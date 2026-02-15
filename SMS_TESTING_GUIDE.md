# SMS Backend Testing Guide

## Quick Test Summary

| Test | Time | Purpose |
|------|------|---------|
| **Unit Test** | 5 min | Verify message parsing works |
| **Manual SMS** | 10 min | Send real SMS via device |
| **Integration Test** | 5 min | Verify Firestore record created |
| **End-to-End** | 15 min | Full offline → SMS → sync flow |

---

## Test 1: Message Format Validation (5 min)

### What This Tests
- Message parsing is correct
- Signature calculation works
- All required fields present

### Steps

1. **Check current SMS format in app:**

```bash
# Open file
code lib/services/sms_service.dart

# Look for _buildSmsMessage() method
# Should build something like:
# ATD|ATT=<id>|EMP=<emp_id>|TS=<iso_time>|BR=<branch>|DEV=<device>|TYPE=check_in|SIG=<sig>
```

2. **Verify format matches backend parser:**

```bash
# Check backend expects same format
code functions/src/index.ts

# Look for parseSmsMessage() function
# Compare with app's _buildSmsMessage()
```

3. **Manual test - Parse example message:**

```bash
# Run this node script to verify parsing works
node -e "
const msg = 'ATD|ATT=abc123|EMP=001|TS=2026-02-13T14:30:00Z|BR=Main|DEV=phone1|TYPE=check_in|SIG=xyz';
const parts = msg.split('|');
const data = {};
parts.slice(1).forEach(p => {
  const [k, v] = p.split('=');
  data[k] = v;
});
console.log('Parsed:', data);
console.log('Valid:', data.EMP && data.TS && data.TYPE);
"
```

Expected output:
```
Parsed: {
  ATT: 'abc123',
  EMP: '001',
  TS: '2026-02-13T14:30:00Z',
  BR: 'Main',
  DEV: 'phone1',
  TYPE: 'check_in',
  SIG: 'xyz'
}
Valid: true
```

---

## Test 2: Firebase Function Locally (5 min)

### Prerequisites
- Node.js installed (v20+)
- Firebase CLI installed
- Firebase project authenticated

### Steps

1. **Run Firebase emulator:**

```bash
cd functions
npm run build          # Build TypeScript
firebase emulators:start --only functions
```

Expected output:
```
✔ functions emulator started at http://localhost:5001
```

2. **In another terminal, send test request:**

```bash
# Using curl (Windows PowerShell)
$body = @{
    From = '+16025551234'
    Body = 'ATD|ATT=test123|EMP=001|TS=2026-02-13T14:30:00Z|BR=Main|DEV=phone1|TYPE=check_in|SIG=xyz'
} | ConvertTo-Json

Invoke-WebRequest `
  -Uri 'http://localhost:5001/attendance-sync-3d9ec/us-central1/processSmsAttendance' `
  -Method POST `
  -ContentType 'application/json' `
  -Body $body
```

3. **Expected response:**

```json
{
  "success": true,
  "attendanceId": "test123",
  "message": "Check-in recorded successfully via SMS"
}
```

4. **Check function logs:**

```bash
# In emulator terminal, you should see:
# Processing SMS attendance request
# Successfully parsed SMS
# Successfully recorded SMS attendance
```

---

## Test 3: Manual Device SMS Test (15 min)

### Prerequisites
- Android/iOS device
- Twilio account configured
- Twilio webhook set to your function URL
- Employee data in Firestore

### Setup Employee Data

Before testing, ensure employee exists in Firestore:

```
Collection: employees
Document ID: 001
Fields:
  - name: "Test Employee"
  - phone: "+16025551234"  (Your phone number)
  - branch: "Main"
  - role: "employee"
  - email: "test@company.com"
```

**Create via Firebase Console:**
1. Go to https://console.firebase.google.com
2. Select project: `attendance-sync-3d9ec`
3. Firestore → Collections → + Add collection "employees"
4. Add document with ID "001"
5. Add fields as shown above

### Steps

1. **Build and run Flutter app on device:**

```bash
# Ensure device is connected
flutter devices

# Run with SMS gateway number
flutter run --dart-define=SMS_GATEWAY_NUMBER=+1XXXXXXXXXX
```

2. **On device, enable Airplane Mode:**
   - Swipe down settings
   - Enable Airplane Mode (airplane icon)

3. **Open Attendance Sync app:**
   - Navigate to Employee screen
   - Tap "Check In"

4. **Should see low internet notification:**
   - Yellow banner: "Low internet connection"
   - Option: "Send via SMS?" button

5. **Tap "Send via SMS?":**
   - SMS app opens with pre-filled message
   - Message format:
     ```
     ATD|ATT=<uuid>|EMP=001|TS=2026-02-13T14:30:00Z|BR=Main|DEV=<deviceId>|TYPE=check_in|SIG=<sig>
     ```

6. **Important: Replace Twilio number if needed:**
   - Check message goes to: **+1XXXXXXXXXX**
   - If different, update SMS_GATEWAY_NUMBER in constants.dart
   - Or use --dart-define flag when running app

7. **Send SMS from device:**
   - Click "Send" button
   - SMS is sent to Twilio

8. **Wait 2-3 seconds, then disable Airplane Mode:**
   - Swipe down settings
   - Disable Airplane Mode

9. **Go back to app:**
   - Should see attendance record created
   - Status shows: "Mode: SMS" or similar indicator

10. **Verify in Firebase Console:**

```
Go to:
https://console.firebase.google.com
→ attendance-sync-3d9ec
→ Firestore → Collections → attendance

Should see new document with:
- mode: "sms"
- syncStatus: "completed"
- type: "check_in"
- employeeId: "001"
- timestamp: <when you sent SMS>
```

