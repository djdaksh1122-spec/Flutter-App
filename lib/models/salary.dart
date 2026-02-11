class Salary {
  final String id;
  final String employeeId;
  final String employeeName;
  final int month;
  final int year;
  final int workingDays;
  final int presentDays;
  final int absentDays;
  final int lateDays;
  final double basicSalary;
  final double deductions;
  final double bonus;
  final double netSalary;
  final String status;
  final DateTime generatedAt;
  final String? approvedBy;
  final DateTime? approvedAt;

  Salary({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.month,
    required this.year,
    required this.workingDays,
    required this.presentDays,
    required this.absentDays,
    required this.lateDays,
    required this.basicSalary,
    required this.deductions,
    required this.bonus,
    required this.netSalary,
    required this.status,
    required this.generatedAt,
    this.approvedBy,
    this.approvedAt,
  });

  factory Salary.fromJson(Map<String, dynamic> json) {
    return Salary(
      id: json['id'] as String? ?? '',
      employeeId: json['employeeId'] as String? ?? '',
      employeeName: json['employeeName'] as String? ?? '',
      month: json['month'] as int? ?? 1,
      year: json['year'] as int? ?? DateTime.now().year,
      workingDays: json['workingDays'] as int? ?? 26,
      presentDays: json['presentDays'] as int? ?? 0,
      absentDays: json['absentDays'] as int? ?? 0,
      lateDays: json['lateDays'] as int? ?? 0,
      basicSalary: (json['basicSalary'] as num?)?.toDouble() ?? 0,
      deductions: (json['deductions'] as num?)?.toDouble() ?? 0,
      bonus: (json['bonus'] as num?)?.toDouble() ?? 0,
      netSalary: (json['netSalary'] as num?)?.toDouble() ?? 0,
      status: json['status'] as String? ?? 'draft',
      generatedAt: json['generatedAt'] != null
          ? DateTime.parse(json['generatedAt'].toString())
          : DateTime.now(),
      approvedBy: json['approvedBy'] as String?,
      approvedAt: json['approvedAt'] != null
          ? DateTime.parse(json['approvedAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employeeId': employeeId,
      'employeeName': employeeName,
      'month': month,
      'year': year,
      'workingDays': workingDays,
      'presentDays': presentDays,
      'absentDays': absentDays,
      'lateDays': lateDays,
      'basicSalary': basicSalary,
      'deductions': deductions,
      'bonus': bonus,
      'netSalary': netSalary,
      'status': status,
      'generatedAt': generatedAt.toIso8601String(),
      'approvedBy': approvedBy,
      'approvedAt': approvedAt?.toIso8601String(),
    };
  }

  String get monthName {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
                    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return months[month - 1];
  }

  String get periodDisplay => '$monthName $year';
}
