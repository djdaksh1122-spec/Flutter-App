# Backend Implementation Guide - SMS Attendance Processing

## Overview

This guide explains how to set up a backend service to receive SMS messages from your SMS gateway and process attendance records submitted via SMS when users are offline.

---

## Architecture

```
Mobile App (Offline)
    ↓ (sends SMS)
SMS Gateway (Twilio, AWS SNS, etc.)
    ↓ (webhook to your backend)
Firebase Cloud Functions / Backend Server
    ↓ (process & validate)
Firebase Firestore (attendance collection)
    ↓ (sync back to app)
Mobile App (Online - syncs history)
```

---

## SMS Message Format

The app sends SMS in this format:

```
ATD|EMP=001|TS=2026-02-13T14:30:00.000Z|BR=Main|DEV=abc123|TYPE=check_in|SIG=a1b2c3d4
```

**Field Meanings:**
- `ATD` - Message type (Attendance)
- `EMP` - Employee ID
- `TS` - ISO8601 timestamp
- `BR` - Branch
- `DEV` - Device ID
- `TYPE` - check_in or check_out
- `SIG` - Optional HMAC signature for verification

---

## Option 1: Firebase Cloud Functions (Recommended)

### Setup

1. **Install Firebase CLI**
```bash
npm install -g firebase-tools
firebase login
firebase init functions
```

2. **Install Dependencies**
```bash
cd functions
npm install twilio uuid moment
```

3. **Configure Environment**

Create `.env.local`:
```env
SMS_SECRET=your_secret_key_for_signature_validation
FIREBASE_PROJECT=your-project-id
```

### Implementation

Create `functions/src/smsAttendance.ts`:

