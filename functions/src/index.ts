import * as functions from 'firebase-functions';
import * as admin from 'firebase-admin';
import * as crypto from 'crypto';

// Initialize Firebase Admin SDK
admin.initializeApp();
const db = admin.firestore();

// Types
interface AttendanceRecord {
  id: string;
  employeeId: string;
  employeeName: string;
  timestamp: string;          // SERVER TIME (authoritative, cannot be faked) ⭐
  clientTimestamp: string;    // What client claimed (for audit/debugging)
  type: 'check_in' | 'check_out';
  branch: string;
  deviceId: string;
  mode: 'sms';
  syncStatus: 'completed';
  processedAt: admin.firestore.Timestamp;
  smsVerified: boolean;
  senderPhone: string;
  messageBody: string;
  timestampMismatch: boolean; // true if client time differs from server by >5 min
}

interface ParsedSms {
  ATT?: string;
  EMP?: string;
  TS?: string;
  BR?: string;
  DEV?: string;
  TYPE?: 'check_in' | 'check_out';
  SIG?: string;
}

/**
 * Read config from env first, then Firebase Runtime Config.
 */
function readSecret(envName: string, runtimePath: string): string {
  const envValue = process.env[envName];
  if (envValue && envValue.trim().length > 0) {
    return envValue.trim();
  }

  const runtimeConfig = functions.config() as Record<string, any>;
  const pathParts = runtimePath.split('.');
  let current: any = runtimeConfig;

  for (const part of pathParts) {
    if (!current || typeof current !== 'object' || !(part in current)) {
      return '';
    }
    current = current[part];
  }

  return typeof current === 'string' ? current : '';
}

/**
 * Verify Twilio request signature
 * Ensures the webhook is actually from Twilio
 */
function verifyTwilioSignature(
  request: functions.https.Request,
  twilioAuthToken: string
): boolean {
  const twilio_signature = request.header('x-twilio-signature');
  if (!twilio_signature) {
    functions.logger.warn('No Twilio signature header found');
    return false;
  }

  // Get full URL with protocol and query string
  const url = `https://${request.hostname}${request.originalUrl}`;

  // Build the validation string (Twilio uses POST body parameters in order)
  const params = request.body;
  if (!params || typeof params !== 'object') {
    functions.logger.warn('Unexpected Twilio request body type');
    return false;
  }
  let data = url;

  // Add parameters in alphabetical order
  const sortedKeys = Object.keys(params).sort();
  for (const key of sortedKeys) {
    data += key + params[key];
  }

  // Compute signature
  const computed_signature = crypto
    .createHmac('sha1', twilioAuthToken)
    .update(data)
    .digest('base64');

  const isValid =
    computed_signature.length === twilio_signature.length &&
    crypto.timingSafeEqual(
      Buffer.from(computed_signature),
      Buffer.from(twilio_signature)
    );
  functions.logger.log('Twilio signature verification:', isValid);

  return isValid;
}

/**
 * Verify SMS message integrity using HMAC-SHA256
 * This is our custom verification on top of Twilio signature
 */
function verifySmsSignature(
  messageBody: string,
  signature: string,
  hmacSecret: string
): boolean {
  if (!signature) {
    functions.logger.warn('No SMS signature in message');
    return false;
  }

  const expectedSignature = crypto
    .createHmac('sha256', hmacSecret)
    .update(messageBody.substring(0, messageBody.lastIndexOf('|SIG=')))
    .digest('hex')
    .substring(0, 8);

  const isValid = expectedSignature === signature;
  functions.logger.log('SMS HMAC verification:', isValid, {
    expected: expectedSignature,
    received: signature,
  });

  return isValid;
}

/**
 * Parse SMS message format
 * Format: ATD|ATT=<id>|EMP=<123>|TS=<iso8601>|BR=<branch>|DEV=<device>|TYPE=<check_in|check_out>|SIG=<signature>
 */
