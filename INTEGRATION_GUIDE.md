# Integration Guide - New Features

## Quick Start

### What's New?

#### 1. **Role Management System** ✅
Admins can now:
- Create custom roles with granular permissions
- Edit roles and assign/revoke permissions  
- Delete custom roles (system roles protected)
- Manage 20+ different permission types

Access: Admin Dashboard → "Roles" tab

#### 2. **Enhanced Check-in/Check-out** ✅
Employees can now:
- Check-in/check-out once per day
- Works offline with local persistence
- Auto-syncs when online
- SMS fallback for weak/no connectivity

Access: New screen available to all employees (add to home navigation)

#### 3. **Offline Persistence** ✅
- Uses Hive for local storage
- Automatic sync when online
- Pending sync counter
- No data loss

---

## Files Added

### Models
- [lib/models/role.dart](lib/models/role.dart) - Role data model with permissions

### Services  
- [lib/services/role_service.dart](lib/services/role_service.dart) - Role CRUD and permission management
- Updated: [lib/services/attendance_service.dart](lib/services/attendance_service.dart) - Enhanced with offline sync & SMS fallback

### Screens
- [lib/screens/admin/role_management_screen.dart](lib/screens/admin/role_management_screen.dart) - Role CRUD UI
- [lib/screens/employee/check_in_check_out_screen.dart](lib/screens/employee/check_in_check_out_screen.dart) - Check-in/check-out UI

### Updated Files
- [lib/services/local_database_service.dart](lib/services/local_database_service.dart) - Added role persistence
- [lib/providers/app_providers.dart](lib/providers/app_providers.dart) - Added RoleService provider
- [lib/screens/admin/admin_dashboard_screen.dart](lib/screens/admin/admin_dashboard_screen.dart) - Added Roles tab

---

## Next Steps

### 1. Generate Hive Adapters for Role Model
Run code generation for the new AppRole model:

```bash
flutter pub run build_runner build --delete-conflicting-outputs
```

This generates: `lib/models/role.g.dart`

### 2. Add Check-in Screen to Employee Navigation
Update the employee home screen to include the new check-in/check-out screen.

Example navigation structure needed:
```
Employee Home
├── Check-in/Check-out (NEW)
├── Attendance History
├── Profile
└── ...
```

### 3. Configure SMS Gateway (Optional)
Edit `lib/utils/constants.dart`:

```dart
// SMS configuration for offline fallback
static const String smsGatewayNumber = '+91XXXXXXXXXX';
```

### 4. Test Offline Functionality
1. Connect to internet and create a role or mark attendance
2. Disable internet
3. Mark attendance - should save locally
4. Enable internet - should auto-sync
5. Check Firebase console to verify sync

### 5. Test Role Permissions
1. Create a custom role with specific permissions
2. Assign role to test employee
3. Verify features are enabled/disabled based on permissions

---

## Feature Usage

### Admin: Create a Role
```
1. Dashboard → Roles tab
2. Tap + button
3. Enter role name: "Team Lead"
4. Enter description
5. Select permissions (e.g., mark own + others attendance)
6. Tap Create
```

### Employee: Check-in/Check-out
```
1. Navigation → Check-in/Check-out
2. View status (Not Checked In)
3. Tap "Check In"
4. If offline: Saved locally, will sync later
5. Tap "Check Out" after work
6. View timeline with duration
```

### Offline Scenario
```
1. Disable WiFi/Data
2. Employee marks attendance
3. Save locally notification appears
4. SMS opens (if configured)
5. Enable internet
6. Auto-sync starts
7. Status changes to "Synced"
```

---

## Permission Categories

| Category | Permissions |
|----------|-------------|
| **Attendance** | view_attendance, mark_own_attendance, mark_others_attendance, view_attendance_reports, edit_attendance |
| **Employee** | view_employees, add_employees, edit_employees, remove_employees, view_sensitive_data |
| **Salary** | view_salary, view_others_salary, manage_salary |
| **Material** | view_materials, add_materials, manage_materials, remove_materials |
| **Role** | view_roles, manage_roles, manage_permissions |
| **System** | view_system_logs, manage_system |

---

## Database Updates

### Firebase: New Collection
```
roles/
  └── {roleId}
      ├── id
      ├── name
      ├── description
      ├── permissions: []
      ├── createdAt
      ├── updatedAt
      ├── isCustom
      └── priority
```

### Local Storage: New Box
```
Hive: roles box
  └── Stores cached role data
```

---

## API References

### RoleService
```dart
// Create role
await roleService.createRole(
  name: "Manager",
  description: "Team manager",
  permissions: [AppPermissions.viewEmployees, AppPermissions.editEmployees]
);

// Update role
await roleService.updateRole(
  roleId: "role_id",
  name: "Updated Name",
  permissions: [...],
);

// Delete role
await roleService.deleteRole("role_id");

// Check permission
bool hasPermission = roleService.roleHasPermission(
  "role_id", 
  AppPermissions.viewAttendance
);
```

### AttendanceService
```dart
// Mark attendance (handles offline)
await attendanceService.markAttendance(
  employeeId: employee.id,
  employeeName: employee.name,
  type: AppConstants.checkIn,
  mode: "mobile_online",
  branch: employee.branch,
);

// Get pending attendance
List<Attendance> pending = attendanceService.getPendingAttendance();

// Sync offline records
await attendanceService.syncPendingAttendance();
```

---

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Role model not generating | Run: `flutter pub run build_runner build --delete-conflicting-outputs` |
| Can't create role | Check user has `manage_roles` permission |
| Attendance not syncing | Enable internet, check connectivity service, restart app |
| SMS not opening | Verify SMS gateway number configured, check permissions |
| Duplicate check-in error | Employee already checked in today, check timeline |

---

## Performance Considerations

1. **Local Cache**: First check local, then Firebase
2. **Sync Batching**: Multiple records synced efficiently
3. **Hive Performance**: ~10k+ records supported
4. **Network**: Auto-retry on sync failures
5. **Memory**: Periodical cleanup of old attendance records recommended

---

## Security Notes

1. All role permissions validated on backend
2. SMS signature included for verification
3. Permission checks at UI and API level
4. Admin bypass controlled for super-admins only
5. Offline data encrypted in Hive by default

---

## Monitoring

### Logs to Check
- `flutter logs` - Watch for sync status
- Firebase Console - Verify attendance records created
- Device storage - Check Hive database size

### Metrics
- Pending sync count - Watch dashboard
- Sync success rate - Monitor Firebase writes
- Offline duration - Track time without connectivity

---

## Documentation
- Full documentation: [NEW_FEATURES.md](NEW_FEATURES.md)
- This integration guide: [INTEGRATION_GUIDE.md](INTEGRATION_GUIDE.md)

---

Ready to go! 🚀 Follow the steps above to get the new features working.
