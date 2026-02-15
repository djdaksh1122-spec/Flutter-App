import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/attendance.dart';
import '../../models/role.dart';
import '../../services/auth_service.dart';
import '../../utils/constants.dart';
import '../../utils/file_exporter/file_exporter.dart';
import '../auth/login_screen.dart';
import 'employee_management_screen.dart';
import 'salary_management_screen.dart';
import 'material_management_screen.dart';
import 'role_management_screen.dart';
import 'add_attendance_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminTab {
  final String title;
  final NavigationDestination destination;
  final Widget screen;

  _AdminTab({
    required this.title,
    required this.destination,
    required this.screen,
  });
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedIndex = 0;
  String _selectedFilter = 'today';
  String _selectedBranch = 'All';
  List<String> _branches = ['All'];

  @override
  void initState() {
    super.initState();
    _loadBranches();
  }

  Future<void> _loadBranches() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('employees')
          .get();
      final branches = snapshot.docs
          .map((doc) => doc.data()['branch'] as String?)
          .where((b) => b != null && b.isNotEmpty)
          .cast<String>()
          .toSet()
          .toList();
      setState(() => _branches = ['All', ...branches]);
    } catch (e) {
      // Ignore errors
    }
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    final employee = authService.currentEmployee;

    final tabs = <_AdminTab>[];

    final canViewAttendance = authService.hasAnyPermission(const [
      AppPermissions.viewAttendance,
      AppPermissions.viewAttendanceReports,
      AppPermissions.editAttendance,
    ]);
    final canViewEmployees =
        authService.hasPermission(AppPermissions.viewEmployees) ||
        authService.canManageEmployees;
    final canViewSalary = authService.canViewSalary ||
        authService.hasAnyPermission(const [
          AppPermissions.viewOthersSalary,
          AppPermissions.manageSalary,
        ]);
    final canViewMaterials = authService.hasAnyPermission(const [
      AppPermissions.viewMaterials,
      AppPermissions.manageMaterials,
      AppPermissions.addMaterials,
      AppPermissions.removeMaterials,
    ]);
    final canViewRoles = authService.hasAnyPermission(const [
      AppPermissions.viewRoles,
      AppPermissions.manageRoles,
      AppPermissions.manageSystem,
    ]);

    if (canViewAttendance) {
      tabs.add(
        _AdminTab(
          title: 'Attendance',
          destination: const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(
              Icons.dashboard,
              color: AppConstants.primaryColor,
            ),
            label: 'Attendance',
          ),
          screen: _buildAttendanceTab(employee),
        ),
      );
    }

    if (canViewEmployees) {
      tabs.add(
        _AdminTab(
          title: 'Employees',
          destination: const NavigationDestination(
            icon: Icon(Icons.people_outlined),
            selectedIcon: Icon(Icons.people, color: AppConstants.primaryColor),
            label: 'Employees',
          ),
          screen: const EmployeeManagementScreen(),
        ),
      );
    }

    if (canViewSalary) {
      tabs.add(
        _AdminTab(
          title: 'Salary',
          destination: const NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(
              Icons.account_balance_wallet,
              color: AppConstants.primaryColor,
            ),
            label: 'Salary',
          ),
          screen: const SalaryManagementScreen(),
        ),
      );
    }

    if (canViewMaterials) {
      tabs.add(
        _AdminTab(
          title: 'Materials',
          destination: const NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(
              Icons.inventory_2,
              color: AppConstants.primaryColor,
            ),
            label: 'Materials',
          ),
          screen: const MaterialManagementScreen(),
        ),
      );
    }

    if (canViewRoles) {
      tabs.add(
        _AdminTab(
          title: 'Roles',
          destination: const NavigationDestination(
            icon: Icon(Icons.security_outlined),
            selectedIcon: Icon(
              Icons.security,
              color: AppConstants.primaryColor,
            ),
            label: 'Roles',
          ),
          screen: const RoleManagementScreen(),
        ),
      );
    }

    // Safety fallback: if user somehow reached AdminDashboard without any tabs, send to login.
    if (tabs.isEmpty) {
      return const Scaffold(
        body: Center(child: Text('No admin permissions assigned')),
      );
    }

    final selectedIndex =
        _selectedIndex >= 0 && _selectedIndex < tabs.length ? _selectedIndex : 0;
    if (selectedIndex != _selectedIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _selectedIndex = selectedIndex);
      });
    }

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: AppBar(
        title: Text(tabs[selectedIndex].title),
        backgroundColor: AppConstants.primaryColor,
        foregroundColor: Colors.white,
        actions: [
          if (tabs[selectedIndex].title == 'Attendance' &&
              authService.hasPermission(AppPermissions.exportAttendance))
            IconButton(
              icon: const Icon(Icons.download),
              tooltip: 'Export attendance',
              onPressed: _showAttendanceExportDialog,
            ),
          if (tabs[selectedIndex].title == 'Attendance' &&
              authService.hasAnyPermission(const [
                AppPermissions.editAttendance,
                AppPermissions.markOthersAttendance,
              ]))
            IconButton(
              icon: const Icon(Icons.person_add),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddAttendanceScreen()),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => _showLogoutDialog(context, authService),
          ),
        ],
      ),
      body: tabs[selectedIndex].screen,
      // Material3 NavigationBar asserts when destinations < 2.
      bottomNavigationBar: tabs.length < 2
          ? null
          : NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: (index) =>
                  setState(() => _selectedIndex = index),
              backgroundColor: Colors.white,
              destinations: tabs.map((t) => t.destination).toList(),
            ),
    );
  }

  Future<void> _showAttendanceExportDialog() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime.now(),
    );

    if (selected == null || !mounted) return;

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
            Text(
              'Export Attendance (${_formatYmd(selected)})',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _selectedBranch == 'All'
                  ? 'All branches'
                  : 'Branch: $_selectedBranch',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: const Icon(
                Icons.table_chart,
                color: AppConstants.successColor,
              ),
              title: const Text('Export as CSV'),
              subtitle: const Text('Comma-separated values for Excel'),
              onTap: () {
                Navigator.pop(context);
                _exportAttendanceToCsv(selected);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.description,
                color: AppConstants.primaryColor,
              ),
              title: const Text('Export as Text'),
              subtitle: const Text('Plain text report'),
              onTap: () {
                Navigator.pop(context);
                _exportAttendanceToText(selected);
              },
            ),
            ListTile(
              leading: const Icon(Icons.code, color: AppConstants.warningColor),
              title: const Text('Export as JSON'),
              subtitle: const Text('JSON format for developers'),
              onTap: () {
                Navigator.pop(context);
                _exportAttendanceToJson(selected);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportAttendanceToCsv(DateTime day) async {
    try {
      final docs = await _getAttendanceDocsForDay(day);
      if (docs.isEmpty) {
        _showExportResult('No attendance records for ${_formatYmd(day)}');
        return;
      }

      final rows = <List<dynamic>>[
        [
          'Date',
          'Time',
          'Employee Name',
          'Employee ID',
          'Type',
          'Mode',
          'Branch',
          'Device ID',
          'Added By',
        ],
      ];

      for (final doc in docs) {
        final data = doc.data() as Map<String, dynamic>;
        final attendance = Attendance.fromJson({...data, 'id': doc.id});
        rows.add([
          attendance.formattedDate,
          attendance.formattedTime,
          attendance.employeeName,
          attendance.employeeId,
          attendance.type,
          attendance.mode,
          attendance.branch,
          attendance.deviceId ?? '',
          (data['addedByName'] ?? '').toString(),
        ]);
      }

      final csvContent = _generateCsv(rows);
      final fileName =
          'attendance_${_formatYmd(day)}_${_safeFilePart(_selectedBranch)}.csv';
      await _exportContent(csvContent, fileName, 'text/csv');
    } catch (e) {
      _showExportResult('Export failed: $e');
    }
  }

  Future<void> _exportAttendanceToText(DateTime day) async {
    try {
      final docs = await _getAttendanceDocsForDay(day);
      if (docs.isEmpty) {
        _showExportResult('No attendance records for ${_formatYmd(day)}');
        return;
      }

      final buffer = StringBuffer();
      buffer.writeln('ATTENDANCE REPORT');
      buffer.writeln('='.padRight(50, '='));
      buffer.writeln('Day: ${_formatYmd(day)}');
      buffer.writeln(
        _selectedBranch == 'All' ? 'Branch: All' : 'Branch: $_selectedBranch',
      );
      buffer.writeln('Generated: ${DateTime.now()}');
      buffer.writeln('');

      for (final doc in docs) {
        final data = doc.data() as Map<String, dynamic>;
        final attendance = Attendance.fromJson({...data, 'id': doc.id});
        buffer.writeln('-'.padRight(50, '-'));
        buffer.writeln('Employee: ${attendance.employeeName}');
        buffer.writeln('Employee ID: ${attendance.employeeId}');
        buffer.writeln('Branch: ${attendance.branch}');
        buffer.writeln('Type: ${attendance.type}');
        buffer.writeln('Mode: ${attendance.mode}');
        buffer.writeln('Time: ${attendance.formattedTime}');
        final addedBy = (data['addedByName'] ?? '').toString().trim();
        if (addedBy.isNotEmpty) {
          buffer.writeln('Added By: $addedBy');
        }
      }

      buffer.writeln('='.padRight(50, '='));
      buffer.writeln('TOTAL RECORDS: ${docs.length}');

      final fileName =
          'attendance_${_formatYmd(day)}_${_safeFilePart(_selectedBranch)}.txt';
      await _exportContent(buffer.toString(), fileName, 'text/plain');
    } catch (e) {
      _showExportResult('Export failed: $e');
    }
  }

  Future<void> _exportAttendanceToJson(DateTime day) async {
    try {
      final docs = await _getAttendanceDocsForDay(day);
      if (docs.isEmpty) {
        _showExportResult('No attendance records for ${_formatYmd(day)}');
        return;
      }

      final data = <String, dynamic>{
        'report_date': DateTime.now().toIso8601String(),
        'day': _formatYmd(day),
        'branch': _selectedBranch,
        'total_records': docs.length,
        'attendance': docs.map((doc) {
          final map = (doc.data() as Map<String, dynamic>);
          return {...map, 'id': doc.id};
        }).toList(),
      };

      final jsonContent = const JsonEncoder.withIndent('  ').convert(data);
      final fileName =
          'attendance_${_formatYmd(day)}_${_safeFilePart(_selectedBranch)}.json';
      await _exportContent(jsonContent, fileName, 'application/json');
    } catch (e) {
      _showExportResult('Export failed: $e');
    }
  }

  Future<void> _exportContent(
    String content,
    String fileName,
    String mimeType,
  ) async {
    final output = await exportContentToFile(
      content: content,
      fileName: fileName,
      mimeType: mimeType,
    );

    if (!mounted) return;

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
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<List<QueryDocumentSnapshot>> _getAttendanceDocsForDay(
    DateTime day,
  ) async {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));

    final snapshot = await FirebaseFirestore.instance
        .collection('attendance')
        .where('timestamp', isGreaterThanOrEqualTo: start.toIso8601String())
        .where('timestamp', isLessThan: end.toIso8601String())
        .orderBy('timestamp')
        .get();

    final docs = snapshot.docs;
    if (_selectedBranch == 'All') return docs;

    // Filter in-memory to avoid requiring a composite Firestore index.
    return docs.where((doc) {
      final data = doc.data() as Map<String, dynamic>;
      return (data['branch'] ?? '').toString() == _selectedBranch;
    }).toList();
  }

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

  String _formatYmd(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _safeFilePart(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return 'all';
    return trimmed
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '')
        .toLowerCase();
  }

  Widget _buildAttendanceTab(employee) {
    return Column(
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
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        employee?.initials ?? 'A',
                        style: const TextStyle(
                          color: AppConstants.primaryColor,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome, ${employee?.name ?? 'Admin'}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Admin Panel',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.8),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _StatsRow(),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: _FilterDropdown(
                  value: _selectedFilter,
                  items: const ['today', 'week', 'month'],
                  onChanged: (v) => setState(() => _selectedFilter = v!),
                  label: 'Period',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _FilterDropdown(
                  value: _selectedBranch,
                  items: _branches,
                  onChanged: (v) => setState(() => _selectedBranch = v!),
                  label: 'Branch',
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _AttendanceList(
            filter: _selectedFilter,
            branch: _selectedBranch,
          ),
        ),
      ],
    );
  }

  void _showLogoutDialog(BuildContext context, AuthService authService) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await authService.logout();
              if (context.mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.errorColor,
              foregroundColor: Colors.white,
            ),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('attendance')
          .orderBy('timestamp', descending: true)
          .limit(500)
          .snapshots(),
      builder: (context, snapshot) {
        int totalToday = 0, onlineCount = 0, offlineCount = 0, adminCount = 0;
        if (snapshot.hasData) {
          final now = DateTime.now();
          final todayStart = DateTime(now.year, now.month, now.day);
          for (final doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            final timestamp = DateTime.tryParse(data['timestamp'] ?? '');
            if (timestamp != null && timestamp.isAfter(todayStart)) {
              totalToday++;
              switch (data['mode']) {
                case 'online':
                  onlineCount++;
                  break;
                case 'offline':
                  offlineCount++;
                  break;
                case 'admin_entry':
                  adminCount++;
                  break;
              }
            }
          }
        }
        return Row(
          children: [
            _StatCard(
              icon: Icons.people,
              label: 'Total',
              value: '$totalToday',
              color: Colors.white,
            ),
            _StatCard(
              icon: Icons.wifi,
              label: 'Online',
              value: '$onlineCount',
              color: AppConstants.successColor,
            ),
            _StatCard(
              icon: Icons.wifi_off,
              label: 'Offline',
              value: '$offlineCount',
              color: AppConstants.offlineColor,
            ),
            _StatCard(
              icon: Icons.admin_panel_settings,
              label: 'Admin',
              value: '$adminCount',
              color: AppConstants.warningColor,
            ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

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
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withOpacity(0.8),
                fontSize: 11,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterDropdown extends StatelessWidget {
  final String value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  final String label;
  const _FilterDropdown({
    required this.value,
    required this.items,
    required this.onChanged,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10),
        ],
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          items: items
              .map(
                (item) => DropdownMenuItem(
                  value: item,
                  child: Text(
                    item == 'today'
                        ? 'Today'
                        : item == 'week'
                        ? 'This Week'
                        : item == 'month'
                        ? 'This Month'
                        : item,
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _AttendanceList extends StatelessWidget {
  final String filter;
  final String branch;
  const _AttendanceList({required this.filter, required this.branch});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('attendance')
          .orderBy('timestamp', descending: true)
          .limit(200)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error, size: 64, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                const Text('Error loading data'),
              ],
            ),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        final now = DateTime.now();
        DateTime startDate;
        switch (filter) {
          case 'week':
            startDate = now.subtract(Duration(days: now.weekday - 1));
            break;
          case 'month':
            startDate = DateTime(now.year, now.month, 1);
            break;
          default:
            startDate = DateTime(now.year, now.month, now.day);
        }

        final filteredDocs = docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final timestamp = DateTime.tryParse(data['timestamp'] ?? '');
          if (timestamp == null || timestamp.isBefore(startDate)) return false;
          if (branch != 'All' && data['branch'] != branch) return false;
          return true;
        }).toList();

        if (filteredDocs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inbox, size: 64, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                const Text('No attendance records found'),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: filteredDocs.length,
          itemBuilder: (context, index) {
            final doc = filteredDocs[index];
            final data = doc.data() as Map<String, dynamic>;
            final attendance = Attendance.fromJson({...data, 'id': doc.id});
            return _AdminAttendanceCard(
              attendance: attendance,
              addedBy: data['addedByName'] as String?,
            );
          },
        );
      },
    );
  }
}

class _AdminAttendanceCard extends StatelessWidget {
  final Attendance attendance;
  final String? addedBy;
  const _AdminAttendanceCard({required this.attendance, this.addedBy});

  @override
  Widget build(BuildContext context) {
    Color modeColor;
    IconData modeIcon;
    String modeText = attendance.mode;

    switch (attendance.mode) {
      case 'online':
        modeColor = AppConstants.successColor;
        modeIcon = Icons.wifi;
        break;
      case 'offline':
        modeColor = AppConstants.offlineColor;
        modeIcon = Icons.wifi_off;
        break;
      case 'sms':
        modeColor = AppConstants.smsColor;
        modeIcon = Icons.sms;
        break;
      case 'admin_entry':
        modeColor = AppConstants.warningColor;
        modeIcon = Icons.admin_panel_settings;
        modeText = 'ADMIN';
        break;
      default:
        modeColor = Colors.grey;
        modeIcon = Icons.circle;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: attendance.isCheckIn
                  ? AppConstants.successColor.withOpacity(0.1)
                  : AppConstants.errorColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              attendance.isCheckIn ? Icons.login : Icons.logout,
              color: attendance.isCheckIn
                  ? AppConstants.successColor
                  : AppConstants.errorColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  attendance.employeeName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: AppConstants.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.access_time,
                      size: 14,
                      color: AppConstants.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${attendance.formattedDate} • ${attendance.formattedTime}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppConstants.textSecondary,
                      ),
                    ),
                  ],
                ),
                if (addedBy != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.person,
                        size: 14,
                        color: AppConstants.warningColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Added by: $addedBy',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppConstants.warningColor,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: modeColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(modeIcon, size: 14, color: modeColor),
                    const SizedBox(width: 4),
                    Text(
                      modeText.toUpperCase(),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: modeColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                attendance.isCheckIn ? 'IN' : 'OUT',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: attendance.isCheckIn
                      ? AppConstants.successColor
                      : AppConstants.errorColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