function parseSmsMessage(messageBody: string): ParsedSms | null {
  try {
    if (!messageBody.startsWith('ATD|')) {
      functions.logger.warn('SMS does not start with ATD|');
      return null;
    }

    const parsed: ParsedSms = {};
    const parts = messageBody.split('|');

    // Skip first part (ATD)
    for (let i = 1; i < parts.length; i++) {
      const [key, ...valueParts] = parts[i].split('=');
      const value = valueParts.join('='); // Handle values with '=' in them

      if (key && value) {
        parsed[key as keyof ParsedSms] = value as any;
      }
    }

    // Validate required fields
    const required = ['EMP', 'TS', 'BR', 'DEV', 'TYPE'];
    for (const field of required) {
      if (!parsed[field as keyof ParsedSms]) {
        functions.logger.warn(`Missing required field: ${field}`);
        return null;
      }
    }

    // Validate TYPE
    if (parsed.TYPE !== 'check_in' && parsed.TYPE !== 'check_out') {
      functions.logger.warn(`Invalid TYPE: ${parsed.TYPE}`);
      return null;
    }

    functions.logger.log('Successfully parsed SMS:', parsed);
    return parsed;
  } catch (error) {
    functions.logger.error('Error parsing SMS:', error);
    return null;
  }
}

/**
 * Validate timestamp is recent (within 1 hour)
 */
function isTimestampValid(timestamp: string, maxAgeHours: number = 1): boolean {
  try {
    const smsTime = new Date(timestamp);
    const now = new Date();
    const diffMs = now.getTime() - smsTime.getTime();
    const diffHours = diffMs / (1000 * 60 * 60);

    const isValid = diffHours <= maxAgeHours && diffHours >= 0;
    functions.logger.log('Timestamp validation:', {
      smsTime: timestamp,
      now: now.toISOString(),
      diffHours: diffHours,
      isValid: isValid,
    });

    return isValid;
  } catch (error) {
    functions.logger.error('Error validating timestamp:', error);
    return false;
  }
}

/**
 * Verify employee phone matches sender
 */
async function verifyEmployeePhone(
  employeeId: string,
  senderPhone: string
): Promise<boolean> {
  try {
    const employeeDoc = await db.collection('employees').doc(employeeId).get();

    if (!employeeDoc.exists) {
      functions.logger.warn(`Employee not found: ${employeeId}`);
      return false;
    }

    const employeePhone = String(employeeDoc.data()?.phone || '').trim();
    const senderPhoneNorm = String(senderPhone || '').trim();
    if (!employeePhone || !senderPhoneNorm) {
      functions.logger.warn('Missing phone for employee verification', {
        employeeId,
        hasEmployeePhone: !!employeePhone,
        hasSenderPhone: !!senderPhoneNorm,
      });
      return false;
    }

    const employeeDigits = employeePhone.replace(/\D/g, '');
    const senderDigits = senderPhoneNorm.replace(/\D/g, '');
    const phoneMatch =
      employeeDigits === senderDigits ||
      (employeeDigits.length >= 10 &&
        senderDigits.length >= 10 &&
        employeeDigits.slice(-10) === senderDigits.slice(-10));

    if (!phoneMatch) {
      functions.logger.warn(
        'Phone mismatch for SMS attendance',
        {
          employeeId,
          expectedLast4: employeeDigits.slice(-4),
          gotLast4: senderDigits.slice(-4),
        }
      );
      return false;
    }

    return true;
  } catch (error) {
    functions.logger.error('Error verifying employee phone:', error);
    return false;
  }
}

/**
 * Check for duplicate attendance today (using SERVER date, not client timestamp)
 * This prevents employees from faking duplicate timestamps
 */
async function checkDuplicateAttendanceServerDate(
  employeeId: string,
  type: 'check_in' | 'check_out'
): Promise<boolean> {
  try {
    // Use SERVER date (cannot be faked by client)
    const now = new Date();
    const startOfDay = new Date(now);
    startOfDay.setHours(0, 0, 0, 0);
    const endOfDay = new Date(now);
    endOfDay.setHours(23, 59, 59, 999);

    const query = db.collection('attendance');
    const snapshot = await query
      .where('employeeId', '==', employeeId)
      .where('type', '==', type)
      .where('timestamp', '>=', startOfDay.toISOString())
      .where('timestamp', '<=', endOfDay.toISOString())
      .where('mode', '==', 'sms')
      .get();

    const isDuplicate = !snapshot.empty;
    functions.logger.log('Duplicate check (server date):', {
      isDuplicate: isDuplicate,
      count: snapshot.size,
      serverDate: startOfDay.toISOString(),
    });

    return isDuplicate;
  } catch (error) {
    functions.logger.error('Error checking duplicate:', error);
    return false;
  }
}

/**
 * Check for duplicate attendance today (using CLIENT timestamp)
 * Kept for backwards compatibility
 */
