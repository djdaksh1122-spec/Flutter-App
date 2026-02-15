import 'package:hive/hive.dart';
import 'role.dart';

part 'employee.g.dart';

@HiveType(typeId: 0)
class Employee extends HiveObject {
  @HiveField(0)
  final String id;
  
  @HiveField(1)
  final String name;
  
  @HiveField(2)
  final String email;
  
  @HiveField(3)
  final String phone;
  
  @HiveField(4)
  final String branch;
  
  @HiveField(5)
  final String role;
  
  @HiveField(6)
  final List<String> registeredDevices;
  
  @HiveField(7)
  final String? profileImageUrl;
  
  @HiveField(8)
  final DateTime createdAt;
  
  @HiveField(9)
  final bool isActive;

  @HiveField(10)
  final String? employeeCode;
  
  @HiveField(11)
  final double? basicSalary;
  
  @HiveField(12)
  final String? department;
  
  @HiveField(13)
  final String? designation;
  
  @HiveField(14)
  final DateTime? joiningDate;
  
  @HiveField(15)
  final List<String>? permissions;

  @HiveField(16)
  final String? address;

  @HiveField(17)
  final String? emergencyContact;

  @HiveField(18)
  final String? bloodGroup;

  @HiveField(19)
  final DateTime? dateOfBirth;

  @HiveField(20)
  final String? gender;

  @HiveField(21)
  final String? bankAccountNumber;

  @HiveField(22)
  final String? bankName;

  @HiveField(23)
  final String? ifscCode;

  @HiveField(24)
  final String? panNumber;

  @HiveField(25)
  final String? aadharNumber;

  Employee({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.branch,
    required this.role,
    required this.registeredDevices,
    this.profileImageUrl,
    required this.createdAt,
    this.isActive = true,
    this.employeeCode,
    this.basicSalary,
    this.department,
    this.designation,
    this.joiningDate,
    this.permissions,
    this.address,
    this.emergencyContact,
    this.bloodGroup,
    this.dateOfBirth,
    this.gender,
    this.bankAccountNumber,
    this.bankName,
    this.ifscCode,
    this.panNumber,
    this.aadharNumber,
  });

