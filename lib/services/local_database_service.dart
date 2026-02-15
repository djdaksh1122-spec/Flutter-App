import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../models/employee.dart';
import '../models/attendance.dart';
import '../models/role.dart';
import '../utils/constants.dart';

class LocalDatabaseService {
  static const String employeesBoxName = 'employees';
  static const String attendanceBoxName = 'attendance';
  static const String settingsBoxName = 'settings';
  static const String rolesBoxName = 'roles';

  Box<Employee>? _employeeBox;
  Box<Attendance>? _attendanceBox;
  Box<dynamic>? _settingsBox;
  Box<AppRole>? _rolesBox;

  Future<void> initialize() async {
    if (kIsWeb) {
      await Hive.initFlutter();
    } else {
      final appSupportDir = await getApplicationSupportDirectory();
      Hive.init(appSupportDir.path);
    }

    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(EmployeeAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(AttendanceAdapter());
    }
    if (!Hive.isAdapterRegistered(3)) {
      Hive.registerAdapter(AppRoleAdapter());
    }

    _employeeBox = await Hive.openBox<Employee>(employeesBoxName);
    _attendanceBox = await Hive.openBox<Attendance>(attendanceBoxName);
    _settingsBox = await Hive.openBox(settingsBoxName);
    _rolesBox = await Hive.openBox<AppRole>(rolesBoxName);
  }

  Future<void> saveEmployee(Employee employee) async {
    await _employeeBox?.put(employee.id, employee);
  }

  Employee? getEmployee(String id) {
    return _employeeBox?.get(id);
  }

  List<Employee> getAllEmployees() {
    return _employeeBox?.values.toList() ?? [];
  }

  Future<void> saveAttendance(Attendance attendance) async {
    await _attendanceBox?.put(attendance.id, attendance);
  }

  Attendance? getAttendance(String id) {
    return _attendanceBox?.get(id);
  }

  List<Attendance> getEmployeeAttendance(String employeeId) {
    return _attendanceBox?.values
            .where((a) => a.employeeId == employeeId)
            .toList() ??
        [];
  }

  List<Attendance> getPendingAttendance() {
    return _attendanceBox?.values
            .where((a) => a.syncStatus == AppConstants.syncPending)
            .toList() ??
        [];
  }

  List<Attendance> getEmployeePendingAttendance(String employeeId) {
    return _attendanceBox?.values
            .where(
              (a) =>
                  a.employeeId == employeeId &&
                  a.syncStatus == AppConstants.syncPending,
            )
            .toList() ??
        [];
  }

  Future<void> updateAttendanceSyncStatus(String id, String status) async {
    final attendance = _attendanceBox?.get(id);
    if (attendance != null) {
      final updated = attendance.copyWith(
        syncStatus: status,
        syncedAt: DateTime.now(),
      );
      await _attendanceBox?.put(id, updated);
    }
  }

  Future<void> saveSetting(String key, dynamic value) async {
    await _settingsBox?.put(key, value);
  }

  dynamic getSetting(String key) {
    return _settingsBox?.get(key);
  }

  Future<void> deleteSetting(String key) async {
    await _settingsBox?.delete(key);
  }

  String? getCurrentEmployeeId() {
    return _settingsBox?.get('currentEmployeeId') as String?;
  }

  Future<void> saveCurrentEmployeeId(String id) async {
    await _settingsBox?.put('currentEmployeeId', id);
  }

  List<Attendance> getTodayAttendance(String employeeId) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = todayStart.add(const Duration(days: 1));

    return _attendanceBox?.values
            .where(
              (a) =>
                  a.employeeId == employeeId &&
                  a.timestamp.isAfter(todayStart) &&
                  a.timestamp.isBefore(todayEnd),
            )
            .toList() ??
        [];
  }

  // Role management methods
  Future<void> saveRole(AppRole role) async {
    await _rolesBox?.put(role.id, role);
  }

  AppRole? getRole(String id) {
    return _rolesBox?.get(id);
  }

  List<AppRole> getAllRoles() {
    return _rolesBox?.values.toList() ?? [];
  }

  Future<void> deleteRole(String id) async {
    await _rolesBox?.delete(id);
  }

  Future<void> clearAll() async {
    await _employeeBox?.clear();
    await _attendanceBox?.clear();
    await _settingsBox?.clear();
    await _rolesBox?.clear();
  }
}
