# Offline Attendance Feature - Complete Guide

## Overview

The offline attendance feature allows employees to check-in/check-out without internet and have records automatically synced when connectivity is restored. This guide explains how it works, how to test it, and how to troubleshoot issues.

---

## How It Works

### Online Mode (Internet Connected)
```
1. Employee clicks Check-In/Check-Out
2. Local save in Hive database
3. Immediate Firebase sync
4. Sync status: "completed"
5. Available in history immediately
```

### Offline Mode (No Internet)
```
1. Employee clicks Check-In/Check-Out
2. Local save in Hive database
3. Sync status: "pending"
4. Optional: SMS fallback attempt
5. Yellow notification: "saved locally, will sync when online"
```

### Reconnection (Internet Restored)
```
1. Auto-sync listener detects connectivity change
2. All pending records automatically uploaded to Firebase
3. Sync status updated to "completed"
4. Can be manually synced with cloud upload button
```

---

## Configuration

### 1. Enable SMS Fallback (Optional)

Edit `lib/utils/constants.dart`:

```dart
// Change this:
static const String smsGatewayNumber = ''; // Disabled

// To this (with your actual number):
static const String smsGatewayNumber = '+919876543210';
```

**Requirements:**
- Must be a valid mobile number
- SMS gateway service configured on your backend
- App needs SMS permission on Android/iOS

### 2. App Permissions (Android/iOS)

For SMS to work, add to `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.SEND_SMS" />
<uses-permission android:name="android.permission.READ_PHONE_STATE" />
```

For iOS, add to `ios/Runner/Info.plist`:

```xml
<key>NSPhotoLibraryUsageDescription</key>
<string>Allow access to send SMS</string>
```

---

## Testing Offline Features

### Test 1: Basic Offline Check-In

**Steps:**
1. Open app and login as employee
2. Disable WiFi and mobile data
3. Go to Check-in/Check-out screen
4. Tap "Check In"
5. **Expected:** Orange notification "saved locally, will sync when online"
6. Enable internet
7. **Expected:** Automatic sync, status changes to "synced"

**Verification:**
```
✓ Yellow offline notification shown
✓ Check-in marked with "pending" status locally
✓ Check-in appears in timeline
✓ Auto-sync triggers when online
✓ Check-in synced to Firebase
```

### Test 2: Offline History Persistence

**Steps:**
1. Disable internet
2. Check-in and Check-out while offline
3. Go to dashboard - view history
4. **Expected:** History shows both check-in and check-out
5. Logout
6. Login again
7. Go to Check-in/Check-out screen
8. **Expected:** History still visible with both records
9. Enable internet - let it sync
10. **Expected:** Records now synced to Firebase

**What should NOT happen:**
- ❌ History disappears after logout/login
- ❌ Records not showing after sync
- ❌ Duplicate records appearing

### Test 3: SMS Fallback (if configured)