---

## Test 4: Check Function Webhook Logs (5 min)

### Firebase Console

1. Go to https://console.firebase.google.com
2. Select project: **attendance-sync-3d9ec**
3. Cloud Functions → **processSmsAttendance**
4. Click **Logs** tab

You should see entries like:
```
timestamp: 2026-02-13 14:30:25.123
severity: INFO
message: Processing SMS attendance request
textPayload.From: +16025551234
textPayload.Body: ATD|ATT=...

timestamp: 2026-02-13 14:30:25.456
severity: INFO
message: Successfully parsed SMS
```

If you see **ERROR**:
```
textPayload: Employee not found: 001
```
→ Create employee in Firestore as shown in Test 3

If you see **SEVERE**:
```
textPayload: Twilio signature verification failed
```
→ Check Twilio webhook URL is correct

### Command Line

```bash
# View live logs
firebase functions:log

# Follow specific function
firebase functions:log --function=processSmsAttendance

# See last 50 lines
firebase functions:log | head -50
```

---

## Test 5: Full End-to-End (20 min)

### Complete Offline → SMS → Sync Flow

1. **Setup:**
   - Open app
   - Online mode (ensure internet working)
   - Verify employee account loaded

2. **Go offline:**
   - Enable Airplane Mode
   - Verify "Low internet" notification appears

3. **Mark attendance:**
   - **Check In** → "Send via SMS?" → **Yes**
   - SMS app opens
   - **Send SMS** to Twilio number

4. **Go online:**
   - Disable Airplane Mode
   - App reconnects

5. **Verify in app:**
   - Attendance appears in local history
   - Status shows "Mode: SMS"

6. **Verify in Firebase:**
   - Open Firestore Console
   - Check `attendance` collection
   - New record exists with `mode: "sms"` and `syncStatus: "completed"`

7. **Logout and login:**
   - Logout from app
   - Login again
   - History should still show SMS attendance

**✅ If this works: SMS feature is fully functional!**

---

## Test 6: Error Cases

### Test: Duplicate Check-In Today

1. **Mark Check-in via SMS** (as in Test 3)
2. **Airplane Mode on** again
3. **Try to Check-in again**
4. **Send SMS** again

**Expected:** Firebase Console shows error in logs:
```
"Duplicate attendance today for employee 001 - check_in"
```

### Test: Invalid Message Format

1. **Send SMS manually:**

```bash
# Use your Twilio number to send:
# (or use Twilio Console test feature)
# Message: "This is random text"
```

**Expected:** Function logs show:
```
"SMS does not start with ATD|"
"Failed to parse SMS message"
```

### Test: Old Timestamp

1. **Send SMS with old timestamp:**

```
ATD|ATT=old123|EMP=001|TS=2026-02-01T14:30:00Z|...
```
(Send it today but timestamp is from 2 days ago)

**Expected:** Function logs show:
```
"SMS timestamp too old or in future"
```

---

## Performance Test

### Load Test: Send 10 SMS Quickly

```bash
# Send 10 messages in rapid succession
# (Or use Twilio webhook test feature 10 times)

for i in {1..10}; do
  echo "Sending SMS $i..."
  # Your curl command here
  sleep 1
done
```

**Expected:**
- All should succeed
- Firebase should show 10 attendance records
- Function latency should be <500ms
- No rate limiting errors

---

## Debugging Commands

### Check Deployed Function Status

```bash
# List all deployed functions
firebase functions:list

# Get specific function info
firebase functions:describe processSmsAttendance

# Check if function is accessible
curl -X GET \
  "https://us-central1-attendance-sync-3d9ec.cloudfunctions.net/smsAttendanceStatus?attendanceId=test"
```

### Debug Message Parsing

```bash
# Test message parser locally
node -e "
const msg = 'ATD|ATT=test|EMP=001|TS=2026-02-13T14:30:00Z|BR=Main|DEV=device1|TYPE=check_in|SIG=abc';
const parsed = {};
msg.split('|').slice(1).forEach(p => {
  const [k, v] = p.split('=');
  parsed[k] = v;
});
console.log(JSON.stringify(parsed, null, 2));
"
```

### View Firestore Records

```bash
# Using Firebase CLI (if installed)
# Install: npm install -g firebase-tools

firebase firestore:get attendance/<DOCUMENT_ID>

# Or use web console
```

---

## Troubleshooting Matrix

| Symptom | Check | Fix |
|---------|-------|-----|
| "Employee not found" | Employee exists in Firestore? | Create employee doc in `employees` collection |
| "Duplicate error" | Already checked in today? | Use different employee ID or wait until tomorrow |
| "Old timestamp" | Message TS is recent? | Fix device clock time |
| SMS app won't open | SMS_GATEWAY_NUMBER set? | Run: `flutter run --dart-define=SMS_GATEWAY_NUMBER=+1XXXXXXXXXX` |
| Function returns 404 | Function deployed? | Run: `firebase deploy --only functions` |
| Signature verification failed | Twilio webhook configured? | Set URL in Twilio Console |

---

## Success Criteria Checklist

- [ ] SMS message parses correctly
- [ ] Firebase function receives webhook
- [ ] Attendance record created in Firestore
- [ ] Record has `mode: "sms"` and `syncStatus: "completed"`
- [ ] Employee phone verified
- [ ] No duplicate records
- [ ] Function latency < 500ms
- [ ] Can send multiple SMS without errors
- [ ] Records persist across logout/login

When all checked: **SMS Backend is Production Ready! 🎉**

---

**Generated:** February 13, 2026  
**Project:** attendance-sync-3d9ec  
**Backend:** Firebase Cloud Functions