async function checkDuplicateAttendance(
  employeeId: string,
  type: 'check_in' | 'check_out',
  timestamp: string
): Promise<boolean> {
  try {
    const smsDate = new Date(timestamp);
    const startOfDay = new Date(smsDate);
    startOfDay.setHours(0, 0, 0, 0);
    const endOfDay = new Date(smsDate);
    endOfDay.setHours(23, 59, 59, 999);

    const query = db.collection('attendance');
    const snapshot = await query
      .where('employeeId', '==', employeeId)
      .where('type', '==', type)
      .where('timestamp', '>=', startOfDay.toISOString())
      .where('timestamp', '<=', endOfDay.toISOString())
      .where('mode', '==', 'sms')
      .get();

    const isDuplicate = !snapshot.empty;
    functions.logger.log('Duplicate check:', {
      isDuplicate: isDuplicate,
      count: snapshot.size,
    });

    return isDuplicate;
  } catch (error) {
    functions.logger.error('Error checking duplicate:', error);
    // Don't fail on error - continue processing
    return false;
  }
}

/**
 * Main HTTP endpoint to receive SMS from Twilio
 * POST /processSmsAttendance
 *
 * Twilio sends:
 * - From: sender phone number
 * - Body: SMS message content
 */
export const processSmsAttendance = functions.https.onRequest(
  async (req, res) => {
    try {
      // Only accept POST
      if (req.method !== 'POST') {
        res.status(405).send('Method not allowed');
        return;
      }

      const twilioAuthToken = readSecret(
        'TWILIO_AUTH_TOKEN',
        'twilio.auth_token'
      );
      const hmacSecret = readSecret('SMS_HMAC_SECRET', 'sms.hmac_secret');

      if (!twilioAuthToken) {
        functions.logger.error('TWILIO_AUTH_TOKEN is not configured');
        res.status(500).json({ error: 'Server misconfigured' });
        return;
      }

      functions.logger.log('Processing SMS attendance request', {
        bodyKeys:
          req.body && typeof req.body === 'object' ? Object.keys(req.body) : [],
        headerKeys: Object.keys(req.headers),
      });

      // Verify Twilio signature
      if (!verifyTwilioSignature(req, twilioAuthToken)) {
        functions.logger.warn('Twilio signature verification failed');
        res.status(401).send('Unauthorized');
        return;
      }

      // Extract Twilio fields
      const fromPhone = req.body.From || req.body.from;
      const messageBody = req.body.Body || req.body.body;
      if (!fromPhone) {
        functions.logger.warn('Missing sender phone (From)');
        res.status(400).json({ error: 'Missing sender phone' });
        return;
      }

      if (!messageBody) {
        functions.logger.warn('Missing message body');
        res.status(400).json({ error: 'Missing message_body' });
        return;
      }

      functions.logger.log('Received SMS:', {
        fromLast4: String(fromPhone).replace(/\\D/g, '').slice(-4),
        bodyLength: String(messageBody).length,
      });

      // Parse SMS
      const parsedSms = parseSmsMessage(messageBody);
      if (!parsedSms) {
        functions.logger.warn('Failed to parse SMS message');
        res.status(400).json({ error: 'Invalid SMS format' });
        return;
      }

      const { ATT, EMP, TS, BR, DEV, TYPE, SIG } = parsedSms;

      // Verify signature (optional but recommended)
      let signatureValid = true;
      if (SIG && hmacSecret) {
        signatureValid = verifySmsSignature(messageBody, SIG, hmacSecret);
        if (!signatureValid) {
          functions.logger.warn('Invalid SMS signature');
          // Continue but mark as unverified
        }
      }

      // Validate timestamp
      if (!isTimestampValid(TS!)) {
        functions.logger.warn('SMS timestamp too old or in future');
        res.status(400).json({ error: 'SMS timestamp too old' });
        return;
      }

      // Verify employee exists
      const employeeVerified = await verifyEmployeePhone(EMP!, String(fromPhone));
      if (!employeeVerified) {
        // Don't leak whether the employee exists.
        res.status(401).json({ error: 'Unauthorized' });
        return;
      }

      // ⭐ Check for duplicate using SERVER date (cannot be bypassed by changing device time)
      const isDuplicate = await checkDuplicateAttendanceServerDate(
        EMP!,
        TYPE!
      );
      if (isDuplicate) {
        functions.logger.warn(
          `Duplicate attendance today for ${EMP} - ${TYPE} (using server date)`
        );
        res.status(400).json({ error: 'Already checked in/out today via SMS' });
        return;
      }

      // Generate attendance ID (use ATT from message if provided, otherwise generate)
      const attendanceId = ATT || crypto.randomUUID();

      // ⭐ CRITICAL: Use SERVER timestamp as authoritative (cannot be faked)
      // Client timestamp is for reference only - we override it here
      const serverTimestamp = new Date().toISOString();
      const clientTime = new Date(TS!).getTime();
      const serverTime = new Date(serverTimestamp).getTime();
      const timeDiffMinutes = Math.abs(serverTime - clientTime) / (1000 * 60);
      
      // Flag if client time differs significantly (possible tampering attempt)
      const timestampMismatch = timeDiffMinutes > 5;
      
      if (timestampMismatch) {
        functions.logger.warn(
          `⚠️ TIMESTAMP MISMATCH for employee ${EMP}!`,
          {
            clientTime: TS,
            serverTime: serverTimestamp,
            diffMinutes: timeDiffMinutes.toFixed(1),
            possibleDeviceTimeTamper: timeDiffMinutes > 60,
          }
        );
      }

      // Create attendance record
      const attendanceRecord: AttendanceRecord = {
        id: attendanceId,
        employeeId: EMP!,
        employeeName: 'Pending', // Could fetch from employee doc if needed
        timestamp: serverTimestamp,        // ⭐ SERVER TIME (authoritative)
        clientTimestamp: TS!,              // What they claimed (for audit)
        type: TYPE!,
        branch: BR!,
        deviceId: DEV!,
        mode: 'sms',
        syncStatus: 'completed',
        processedAt: admin.firestore.Timestamp.now(),
        smsVerified: signatureValid,
        senderPhone: fromPhone,
        messageBody: messageBody,
        timestampMismatch: timestampMismatch,  // Flag suspicious timestamps
      };

      // Save to Firebase
      await db.collection('attendance').doc(attendanceId).set(attendanceRecord);

      functions.logger.log('Successfully recorded SMS attendance', {
        attendanceId: attendanceId,
        employeeId: EMP,
        type: TYPE,
        serverTime: serverTimestamp,
        clientTime: TS,
        mismatch: timestampMismatch,
      });

      // Return success response
      res.status(200).json({
        success: true,
        attendanceId: attendanceId,
        message: `${TYPE === 'check_in' ? 'Check-in' : 'Check-out'} recorded successfully via SMS`,
        serverTimestamp: serverTimestamp,  // Confirm to client what server recorded
      });
    } catch (error) {
      functions.logger.error('Error processing SMS:', error);
      res.status(500).json({ error: 'Internal server error' });
    }
  }
);