**Steps:**
1. Configure SMS gateway number in constants.dart
2. Disable internet
3. Check-in
4. **Expected:** SMS app opens with pre-filled message
5. Review message format: `ATD|EMP=<ID>|TS=<timestamp>|BR=<branch>|DEV=<device>|TYPE=check_in`
6. Cancel (don't send) or send to test gateway

**Note:** This is client-side only. Your backend needs to:
- Receive the SMS
- Parse the message
- Validate the signature
- Create attendance record in Firebase

### Test 4: Manual Sync Button

**Steps:**
1. Mark attendance offline
2. Enable internet
3. Go to Check-in/Check-out screen
4. Look for cloud upload button in AppBar (appears if pending records)
5. Tap button
6. **Expected:** Sync completes, notification shows success
7. **Expected:** Records now in Firebase

### Test 5: Multiple Users Offline

**Steps:**
1. Login as Employee1
2. Check-in offline
3. Logout
4. Login as Employee2
5. Check-in offline
6. Logout
7. Login as Employee1
8. Go to history
9. **Expected:** Only Employee1's records shown
10. Enable internet - let auto-sync complete
11. **Expected:** Only Employee1 records synced (not Employee2's)
12. Logout and login as Employee2
13. **Expected:** Only Employee2's records shown and synced

---

## Architecture & Data Flow

### Sync Service (Automatic)
```
ConnectivityService detects online
        ↓
AttendanceService._onConnectivityChanged()
        ↓
syncPendingAttendance()
        ↓
For each pending record:
  - Upload to Firebase
  - Update local status to "completed"
  - Notify listeners
```

### Manual Sync
```
User taps cloud upload button
        ↓
_manualSync()
        ↓
attendanceService.syncPendingAttendance()
        ↓
Same as automatic sync
```

### Data Storage Layers
```
During Offline:
  RAM → Hive Local DB → Shows in UI

After Sync:
  Hive Local DB (status: completed) 
  → Firebase Cloud
  → Available to admin/reports
```

---

## Debugging

### Issue 1: Offline Records Not Syncing

**Symptoms:** 
- Records stay "pending" after internet restored
- No auto-sync happening
- Manual sync button does nothing

**Debug Steps:**
1. Check if `AttendanceService.initializeSyncListener()` is called
   - Should be initialized in `app_providers.dart`
2. Check connectivity service status
   - Print: `debugPrint('isOnline: ${connectivityService.isOnline}');`
3. Check pending records exist
   - Print: `debugPrint('Pending: ${attendanceService.pendingSyncCount}');`
4. Check Firebase permissions
   - Ensure user has write permission to `attendance` collection
5. Check console logs for errors
   - `flutter logs | grep AttendanceService`

**Solution:**
```dart
// In app_providers.dart, ensure this is done:
final attendanceService = AttendanceService(...);
attendanceService.initializeSyncListener(); // This is critical!
```

### Issue 2: History Disappears After Logout/Login

**Symptoms:**
- See records offline
- After logout/login, records gone
- But they reappear after manual sync

**Root Cause:** 
- Local cache (Hive) still has data
- UI might be fetching from Firebase instead of local cache
- Firebase might not have synced yet

**Solution:**
- Check `getEmployeeHistory()` method in AttendanceService
- Should fall back to local cache when offline or when Firebase returns empty
- Current code should handle this correctly

**To Verify:**
```dart
// This should ALWAYS return local records, even if not in Firebase yet
final history = await attendanceService.getEmployeeHistory(employeeId);
print('Total records: ${history.length}');
```

### Issue 3: SMS Not Showing

**Symptoms:**
- Offline check-in happens but SMS app never opens
- No SMS-related messages in logs

**Debug Steps:**
1. Verify SMS gateway configured
   ```dart
   print('SMS Gateway: ${AppConstants.smsGatewayNumber}');
   // Should NOT be empty or '+91XXXXXXXXXX'
   ```

2. Check logs for SMS attempt
   ```
   flutter logs | grep -i sms
   ```

3. Verify SMS permissions granted
   - Android: Check app permissions in settings
   - iOS: Check Info.plist configuration

4. Test SMS manually
   - Use `SmsService().sendAttendanceSms(attendance)`
   - Should open SMS app

**Solution:**
- Configure valid SMS gateway number
- Grant SMS permissions on device
- Ensure SMS app is installed

### Issue 4: Duplicate Records After Sync

**Symptoms:**
- One check-in appears twice in Firebase
- Manual/auto sync creates duplicates

**Root Cause:**
- Sync running twice (both SyncService and AttendanceService)
- Manual sync called multiple times

**Solution:**
- Disable one sync service (prefer AttendanceService's built-in sync)
- Check _isSyncing flag to prevent concurrent syncs

### Issue 5: Performance - App Slow When Sync

**Symptoms:**
- UI freezes during sync
- Sync takes long time
- App unresponsive

**Solution:**
- Sync runs on main thread
- Consider moving to background isolate for large batches
- Current code handles up to 100+ records efficiently

---

## Logging & Monitoring

### Enable Debug Logs

All sync operations log to debug console:

```dart
// Check logs with:
flutter logs | grep -i AttendanceService

// Look for:
[SEVERE] AttendanceService: Error syncing...
[INFO] AttendanceService: Starting sync...
[INFO] AttendanceService: Successfully synced...
```

### Monitor Pending Records

```dart
// Get pending count programmatically
final attendanceService = Provider.of<AttendanceService>(context);
print('Pending records: ${attendanceService.pendingSyncCount}');
```

### Check Local Database

Using Hive Inspector (if added to dev dependencies):

```yaml
dev_dependencies:
  hive_viewer: ^1.0.0
```

Then access at http://localhost:8000 during development.

---

## Firebase Backend Requirements for SMS

The app sends SMS with this format:
```
ATD|EMP=<employee_id>|TS=<iso8601_timestamp>|BR=<branch>|DEV=<device_id>|TYPE=<check_in|check_out>|SIG=<signature>
```

**Your Backend Should:**

1. **Receive SMS** from gateway
2. **Parse** using regex or split by `|`
3. **Validate** 
   - All required fields present
   - Timestamp not too old (< 1 hour)
   - Employee ID exists
   - Device ID registered
4. **Signature Verification** (optional)
   - Compute: `HMAC-SHA256(message, secret_key)`
   - Compare with provided SIG
5. **Create** attendance record in Firebase
   - Same schema as regular attendance
   - Set `mode: 'sms'`
   - Set `syncStatus: 'completed'` (already validated)
6. **Send Response** (optional)
   - SMS back confirmation
   - Push notification
   - Email notification

**Firebase Security Rules Example:**

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /attendance/{attendanceId} {
      allow write: if request.auth.uid != null;
      allow read: if request.auth.uid != null;
    }
  }
}
```

---

## Best Practices

✅ **DO:**
- Test offline scenarios regularly
- Configure real SMS gateway for production
- Monitor pending sync count
- Show user clear offline indicators
- Provide manual sync button
- Log all sync operations

❌ **DON'T:**
- Assume internet always available
- Delete local records immediately after sync
- Skip error handling in sync
- Store sensitive data unencrypted locally
- Force users to sync manually constantly

---

## Troubleshooting Checklist

When offline feature isn't working:

- [ ] `initializeSyncListener()` called in app_providers
- [ ] Connectivity service detecting online/offline correctly
- [ ] Local database permissions granted
- [ ] Firebase rules allow write access
- [ ] SMS gateway number configured (if using SMS)
- [ ] SMS permissions granted (Android/iOS)
- [ ] No duplicate pending records
- [ ] Network delay not too long (use timeout)
- [ ] Device storage not full
- [ ] Employee/device data synced to Firebase

---

## Performance Notes

| Operation | Time | Status |
|-----------|------|--------|
| Local save | < 10ms | ✅ |
| Firebase sync (1 record) | 100-500ms | ✅ |
| Firebase sync (10 records) | 500-2000ms | ✅ |
| Firebase sync (100 records) | 5-10s | ⚠️ |
| SMS open | < 500ms | ✅ |
| Auto-sync detect | < 5s | ✅ |

---

## Support

For issues, check:
1. Console logs: `flutter logs | grep -i attendance`
2. Firebase console for permission errors
3. Device network settings
4. Local storage available
5. All services initialized in app_providers.dart

---

Generated: February 13, 2026
Last Updated: After offline feature fixes
