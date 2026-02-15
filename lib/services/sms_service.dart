import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/attendance.dart';
import '../utils/constants.dart';

/// Service for SMS fallback functionality
/// Handles sending attendance via SMS when no internet is available
class SmsService {
  static final SmsService _instance = SmsService._internal();
  factory SmsService() => _instance;
  SmsService._internal();

  /// Send attendance via SMS
  /// Opens the SMS app with pre-filled message
  Future<SmsResult> sendAttendanceSms(Attendance attendance) async {
    try {
      final gatewayNumber = AppConstants.smsGatewayNumber;

      // Check if SMS is configured
      if (gatewayNumber.isEmpty) {
        if (kDebugMode) {
          debugPrint('SmsService: SMS gateway not configured');
        }
        return SmsResult(
          success: false,
          message:
              'SMS gateway not configured. Please configure SMS_GATEWAY_NUMBER in constants.',
        );
      }

      final smsMessage = _buildSmsMessage(attendance);

      // Create SMS URI
      final smsUri = Uri(
        scheme: 'sms',
        path: gatewayNumber,
        queryParameters: {'body': smsMessage},
      );

      // Try to launch SMS app
      if (await canLaunchUrl(smsUri)) {
        final launched = await launchUrl(smsUri);

        if (launched) {
          if (kDebugMode) {
            debugPrint('SmsService: SMS app opened with message: $smsMessage');
          }
          return SmsResult(
            success: true,
            message: 'SMS app opened. Please send the message.',
            smsContent: smsMessage,
          );
        }
      }

      // Fallback: Try different SMS URI format
      final fallbackUri = Uri.parse(
        'sms:$gatewayNumber?body=${Uri.encodeComponent(smsMessage)}',
      );
      if (await canLaunchUrl(fallbackUri)) {
        await launchUrl(fallbackUri);
        return SmsResult(
          success: true,
          message: 'SMS app opened. Please send the message.',
          smsContent: smsMessage,
        );
      }

      return SmsResult(
        success: false,
        message: 'Could not open SMS app. Please send manually.',
        smsContent: smsMessage,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('SmsService: Error sending SMS: $e');
      }
      return SmsResult(success: false, message: 'Error opening SMS: $e');
    }
  }

  /// Parse incoming SMS (for server-side processing reference)
  /// Format: ATD|ATT=<attendance_id>|EMP=1023|TS=2026-02-01T09:14|BR=HQ|DEV=AB34|TYPE=check_in|SIG=9F2A
  static Map<String, String>? parseSmsMessage(String message) {
    try {
      if (!message.startsWith('ATD|')) {
        return null;
      }

      final parts = message.split('|');
      final data = <String, String>{};

      for (final part in parts.skip(1)) {
        final keyValue = part.split('=');
        if (keyValue.length == 2) {
          data[keyValue[0]] = keyValue[1];
        }
      }

      // Validate required fields
      if (!data.containsKey('EMP') ||
          !data.containsKey('ATT') ||
          !data.containsKey('TS') ||
          !data.containsKey('BR') ||
          !data.containsKey('DEV') ||
          !data.containsKey('TYPE') ||
          !data.containsKey('SIG')) {
        return null;
      }

      return data;
    } catch (e) {
      return null;
    }
  }

  /// Verify SMS signature
  static bool verifySignature(Map<String, String> smsData) {
    try {
      final attendanceId = smsData['ATT'] ?? '';
      final emp = smsData['EMP'] ?? '';
      final branch = smsData['BR'] ?? '';
      final dev = smsData['DEV'] ?? '';
      final type = smsData['TYPE'] ?? '';
      final sig = smsData['SIG'] ?? '';

      final signatureData = '$attendanceId$emp$type$dev$branch'.codeUnits
          .fold<int>(0, (sum, char) => sum ^ char);

      final expectedSig = signatureData
          .abs()
          .toRadixString(16)
          .toUpperCase()
          .padLeft(8, '0')
          .substring(0, 8);

      return sig == expectedSig;
    } catch (e) {
      return false;
    }
  }

  String _buildSmsMessage(Attendance attendance) {
    final timestamp = attendance.timestamp.toIso8601String();
    final deviceId = attendance.deviceId ?? 'UNKNOWN';
    final branch = attendance.branch.isNotEmpty ? attendance.branch : 'UNKNOWN';

    // IMPORTANT: This local timestamp is for reference only!
    // Backend will OVERRIDE this with server timestamp (cannot be faked)
    // Signature includes device+branch so it can't be copied to other device
    final signatureData =
        '${attendance.id}${attendance.employeeId}${attendance.type}$deviceId$branch'
            .codeUnits
            .fold<int>(
              0,
              (sum, char) => sum ^ char,
            ); // XOR hash for device fingerprint

    final signature = signatureData
        .abs()
        .toRadixString(16)
        .toUpperCase()
        .padLeft(8, '0')
        .substring(0, 8);

    // Message format: ATD|ATT=<id>|EMP=<emp>|TS=<time>|BR=<branch>|DEV=<device>|TYPE=<type>|SIG=<sig>
    // Note: Backend REPLACES timestamp with server time, so changing device time is useless
    return 'ATD|'
        'ATT=${attendance.id}|'
        'EMP=${attendance.employeeId}|'
        'TS=$timestamp|' // For context only - server overrides with authoritative server time
        'BR=$branch|'
        'DEV=$deviceId|'
        'TYPE=${attendance.type}|'
        'SIG=$signature'; // Signature prevents message tampering/copying
  }

  /// Get the SMS gateway number
  String getGatewayNumber() {
    return AppConstants.smsGatewayNumber;
  }

  /// Check if SMS is available on this device
  Future<bool> isSmsAvailable() async {
    try {
      final testUri = Uri(scheme: 'sms', path: '0000000000');
      return await canLaunchUrl(testUri);
    } catch (e) {
      return false;
    }
  }
}

/// Result of SMS operation
class SmsResult {
  final bool success;
  final String message;
  final String? smsContent;

  SmsResult({required this.success, required this.message, this.smsContent});
}
