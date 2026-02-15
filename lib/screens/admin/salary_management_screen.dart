import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:convert';
import '../../models/salary.dart';
import '../../models/employee.dart';
import '../../services/salary_service.dart';
import '../../utils/constants.dart';
import '../../utils/file_exporter/file_exporter.dart';

class SalaryManagementScreen extends StatefulWidget {
  const SalaryManagementScreen({super.key});

  @override
  State<SalaryManagementScreen> createState() => _SalaryManagementScreenState();
}

class _SalaryManagementScreenState extends State<SalaryManagementScreen> {
  List<Salary> _salaries = [];
  bool _isLoading = true;
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    _loadSalaries();
  }

  Future<void> _loadSalaries() async {
    setState(() => _isLoading = true);
    final salaryService = Provider.of<SalaryService>(context, listen: false);
    final salaries = await salaryService.getSalariesForMonth(_selectedMonth, _selectedYear);
    setState(() {
      _salaries = salaries;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: AppConstants.primaryColor,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _selectedMonth,
                            dropdownColor: AppConstants.primaryColor,
                            iconEnabledColor: Colors.white,
                            items: List.generate(12, (i) => DropdownMenuItem(
                              value: i + 1,
                              child: Text(
                                ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][i],
                                style: const TextStyle(color: Colors.white),
                              ),
                            )),
                            onChanged: (v) {
                              setState(() => _selectedMonth = v!);
                              _loadSalaries();
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _selectedYear,
                            dropdownColor: AppConstants.primaryColor,
                            iconEnabledColor: Colors.white,
                            items: List.generate(5, (i) => DropdownMenuItem(
                              value: DateTime.now().year - 2 + i,
                              child: Text(
                                '${DateTime.now().year - 2 + i}',
                                style: const TextStyle(color: Colors.white),
                              ),
                            )),
                            onChanged: (v) {
                              setState(() => _selectedYear = v!);
                              _loadSalaries();
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _SalarySummary(salaries: _salaries),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _generateSalaries,
                    icon: const Icon(Icons.auto_awesome),
                    label: const Text('Generate All'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConstants.successColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _salaries.isEmpty ? null : _showExportDialog,
                    icon: const Icon(Icons.download),
                    label: const Text('Export'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConstants.primaryColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _salaries.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.account_balance_wallet_outlined, size: 64, color: Colors.grey.shade300),
                            const SizedBox(height: 16),
                            const Text('No salary records found'),
                            const SizedBox(height: 8),
                            const Text('Tap "Generate All" to create salaries', style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadSalaries,
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _salaries.length,
                          itemBuilder: (context, index) => _SalaryCard(
                            salary: _salaries[index],
                            onUpdate: _loadSalaries,
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Future<void> _generateSalaries() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Generate Salaries'),
        content: Text('Generate salaries for all employees for ${['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][_selectedMonth - 1]} $_selectedYear?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Generate')),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isLoading = true);

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('employees')
          .where('isActive', isEqualTo: true)
          .get();

      final salaryService = Provider.of<SalaryService>(context, listen: false);

      for (final doc in snapshot.docs) {
        final data = doc.data();
        data['id'] = doc.id;
        final employee = Employee.fromJson(data);
        
        await salaryService.generateSalary(
          employeeId: employee.id,
          employeeName: employee.name,
          month: _selectedMonth,
          year: _selectedYear,
          basicSalary: employee.basicSalary ?? 30000,
        );
      }

      await _loadSalaries();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Salaries generated!'), backgroundColor: AppConstants.successColor),
        );
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppConstants.errorColor),
        );
      }
    }
  }

  void _showExportDialog() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Export Salary Report', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            ListTile(
              leading: const Icon(Icons.table_chart, color: AppConstants.successColor),
              title: const Text('Export as CSV'),
              subtitle: const Text('Comma-separated values for Excel'),
              onTap: () {
                Navigator.pop(context);
                _exportToCSV();
              },
            ),
            ListTile(
              leading: const Icon(Icons.description, color: AppConstants.primaryColor),
              title: const Text('Export as Text'),
              subtitle: const Text('Plain text report'),
              onTap: () {
                Navigator.pop(context);
                _exportToText();
              },
            ),
            ListTile(
              leading: const Icon(Icons.code, color: AppConstants.warningColor),
              title: const Text('Export as JSON'),
              subtitle: const Text('JSON format for developers'),
              onTap: () {
                Navigator.pop(context);
                _exportToJSON();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportToCSV() async {
    try {
      final List<List<dynamic>> rows = [
        [
          'Employee Name',
          'Employee ID',
          'Basic Salary',
          'Present Days',
          'Absent Days',
          'Late Days',
          'Deductions',
          'Bonus',
          'Net Salary',
          'Status',
        ],
      ];

      for (final salary in _salaries) {
        rows.add([
          salary.employeeName,
          salary.employeeId,
          salary.basicSalary,
          salary.presentDays,
          salary.absentDays,
          salary.lateDays,
          salary.deductions,
          salary.bonus,
          salary.netSalary,
          salary.status,
        ]);
      }

      final csvContent = _generateCsv(rows);
      final fileName = 'salary_report_${_selectedMonth}_$_selectedYear.csv';

      await _exportContent(csvContent, fileName, 'text/csv');
    } catch (e) {
      _showExportResult('Export failed: $e');
    }
  }

  /// Simple CSV generator that works across all platforms without extra APIs.
  String _generateCsv(List<List<dynamic>> rows) {
    final buffer = StringBuffer();
    for (final row in rows) {
      buffer.writeln(row.map(_escapeCsvValue).join(','));
    }
    return buffer.toString();
  }

  String _escapeCsvValue(dynamic value) {
    final str = value?.toString() ?? '';
    if (str.contains('"') || str.contains(',') || str.contains('\n')) {
      final escaped = str.replaceAll('"', '""');
      return '"$escaped"';
    }
    return str;
  }

  Future<void> _exportToText() async {
    try {
      final buffer = StringBuffer();
      buffer.writeln('SALARY REPORT');
      buffer.writeln('='.padRight(50, '='));
      buffer.writeln('Period: ${['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][_selectedMonth - 1]} $_selectedYear');
      buffer.writeln('Generated: ${DateTime.now()}');
      buffer.writeln('');

      double totalNet = 0;
      for (final salary in _salaries) {
        buffer.writeln('-'.padRight(50, '-'));
        buffer.writeln('Employee: ${salary.employeeName}');
        buffer.writeln('ID: ${salary.employeeId}');
        buffer.writeln('Basic Salary: \$${salary.basicSalary.toStringAsFixed(2)}');
        buffer.writeln('Present/Absent/Late: ${salary.presentDays}/${salary.absentDays}/${salary.lateDays}');
        buffer.writeln('Deductions: \$${salary.deductions.toStringAsFixed(2)}');
        buffer.writeln('Bonus: \$${salary.bonus.toStringAsFixed(2)}');
        buffer.writeln('Net Salary: \$${salary.netSalary.toStringAsFixed(2)}');
        buffer.writeln('Status: ${salary.status.toUpperCase()}');
        totalNet += salary.netSalary;
      }

      buffer.writeln('='.padRight(50, '='));
      buffer.writeln('TOTAL PAYABLE: \$${totalNet.toStringAsFixed(2)}');
      buffer.writeln('TOTAL EMPLOYEES: ${_salaries.length}');

      final fileName = 'salary_report_${_selectedMonth}_$_selectedYear.txt';

      await _exportContent(buffer.toString(), fileName, 'text/plain');
    } catch (e) {
      _showExportResult('Export failed: $e');
    }
  }

  Future<void> _exportToJSON() async {
    try {
      final data = {
        'report_date': DateTime.now().toIso8601String(),
        'period': '$_selectedMonth/$_selectedYear',
        'total_employees': _salaries.length,
        'total_payable': _salaries.fold<double>(0, (total, s) => total + s.netSalary),
        'salaries': _salaries.map((s) => s.toJson()).toList(),
      };

      final json = const JsonEncoder.withIndent('  ').convert(data);
      final fileName = 'salary_report_${_selectedMonth}_$_selectedYear.json';

      await _exportContent(json, fileName, 'application/json');
    } catch (e) {
      _showExportResult('Export failed: $e');
    }
  }

  Future<void> _exportContent(String content, String fileName, String mimeType) async {
    final output = await exportContentToFile(
      content: content,
      fileName: fileName,
      mimeType: mimeType,
    );

    if (output == null) {
      _showExportResult('Export failed for $fileName');
      return;
    }

    if (output == fileName) {
      _showExportResult('File downloaded: $fileName');
      return;
    }

    _showExportResult('File saved: $output');
  }

  void _showExportResult(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}

class _SalarySummary extends StatelessWidget {
  final List<Salary> salaries;

  const _SalarySummary({required this.salaries});

  @override
  Widget build(BuildContext context) {
    final totalPayable = salaries.fold<double>(0, (total, s) => total + s.netSalary);
    final approved = salaries.where((s) => s.status == 'approved').length;
    final paid = salaries.where((s) => s.status == 'paid').length;

    return Row(
      children: [
        _SummaryItem(label: 'Total', value: '\$${(totalPayable / 1000).toStringAsFixed(1)}K', icon: Icons.account_balance_wallet),
        _SummaryItem(label: 'Count', value: '${salaries.length}', icon: Icons.people),
        _SummaryItem(label: 'Approved', value: '$approved', icon: Icons.check_circle),
        _SummaryItem(label: 'Paid', value: '$paid', icon: Icons.payments),
      ],
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _SummaryItem({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.15),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withOpacity(0.8),
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SalaryCard extends StatelessWidget {
  final Salary salary;
  final VoidCallback onUpdate;

  const _SalaryCard({required this.salary, required this.onUpdate});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppConstants.primaryLight,
                  child: Text(
                    salary.employeeName.isNotEmpty ? salary.employeeName[0].toUpperCase() : '?',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(salary.employeeName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      Text(salary.employeeId.length > 8 ? salary.employeeId.substring(0, 8).toUpperCase() : salary.employeeId.toUpperCase(), style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                    ],
                  ),
                ),
                _StatusBadge(status: salary.status),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _InfoColumn('Basic', '\$${salary.basicSalary.toStringAsFixed(0)}'),
                _InfoColumn('Present', '${salary.presentDays}d'),
                _InfoColumn('Deduct', '-\$${salary.deductions.toStringAsFixed(0)}'),
                _InfoColumn('Net', '\$${salary.netSalary.toStringAsFixed(0)}', highlight: true),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (salary.status == 'draft')
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _approveSalary(context),
                      child: const Text('Approve'),
                    ),
                  ),
                if (salary.status == 'approved') ...[
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _markAsPaid(context),
                      style: ElevatedButton.styleFrom(backgroundColor: AppConstants.successColor),
                      child: const Text('Mark Paid', style: TextStyle(color: Colors.white)),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _approveSalary(BuildContext context) async {
    final salaryService = Provider.of<SalaryService>(context, listen: false);
    await salaryService.approveSalary(salary.id, 'admin');
    onUpdate();
  }

  Future<void> _markAsPaid(BuildContext context) async {
    final salaryService = Provider.of<SalaryService>(context, listen: false);
    await salaryService.markAsPaid(salary.id);
    onUpdate();
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    Color color;
    switch (status) {
      case 'approved':
        color = AppConstants.primaryColor;
        break;
      case 'paid':
        color = AppConstants.successColor;
        break;
      default:
        color = AppConstants.warningColor;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status.toUpperCase(),
        style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _InfoColumn extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _InfoColumn(this.label, this.value, {this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: highlight ? 18 : 14,
            color: highlight ? AppConstants.successColor : null,
          ),
        ),
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      ],
    );
  }
}
