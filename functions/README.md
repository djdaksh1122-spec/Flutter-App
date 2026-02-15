# Firebase Cloud Functions - SMS Attendance Backend

## Overview

This is the backend service for SMS-based attendance recording. It receives SMS messages from employees via Twilio webhook and records them in Firestore.

## Architecture

```
Employee Phone
    ↓ (sends SMS)
Twilio Number: +1XXXXXXXXXX
    ↓ (webhook POST)
Firebase Cloud Function: processSmsAttendance
    ↓ (parse and validate)
Firestore Database (attendance collection)
    ↓ (Cloud Firestore listeners)
Flutter App (updates history)
```

## Project Structure

```
functions/
├── src/
│   └── index.ts              # Main backend code
├── package.json              # Dependencies and scripts
├── tsconfig.json             # TypeScript configuration
├── .gitignore                # Don't commit secrets
├── .env.example              # Example environment variables
└── README.md                 # This file
```

## Required Functions

### `processSmsAttendance` (HTTP)

**Endpoint:** `POST /processSmsAttendance`

**Triggered by:** Twilio webhook when SMS received

**Input:**
```json
{
  "From": "+16025551234",
  "Body": "ATD|ATT=uuid|EMP=001|TS=2026-02-13T14:30:00Z|BR=Main|DEV=device|TYPE=check_in|SIG=abc123"
}
```

**Output:**
```json
{
  "success": true,
  "attendanceId": "uuid",
  "message": "Check-in recorded successfully via SMS"
}
```

**Validation:**
- Twilio request signature ✓
- SMS message format ✓
- Employee exists ✓
- Timestamp recent (< 1 hour) ✓
- No duplicate today ✓
- HMAC signature (optional) ✓

### `smsAttendanceStatus` (HTTP)

**Endpoint:** `GET /smsAttendanceStatus?attendanceId=<id>`

**Used for:** Checking if SMS attendance was recorded

**Output:**
```json
{
  "success": true,
  "data": {
    "id": "uuid",
    "employeeId": "001",
    "type": "check_in",
    "mode": "sms",
    "syncStatus": "completed"
  }
}
```

### `cleanupOldSmsRecords` (Scheduled)

**Trigger:** Daily at 02:00 IST

**Purpose:** Delete pending SMS records older than 7 days

**Schedule:** `every day 02:00` (Asia/Kolkata timezone)

## Setup Instructions

### 1. Install Dependencies

```bash
cd functions
npm install
```

### 2. Configure Secrets

```bash
firebase functions:secrets:set TWILIO_ACCOUNT_SID
firebase functions:secrets:set TWILIO_AUTH_TOKEN
firebase functions:secrets:set TWILIO_PHONE_NUMBER
firebase functions:secrets:set SMS_HMAC_SECRET
```

See [DEPLOYMENT_CHECKLIST.md](../DEPLOYMENT_CHECKLIST.md) for detailed steps.

### 3. Build

```bash
npm run build
```

### 4. Deploy

```bash
firebase deploy --only functions
```

## Development

### Local Testing

```bash
# Build TypeScript
npm run build

# Start emulator
firebase emulators:start --only functions

# In another terminal, test endpoint
curl -X POST http://localhost:5001/attendance-sync-3d9ec/us-central1/processSmsAttendance \
  -H 'Content-Type: application/json' \
  -d '{"From":"+16025551234","Body":"ATD|ATT=test|EMP=001|..."}'
```

### View Logs

```bash
# Real-time logs
firebase functions:log

# Filter by function
firebase functions:log --function=processSmsAttendance

# View in console
# https://console.firebase.google.com → Cloud Functions → Logs
```

### Debug Mode

Edit `src/index.ts`:
```typescript
functions.logger.log('Debug message', { data: someData });
functions.logger.warn('Warning message');
functions.logger.error('Error message', error);
```

Then view in Firebase Console logs.

## SMS Message Format

### Structure

```
ATD|ATT=<id>|EMP=<emp_id>|TS=<timestamp>|BR=<branch>|DEV=<device>|TYPE=<type>|SIG=<sig>
```

### Fields

| Field | Example | Required | Description |
|-------|---------|----------|-------------|
| ATT | `u123-abc-456` | No | Attendance ID (UUID, auto-generated if missing) |
| EMP | `001` | Yes | Employee ID |
| TS | `2026-02-13T14:30:00Z` | Yes | ISO 8601 timestamp |
| BR | `Main` | Yes | Branch name |
| DEV | `device-123` | Yes | Device identifier |
| TYPE | `check_in` | Yes | `check_in` or `check_out` |
| SIG | `a1b2c3d4` | No | HMAC signature (first 8 chars) |

### Example Message

