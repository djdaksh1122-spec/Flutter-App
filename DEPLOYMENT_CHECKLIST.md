# Deployment Checklist for SMS Backend

## Pre-Deployment Checklist

### ✅ Security - CRITICAL

- [ ] **Rotate Twilio AUTH_TOKEN immediately**
  - The AUTH_TOKEN has been shared in Slack/chat
  - Go to: https://www.twilio.com/console/account/settings
  - Click "Auth Token" → Generate new
  - Update the secret below

- [ ] **Revoke Firebase Service Key**
  - Service account key was in firebase.json (now removed)
  - Go to: https://console.cloud.google.com
  - IAM & Admin → Service Accounts
  - Click service account for your project
  - Keys tab → Delete compromised key

### ✅ Configuration

- [ ] Firebase project: `YOUR_FIREBASE_PROJECT_ID`
- [ ] Twilio account SID: `YOUR_TWILIO_ACCOUNT_SID` (from Twilio Console)
- [ ] Twilio phone: `YOUR_TWILIO_PHONE_NUMBER` (from Twilio Console)
- [ ] Node.js installed (v20+)
  ```bash
  node --version  # Should be v20.x or higher
  ```

## Deployment Steps

### Step 1: Install Firebase CLI

```bash
npm install -g firebase-tools
firebase --version
```

### Step 2: Authenticate

```bash
firebase login
# Opens browser, sign in with Google account
```

### Step 3: Set Project

```bash
firebase use attendance-sync-3d9ec
```

### Step 4: Set Firebase Secrets

These are environment variables accessed by Cloud Functions.

```bash
# 1. Twilio Account SID
firebase functions:secrets:set TWILIO_ACCOUNT_SID
# Paste: ACXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX
# Press Enter

# 2. Twilio Auth Token (USE NEW ONE FROM STEP ABOVE)
firebase functions:secrets:set TWILIO_AUTH_TOKEN
# Paste: <your_new_auth_token>
# Press Enter

# 3. Twilio Phone Number
firebase functions:secrets:set TWILIO_PHONE_NUMBER
# Paste: +1XXXXXXXXXX
# Press Enter

# 4. SMS HMAC Secret
# Generate a random secret:
node -e "console.log(require('crypto').randomBytes(16).toString('hex'))"
# Copy the output (example: abc123def456ghi789jkl012mno345pq)

firebase functions:secrets:set SMS_HMAC_SECRET
# Paste: <the_hex_string_from_above>
# Press Enter
```

### Step 5: Install Dependencies

```bash
cd functions
npm install
```

### Step 6: Build

```bash
npm run build
# Should output: "Successfully compiled TypeScript"
```

### Step 7: Deploy

```bash
firebase deploy --only functions
```

Expected output:
```
✔ functions[processSmsAttendance(us-central1)]: Successful
✔ functions[smsAttendanceStatus(us-central1)]: Successful
✔ functions[cleanupOldSmsRecords(us-central1)]: Successful
```

**⚠️ If deployment fails:**
- Check internet connection
- Run `firebase login` again
- Check Node.js version: `node --version` (need v20+)
- Check logs: `firebase functions:log`

### Step 8: Get Function URL

From the deployment output, note the HTTPS URL:

```
https://us-central1-attendance-sync-3d9ec.cloudfunctions.net/processSmsAttendance
```

### Step 9: Configure Twilio Webhook

1. Go to https://www.twilio.com/console
2. Click "Phone Numbers" → "Manage"
3. Click on **+1XXXXXXXXXX**
4. Scroll to "Messaging"
5. Under "A Message Comes In":
   - URL: `https://us-central1-attendance-sync-3d9ec.cloudfunctions.net/processSmsAttendance`
   - Method: **POST**
6. Scroll to bottom and click **Save**

### Step 10: Update Flutter App

```bash
# Ensure you're in flutter_app directory
cd ..

# Run with SMS gateway number
flutter run --dart-define=SMS_GATEWAY_NUMBER=+1XXXXXXXXXX

# Or add to launch.json for VS Code (if preferred)
```

## Testing

### Test 1: Manual SMS

1. Enable **Airplane Mode** (simulate offline)
2. Open app
3. **Employee screen** → **Check In**
4. Low internet notification appears
5. **"Send via SMS?"** → Click **Yes**
6. SMS app opens with pre-filled message
7. **Send SMS** from your phone
8. **Disable Airplane Mode**
9. Go to Firebase Console → Firestore → `attendance` collection
   - Should see new record with `mode: "sms"` and `syncStatus: "completed"`

### Test 2: View Function Logs

```bash
# Real-time logs
firebase functions:log

# Or in Firebase Console:
# Cloud Functions → processSmsAttendance → Logs tab
```

### Test 3: Status Check

```bash
# After SMS is sent, check if record created
# Get the attendance ID from the response

curl -X GET \
  "https://us-central1-attendance-sync-3d9ec.cloudfunctions.net/smsAttendanceStatus?attendanceId=<ID_HERE>"
```

## Post-Deployment

- [ ] Verify function URL is responding
- [ ] Test SMS webhook in Twilio console
- [ ] Send test SMS from employee phone
- [ ] Confirm record appears in Firestore
- [ ] Test on mobile device (not emulator if possible)
- [ ] Update team with new Twilio backup codes

## Monitoring

Daily checks:
```bash
# View logs
firebase functions:log

# Check quota
firebase use
firebase projects:list
```

## Common Issues & Solutions

| Problem | Solution |
|---------|----------|
| `firebase: command not found` | Install Firebase CLI: `npm install -g firebase-tools` |
| `Error: Could not create OAuth tokens` | Run `firebase login` again |
| `Function deployed but URL 404` | Wait 1-2 minutes for deployment to fully complete |
| `SMS not received` | Check Twilio webhook URL is correct and endpoint logs |
| `Employee not found error` | Ensure employee exists in Firestore `employees` collection |

## Rollback

If you need to disable the SMS feature:

```bash
# Delete the functions
firebase functions:delete processSmsAttendance

# Or set Twilio webhook to empty
# Twilio Console → Phone Numbers → +1XXXXXXXXXX → Messaging → URL: (blank)
```

## Support

**Logs:**
```bash
firebase functions:log
```

**Twilio Support:** https://support.twilio.com

**Firebase Support:** https://firebase.google.com/support

## Files Created

- `functions/src/index.ts` - Backend code
- `functions/package.json` - Dependencies
- `functions/tsconfig.json` - TypeScript config
- `firebase.json` - Firebase configuration
- `functions/.env.example` - Environment template
- `TWILIO_SMS_SETUP.md` - Detailed guide

---

**Generated:** February 13, 2026  
**Project:** attendance-sync-3d9ec