/**
 * Optional: HTTP endpoint for backend testing
 * GET /smsAttendanceStatus?attendanceId=<id>
 */
export const smsAttendanceStatus = functions.https.onRequest(
  async (req, res) => {
    try {
      const isEmulator =
        !!process.env.FUNCTIONS_EMULATOR || !!process.env.FIREBASE_EMULATOR_HUB;

      // This endpoint is for debugging only. Require admin auth in production.
      if (!isEmulator) {
        const authHeader = String(req.headers.authorization || '');
        const hasBearer = authHeader.startsWith('Bearer ');
        const idToken = hasBearer ? authHeader.substring('Bearer '.length).trim() : '';
        if (!idToken) {
          res.status(401).send('Unauthorized');
          return;
        }

        const decoded = await admin.auth().verifyIdToken(idToken);
        const requesterId = decoded.uid;
        const requesterDoc = await db
          .collection('employees')
          .doc(requesterId)
          .get();
        const requester = requesterDoc.data() as any;
        const role = String(requester?.role || '').toLowerCase();
        const perms = Array.isArray(requester?.permissions)
          ? requester.permissions.map(String)
          : [];
        const isAdmin = role === 'admin' || perms.includes('manage_system');
        if (!isAdmin) {
          res.status(403).send('Forbidden');
          return;
        }
      }

      const attendanceId = req.query.attendanceId as string;

      if (!attendanceId) {
        res.status(400).json({ error: 'Missing attendanceId parameter' });
        return;
      }

      const doc = await db.collection('attendance').doc(attendanceId).get();

      if (!doc.exists) {
        res.status(404).json({ error: 'Attendance record not found' });
        return;
      }

      res.status(200).json({
        success: true,
        data: doc.data(),
      });
    } catch (error) {
      functions.logger.error('Error fetching attendance status:', error);
      res.status(500).json({ error: 'Internal server error' });
    }
  }
);

/**
 * Optional: Scheduled function to clean up old pending SMS records
 * Runs daily, deletes records older than 7 days with syncStatus='pending'
 */