  factory Employee.fromJson(Map<String, dynamic> json) {
    return Employee(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      branch: json['branch'] as String? ?? '',
      role: json['role'] as String? ?? 'employee',
      registeredDevices: (json['registeredDevices'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toList() ?? [],
      profileImageUrl: json['profileImageUrl'] as String?,
      createdAt: json['createdAt'] != null 
          ? DateTime.parse(json['createdAt'].toString())
          : DateTime.now(),
      isActive: json['isActive'] as bool? ?? true,
      employeeCode: json['employeeCode'] as String?,
      basicSalary: (json['basicSalary'] as num?)?.toDouble(),
      department: json['department'] as String?,
      designation: json['designation'] as String?,
      joiningDate: json['joiningDate'] != null
          ? DateTime.parse(json['joiningDate'].toString())
          : null,
      permissions: (json['permissions'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toList(),
      address: json['address'] as String?,
      emergencyContact: json['emergencyContact'] as String?,
      bloodGroup: json['bloodGroup'] as String?,
      dateOfBirth: json['dateOfBirth'] != null
          ? DateTime.parse(json['dateOfBirth'].toString())
          : null,
      gender: json['gender'] as String?,
      bankAccountNumber: json['bankAccountNumber'] as String?,
      bankName: json['bankName'] as String?,
      ifscCode: json['ifscCode'] as String?,
      panNumber: json['panNumber'] as String?,
      aadharNumber: json['aadharNumber'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'branch': branch,
      'role': role,
      'registeredDevices': registeredDevices,
      'profileImageUrl': profileImageUrl,
      'createdAt': createdAt.toIso8601String(),
      'isActive': isActive,
      'employeeCode': employeeCode,
      'basicSalary': basicSalary,
      'department': department,
      'designation': designation,
      'joiningDate': joiningDate?.toIso8601String(),
      'permissions': permissions,
      'address': address,
      'emergencyContact': emergencyContact,
      'bloodGroup': bloodGroup,
      'dateOfBirth': dateOfBirth?.toIso8601String(),
      'gender': gender,
      'bankAccountNumber': bankAccountNumber,
      'bankName': bankName,
      'ifscCode': ifscCode,
      'panNumber': panNumber,
      'aadharNumber': aadharNumber,
    };
  }

  Employee copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? branch,
    String? role,
    List<String>? registeredDevices,
    String? profileImageUrl,
    DateTime? createdAt,
    bool? isActive,
    String? employeeCode,
    double? basicSalary,
    String? department,
    String? designation,
    DateTime? joiningDate,
    List<String>? permissions,
    String? address,
    String? emergencyContact,
    String? bloodGroup,
    DateTime? dateOfBirth,
    String? gender,
    String? bankAccountNumber,
    String? bankName,
    String? ifscCode,
    String? panNumber,
    String? aadharNumber,
  }) {
    return Employee(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      branch: branch ?? this.branch,
      role: role ?? this.role,
      registeredDevices: registeredDevices ?? this.registeredDevices,
      profileImageUrl: profileImageUrl ?? this.profileImageUrl,
      createdAt: createdAt ?? this.createdAt,
      isActive: isActive ?? this.isActive,
      employeeCode: employeeCode ?? this.employeeCode,
      basicSalary: basicSalary ?? this.basicSalary,
      department: department ?? this.department,
      designation: designation ?? this.designation,
      joiningDate: joiningDate ?? this.joiningDate,
      permissions: permissions ?? this.permissions,
      address: address ?? this.address,
      emergencyContact: emergencyContact ?? this.emergencyContact,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      gender: gender ?? this.gender,
      bankAccountNumber: bankAccountNumber ?? this.bankAccountNumber,
      bankName: bankName ?? this.bankName,
      ifscCode: ifscCode ?? this.ifscCode,
      panNumber: panNumber ?? this.panNumber,
      aadharNumber: aadharNumber ?? this.aadharNumber,
    );
  }

  bool hasPermission(String permission) {
    final perms = permissions ?? const <String>[];

    // System-level permission implies full access.
    if (perms.contains(AppPermissions.manageSystem)) return true;

    return perms.contains(permission);
  }

  /// "Admin" here means system-level privileges, not a role name.
  bool get isAdmin => hasPermission(AppPermissions.manageSystem);

  bool get canViewSalary =>
      isAdmin ||
      hasPermission(AppPermissions.viewSalary) ||
      hasPermission(AppPermissions.viewOthersSalary) ||
      hasPermission(AppPermissions.manageSalary);

  bool get canManageMaterials =>
      isAdmin ||
      hasPermission(AppPermissions.manageMaterials) ||
      hasPermission(AppPermissions.addMaterials) ||
      hasPermission(AppPermissions.removeMaterials);

  bool get canRemoveMaterials =>
      isAdmin || hasPermission(AppPermissions.removeMaterials);

  bool get canAddAttendance =>
      isAdmin ||
      hasPermission(AppPermissions.editAttendance) ||
      hasPermission(AppPermissions.markOthersAttendance);

  bool get canManageEmployees =>
      isAdmin ||
      hasPermission(AppPermissions.addEmployees) ||
      hasPermission(AppPermissions.editEmployees) ||
      hasPermission(AppPermissions.removeEmployees);

  bool get canEditCredentials =>
      isAdmin || hasPermission(AppPermissions.editEmployees);
  
  String get initials {
    final parts = name.split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  String get displayId => employeeCode ?? id.substring(0, 8).toUpperCase();
  
  int? get age {
    if (dateOfBirth == null) return null;
    final now = DateTime.now();
    int age = now.year - dateOfBirth!.year;
    if (now.month < dateOfBirth!.month || 
        (now.month == dateOfBirth!.month && now.day < dateOfBirth!.day)) {
      age--;
    }
    return age;
  }
}
