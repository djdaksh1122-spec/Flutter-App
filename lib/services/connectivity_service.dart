import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import '../utils/constants.dart';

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
        // This status represents a weak/slow connection (high latency),
        // not necessarily SMS usage.
        return 'Weak Internet';
    }
  }

  IconData get icon {
    switch (this) {
      case ConnectionStatus.online:
        return Icons.wifi;
      case ConnectionStatus.offline:
        return Icons.wifi_off;
      case ConnectionStatus.sms:
        return Icons.network_check;
    }
  }
}

class ConnectivityService extends ChangeNotifier {
  final Connectivity _connectivity = Connectivity();
  ConnectionStatus _status = ConnectionStatus.offline;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  Timer? _healthCheckTimer;
  List<ConnectivityResult> _lastTransportResults = const [];
  Duration? _lastProbeLatency;
  DateTime? _lastProbeAt;
  bool _isProbing = false;

  ConnectionStatus get status => _status;
  bool get isOnline => _status == ConnectionStatus.online;
  bool get isOffline => _status == ConnectionStatus.offline;
  // Alias: historically this was used to trigger SMS fallback. It now represents
  // a weak/high-latency internet connection.
  bool get isSmsMode => _status == ConnectionStatus.sms;
  bool get isWeakInternet => _status == ConnectionStatus.sms;
  Duration? get lastProbeLatency => _lastProbeLatency;

  Future<void> initialize() async {
    await _checkConnectivity();
    _subscription = _connectivity.onConnectivityChanged.listen(
      _onConnectivityChanged,
    );
    _startHealthCheckTimer();
  }

  Future<void> _checkConnectivity() async {
    final results = await _connectivity.checkConnectivity();
    _lastTransportResults = results;
    await _updateStatus(results, forceProbe: true);
  }

  Future<void> _onConnectivityChanged(List<ConnectivityResult> results) async {
    _lastTransportResults = results;
    await _updateStatus(results, forceProbe: true);
  }

  Future<void> _updateStatus(
    List<ConnectivityResult> results, {
    bool forceProbe = false,
  }) async {
    if (!_hasNetworkTransport(results)) {
      _setStatus(ConnectionStatus.offline);
      return;
    }

    // Web can fail external HTTP probes due browser/network constraints;
    // keep transport-level detection for web targets.
    if (kIsWeb) {
      _setStatus(ConnectionStatus.online);
      return;
    }

    if (_isProbing && !forceProbe) {
      return;
    }

    if (!forceProbe &&
        _lastProbeAt != null &&
        DateTime.now().difference(_lastProbeAt!) < const Duration(seconds: 8)) {
      return;
    }

    _isProbing = true;
    _lastProbeAt = DateTime.now();

    final latency = await _probeInternetLatency();
    _isProbing = false;
    _lastProbeLatency = latency;

    if (latency == null) {
      _setStatus(ConnectionStatus.offline);
      return;
    }

    if (latency > AppConstants.weakConnectionThreshold) {
      _setStatus(ConnectionStatus.sms);
      return;
    }

    _setStatus(ConnectionStatus.online);
  }

  Future<ConnectionStatus> refreshStatus({bool forceProbe = false}) async {
    if (_lastTransportResults.isEmpty) {
      _lastTransportResults = await _connectivity.checkConnectivity();
    }
    await _updateStatus(_lastTransportResults, forceProbe: forceProbe);
    return _status;
  }

  Future<Duration?> _probeInternetLatency() async {
    final stopwatch = Stopwatch()..start();
    try {
      final response = await http
          .get(Uri.parse(AppConstants.connectivityProbeUrl))
          .timeout(AppConstants.connectivityProbeTimeout);
      stopwatch.stop();
      if (response.statusCode == 204 || response.statusCode == 200) {
        return stopwatch.elapsed;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  bool _hasNetworkTransport(List<ConnectivityResult> results) {
    return results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet) ||
        results.contains(ConnectivityResult.mobile);
  }

  void _setStatus(ConnectionStatus newStatus) {
    if (_status == newStatus) {
      return;
    }
    _status = newStatus;
    notifyListeners();
  }

  void _startHealthCheckTimer() {
    _healthCheckTimer?.cancel();
    _healthCheckTimer = Timer.periodic(
      AppConstants.connectivityHealthCheckInterval,
      (_) {
        if (_hasNetworkTransport(_lastTransportResults)) {
          refreshStatus(forceProbe: true);
        }
      },
    );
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
    _healthCheckTimer?.cancel();
    super.dispose();
  }
}
