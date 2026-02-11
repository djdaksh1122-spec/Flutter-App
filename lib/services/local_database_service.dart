import 'package:hive_flutter/hive_flutter.dart';
import '../models/employee.dart';
import '../models/attendance.dart';

class LocalDatabaseService {
  static const String employeesBoxName = 'employees';
  static const String attendanceBoxName = 'attendance';
  static const String settingsBoxName = 'settings';

  Box<Employee>? _employeeBox;
  Box<Attendance>? _attendanceBox;
  Box<dynamic>? _settingsBox;

  Future<void> initialize() async {
    await Hive.initFlutter();
    
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(EmployeeAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(AttendanceAdapter());
    }

    _employeeBox = await Hive.openBox<Employee>(employeesBoxName);
    _attendanceBox = await Hive.openBox<Attendance>(attendanceBoxName);
    _settingsBox = await Hive.openBox(settingsBoxName);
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
        .toList() ?? [];
  }

  List<Attendance> getPendingAttendance() {
    return _attendanceBox?.values
        .where((a) => a.syncStatus == 'pending')
        .toList() ?? [];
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
        .where((a) => 
          a.employeeId == employeeId &&
          a.timestamp.isAfter(todayStart) &&
          a.timestamp.isBefore(todayEnd))
        .toList() ?? [];
  }

  Future<void> clearAll() async {
    await _employeeBox?.clear();
    await _attendanceBox?.clear();
    await _settingsBox?.clear();
  }
}