```
ATD|ATT=550e8400-e29b-41d4-a716-446655440000|EMP=001|TS=2026-02-13T14:30:00.000Z|BR=Main|DEV=REDMINote11Pro|TYPE=check_in|SIG=abc12345
```

## Firestore Schema

### Collection: attendance

```
attendance/{attendanceId}
├── id: string                    # Attendance ID
├── employeeId: string            # Employee reference
├── employeeName: string          # Employee name snapshot
├── type: string                  # "check_in" or "check_out"
├── timestamp: string             # ISO 8601 timestamp
├── branch: string                # Branch name
├── deviceId: string              # Device that recorded it
├── mode: string                  # "sms", "online", or "offline"
├── syncStatus: string            # "completed", "pending", "failed"
├── processedAt: Timestamp        # Server timestamp
├── smsVerified: boolean          # HMAC signature valid
├── senderPhone: string           # Phone that sent SMS
└── messageBody: string           # Original SMS message
```

### Collection: employees

```
employees/{employeeId}
├── name: string
├── phone: string
├── email: string
├── branch: string
├── role: string
└── ...
```

## Security Considerations

### 1. Twilio Signature Verification ✓

```typescript
verifyTwilioSignature(req, '', twilioAuthToken)
```

Validates that the webhook came from Twilio, not attacker.

### 2. Message Format Validation ✓

```typescript
parseSmsMessage(messageBody)
```

Ensures message starts with `ATD|` and has all required fields.

### 3. Employee Verification ✓

```typescript
verifyEmployeePhone(employeeId, senderPhone)
```

Checks sender phone matches employee in database.

### 4. Timestamp Validation ✓

```typescript
isTimestampValid(timestamp, 1) // Max 1 hour old
```

Prevents replay attacks using old timestamps.

### 5. Duplicate Prevention ✓

```typescript
checkDuplicateAttendance(employeeId, type, timestamp)
```

Ensures only one check-in/out per day per employee.

### 6. HMAC Signature (Optional) ✓

```typescript
verifySmsSignature(messageBody, signature, hmacSecret)
```

Additional verification using shared secret (optional).

## Error Handling

| Error | HTTP Status | Meaning | Solution |
|-------|-------------|---------|----------|
| `Method not allowed` | 405 | Request not POST | Use POST method |
| `Unauthorized` | 401 | Twilio signature invalid | Check webhook URL correct |
| `Missing message_body` | 400 | No SMS content | SMS service issue |
| `Invalid SMS format` | 400 | Doesn't start with `ATD\|` | Check message format in app |
| `Employee not found` | 400 | EMP ID doesn't exist | Create employee in Firestore |
| `Invalid timestamp` | 400 | Timestamp > 1 hour old | Check device clock |
| `Duplicate attendance` | 400 | Already checked in today | Different employee ID or wait until tomorrow |
| `Internal server error` | 500 | Unexpected error | Check function logs |

## Monitoring

### Metrics to Track

1. **Function Invocation Count**
   - Expected: 2x daily per employee
   - Alert if: > 5x per employee per day (possible duplicates)

2. **Function Duration**
   - Target: < 500ms
   - Alert if: > 2000ms (database latency issue)

3. **Error Rate**
   - Target: < 1%
   - Alert if: > 5% (possible configuration issue)

4. **Unauthorized Requests**
   - Target: None
   - Alert if: > 0 (possible attack)

### View Metrics

**Firebase Console:**
1. Cloud Functions → `processSmsAttendance`
2. Metrics tab
3. Check Invocations, Duration, Error Count

**Command Line:**
```bash
firebase functions:log --filter="ERROR"
```

## Costs

**Typical monthly costs (100 employees):**
- Twilio SMS receive: $0.0075 × 200 = $1.50
- Twilio phone rental: $1.00
- Cloud Functions: ~$0.40
- Firestore: ~$0.10
- **Total: ~$3/month**

## Troubleshooting

### SMS not being received

1. Check Twilio webhook URL in Console
2. Verify function is deployed: `firebase functions:list`
3. Check function logs: `firebase functions:log`
4. Test webhook in Twilio Console

### "Employee not found" error

1. Verify employee exists in Firestore
2. Check employee ID matches EMP field in SMS
3. Ensure employee has `phone` field

### High latency

1. Check Firestore read/write quota
2. Check network connectivity
3. Monitor function duration in Firebase Console

### Duplicate records

1. This is expected if SMS sent twice
2. Backend validates no duplicate per day
3. Check duplicate error in logs

## Support

- **Firebase Docs:** https://firebase.google.com/docs
- **Cloud Functions:** https://firebase.google.com/docs/functions
- **Twilio Docs:** https://www.twilio.com/docs
- **Project Guide:** See [TWILIO_SMS_SETUP.md](../TWILIO_SMS_SETUP.md)

---

**Generated:** February 13, 2026  
**Version:** 1.0  
**Project:** attendance-sync-3d9ec