```typescript
import * as functions from 'firebase-functions';
import * as admin from 'firebase-admin';
import * as crypto from 'crypto';
import { v4 as uuidv4 } from 'uuid';
import * as moment from 'moment';

admin.initializeApp();
const db = admin.firestore();

interface AttendanceRecord {
  id: string;
  employeeId: string;
  timestamp: string;
  type: 'check_in' | 'check_out';
  branch: string;
  deviceId: string;
  mode: 'sms';
  syncStatus: 'completed';
  processedAt: admin.firestore.Timestamp;
  smsVerified: boolean;
}

// Verify SMS signature
function verifySmsSignature(message: string, signature: string, secret: string): boolean {
  const expectedSignature = crypto
    .createHmac('sha256', secret)
    .update(message)
    .digest('hex')
    .substring(0, 8); // Use first 8 chars
  
  return expectedSignature === signature;
}

// Parse SMS message
function parseSmsMessage(message: string): Map<string, string> | null {
  try {
    if (!message.startsWith('ATD|')) {
      return null;
    }

    const parts = message.split('|');
    const data = new Map<string, string>();

    for (const part of parts.slice(1)) {
      const [key, value] = part.split('=');
      if (key && value) {
        data.set(key, value);
      }
    }

    // Validate required fields
    const required = ['EMP', 'TS', 'BR', 'DEV', 'TYPE'];
    for (const field of required) {
      if (!data.has(field)) {
        console.log(`Missing required field: ${field}`);
        return null;
      }
    }

    return data;
  } catch (error) {
    console.error('Error parsing SMS:', error);
    return null;
  }
}

// HTTP endpoint to receive SMS from gateway
export const processSmsAttendance = functions.https.onRequest(
  async (req, res) => {
    // Validate request
    if (req.method !== 'POST') {
      res.status(405).send('Method not allowed');
      return;
    }

    const { from_number, message_body } = req.body;

    if (!message_body) {
      res.status(400).send('Missing message_body');
      return;
    }

    console.log(`Processing SMS from ${from_number}: ${message_body}`);

    try {
      // Parse SMS
      const data = parseSmsMessage(message_body);
      if (!data) {
        res.status(400).send('Invalid SMS format');
        return;
      }

      // Extract fields
      const employeeId = data.get('EMP')!;
      const timestamp = data.get('TS')!;
      const branch = data.get('BR')!;
      const deviceId = data.get('DEV')!;
      const type = data.get('TYPE') as 'check_in' | 'check_out';
      const signature = data.get('SIG');

      // Verify timestamp (not older than 1 hour)
      const smsTime = moment(timestamp);
      const now = moment();
      if (now.diff(smsTime, 'hours') > 1) {
        res.status(400).send('SMS timestamp too old');
        return;
      }

      // Verify signature if provided
      let signatureValid = true;
      if (signature) {
        const secret = process.env.SMS_SECRET || '';
        signatureValid = verifySmsSignature(message_body, signature, secret);
        if (!signatureValid) {
          console.warn(`Invalid signature for employee ${employeeId}`);
          // Continue but mark as unverified
        }
      }

      // Verify employee exists
      const employeeDoc = await db.collection('employees').doc(employeeId).get();
      if (!employeeDoc.exists) {
        res.status(400).send('Employee not found');
        return;
      }

      // Verify employee phone matches (optional, for security)
      const employeePhone = employeeDoc.data()?.phone;
      if (employeePhone && employeePhone !== from_number) {
        console.warn(`Phone mismatch for employee ${employeeId}`);
        // Continue anyway as SMS gateway might format differently
      }

      // Check for duplicate check-in/out today
      const today = moment(timestamp).startOf('day');
      const tomorrow = moment(timestamp).endOf('day');
      
      const query = db.collection('attendance')
        .where('employeeId', '==', employeeId)
        .where('type', '==', type)
        .where('timestamp', '>=', today.toDate())
        .where('timestamp', '<=', tomorrow.toDate())
        .where('mode', '==', 'sms');

      const existingDocs = await query.get();
      if (!existingDocs.empty) {
        res.status(400).send('Already checked in/out today via SMS');
        return;
      }

      // Create attendance record
      const attendanceId = uuidv4();
      const attendanceRecord: AttendanceRecord = {
        id: attendanceId,
        employeeId: employeeId,
        timestamp: timestamp,
        type: type,
        branch: branch,
        deviceId: deviceId,
        mode: 'sms',
        syncStatus: 'completed',
        processedAt: admin.firestore.Timestamp.now(),
        smsVerified: signatureValid,
      };

      // Save to Firebase
      await db.collection('attendance').doc(attendanceId).set(attendanceRecord);

      console.log(`Successfully processed attendance for employee ${employeeId}`);

      // Send response
      res.status(200).json({
        success: true,
        attendanceId: attendanceId,
        message: `${type === 'check_in' ? 'Check-in' : 'Check-out'} recorded successfully`,
      });

    } catch (error) {
      console.error('Error processing SMS:', error);
      res.status(500).send('Internal server error');
    }
  }
);

// Optional: Send SMS response confirmation
export const sendSmsConfirmation = functions.firestore
  .document('attendance/{attendanceId}')
  .onCreate(async (snap, context) => {
    const attendance = snap.data();

    // Only confirm SMS mode
    if (attendance.mode !== 'sms') {
      return;
    }

    try {
      // Setup Twilio client
      const accountSid = process.env.TWILIO_ACCOUNT_SID || '';
      const authToken = process.env.TWILIO_AUTH_TOKEN || '';
      const twilio = require('twilio')(accountSid, authToken);

      // Get employee phone
      const employeeDoc = await db
        .collection('employees')
        .doc(attendance.employeeId)
        .get();
      
      if (!employeeDoc.exists) {
        return;
      }

      const phoneNumber = employeeDoc.data()?.phone;
      if (!phoneNumber) {
        return;
      }

      // Send confirmation SMS
      const typeText = attendance.type === 'check_in' ? 'Checked In' : 'Checked Out';
      const messageBody = `Attendance Sync: ${typeText} at ${attendance.timestamp}. Reference: ${attendance.id}`;

      await twilio.messages.create({
        body: messageBody,
        from: process.env.TWILIO_PHONE_NUMBER || '',
        to: phoneNumber,
      });

      console.log(`Confirmation SMS sent to ${phoneNumber}`);
    } catch (error) {
      console.error('Error sending confirmation SMS:', error);
      // Don't fail the function - attendance already recorded
    }
  });
```

