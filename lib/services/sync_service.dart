import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/constants.dart';
import 'local_database_service.dart';
import 'connectivity_service.dart';

class SyncService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final LocalDatabaseService _localDb;
  final ConnectivityService _connectivityService;

  int _pendingCount = 0;
  bool _isSyncing = false;
  DateTime? _lastSyncTime;

  int get pendingCount => _pendingCount;
  bool get isSyncing => _isSyncing;
  DateTime? get lastSyncTime => _lastSyncTime;

  SyncService({
    required LocalDatabaseService localDb,
    required ConnectivityService connectivityService,
  }) : _localDb = localDb,
       _connectivityService = connectivityService {
    _connectivityService.addListener(_onConnectivityChanged);
    _updatePendingCount();

    // If app starts while connected, sync immediately (don't wait for a status change).
    if (!_connectivityService.isOffline && _pendingCount > 0) {
      // ignore: unawaited_futures
      syncPendingRecords();
    }
  }

  void _onConnectivityChanged() {
    if (!_connectivityService.isOffline && _pendingCount > 0) {
      syncPendingRecords();
    }
  }

  void _updatePendingCount() {
    _pendingCount = _localDb.getPendingAttendance().length;
    notifyListeners();
  }

  Future<void> syncPendingRecords() async {
    if (_isSyncing || _connectivityService.isOffline) return;

    _isSyncing = true;
    notifyListeners();

    final pendingRecords = _localDb.getPendingAttendance();

    for (final attendance in pendingRecords) {
      try {
        final existingDoc = await _firestore
            .collection('attendance')
            .doc(attendance.id)
            .get()
            .timeout(AppConstants.connectionTimeout);
        if (!existingDoc.exists) {
          await _firestore
              .collection('attendance')
              .doc(attendance.id)
              .set(attendance.toJson())
              .timeout(AppConstants.connectionTimeout);
        }
        await _localDb.updateAttendanceSyncStatus(
          attendance.id,
          AppConstants.syncCompleted,
        );
      } catch (e) {
        if (kDebugMode) {
          debugPrint('SyncService: Error syncing record ${attendance.id}: $e');
        }
      }
    }

    _lastSyncTime = DateTime.now();
    _isSyncing = false;
    _updatePendingCount();
  }

  Future<void> syncAll() async {
    await syncPendingRecords();
  }

  @override
  void dispose() {
    _connectivityService.removeListener(_onConnectivityChanged);
    super.dispose();
  }
}
