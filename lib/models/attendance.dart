import 'package:hive/hive.dart';

part 'attendance.g.dart';

@HiveType(typeId: 1)
class Attendance extends HiveObject {
  @HiveField(0)
  final String id;
  
  @HiveField(1)
  final String employeeId;
  
  @HiveField(2)
  final String employeeName;
  
  @HiveField(3)
  final DateTime timestamp;
  
  @HiveField(4)
  final String type;
  
  @HiveField(5)
  final String mode;
  
  @HiveField(6)
  final String? deviceId;
  
  @HiveField(7)
  final String branch;
  
  @HiveField(8)
  final String syncStatus;
  
  @HiveField(9)
  final DateTime? syncedAt;

  Attendance({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.timestamp,
    required this.type,
    required this.mode,
    this.deviceId,
    required this.branch,
    this.syncStatus = 'pending',
    this.syncedAt,
  });

  factory Attendance.fromJson(Map<String, dynamic> json) {
    return Attendance(
      id: json['id'] as String? ?? '',
      employeeId: json['employeeId'] as String? ?? '',
      employeeName: json['employeeName'] as String? ?? '',
      timestamp: json['timestamp'] != null 
          ? DateTime.parse(json['timestamp'].toString())
          : DateTime.now(),
      type: json['type'] as String? ?? 'check_in',
      mode: json['mode'] as String? ?? 'online',
      deviceId: json['deviceId'] as String?,
      branch: json['branch'] as String? ?? '',
      syncStatus: json['syncStatus'] as String? ?? 'pending',
      syncedAt: json['syncedAt'] != null
          ? DateTime.parse(json['syncedAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employeeId': employeeId,
      'employeeName': employeeName,
      'timestamp': timestamp.toIso8601String(),
      'type': type,
      'mode': mode,
      'deviceId': deviceId,
      'branch': branch,
      'syncStatus': syncStatus,
      'syncedAt': syncedAt?.toIso8601String(),
    };
  }

  Attendance copyWith({
    String? id,
    String? employeeId,
    String? employeeName,
    DateTime? timestamp,
    String? type,
    String? mode,
    String? deviceId,
    String? branch,
    String? syncStatus,
    DateTime? syncedAt,
  }) {
    return Attendance(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      employeeName: employeeName ?? this.employeeName,
      timestamp: timestamp ?? this.timestamp,
      type: type ?? this.type,
      mode: mode ?? this.mode,
      deviceId: deviceId ?? this.deviceId,
      branch: branch ?? this.branch,
      syncStatus: syncStatus ?? this.syncStatus,
      syncedAt: syncedAt ?? this.syncedAt,
    );
  }

  bool get isCheckIn => type == 'check_in';
  bool get isCheckOut => type == 'check_out';
  bool get isSynced => syncStatus == 'completed';
  bool get isPending => syncStatus == 'pending';

  String get formattedDate {
    return '${timestamp.day}/${timestamp.month}/${timestamp.year}';
  }

  String get formattedTime {
    final hour = timestamp.hour;
    final minute = timestamp.minute.toString().padLeft(2, '0');
    final period = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
    return '$displayHour:$minute $period';
  }
}