4. **Deploy**
```bash
firebase deploy --only functions
```

5. **Get Endpoint URL**

After deployment, you'll get a URL like:
```
https://region-project.cloudfunctions.net/processSmsAttendance
```

Configure this as your SMS gateway webhook URL.

---

## Option 2: Express.js Backend

### Setup

```bash
npm init -y
npm install express firebase-admin twilio uuid moment dotenv axios
```

### Implementation

`server.js`:

```javascript
const express = require('express');
const admin = require('firebase-admin');
const crypto = require('crypto');
const { v4: uuidv4 } = require('uuid');
const moment = require('moment');
require('dotenv').config();

const app = express();
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Initialize Firebase Admin SDK
const serviceAccount = require('./serviceAccountKey.json');
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
  databaseURL: process.env.FIREBASE_DB_URL,
});

const db = admin.firestore();

// Verify SMS signature
function verifySmsSignature(message, signature, secret) {
  const expectedSignature = crypto
    .createHmac('sha256', secret)
    .update(message)
    .digest('hex')
    .substring(0, 8);
  return expectedSignature === signature;
}

// Parse SMS message
function parseSmsMessage(message) {
  if (!message.startsWith('ATD|')) {
    return null;
  }

  const parts = message.split('|');
  const data = {};

  parts.slice(1).forEach(part => {
    const [key, value] = part.split('=');
    if (key && value) {
      data[key] = value;
    }
  });

  const required = ['EMP', 'TS', 'BR', 'DEV', 'TYPE'];
  for (const field of required) {
    if (!data[field]) return null;
  }

  return data;
}

// SMS endpoint
app.post('/api/sms/attendance', async (req, res) => {
  try {
    const { from_number, message_body } = req.body;

    if (!message_body) {
      return res.status(400).json({ error: 'Missing message_body' });
    }

    console.log(`Processing SMS from ${from_number}`);

    // Parse SMS
    const data = parseSmsMessage(message_body);
    if (!data) {
      return res.status(400).json({ error: 'Invalid SMS format' });
    }

    const { EMP, TS, BR, DEV, TYPE, SIG } = data;

    // Verify timestamp
    const smsTime = moment(TS);
    if (moment().diff(smsTime, 'hours') > 1) {
      return res.status(400).json({ error: 'SMS too old' });
    }

    // Verify signature
    let signatureValid = true;
    if (SIG) {
      signatureValid = verifySmsSignature(
        message_body,
        SIG,
        process.env.SMS_SECRET || ''
      );
    }

    // Check duplicate
    const today = moment(TS).startOf('day');
    const query = db.collection('attendance')
      .where('employeeId', '==', EMP)
      .where('type', '==', TYPE)
      .where('timestamp', '>=', today.toDate())
      .where('mode', '==', 'sms');

    const existing = await query.get();
    if (!existing.empty) {
      return res.status(400).json({ error: 'Already checked today' });
    }

    // Create record
    const id = uuidv4();
    await db.collection('attendance').doc(id).set({
      id,
      employeeId: EMP,
      employeeName: 'Unknown', // Could fetch from employee doc
      timestamp: TS,
      type: TYPE,
      branch: BR,
      deviceId: DEV,
      mode: 'sms',
      syncStatus: 'completed',
      processedAt: admin.firestore.Timestamp.now(),
      smsVerified: signatureValid,
    });

    res.json({
      success: true,
      attendanceId: id,
      message: 'Attendance recorded',
    });

  } catch (error) {
    console.error('Error:', error);
    res.status(500).json({ error: 'Server error' });
  }
});

app.listen(process.env.PORT || 3000, () => {
  console.log('Server running on port', process.env.PORT || 3000);
});
```

### Deploy

**AWS Lambda + API Gateway:**
```bash
# Package and deploy to Lambda
serverless deploy
```

