import 'package:flutter/material.dart';

/// Application-wide constants
class AppConstants {
  // Colors
  static const Color primaryColor = Color(0xFF1565C0);
  static const Color primaryDark = Color(0xFF0D47A1);
  static const Color primaryLight = Color(0xFF42A5F5);
  static const Color successColor = Color(0xFF4CAF50);
  static const Color errorColor = Color(0xFFE53935);
  static const Color warningColor = Color(0xFFFFA726);
  static const Color offlineColor = Color(0xFF78909C);
  static const Color smsColor = Color(0xFF7E57C2);
  static const Color backgroundColor = Color(0xFFF5F7FA);
  static const Color textPrimary = Color(0xFF212121);
  static const Color textSecondary = Color(0xFF757575);

  // Sync status
  static const String syncPending = 'pending';
  static const String syncCompleted = 'completed';
  static const String syncFailed = 'failed';

  // Attendance types
  static const String checkIn = 'check_in';
  static const String checkOut = 'check_out';

  // Connection modes
  static const String modeOnline = 'online';
  static const String modeOffline = 'offline';
  static const String modeSms = 'sms';

  // SMS Gateway
  static const String smsGatewayNumber = '+91XXXXXXXXXX';

  // Timeouts
  static const Duration connectionTimeout = Duration(seconds: 10);
  static const Duration syncInterval = Duration(minutes: 5);
}
