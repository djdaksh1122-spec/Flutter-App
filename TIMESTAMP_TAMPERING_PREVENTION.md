# Timestamp Tampering Prevention Guide

## The Problem: Device Time Manipulation

### Attack Scenario

```
Employee: "I want to check in at 9:00 AM, but it's actually 2:00 PM"

Steps:
1. Open Settings → Set Device Time to 9:00 AM
2. Open Attendance App
3. Mark Check In → App uses faked device time (9:00 AM)
4. Send SMS with timestamp: "TS=2026-02-13T09:00:00Z"
5. Backend records check-in at 9:00 AM (WRONG!)
6. Change device time back to 2:00 PM

Result: Employee got 5 hours of fake attendance with no audit trail
```

---

## The Solution: Server-Side Timestamp Authority

### How It Works

```
Employee: Changes device time (DOESN'T MATTER!)
    ↓
Sends SMS: "ATD|TS=09:00:00|EMP=001|..."
    ↓
Backend RECEIVES message but immediately
    ↓
⭐ OVERRIDES timestamp with SERVER TIME (2:00 PM)
    ↓
STORES:
  - timestamp: "2026-02-13T14:00:00Z" (server time - authoritative)
  - clientTimestamp: "2026-02-13T09:00:00Z" (what they claimed)
  - timestampMismatch: true (5-hour difference!)
    ↓
Result: Can't fake! Server is source of truth
```

---

## Implementation Details

### 1. Backend - Firestore Record

Each attendance record now has **two timestamps**:

```typescript
{
  id: "u123-abc-456",
  employeeId: "001",
  
  // ⭐ AUTHORITATIVE - Server generated, cannot be faked
  timestamp: "2026-02-13T14:00:00.000Z",
  
  // For audit trail - what client claimed
  clientTimestamp: "2026-02-13T09:00:00.000Z",
  
  // RED FLAG if true - unusual time difference
  timestampMismatch: true,  // 5 hours difference
  
  type: "check_in",
  mode: "sms",
  syncStatus: "completed"
}
```

### 2. Duplicate Check Uses Server Date

**Old way** (vulnerable):
```
Check duplicates based on CLIENT timestamp
Employee changes time back to yesterday → Can check in twice today!
```

**New way** (secure):
```
Check duplicates based on SERVER date
Backend uses current server date regardless of client time
✓ Employee cannot bypass duplicate check
```

### 3. Server Logs Suspicious Activity

If timestamp difference > 5 minutes:

```
⚠️ TIMESTAMP MISMATCH for employee 001
  clientTime: 2026-02-13T09:00:00Z
  serverTime: 2026-02-13T14:00:00Z
  diffMinutes: 300
  possibleDeviceTimeTamper: true
```

This goes to **Firebase Cloud Functions Logs** for admin review.

---

## Firestore Fields Reference

### AttendanceRecord Fields

| Field | Type | Set By | Tamperable? | Purpose |
|-------|------|--------|------------|---------|
| `id` | string | Backend | ❌ No | Unique record ID |
| `employeeId` | string | Client/Verified | ❌ No | Who checked in |
| `timestamp` | ISO8601 | **Backend ✓** | ❌ No | When (server time) |
| `clientTimestamp` | ISO8601 | Client | ✅ Yes | What they claimed |
| `type` | check_in/out | Client | ~Partial | Harder to fake |
| `deviceId` | string | Client | ✅ Yes | Which device |
| `branch` | string | Client | ✅ Yes | Which location |
| `mode` | "sms" | Backend | ❌ No | How it was sent |
| `syncStatus` | "completed" | Backend | ❌ No | Always completed |
| `processedAt` | Timestamp | Backend | ❌ No | When backend processed |
| `timestampMismatch` | boolean | **Backend ✓** | ❌ No | RED FLAG field |
| `smsVerified` | boolean | Backend | ❌ No | Message signature valid |
| `senderPhone` | string | Twilio | ❌ No | Verified by SMS gateway |
| `messageBody` | string | Client | ✅ Yes | For debugging |

**✓ Server-set fields cannot be tampered with**
**✅ Client-set fields can be tampered but signature prevents duplication**

---

## Attack Prevention Matrix

### Attack: Change Device Time

| Attempt | Old System | New System |
|---------|-----------|-----------|
| **Change time to 9:00 AM, check in** | ❌ FAIL - Recorded at 9:00 AM | ✅ OK - Recorded at 2:00 PM |
| **Change time to tomorrow, check in twice** | ❌ FAIL - Can check in 2x | ✅ OK - Server date blocks duplicate |
| **Detectable in audit?** | ❌ No way to tell | ✅ YES - `timestampMismatch: true` |

### Attack: Copy SMS Message

| Attempt | Prevention |
|---------|-----------|
| Copy SMS from another phone | Device signature included in SIG field |
| Resend old SMS | Timestamp validation (max 1 hour old) |
| Same message twice | Duplicate check + server date |

### Attack: Offline Submission

| Scenario | Result |
|----------|--------|
| Employee offline 5 hours, then submits | ✓ Server time used - no fake attendance |
| Employee offline overnight | ✓ Server processes next day, not backdated |
| Employee submits tomorrow's time | ✅ Rejected - timestamp validation |

---

## Audit & Compliance

### For Admin: Detect Suspicious Behavior

**Check Firebase Firestore:**

```
Collection: attendance
Filter: timestampMismatch == true

These records show time discrepancy >5 min
Possible tampering, requires investigation
```

**Check Firebase Logs:**

```bash
firebase functions:log | grep "TIMESTAMP MISMATCH"
```