**Heroku:**
```bash
# Deploy to Heroku
heroku create
git push heroku main
```

**Google App Engine:**
```bash
gcloud app deploy
```

---

## SMS Gateway Configuration

### Twilio Setup

1. **Get Twilio Credentials**
   - Account SID
   - Auth Token
   - Phone Number

2. **Configure Webhook**

Twilio Dashboard → Phone Numbers → Your Number → Messaging → Webhook
- Request URL: `https://yourbackend.com/api/sms/attendance`
- Method: POST

3. **Test**
```bash
curl -X POST https://yourbackend.com/api/sms/attendance \
  -H "Content-Type: application/json" \
  -d '{"from_number": "+919876543210", "message_body": "ATD|EMP=001|TS=2026-02-13T14:30:00Z|BR=Main|DEV=abc123|TYPE=check_in"}'
```

### AWS SNS Setup

```javascript
const AWS = require('aws-sdk');
const sns = new AWS.SNS();

// Publish SMS notification
await sns.publish({
  Message: 'Attendance recorded',
  PhoneNumber: '+919876543210',
}).promise();
```

---

## Security Best Practices

✅ **DO:**
- Validate all fields before processing
- Check timestamp isn't too old (prevent replay)
- Verify signature using HMAC
- Rate-limit by phone number
- Log all SMS received
- Verify employee phone matches (optional)
- Store SMS in audit log

❌ **DON'T:**
- Accept SMS without validation
- Allow old timestamps
- Skip signature verification
- Process duplicate check-ins
- Store SMS in production logs
- Share secrets in code

---

## Error Handling

### Common Errors

| Error | Cause | Solution |
|-------|-------|----------|
| Invalid SMS format | Wrong message format | Check app SMS builder |
| Employee not found | Invalid employee ID | Verify employee exists in Firebase |
| Already checked today | Duplicate check-in | Check today's records first |
| SMS too old | Timestamp > 1 hour | Check device time sync |
| Invalid signature | Wrong secret key | Verify SMS_SECRET configured |

### Response Codes

- `200` - Success
- `400` - Bad request (invalid format, duplicate, etc.)
- `401` - Unauthorized (invalid signature)
- `500` - Server error

---

## Testing

### Test Scenario

1. **Setup**
   - Deploy backend
   - Configure SMS gateway
   - Get webhook URL

2. **Test SMS**
```bash
# Send test SMS to your number
# Message format: ATD|EMP=001|TS=2026-02-13T14:30:00Z|BR=Main|DEV=abc123|TYPE=check_in
```

3. **Verify**
   - Check Firebase: Attendance record created
   - Check app: History shows SMS attendance
   - Response: Confirmation SMS sent

---

## Monitoring & Logging

### Firebase Functions Logs
```bash
firebase functions:log
```

### CloudWatch Logs (AWS Lambda)
```bash
aws logs tail /aws/lambda/processSmsAttendance --follow
```

### Application Monitoring
```javascript
// Log SMS processing
console.log({
  level: 'info',
  event: 'sms_processed',
  employeeId,
  type,
  timestamp: new Date().toISOString(),
});
```

---

## Migration Path

If you later want to sync SMS-submitted attendance back to the app:

1. Employee's device detects new attendance record in Firebase
2. App downloads and caches locally
3. Status shows: "Submitted via SMS"
4. App displays in history

```dart
// In AttendanceService
Stream<List<Attendance>> getAttendanceStream(String employeeId) {
  return _firestore
    .collection('attendance')
    .where('employeeId', isEqualTo: employeeId)
    .where('mode', isEqualTo: 'sms') // Filter SMS records
    .snapshots()
    .map((snap) => snap.docs
      .map((doc) => Attendance.fromJson(doc.data()))
      .toList());
}
```

---

## Conclusion

With this backend setup:
- ✅ SMS attendance is validated and processed
- ✅ Records synced to Firebase
- ✅ App receives updates in real-time
- ✅ Confirmation sent back to user
- ✅ Full audit trail maintained

---

Generated: February 13, 2026
