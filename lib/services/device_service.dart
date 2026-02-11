import 'package:flutter/foundation.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class DeviceService {
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();
  
  String? _deviceId;
  String? _platform;
  String? _deviceModel;

  String? get deviceId => _deviceId;
  String? get platform => _platform;
  String? get deviceModel => _deviceModel;

  Future<void> initialize() async {
    try {
      if (kIsWeb) {
        final webInfo = await _deviceInfo.webBrowserInfo;
        _deviceId = 'web_${webInfo.userAgent?.hashCode ?? DateTime.now().millisecondsSinceEpoch}';
        _platform = 'web';
        _deviceModel = webInfo.browserName.name;
      } else {
        // For mobile, we'll handle this at runtime
        _deviceId = 'mobile_${DateTime.now().millisecondsSinceEpoch}';
        _platform = 'mobile';
        _deviceModel = 'Mobile Device';
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('DeviceService: Error getting device info: $e');
      }
      _deviceId = 'unknown_${DateTime.now().millisecondsSinceEpoch}';
      _platform = 'unknown';
      _deviceModel = 'Unknown Device';
    }
  }
}
