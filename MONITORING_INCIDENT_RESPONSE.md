# Monitoring & Incident Response Guide

## 🔍 What to Monitor

### 1. Twilio Dashboard (Daily Check)

**Link:** https://www.twilio.com/console

Check:
- ✓ SMS sent count (should match your actual app usage)
- ✓ Billing charges (check if higher than expected)
- ✓ Message logs (any unknown senders?)

**Red Flag:**
```
If SMS count suddenly 10x → Someone is abusing your gateway
Action: Rotate SMS_GATEWAY_NUMBER immediately
```

### 2. Firebase Cloud Functions (Weekly Check)

**Link:** https://console.firebase.google.com/project/attendance-sync-3d9ec/functions

Check logs for `processSmsAttendance`:
```
✓ Normal: 10-20 function invocations per day
✓ Normal: All with valid HMAC signatures
✗ Suspicious: 1000s of invocations per hour
✗ Suspicious: Invalid signatures in logs
✗ Suspicious: Unknown phone numbers
```

### 3. Firestore Database (Weekly Check)

**Link:** https://console.firebase.google.com/project/attendance-sync-3d9ec/firestore

Check attendance collection:
```
✓ Normal: Same time patterns (9 AM, 6 PM)
✓ Normal: Known employee IDs
✗ Suspicious: Attendance at 3 AM
✗ Suspicious: Unknown employee IDs in records
✗ Suspicious: Timestamps from future dates
```

---

## 🛑 How to Detect Abuse

### Signal 1: Timestamp Mismatch Spike

In Firestore, look for `timestampMismatch: true`:

```
// Normal: 0-2 per week (device clocks slightly off)
// Suspicious: 10+ per day (someone tampering)
```

**Response:**
```
Check logs → Identify pattern → Block phone numbers → Notify employees
```

### Signal 2: Invalid Signature Errors

Check Firebase Cloud Functions logs:

```
// Normal: 0 per day
// Suspicious: Even 1 is suspicious
```

**Search logs for:**
```
"Invalid HMAC signature"
"Unauthorized SMS"
"Verification failed"
```

**If found:**
```
1. Note the phone number
2. Check if it's a known employee
3. If not: Block the number in function code
4. Redeploy functions
```

### Signal 3: Duplicate Attendance Same Day

Check Firestore for duplicate entries:

```typescript
// Query to find duplicates
db.collection('attendance')
  .where('employeeId', '==', 'EMP001')
  .where('date', '==', '2024-01-15')
  .where('type', '==', 'CHECK_IN')
  .orderBy('timestamp')
```

**Normal:** 1 check-in per day per employee  
**Suspicious:** 5+ check-ins same day same employee

---

## ⚠️ Abuse Scenarios & Responses

### Scenario 1: Someone Sending Bulk SMS

**Signs:**
- Twilio billing jumps from $5 to $50/day
- SMS count: 20→200+ per day
- Unknown sender numbers

**Response:**
```bash
# Step 1: Rotate SMS gateway
firebase functions:secrets:set SMS_GATEWAY_NUMBER

# Step 2: Redeploy
firebase deploy --only functions

# Step 3: Block old number in Twilio
# (optional: configure inbound rules)

# Step 4: Notify team
# Send internal alert about incident
```

### Scenario 2: Someone Sending Valid SMS (Have Device Fingerprint)

**Signs:**
- Valid HMAC signatures
- Correct message format
- But from unauthorized phone

**Response:**
```typescript
// In functions/src/index.ts, add phone verification

const knownEmployeePhones = [
  '+919876543210',
  '+918765432109',
  '+917654321098'
];

if (!knownEmployeePhones.includes(fromNumber)) {
  console.warn(`⚠️ UNAUTHORIZED PHONE: ${fromNumber}`);
  // Don't record attendance, just log alert
  return {
    success: false,
    message: 'Phone number not registered'
  };
}
```

Then redeploy:
```bash
firebase deploy --only functions
```

### Scenario 3: Timestamp Tampering Detected

**Signs:**
- `timestampMismatch: true` in multiple records
- `clientTimestamp` shows impossible times (3 AM)

**Response:**
```bash
# Check the employee
firebase firestore:query \
  --collection-path="attendance" \
  --limit=100 \
  --as-json | grep timestampMismatch

# Investigate: Talk to employee
# "We noticed unusual attendance times"
# Could be legitimate (clock sync issue) or abuse

# If abuse confirmed:
# 1. Disable employee account
# 2. Delete fraudulent records
# 3. Adjust sync time tolerance (increase from 5 to 15 min)
```

### Scenario 4: Device Fingerprint Reused (Message Copied)

**Signs:**
- Same deviceId in records from different times
- Same signature on messages hours apart

**Response:**
```typescript
// Check for device fingerprint abuse
// In functions, add alert:

const recentAttendanceWithDeviceId = await db
  .collection('attendance')
  .where('deviceFingerprint', '==', deviceId)
  .where('timestamp', '>', oneHourAgo)
  .get();

if (recentAttendanceWithDeviceId.size > 1) {
  console.warn(`⚠️ POSSIBLE FRAUD: Device ${deviceId} used twice within 1 hour`);
  // Flag for investigation
}
```

---

## 📊 Monitoring Dashboard Setup

### Create Spreadsheet to Track

**File:** `monitoring_checklist.md`

