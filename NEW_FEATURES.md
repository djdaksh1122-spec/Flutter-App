# New Features Documentation

## Overview
This document describes the new features added to the Attendance Sync application:

1. **Role Management System** - Admin addon feature for managing roles and permissions
2. **Enhanced Check-in/Check-out** - Daily attendance with offline persistence and SMS fallback

---

## 1. Role Management System

### Features

#### Add Roles
- Admin can create custom roles with specific permissions
- Each role has a name, description, and set of permissions
- System roles cannot be deleted

#### Edit Roles
- Update role details (name, description)
- Add or remove permissions
- Changes are synced to Firebase when online

#### Remove Roles
- Delete custom roles (system roles are protected)
- Only admins with manage_roles permission can delete roles

#### Permission Management
The system supports comprehensive permission categories:

**Attendance Permissions:**
- `view_attendance` - View attendance records
- `mark_own_attendance` - Mark self check-in/check-out
- `mark_others_attendance` - Mark attendance for other employees
- `view_attendance_reports` - View attendance analytics/reports
- `edit_attendance` - Edit existing attendance records

**Employee Permissions:**
- `view_employees` - View employee list
- `add_employees` - Create new employee records
- `edit_employees` - Modify employee details
- `remove_employees` - Delete employee records
- `view_sensitive_data` - View personal/sensitive information

**Salary Permissions:**
- `view_salary` - View own salary information
- `view_others_salary` - View other employees' salary
- `manage_salary` - Manage salary records and calculations

**Material Permissions:**
- `view_materials` - View material inventory
- `add_materials` - Add new materials
- `manage_materials` - Manage material records
- `remove_materials` - Delete material records

**Role Permissions:**
- `view_roles` - View available roles
- `manage_roles` - Create and edit roles
- `manage_permissions` - Assign permissions to roles

**System Permissions:**
- `view_system_logs` - View system activity logs
- `manage_system` - Administrative system controls

### Usage

#### To Access Role Management (Admin):
1. Open Admin Dashboard
2. Navigate to "Roles" tab (last tab in bottom navigation)
3. View all available roles
4. Use FAB (+) button to create new roles

#### To Create a New Role:
1. Tap the "+" button
2. Enter role name and description
3. Select permissions from categorized lists
4. Tap "Create"

#### To Edit a Role:
1. Long press or tap menu on a role card
2. Select "Edit"
3. Modify details and permissions
4. Tap "Update"

#### To Delete a Role:
1. Long press or tap menu on a role card
2. Select "Delete"
3. Confirm deletion (only custom roles can be deleted)

### Data Model

```dart
class AppRole {
  final String id;                    // Unique identifier
  final String name;                  // Role name
  final String description;           // Role description
  final List<String> permissions;    // Assigned permissions
  final DateTime createdAt;           // Creation timestamp
  final DateTime? updatedAt;          // Last update timestamp
  final bool isCustom;                // Custom or system role
  final int priority;                 // Role priority level
}
```

### Permission Checking in Code

To check if a role has a specific permission:

```dart
final roleService = Provider.of<RoleService>(context);
bool hasPermission = roleService.roleHasPermission(roleId, AppPermissions.viewAttendance);

// Or add permissions to a role
await roleService.addPermissionToRole(roleId, AppPermissions.editAttendance);

// Or remove permissions
await roleService.removePermissionFromRole(roleId, AppPermissions.viewSalary);
```

---

## 2. Enhanced Check-in/Check-out System

### Features

#### Daily Check-in/Check-out Limit
- Each employee can check-in once per day
- Each employee can check-out once per day
- The system prevents duplicate check-ins/check-outs
- After check-out, new check-in is allowed next day

#### Online Mode (Normal Attendance)
- When device is connected to internet:
  - Attendance is immediately recorded in Firebase
  - Real-time confirmation is displayed
  - Data is synchronized across all devices

#### Offline Mode (Persistent Storage)
- When device has no internet or weak connection:
  - Attendance is saved locally using Hive database
  - Persistent storage allows offline functionality
  - Status shows "locally cached, pending sync"
  - Automatic sync when connectivity is restored

#### SMS Fallback (Android & iOS Only)
- When offline, the system attempts SMS gateway submission
- Opens SMS app with pre-filled attendance message
- Works only on Android and iOS (not Web)
- Format: `ATD|EMP=<id>|TS=<timestamp>|BR=<branch>|DEV=<device>|TYPE=<type>|SIG=<signature>`

### Usage

#### To Access Check-in/Check-out (All Employees):
1. Navigate from dashboard to "Check-in/Check-out" screen
2. View current status and employee information
3. Tap appropriate button

#### To Check-in:
1. Ensure you haven't checked in today
2. Tap "Check In" button
3. If online: Immediate confirmation
4. If offline: Confirmation with sync notice
5. View timeline showing check-in time

#### To Check-out:
1. Ensure you've checked in today
2. Tap "Check Out" button
3. Similar process as check-in
4. View duration between check-in and check-out

#### Viewing Check-in/Check-out Status:
- **Not Checked In**: Able to check in
- **Checked In**: Able to check out, shows check-in time
- **Checked Out**: Shows check-in and check-out times with total duration

### Offline Persistence Details

#### Local Storage
- Uses Hive database for fast, offline persistence
- Automatically syncs when online
- Maintains attendance history even without connectivity

