import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

class DeviceService {
  static const String _deviceIdPrefsKey = 'deviceId';
  static const Uuid _uuid = Uuid();

  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  String? _deviceId;
  String? _platform;
  String? _deviceModel;

  String? get deviceId => _deviceId;
  String? get platform => _platform;
  String? get deviceModel => _deviceModel;

  Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final platformInfo = await _readPlatformInfo();
      _platform = platformInfo.platform;
      _deviceModel = platformInfo.model;

      // Persist a stable, install-scoped ID. This is used for device registration
      // and must not change on every app launch.
      var id = prefs.getString(_deviceIdPrefsKey);
      if (id == null || id.trim().isEmpty) {
        id = '${_platform ?? 'device'}_${_uuid.v4()}';
        await prefs.setString(_deviceIdPrefsKey, id);
      }
      _deviceId = id;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('DeviceService: Error initializing device info: $e');
      }

      _deviceId ??= 'unknown_${DateTime.now().millisecondsSinceEpoch}';
      _platform ??= 'unknown';
      _deviceModel ??= 'Unknown Device';
    }
  }

  Future<_PlatformInfo> _readPlatformInfo() async {
    try {
      if (kIsWeb) {
        final webInfo = await _deviceInfo.webBrowserInfo;
        return _PlatformInfo(platform: 'web', model: webInfo.browserName.name);
      }

      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final info = await _deviceInfo.androidInfo;
          return _PlatformInfo(
            platform: 'android',
            model: '${info.brand} ${info.model}'.trim(),
          );
        case TargetPlatform.iOS:
          final info = await _deviceInfo.iosInfo;
          final machine = info.utsname.machine;
          return _PlatformInfo(
            platform: 'ios',
            model:
                (machine != null && machine.trim().isNotEmpty)
                    ? machine.trim()
                    : 'iOS Device',
          );
        case TargetPlatform.macOS:
          final info = await _deviceInfo.macOsInfo;
          return _PlatformInfo(platform: 'macos', model: info.model);
        case TargetPlatform.windows:
          final info = await _deviceInfo.windowsInfo;
          return _PlatformInfo(platform: 'windows', model: info.computerName);
        case TargetPlatform.linux:
          final info = await _deviceInfo.linuxInfo;
          return _PlatformInfo(platform: 'linux', model: info.prettyName);
        case TargetPlatform.fuchsia:
          return const _PlatformInfo(
            platform: 'fuchsia',
            model: 'Fuchsia Device',
          );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('DeviceService: Could not read platform info: $e');
      }
      return const _PlatformInfo(platform: 'unknown', model: 'Unknown Device');
    }
  }
}

class _PlatformInfo {
  final String platform;
  final String model;

  const _PlatformInfo({required this.platform, required this.model});
}