export const cleanupOldSmsRecords = functions.pubsub
  .schedule('every day 02:00')
  .timeZone('Asia/Kolkata')
  .onRun(async (context) => {
    try {
      const sevenDaysAgo = new Date();
      sevenDaysAgo.setDate(sevenDaysAgo.getDate() - 7);

      const snapshot = await db.collection('attendance')
        .where('mode', '==', 'sms')
        .where('syncStatus', '==', 'pending')
        .where('processedAt', '<', sevenDaysAgo)
        .get();

      let deleteCount = 0;
      const batch = db.batch();

      snapshot.docs.forEach((doc) => {
        batch.delete(doc.ref);
        deleteCount++;
      });

      if (deleteCount > 0) {
        await batch.commit();
        functions.logger.log(
          `Cleaned up ${deleteCount} old SMS records`
        );
      }

      return { success: true, deletedCount: deleteCount };
    } catch (error) {
      functions.logger.error('Error cleaning up old SMS records:', error);
      return { success: false, error: String(error) };
    }
  });

/**
 * Keep public login lookup docs in sync with employees records.
 *
 * The Flutter app supports "Phone / Employee ID" login by first resolving an
 * identifier to the user's email via `login_lookup/{docId}` (public get-only),
 * then signing in with Firebase Auth email+password.
 */
function _digitsOnly(value: string): string {
  return (value || '').replace(/\D/g, '');
}

function _phoneLookupId(phoneE164: string): string {
  const digits = _digitsOnly(phoneE164);
  return digits ? `phone_${digits}` : '';
}

function _codeLookupId(code: string): string {
  const norm = (code || '').trim().toUpperCase();
  return norm ? `code_${norm}` : '';
}

export const syncLoginLookup = functions.firestore
  .document('employees/{employeeId}')
  .onWrite(async (change, context) => {
    const employeeId = String(context.params.employeeId || '').trim();
    if (!employeeId) return;

    const before = change.before.exists ? (change.before.data() as any) : null;
    const after = change.after.exists ? (change.after.data() as any) : null;

    const lookupCol = db.collection('login_lookup');

    const beforePhoneId = before
      ? _phoneLookupId(String(before.phone || ''))
      : '';
    const beforeCodeId = before
      ? _codeLookupId(String(before.employeeCode || ''))
      : '';

    // Employee deleted: remove old lookups.
    if (!after) {
      const batch = db.batch();
      let ops = 0;
      if (beforePhoneId) {
        batch.delete(lookupCol.doc(beforePhoneId));
        ops++;
      }
      if (beforeCodeId) {
        batch.delete(lookupCol.doc(beforeCodeId));
        ops++;
      }
      if (ops > 0) {
        await batch.commit();
      }
      return;
    }

    const email = String(after.email || '').trim();
    const phone = String(after.phone || '').trim();
    const code = String(after.employeeCode || '').trim();
    const isActive = after.isActive !== false;
    const updatedAt = new Date().toISOString();

    const afterPhoneId = _phoneLookupId(phone);
    const afterCodeId = _codeLookupId(code);

    const batch = db.batch();
    let ops = 0;

    // Delete stale ids if key fields changed (or were removed).
    if (beforePhoneId && beforePhoneId != afterPhoneId) {
      batch.delete(lookupCol.doc(beforePhoneId));
      ops++;
    }
    if (beforeCodeId && beforeCodeId != afterCodeId) {
      batch.delete(lookupCol.doc(beforeCodeId));
      ops++;
    }

    if (!email) {
      functions.logger.warn('syncLoginLookup: missing email, skipping upsert', {
        employeeId,
        afterPhoneId,
        afterCodeId,
      });
      if (ops > 0) {
        await batch.commit();
      }
      return;
    }

    if (afterPhoneId) {
      batch.set(
        lookupCol.doc(afterPhoneId),
        {
          type: 'phone',
          uid: employeeId,
          email,
          isActive,
          updatedAt,
        },
        { merge: true }
      );
      ops++;
    }

    if (afterCodeId) {
      batch.set(
        lookupCol.doc(afterCodeId),
        {
          type: 'code',
          uid: employeeId,
          email,
          isActive,
          updatedAt,
        },
        { merge: true }
      );
      ops++;
    }

    if (ops > 0) {
      await batch.commit();
      functions.logger.log('syncLoginLookup: updated', {
        employeeId,
        afterPhoneId,
        afterCodeId,
        isActive,
      });
    }
  });