```markdown
| Date | Check | Value | Status | Action |
|------|-------|-------|--------|--------|
| 2024-01-15 | Twilio SMS Count | 12 | ✓ Normal | - |
| 2024-01-15 | Firebase Invocations | 15 | ✓ Normal | - |
| 2024-01-15 | Timestamp Mismatches | 1 | ✓ Normal | - |
| 2024-01-15 | Invalid Signatures | 0 | ✓ Normal | - |
| 2024-01-22 | Twilio SMS Count | 200 | ✗ SPIKE | Investigate! |
```

---

## 🔐 Credential Rotation Alert System

### Setup Calendar Reminders

**Quarterly (Every 90 Days):**
```
1. Rotate Twilio AUTH_TOKEN
2. Rotate SMS HMAC Secret
3. Review Firebase access logs
4. Update security documentation
```

**Immediately if exposed:**
```
1. Rotate Twilio AUTH_TOKEN (max 1 hour)
2. Rotate SMS HMAC Secret (max 1 hour)
3. Scan Firebase logs for authorizations
4. Notify security team
```

---

## 🚨 Emergency Response Plan

### If You Suspect App Compromise

**Timeline: IMMEDIATE ACTION REQUIRED**

#### Minute 1-5: Initial Response
```bash
# 1. Stop the bleeding - rotate SMS gateway
firebase functions:secrets:set SMS_GATEWAY_NUMBER --prompt
# (Change to new Twilio number or disable SMS capability)

# 2. Redeploy functions
firebase deploy --only functions

# 3. Stop accepting SMS temporarily (optional)
# Comment out processSmsAttendance endpoint
```

#### Minute 5-15: Investigation
```bash
# 4. Check Twilio logs
# Visit: https://www.twilio.com/console/sms/logs
# Look for: Unauthorized senders, bulk SMS

# 5. Check Firebase logs
firebase functions:log --only processSmsAttendance

# 6. Query suspicious records
firebase firestore:query \
  --collection-path="attendance" \
  --limit=100 | grep lastModified

# 7. Export data for analysis
firebase firestore:export gs://attendance-sync-3d9ec/backup-$(date +%s)
```

#### Minute 15-60: Communication
```
1. Notify security team
2. Document timeline of events
3. Preserve logs (don't delete)
4. Create incident ticket
5. Plan communication to users
```

#### Hour 1-24: Recovery
```
1. Build and deploy security fixes
2. Distribute updated APK
3. Monitor for recurring abuse
4. Post-incident review
```

---

## 📋 Daily Checklist

**Every Morning (2 minutes):**

- [ ] Check Twilio dashboard
  - [ ] SMS count reasonable?
  - [ ] Billing normal?
  - [ ] Recent logs look legitimate?

- [ ] Check Firebase functions
  - [ ] Any errors in logs?
  - [ ] Invocation count normal?
  - [ ] Any suspicious patterns?

- [ ] Spot check Firestore
  - [ ] Recent attendance records reasonable?
  - [ ] Any impossible timestamps?
  - [ ] All employees recognized?

---

## 🛠️ Tools for Monitoring

### Firebase CLI Commands

```bash
# View recent function logs (live)
firebase functions:log --only processSmsAttendance

# Query suspicious attendance
firebase firestore:query \
  --collection-path="attendance" \
  --field-filters="timestampMismatch==true" \
  --limit=50

# Export database backup
firebase firestore:export gs://attendance-sync-3d9ec/backup-$(date +%Y%m%d)

# Check Firebase project info
firebase projects:list
firebase projects:describe attendance-sync-3d9ec
```

### Twilio Commands

```bash
# View message logs (if Twilio CLI installed)
twilio api:core:messages:list

# Check account balance
twilio api:core:balance:fetch

# View billing
twilio api:core:usage-flags:list
```

---

## 📞 Escalation Contacts

**If suspicious activity detected:**

1. **Internal:** Notify IT Security Team
2. **Infrastructure:** Firebase Support (production.firebase.google.com)
3. **Payment:** Twilio Support (if billing spike)
4. **Legal:** If intentional fraud suspected

---

## 🎯 Success Metrics

**You're monitoring effectively if:**

- ✓ Zero unauthorized SMS
- ✓ Zero invalid HMAC signatures
- ✓ <2 timestamp mismatches per week
- ✓ All attendance from recognized employees
- ✓ Billing matches expected costs
- ✓ Function invocations match app usage

---

## 📚 Related Documentation

- [CREDENTIAL_SECURITY_GUIDE.md](CREDENTIAL_SECURITY_GUIDE.md) - How to rotate credentials
- [APP_REVERSE_ENGINEERING_PROTECTION.md](APP_REVERSE_ENGINEERING_PROTECTION.md) - How to prevent reverse engineering
- [TIMESTAMP_TAMPERING_PREVENTION.md](TIMESTAMP_TAMPERING_PREVENTION.md) - How tampering is prevented
- [QUICK_APP_PROTECTION_GUIDE.md](QUICK_APP_PROTECTION_GUIDE.md) - Quick hardening steps

---

## 💬 Key Takeaway

**Your app is secure because:**
1. All secrets are server-side (Firebase Secrets)
2. Even if reverse engineered, no credentials exposed
3. All validation happens on server (client can't be trusted)
4. SMS gateway number can be rotated anytime
5. You can disable authentication/SMS instantly

**Just monitor regularly to catch abuse early.** 🛡️
