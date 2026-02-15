# SMS Backend Setup Guide - Twilio + Firebase Cloud Functions

## Overview

This guide walks through deploying an SMS attendance backend that:
- ✅ Receives SMS from employees via Twilio  
- ✅ Validates message format and sender phone
- ✅ Records attendance in Firebase Firestore
- ✅ Prevents duplicate check-ins
- ✅ Syncs back to app automatically

---

## Quick Start (5 minutes)

### 1. Install Firebase CLI

```bash
# Windows
npm install -g firebase-tools

# macOS/Linux  
npm install -g firebase-tools
```

### 2. Login to Firebase

```bash
firebase login
```

### 3. Set Up Firebase Project Credentials

```bash
firebase init
```
When prompted:
- Select project: `attendance-sync-3d9ec`
- Skip other options (we only need functions)

### 4. Set Secrets

```bash
# Set Twilio credentials as secrets (not in code)
firebase functions:secrets:set TWILIO_ACCOUNT_SID
# Paste: YOUR_ACTUAL_TWILIO_ACCOUNT_SID

firebase functions:secrets:set TWILIO_AUTH_TOKEN
# Paste: YOUR_ACTUAL_TWILIO_AUTH_TOKEN (NEW ONE - not the old one)

firebase functions:secrets:set TWILIO_PHONE_NUMBER
# Paste: YOUR_ACTUAL_TWILIO_PHONE_NUMBER

firebase functions:secrets:set SMS_HMAC_SECRET
# Generate: node -e "console.log(require('crypto').randomBytes(16).toString('hex'))"
```

### 5. Deploy

```bash
cd functions
npm install
npm run build
firebase deploy --only functions
```

---

## Detailed Setup

### Step 1: Install Node.js (if not already installed)

```bash
# Check if Node.js is installed
node --version

# If not, download from https://nodejs.org/
# Choose LTS version (v20+)
```

### Step 2: Set Up Project Structure (Already done)

Your project structure should look like:
```
flutter_app/
├── functions/
│   ├── src/
│   │   └── index.ts          ← Main backend code
│   ├── package.json          ← Dependencies
│   ├── tsconfig.json         ← TypeScript config
│   └── .env.example          ← Example secrets
├── firebase.json             ← Firebase config
└── lib/
    └── services/
        └── sms_service.dart  ← Flutter app
```

### Step 3: Install Dependencies

```bash
cd functions
npm install
```

This installs:
- `firebase-functions` - Firebase function framework
- `firebase-admin` - Firebase SDK for backend
- `twilio` - Twilio SDK (optional, for sending SMS back)
- `uuid` - Generate unique IDs
- `typescript` - TypeScript compiler

### Step 4: Configure Firebase Project

#### Option A: If You Already Have Firebase Initialized

```bash
# List your Firebase projects
firebase projects:list

# Set project
firebase use attendance-sync-3d9ec
```

#### Option B: Initialize Firebase (If New Project)

```bash
firebase init
```

When prompted:
```
? Which Firebase features do you want to set up?
→ (Space to select) → Functions → Enter

? Which project do you want to associate as default?
→ attendance-sync-3d9ec

? What language would you like to use to write Cloud Functions?
→ TypeScript

? Do you want to use ESLint?
→ y (recommended)

? Do you want to install dependencies now?
→ y
```

### Step 5: Set Firebase Secrets

Store your credentials securely as Firebase secrets (not in code):

```bash
# Twilio Account SID
firebase functions:secrets:set TWILIO_ACCOUNT_SID
# When prompted, paste: ACXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX
# Press Enter

# Twilio Auth Token  
firebase functions:secrets:set TWILIO_AUTH_TOKEN
# When prompted, paste: TWILIO_AUTH_TOKEN_REDACTED
# Press Enter

# Twilio Phone Number
firebase functions:secrets:set TWILIO_PHONE_NUMBER
# When prompted, paste: +1XXXXXXXXXX
# Press Enter

# Your HMAC Secret for SMS verification
firebase functions:secrets:set SMS_HMAC_SECRET
# Generate a random string: openssl rand -hex 16
# Result might be: abc123def456ghi789jkl012mno345pq
# Press Enter
```

