import 'package:hive/hive.dart';

part 'role.g.dart';

@HiveType(typeId: 3)
class AppRole extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String name;

  @HiveField(2)
  final String description;

  @HiveField(3)
  final List<String> permissions;

  @HiveField(4)
  final DateTime createdAt;

  @HiveField(5)
  final DateTime? updatedAt;

  @HiveField(6)
  final bool isCustom; // true if created by admin, false if system role

  @HiveField(7)
  final int priority; // Higher priority = higher access level

  AppRole({
    required this.id,
    required this.name,
    required this.description,
    required this.permissions,
    required this.createdAt,
    this.updatedAt,
    this.isCustom = false,
    this.priority = 0,
  });

  factory AppRole.fromJson(Map<String, dynamic> json) {
    return AppRole(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      permissions:
          (json['permissions'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'].toString())
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'].toString())
          : null,
      isCustom: json['isCustom'] as bool? ?? false,
      priority: json['priority'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'permissions': permissions,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'isCustom': isCustom,
      'priority': priority,
    };
  }

  AppRole copyWith({
    String? id,
    String? name,
    String? description,
    List<String>? permissions,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isCustom,
    int? priority,
  }) {
    return AppRole(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      permissions: permissions ?? this.permissions,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isCustom: isCustom ?? this.isCustom,
      priority: priority ?? this.priority,
    );
  }
}

// Standard permissions that can be assigned to roles
class AppPermissions {
  // Attendance permissions
  static const String viewAttendance = 'view_attendance';
  static const String markOwnAttendance = 'mark_own_attendance';
  static const String markOthersAttendance = 'mark_others_attendance';
  static const String viewAttendanceReports = 'view_attendance_reports';
  static const String editAttendance = 'edit_attendance';
  static const String exportAttendance = 'export_attendance';

  // Employee permissions
  static const String viewEmployees = 'view_employees';
  static const String addEmployees = 'add_employees';
  static const String editEmployees = 'edit_employees';
  static const String removeEmployees = 'remove_employees';
  static const String viewSensitiveData = 'view_sensitive_data';

  // Salary permissions
  static const String viewSalary = 'view_salary';
  static const String viewOthersSalary = 'view_others_salary';
  static const String manageSalary = 'manage_salary';

  // Material permissions
  static const String viewMaterials = 'view_materials';
  static const String addMaterials = 'add_materials';
  static const String manageMaterials = 'manage_materials';
  static const String removeMaterials = 'remove_materials';

  // Role permissions
  static const String viewRoles = 'view_roles';
  static const String manageRoles = 'manage_roles';
  static const String managePermissions = 'manage_permissions';

  // System permissions
  static const String viewSystemLogs = 'view_system_logs';
  static const String manageSystem = 'manage_system';

  static List<String> getAllPermissions() {
    return [
      // Attendance
      viewAttendance,
      markOwnAttendance,
      markOthersAttendance,
      viewAttendanceReports,
      editAttendance,
      exportAttendance,
      // Employee
      viewEmployees,
      addEmployees,
      editEmployees,
      removeEmployees,
      viewSensitiveData,
      // Salary
      viewSalary,
      viewOthersSalary,
      manageSalary,
      // Material
      viewMaterials,
      addMaterials,
      manageMaterials,
      removeMaterials,
      // Role
      viewRoles,
      manageRoles,
      managePermissions,
      // System
      viewSystemLogs,
      manageSystem,
    ];
  }

  static String getPermissionLabel(String permission) {
    const labels = {
      viewAttendance: 'View Attendance',
      markOwnAttendance: 'Mark Own Attendance',
      markOthersAttendance: 'Mark Others Attendance',
      viewAttendanceReports: 'View Attendance Reports',
      editAttendance: 'Edit Attendance',
      exportAttendance: 'Export Attendance',
      viewEmployees: 'View Employees',
      addEmployees: 'Add Employees',
      editEmployees: 'Edit Employees',
      removeEmployees: 'Remove Employees',
      viewSensitiveData: 'View Sensitive Data',
      viewSalary: 'View Own Salary',
      viewOthersSalary: 'View Others Salary',
      manageSalary: 'Manage Salary',
      viewMaterials: 'View Materials',
      addMaterials: 'Add Materials',
      manageMaterials: 'Manage Materials',
      removeMaterials: 'Remove Materials',
      viewRoles: 'View Roles',
      manageRoles: 'Manage Roles',
      managePermissions: 'Manage Permissions',
      viewSystemLogs: 'View System Logs',
      manageSystem: 'Manage System',
    };
    return labels[permission] ?? permission;
  }
}
