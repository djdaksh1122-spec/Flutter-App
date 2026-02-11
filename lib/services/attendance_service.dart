import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/attendance.dart';
import '../models/employee.dart';
import '../utils/constants.dart';
import 'local_database_service.dart';
import 'device_service.dart';
import 'connectivity_service.dart';

class AttendanceService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final LocalDatabaseService _localDb;
  final DeviceService _deviceService;
  final ConnectivityService _connectivityService;
  final Uuid _uuid = const Uuid();

  bool _isLoading = false;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;

  AttendanceService({
    required LocalDatabaseService localDb,
    required DeviceService deviceService,
    required ConnectivityService connectivityService,
  })  : _localDb = localDb,
        _deviceService = deviceService,
        _connectivityService = connectivityService;

  Future<Attendance?> markAttendance({
    required String employeeId,
    required String employeeName,
    required String type,
    required String mode,
    required String branch,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final attendance = Attendance(
        id: _uuid.v4(),
        employeeId: employeeId,
        employeeName: employeeName,
        timestamp: DateTime.now(),
        type: type,
        mode: mode,
        deviceId: _deviceService.deviceId,
        branch: branch,
        syncStatus: _connectivityService.isOnline ? AppConstants.syncCompleted : AppConstants.syncPending,
        syncedAt: _connectivityService.isOnline ? DateTime.now() : null,
      );

      // Save locally first
      await _localDb.saveAttendance(attendance);

      // If online, sync to Firebase
      if (_connectivityService.isOnline) {
        await _firestore.collection('attendance').doc(attendance.id).set(attendance.toJson());
      }

      _isLoading = false;
      notifyListeners();
      return attendance;
    } catch (e) {
      _isLoading = false;
      _error = 'Error marking attendance: $e';
      notifyListeners();
      return null;
    }
  }

  List<Attendance> getTodayAttendance(String employeeId) {
    return _localDb.getTodayAttendance(employeeId);
  }

  Future<List<Attendance>> getEmployeeHistory(String employeeId, {int limit = 50}) async {
    try {
      if (_connectivityService.isOnline) {
        final snapshot = await _firestore
            .collection('attendance')
            .where('employeeId', isEqualTo: employeeId)
            .limit(limit)
            .get();

        final results = snapshot.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return Attendance.fromJson(data);
        }).toList();
        
        // Sort in memory
        results.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        return results;
      } else {
        return _localDb.getEmployeeAttendance(employeeId);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AttendanceService: Error getting history: $e');
      }
      return _localDb.getEmployeeAttendance(employeeId);
    }
  }

  bool hasCheckedInToday(String employeeId) {
    final todayAttendance = getTodayAttendance(employeeId);
    return todayAttendance.any((a) => a.isCheckIn);
  }

  bool hasCheckedOutToday(String employeeId) {
    final todayAttendance = getTodayAttendance(employeeId);
    return todayAttendance.any((a) => a.isCheckOut);
  }
}