**To view saved secrets:**
```bash
firebase functions:config:get
```

### Step 6: Update Firestore Security Rules

Update `firestore.rules` to allow Cloud Functions to write attendance:

```bash
# Create/update firestore.rules
```

Example rules for Firestore:
```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Employees can only read/write their own data
    match /employees/{employeeId} {
      allow read, write: if request.auth.uid == employeeId;
    }

    // Attendance records (functions can write, users can read their own)
    match /attendance/{attendanceId} {
      allow create: if request.auth == null; // Cloud Functions
      allow read: if request.auth != null;    // Authenticated users
      allow write: if request.auth.uid == resource.data.employeeId;
    }

    // Roles (admin only)
    match /roles/{roleId} {
      allow read: if request.auth != null;
      allow write: if request.auth.token.role == 'admin';
    }
  }
}
```

### Step 7: Build and Deploy

```bash
# Build TypeScript
npm run build

# Deploy Cloud Functions
firebase deploy --only functions
```

You should see output:
```
✔ functions[processSmsAttendance(us-central1)]: Successful
✔ functions[smsAttendanceStatus(us-central1)]: Successful
✔ functions[cleanupOldSmsRecords(us-central1)]: Successful
```

**Copy the HTTPS function URL** - looks like:
```
https://us-central1-attendance-sync-3d9ec.cloudfunctions.net/processSmsAttendance
```

---

## Configure Twilio Webhook

Now tell Twilio where to send SMS messages.

### Step 1: Get Twilio Console

1. Go to https://www.twilio.com/console
2. Login with your Twilio account
3. Navigate to **Phone Numbers** → **Manage Numbers** → **Active Numbers**
4. Click on your number: **+1XXXXXXXXXX**

### Step 2: Set Messaging Webhook

Under **Messaging → A Message Comes In:**
- Set **Webhook URL** to your Firebase Function URL
  ```
  https://us-central1-attendance-sync-3d9ec.cloudfunctions.net/processSmsAttendance
  ```
- Method: **HTTP POST**
- Save

This tells Twilio: "When you receive an SMS, send the details to this URL"

### Step 3: Test Webhook (Optional)

Click **Test** button in Twilio dashboard to simulate incoming SMS.

---

## Configure Flutter App

### Update App Constants

In `lib/utils/constants.dart`, the SMS gateway is already set:

```dart
static const String smsGatewayNumber = String.fromEnvironment(
  'SMS_GATEWAY_NUMBER',
  defaultValue: '',
);
```

### Run App with SMS Gateway

```bash
flutter run --dart-define=SMS_GATEWAY_NUMBER=+1XXXXXXXXXX
```

This tells the app to use your Twilio number for SMS fallback.

---

## Message Format

### Employee Sends SMS

Float app → Offline check-in → "Send via SMS?" → Opens SMS app with pre-filled:

```
ATD|ATT=u123-abc-456|EMP=001|TS=2026-02-13T14:30:00.000Z|BR=Main|DEV=device-123|TYPE=check_in|SIG=a1b2c3d4
```

**Field Meanings:**
| Field | Example | Meaning |
|-------|---------|---------|
| ATT | u123-abc-456 | Attendance ID (optional) |
| EMP | 001 | Employee ID |
| TS | 2026-02-13T14:30:00Z | ISO 8601 timestamp |
| BR | Main | Branch name |
| DEV | device-123 | Device identifier |
| TYPE | check_in | check_in or check_out |
| SIG | a1b2c3d4 | HMAC signature (first 8 chars) |

### Backend Processing

1. Receives SMS from Twilio webhook
2. Verifies Twilio request signature
3. Parses message format
4. Validates HMAC signature (optional)
5. Checks timestamp (max 1 hour old)
6. Verifies employee exists
7. Checks no duplicate today
8. Writes to `attendance/{ATT}` in Firestore
9. Returns success response

### Employee Gets Confirmation

Firestore triggers listener in app:
- App sees new attendance record
- Type: `sms`
- Status: `completed`
- Automatically syncs to local cache
- Shows in history

---

## Testing

### Manual Test via SMS

