import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import 'dart:async';
import '../models/attendance.dart';
import '../utils/constants.dart';
import 'local_database_service.dart';
import 'device_service.dart';
import 'connectivity_service.dart';
import 'sms_service.dart';

class AttendanceService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final LocalDatabaseService _localDb;
  final DeviceService _deviceService;
  final ConnectivityService _connectivityService;
  final SmsService _smsService = SmsService();
  final Uuid _uuid = const Uuid();

  bool _isLoading = false;
  String? _error;
  int _pendingSyncCount = 0;

  bool get isLoading => _isLoading;
  String? get error => _error;
  int get pendingSyncCount => _pendingSyncCount;

  AttendanceService({
    required LocalDatabaseService localDb,
    required DeviceService deviceService,
    required ConnectivityService connectivityService,
  }) : _localDb = localDb,
       _deviceService = deviceService,
       _connectivityService = connectivityService;

  Map<String, dynamic> _toFirestoreJsonCompleted(Attendance attendance) {
    // Keep Firestore record authoritative for sync status (server has the record).
    // We store timestamps as ISO-8601 strings for compatibility with existing queries.
    final now = DateTime.now();
    return attendance
        .copyWith(syncStatus: AppConstants.syncCompleted, syncedAt: now)
        .toJson();
  }

  Future<bool> _trySyncAttendanceToFirebase(
    Attendance attendance, {
    bool notify = true,
  }) async {
    try {
      await _firestore
          .collection('attendance')
          .doc(attendance.id)
          .set(_toFirestoreJsonCompleted(attendance))
          .timeout(AppConstants.connectionTimeout);

      await _localDb.updateAttendanceSyncStatus(
        attendance.id,
        AppConstants.syncCompleted,
      );

      if (notify) {
        _updatePendingSyncCount();
        notifyListeners();
      }
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          'AttendanceService: Error syncing ${attendance.id} to Firebase: $e',
        );
      }

      // If security rules block overwriting an existing doc, treat "already exists"
      // as synced after verifying the doc exists.
      try {
        final existing = await _firestore
            .collection('attendance')
            .doc(attendance.id)
            .get()
            .timeout(AppConstants.connectionTimeout);
        if (existing.exists) {
          await _localDb.updateAttendanceSyncStatus(
            attendance.id,
            AppConstants.syncCompleted,
          );
          if (notify) {
            _updatePendingSyncCount();
            notifyListeners();
          }
          return true;
        }
      } catch (_) {}

      return false;
    }
  }

  /// Mark attendance with offline fallback support
  Future<Attendance?> markAttendance({
    required String employeeId,
    required String employeeName,
    required String type,
    required String branch,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Check if employee has already marked attendance today
      final todayAttendance = getTodayAttendance(employeeId);

      if (type == AppConstants.checkIn &&
          todayAttendance.any((a) => a.isCheckIn)) {
        _isLoading = false;
        _error = 'Already checked in today';
        notifyListeners();
        return null;
      }

      if (type == AppConstants.checkOut &&
          todayAttendance.any((a) => a.isCheckOut)) {
        _isLoading = false;
        _error = 'Already checked out today';
        notifyListeners();
        return null;
      }

      final connectionStatus = await _connectivityService.refreshStatus(
        forceProbe: true,
      );
      final effectiveMode = _resolveMode(connectionStatus);

      final attendance = Attendance(
        id: _uuid.v4(),
        employeeId: employeeId,
        employeeName: employeeName,
        timestamp: DateTime.now(),
        type: type,
        mode: effectiveMode,
        deviceId: _deviceService.deviceId,
        branch: branch,
        syncStatus: AppConstants.syncPending,
        syncedAt: null,
      );

      // Save locally first
      await _localDb.saveAttendance(attendance);

      // If we have any connectivity (online OR weak), try to sync.
      // For weak connections we don't block the UI; we sync in background.
      if (connectionStatus == ConnectionStatus.online) {
        final ok = await _trySyncAttendanceToFirebase(attendance);
        // Optional SMS fallback only when configured.
        if (!ok && AppConstants.smsGatewayNumber.isNotEmpty) {
          await _attemptSmsFallback(attendance);
        }
      } else if (connectionStatus == ConnectionStatus.sms) {
        // Weak internet: queue locally and attempt background sync.
        unawaited(_trySyncAttendanceToFirebase(attendance));
      } else {
        // Fully offline: only attempt SMS fallback if configured.
        if (AppConstants.smsGatewayNumber.isNotEmpty) {
          await _attemptSmsFallback(attendance);
        }
      }

      _updatePendingSyncCount();
      _isLoading = false;
      notifyListeners();
      return _localDb.getAttendance(attendance.id) ?? attendance;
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

  Future<List<Attendance>> getEmployeeHistory(
    String employeeId, {
    int limit = 50,
  }) async {
    final pendingLocalRecords = _localDb.getEmployeePendingAttendance(
      employeeId,
    );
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

        // Keep pending local records visible until cloud sync is completed.
        final mergedById = <String, Attendance>{
          for (final record in results) record.id: record,
          for (final record in pendingLocalRecords) record.id: record,
        };

        final mergedResults = mergedById.values.toList();

        // Sort in memory
        mergedResults.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        return mergedResults.take(limit).toList();
      } else {
        final localHistory = _localDb.getEmployeeAttendance(employeeId);
        localHistory.sort((a, b) => b.timestamp.compareTo(a.timestamp));
        return localHistory.take(limit).toList();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AttendanceService: Error getting history: $e');
      }
      final localHistory = _localDb.getEmployeeAttendance(employeeId);
      localHistory.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return localHistory.take(limit).toList();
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

  /// Get pending attendance records
  List<Attendance> getPendingAttendance() {
    return _localDb.getPendingAttendance();
  }

  int getEmployeePendingCount(String employeeId) {
    return _localDb.getEmployeePendingAttendance(employeeId).length;
  }

  /// Sync all pending attendance records to Firebase
  Future<bool> syncPendingAttendance() async {
    final pendingRecords = _localDb.getPendingAttendance();
    if (pendingRecords.isEmpty) {
      if (kDebugMode) {
        debugPrint('AttendanceService: No pending records to sync');
      }
      return true;
    }

    final connectionStatus = await _connectivityService.refreshStatus(
      forceProbe: true,
    );
    // Allow sync even in SMS Mode (weak internet). Block only when fully offline.
    if (connectionStatus == ConnectionStatus.offline) {
      if (kDebugMode) {
        debugPrint(
          'AttendanceService: Cannot sync - connection is ${connectionStatus.displayName}',
        );
      }
      return false;
    }

    if (kDebugMode) {
      debugPrint(
        'AttendanceService: Starting sync of ${pendingRecords.length} pending records',
      );
    }

    int successCount = 0;
    for (final attendance in pendingRecords) {
      final ok = await _trySyncAttendanceToFirebase(attendance, notify: false);
      if (ok) {
        successCount++;
      }
    }

    // Refresh pending count
    _updatePendingSyncCount();

    // Notify listeners about sync completion
    notifyListeners();

    if (kDebugMode) {
      debugPrint(
        'AttendanceService: Sync completed - $successCount of ${pendingRecords.length} records synced',
      );
    }

    return successCount == pendingRecords.length;
  }

  /// Update the pending sync count
  void _updatePendingSyncCount() {
    _pendingSyncCount = _localDb.getPendingAttendance().length;
  }

  /// Initialize sync listener - watches for connectivity changes
  void initializeSyncListener() {
    _connectivityService.addListener(_onConnectivityChanged);
    _updatePendingSyncCount();

    // If the app starts while already connected (online or weak),
    // make sure any pending offline records sync without waiting for a
    // connectivity "change" event.
    if (!_connectivityService.isOffline && _pendingSyncCount > 0) {
      unawaited(syncPendingAttendance());
    }
  }

  /// Called when connectivity changes
  void _onConnectivityChanged() {
    if (!_connectivityService.isOffline) {
      if (kDebugMode) {
        debugPrint(
          'AttendanceService: Connectivity available, starting sync...',
        );
      }
      syncPendingAttendance();
    }
    _updatePendingSyncCount();
    notifyListeners();
  }

  String _resolveMode(ConnectionStatus status) {
    switch (status) {
      case ConnectionStatus.online:
        return AppConstants.modeOnline;
      case ConnectionStatus.offline:
        return AppConstants.modeOffline;
      case ConnectionStatus.sms:
        // Weak internet (historically named "sms") behaves like offline queue.
        // Real SMS-based attendance is written by the backend with mode='sms'.
        return AppConstants.modeOffline;
    }
  }

  Future<void> _attemptSmsFallback(Attendance attendance) async {
    if (kDebugMode) {
      debugPrint(
        'AttendanceService: Attempting SMS fallback for ${attendance.id}',
      );
    }

    final smsResult = await _smsService.sendAttendanceSms(attendance);
    if (kDebugMode) {
      debugPrint(
        'AttendanceService: SMS fallback result for ${attendance.id}: '
        '${smsResult.success} (${smsResult.message})',
      );
    }
  }

  /// Dispose the service
  @override
  void dispose() {
    _connectivityService.removeListener(_onConnectivityChanged);
    super.dispose();
  }
}