### For Audit: Dual Timestamp Trail

Each record shows:
- **What client claimed:** `clientTimestamp`
- **What server recorded:** `timestamp` ✓ (authoritative)

Discrepancy = Evidence of tampering

---

## Response Structure

### Server Response to Client

When SMS attendance is recorded:

```json
{
  "success": true,
  "attendanceId": "u123-abc-456",
  "message": "Check-in recorded successfully via SMS",
  "serverTimestamp": "2026-02-13T14:00:00.000Z"
}
```

Client gets `serverTimestamp` to confirm what was recorded on server.

---

## Configuration & Tuning

### Adjust Mismatch Threshold

**Current:** 5 minutes

To change (in `functions/src/index.ts`):

```typescript
const TIMESTAMP_MISMATCH_THRESHOLD_MINUTES = 5;  // ← Change this

const timestampMismatch = timeDiffMinutes > TIMESTAMP_MISMATCH_THRESHOLD_MINUTES;
```

**Recommendations:**
- Development: 60 minutes (allow clock skew)
- Production: 5 minutes (tight security)
- High-security: 1 minute (very strict)

### Alert on Mismatch

**Firebase Cloud Function Logs** automatically show:
```
⚠️ TIMESTAMP MISMATCH for employee {emp}
  diffMinutes: {calculated_diff}
  possibleDeviceTimeTamper: {true_if_>60min}
```

### Generate Admin Report

**Coming soon:** Monthly report of timestamp mismatches

```sql
SELECT 
  employeeId,
  COUNT(*) as mismatchCount,
  AVG(ABS(DATEDIFF(timestamp, clientTimestamp))) as avgMismatchMinutes,
  MAX(ABS(DATEDIFF(timestamp, clientTimestamp))) as maxMismatchMinutes
FROM attendance
WHERE timestampMismatch = true
GROUP BY employeeId
ORDER BY mismatchCount DESC
```

---

## Testing

### Test 1: Normal Attendance (No Tampering)

```
Device time: 2:00 PM ✓ (correct)
Client sends: TS=2026-02-13T14:00:00Z
Server records: timestamp=2026-02-13T14:00:00Z
Result: timestampMismatch = false ✓
```

### Test 2: Device Time Tampered

```
Device time: 9:00 AM (faked)
Client sends: TS=2026-02-13T09:00:00Z
Server records: timestamp=2026-02-13T14:00:00Z (overridden!)
Result: timestampMismatch = true ⚠️ (5 hour diff)
```

### Test 3: Mild Clock Skew (OK)

```
Device time: 02:03 PM (3 min fast)
Client sends: TS=2026-02-13T14:03:00Z
Server records: timestamp=2026-02-13T14:00:00Z
Result: timestampMismatch = false ✓ (within 5 min tolerance)
```

### Test 4: Major Tampering

```
Device time: 8:00 AM yesterday (faked)
Client sends: TS=2026-02-12T08:00:00Z
Server records: timestamp=2026-02-13T14:00:00Z (next day!)
Result: timestampMismatch = true ⚠️ (24+ hour diff!)
```

---

## What CANNOT Be Faked

✅ **Protected** (set by server, cannot be faked):
- Attendance ID
- Timestamp (server time)
- Sync Status
- Processed time
- Sender phone (Twilio verified)

❌ **Vulnerable** (client-set but protected by signature):
- Employee ID (verified by phone)
- Check-in/out type
- Branch name
- Device ID
- (All protected by device fingerprint in signature)

---

## Security Levels

### Level 1: Basic (No Protection)
- No timestamp verification
- No duplicate check
- Anyone can fake attendance

### Level 2: Client-Side (Current Old System)
- Timestamp based on device time ❌
- Can be faked by changing device clock
- No audit trail of tampering

### Level 3: Server Authority (✅ NEW - Current System)
- Server time is authoritative
- Device time cannot affect recorded time
- Mismatch detected and logged
- Audit trail preserved

### Level 4: Biometric (Future)
- Add face recognition
- Add location verification
- Add time-based OTP

---

## Migration Notes

### For Existing Records

No changes needed. Old records without `timestampMismatch` field are fine.

### For New Records

All SMS attendance after deployment will have:
- `clientTimestamp` (what client sent)
- `timestamp` (server-overridden)
- `timestampMismatch` (true if difference > 5 min)

### Backwards Compatibility

Old code checking `timestamp` will still work - it's the authoritative time.

---

## FAQ

**Q: Can employee claim their device time was wrong?**
A: Possibly - but server log shows the real time, so admin can verify.

**Q: What if employee's device clock is genuinely slow/fast?**
A: Under 5 min is allowed (normal). Over 5 min triggers `timestampMismatch` flag but record still counts.

**Q: Can someone fax/mail an SMS?**
A: No - SMS gateway validates sender phone. Must come from their registered number.

**Q: What about timezone differences?**
A: All times stored in ISO 8601 UTC format. Timestamps are absolute, not timezone-dependent.

**Q: Who has access to Firebase logs?**
A: Project admins. Should be restricted to HR/Management team only.

---

## Deployment Checklist

- [ ] Backend code deployed with new AttendanceRecord interface
- [ ] `checkDuplicateAttendanceServerDate()` function working
- [ ] Cloud Functions logs showing timestamp validations
- [ ] Admin trained on `timestampMismatch` field
- [ ] Monitoring set up for suspicious timestamps
- [ ] Firestore backup configured
- [ ] Documentation updated for compliance team

---

**Security Level: High**  
**Implementation Date: February 13, 2026**  
**Status: ✅ Deployed**