1. **Enable offline mode** (airplane mode)
2. **Open app** → Employee screen
3. **Mark check-in** → "Send via SMS?" → Click **Yes**
4. **SMS app opens** with pre-filled message
5. **Send SMS** from your phone to **+1XXXXXXXXXX**
6. **Enable internet**
7. **Check Firebase Console** → Firestore → attendance collection
   - You should see new record with `mode: 'sms'` and `syncStatus: 'completed'`
8. **Restart app** → History shows the SMS attendance

### Automated Test via curl

```bash
# Test the function directly
curl -X POST \
  https://us-central1-attendance-sync-3d9ec.cloudfunctions.net/processSmsAttendance \
  -H 'Content-Type: application/x-www-form-urlencoded' \
  -H 'X-Twilio-Signature: dummy-signature' \
  -d 'From=%2B16025551234&Body=ATD%7CEMP%3D001%7CTS%3D2026-02-13T14%3A30%3A00Z%7CBR%3DMain%7CDEV%3Dphone123%7CTYPE%3Dcheck_in'
```

### Check Function Logs

```bash
# View live logs
firebase functions:log

# Or in Firebase Console:
# Cloud Functions → processSmsAttendance → Logs
```

---

## Troubleshooting

### Issue: "Function URL not working"

**Solution:**
1. Check function deployed: `firebase deploy --only functions`
2. Verify function name in Firebase Console
3. Check CloudFunctions logs for errors

### Issue: "SMS not received"

**Solution:**
1. Check Twilio webhook URL is correct
2. Test webhook in Twilio Console → "Test"
3. Check function logs for parse errors
4. Verify message format starts with `ATD|`

### Issue: "Employee not found error"

**Solution:**
1. Verify employee ID in database: `firestore.google.com`
2. Check collection name: `employees`
3. Ensure employee has `phone` field with SMS sender number

### Issue: "Duplicate attendance error"

**Solution:**
This is expected if:
- Employee checked in once today
- Trying to check in again via SMS

To reset: Mark employee as checked out, then try again.

### Issue: "Signature verification failed"

**Solution:**
1. First deployment doesn't need signature (set empty secret)
2. For production, generate HMAC secret:
   ```bash
   # Generate random 32-char string
   node -e "console.log(require('crypto').randomBytes(16).toString('hex'))"
   ```
3. Use same secret in app SMS builder

---

## Monitoring & Logging

### View Function Logs

```bash
# Real-time logs
firebase functions:log

# Filter by function
firebase functions:log --function=processSmsAttendance
```

### Firebase Console

1. Go to https://console.firebase.google.com
2. Select project: **attendance-sync-3d9ec**
3. Cloud Functions → processSmsAttendance → Logs tab
4. Filter by severity or timestamp

### Common Log Entries

```
✓ SMS parsed successfully
✓ Twilio signature verified
✓ Employee phone verified
✓ Duplicate check passed
✓ Attendance record created: u123-abc-456
```

---

## Production Checklist

Before going live:

- [ ] Rotate Twilio AUTH_TOKEN immediately (shared in chat)
- [ ] Set strong SMS_HMAC_SECRET (32+ characters)
- [ ] Enable Firestore security rules
- [ ] Configure Twilio webhook URL
- [ ] Test end-to-end flow
- [ ] Set up monitoring/alerts
- [ ] Document on-call process
- [ ] Backup Firestore regularly

---

## Cost Estimate

**Monthly cost for 100 employees:**

- Twilio incoming SMS: $0.0075 × 200 check-ins = $1.50
- Twilio phone number rental: $1.00
- Firebase Cloud Functions: ~$0.40 (first million calls free)
- Firestore: ~$0.10 (free tier includes 50k reads/day)

**Total: ~$3/month**

---

## Support

For issues:
1. Check function logs: `firebase functions:log`
2. Verify Firestore records are created
3. Check Twilio webhook configuration
4. Review message format in app `sms_service.dart`

For Twilio support: https://support.twilio.com
For Firebase support: https://firebase.google.com/support

---

**Setup Date:** February 13, 2026  
**Project:** attendance-sync-3d9ec  
**Function Endpoint:** `processSmsAttendance`