#### Sync Status
Three possible states:
- `pending` - Waiting to sync to Firebase
- `completed` - Successfully synced
- `failed` - Sync error (will retry)

#### Automatic Sync
- Triggered when internet connectivity is restored
- Runs in background without user intervention
- Retries failed records
- Updates sync timestamps

### SMS Configuration

The SMS feature requires configuration in your app constants:

```dart
// In utils/constants.dart
static const String smsGatewayNumber = '+91XXXXXXXXXX'; // Your SMS gateway number
```

When SMS is sent:
1. SMS app opens automatically
2. Pre-filled message appears
3. User taps "Send"
4. Message is sent to gateway for server-side validation

### Connection Status Indicator

The app displays:
- **Green (Online)**: Normal attendance recording
- **Orange (Offline)**: Offline mode with local persistence
- **Weak Connection**: Shows orange indicator with notice

---

## 3. Services Integration

### RoleService

Located at: `lib/services/role_service.dart`

Methods:
- `initialize()` - Load roles from Firebase or cache
- `createRole()` - Create new role
- `updateRole()` - Update existing role
- `deleteRole()` - Delete custom role
- `getRole()` - Retrieve specific role
- `addPermissionToRole()` - Add permission to role
- `removePermissionFromRole()` - Remove permission from role
- `roleHasPermission()` - Check if role has permission
- `syncRoles()` - Sync to Firebase when online

### Enhanced AttendanceService

Located at: `lib/services/attendance_service.dart`

New/Enhanced Methods:
- `markAttendance()` - Mark check-in/check-out with duplicate prevention
- `getPendingAttendance()` - Get offline attendance records
- `syncPendingAttendance()` - Sync offline records to Firebase
- `initializeSyncListener()` - Setup connectivity listener

---

## 4. Database Schema

### Roles Collection (Firebase)
```
roles/
├── {roleId}
│   ├── id: string
│   ├── name: string
│   ├── description: string
│   ├── permissions: array
│   ├── createdAt: timestamp
│   ├── updatedAt: timestamp
│   ├── isCustom: boolean
│   └── priority: number
```

### Attendance Collection (Firebase)
```
attendance/
├── {attendanceId}
│   ├── id: string
│   ├── employeeId: string
│   ├── employeeName: string
│   ├── timestamp: timestamp
│   ├── type: string (check_in / check_out)
│   ├── mode: string (online / offline)
│   ├── deviceId: string
│   ├── branch: string
│   ├── syncStatus: string (completed / pending / failed)
│   └── syncedAt: timestamp
```

### Local Storage (Hive)
- `roles` box - Cached role data
- `attendance` box - Offline attendance records
- `employees` box - Cached employee data
- `settings` box - App settings and preferences

---

## 5. Screens

### Admin Screens

#### Role Management Screen
- Path: `lib/screens/admin/role_management_screen.dart`
- Permissions required: `manage_roles`
- Features: Create, edit, delete roles, manage permissions

### Employee Screens

#### Check-in/Check-out Screen
- Path: `lib/screens/employee/check_in_check_out_screen.dart`
- Accessible to: All employees
- Features: Daily attendance with offline support

---

## 6. Permission System Integration

### How Permissions Work

1. **Role-based permissions** are assigned to employees through their role
2. **Permission checking** is done at UI and API levels
3. **Fallback** - Admin role bypasses all permission checks

### Checking Permissions in Code

```dart
// Get current employee
final employee = authService.currentEmployee;

// Check specific permissions
if (employee?.permissions?.contains(AppPermissions.viewAttendance) ?? false) {
  // Show attendance UI
}

// Or check through role
if (roleService.roleHasPermission(employee?.role ?? '', AppPermissions.editAttendance)) {
  // Allow editing
}
```

---

## 7. Error Handling

### Offline Attendance Errors
- **No internet**: Attendance saved locally, user notified
- **Weak connection**: May attempt SMS fallback
- **Sync failed**: Retried when online

### Role Management Errors
- **Cannot delete system role**: Alert shown to user
- **Sync error**: Attempts retry when online
- **Permission denied**: Feature disabled in UI

---

## 8. Testing

### Offline Testing
1. Disable internet on device
2. Attempt check-in/check-out
3. Verify local storage (check Firebase after reconnect)

### Role Testing
1. Create test roles with specific permissions
2. Assign to employees
3. Verify permission checks in features

### SMS Testing (Android)
1. Disable internet
2. Mark attendance
3. Verify SMS app opens with correct message

---

## 9. Future Enhancements

Potential improvements:
- Biometric authentication for check-in/check-out
- Geo-location based attendance
- Advanced analytics and reports
- Role hierarchy and inheritance
- Two-factor authentication
- Attendance approval workflow
- Leave management integration
- Performance reports by role/department

---

## 10. Troubleshooting

### Issue: Attendance not syncing
**Solution**: Check connectivity, restart app, manually trigger sync

### Issue: SMS not opening
**Solution**: Verify SMS gateway number configured, check SMS permissions

### Issue: Can't create role
**Solution**: Ensure user has `manage_roles` permission

### Issue: Duplicate check-in error
**Solution**: Already checked in today, check timeline for previous entry

---

For questions or issues, please refer to the main README.md or contact support.
