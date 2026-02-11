import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:async';

enum ConnectionStatus {
  online,
  offline,
  sms;

  String get displayName {
    switch (this) {
      case ConnectionStatus.online:
        return 'Online';
      case ConnectionStatus.offline:
        return 'Offline';
      case ConnectionStatus.sms:
        return 'SMS Mode';
    }
  }

  IconData get icon {
    switch (this) {
      case ConnectionStatus.online:
        return Icons.wifi;
      case ConnectionStatus.offline:
        return Icons.wifi_off;
      case ConnectionStatus.sms:
        return Icons.sms;
    }
  }
}

class ConnectivityService extends ChangeNotifier {
  final Connectivity _connectivity = Connectivity();
  ConnectionStatus _status = ConnectionStatus.offline;
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  ConnectionStatus get status => _status;
  bool get isOnline => _status == ConnectionStatus.online;
  bool get isOffline => _status == ConnectionStatus.offline;
  bool get isSmsMode => _status == ConnectionStatus.sms;

  Future<void> initialize() async {
    await _checkConnectivity();
    _subscription = _connectivity.onConnectivityChanged.listen(_onConnectivityChanged);
  }

  Future<void> _checkConnectivity() async {
    final results = await _connectivity.checkConnectivity();
    _updateStatus(results);
  }

  void _onConnectivityChanged(List<ConnectivityResult> results) {
    _updateStatus(results);
  }

  void _updateStatus(List<ConnectivityResult> results) {
    ConnectionStatus newStatus;
    
    if (results.contains(ConnectivityResult.wifi) || 
        results.contains(ConnectivityResult.ethernet) ||
        results.contains(ConnectivityResult.mobile)) {
      newStatus = ConnectionStatus.online;
    } else {
      newStatus = ConnectionStatus.offline;
    }

    if (_status != newStatus) {
      _status = newStatus;
      notifyListeners();
    }
  }

  void forceSmsMode() {
    _status = ConnectionStatus.sms;
    notifyListeners();
  }

  void forceOfflineMode() {
    _status = ConnectionStatus.offline;
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
