import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/attendance.dart';
import '../../services/auth_service.dart';
import '../../utils/constants.dart';
import '../auth/login_screen.dart';
import 'employee_management_screen.dart';
import 'salary_management_screen.dart';
import 'material_management_screen.dart';
import 'add_attendance_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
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
      final snapshot = await FirebaseFirestore.instance.collection('employees').get();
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

    final screens = [
      _buildAttendanceTab(employee),
      const EmployeeManagementScreen(),
      const SalaryManagementScreen(),
      const MaterialManagementScreen(),
    ];

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: AppBar(
        title: Text(['Attendance', 'Employees', 'Salary', 'Materials'][_selectedIndex]),
        backgroundColor: AppConstants.primaryColor,
        foregroundColor: Colors.white,
        actions: [
          if (_selectedIndex == 0)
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
      body: screens[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) => setState(() => _selectedIndex = index),
        backgroundColor: Colors.white,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard, color: AppConstants.primaryColor),
            label: 'Attendance',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outlined),
            selectedIcon: Icon(Icons.people, color: AppConstants.primaryColor),
            label: 'Employees',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet, color: AppConstants.primaryColor),
            label: 'Salary',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2, color: AppConstants.primaryColor),
            label: 'Materials',
          ),
        ],
      ),
    );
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
                          color: Colors.white.withValues(alpha: 0.8),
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
          child: _AttendanceList(filter: _selectedFilter, branch: _selectedBranch),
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
            _StatCard(icon: Icons.people, label: 'Total', value: '$totalToday', color: Colors.white),
            _StatCard(icon: Icons.wifi, label: 'Online', value: '$onlineCount', color: AppConstants.successColor),
            _StatCard(icon: Icons.wifi_off, label: 'Offline', value: '$offlineCount', color: AppConstants.offlineColor),
            _StatCard(icon: Icons.admin_panel_settings, label: 'Admin', value: '$adminCount', color: AppConstants.warningColor),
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
  const _StatCard({required this.icon, required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
            ),
            Text(
              label,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11),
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
  const _FilterDropdown({required this.value, required this.items, required this.onChanged, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10)],
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          items: items.map((item) => DropdownMenuItem(
            value: item,
            child: Text(
              item == 'today' ? 'Today' : item == 'week' ? 'This Week' : item == 'month' ? 'This Month' : item,
              style: const TextStyle(fontSize: 14),
            ),
          )).toList(),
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
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 2))],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: attendance.isCheckIn
                  ? AppConstants.successColor.withValues(alpha: 0.1)
                  : AppConstants.errorColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              attendance.isCheckIn ? Icons.login : Icons.logout,
              color: attendance.isCheckIn ? AppConstants.successColor : AppConstants.errorColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  attendance.employeeName,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppConstants.textPrimary),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.access_time, size: 14, color: AppConstants.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      '${attendance.formattedDate} • ${attendance.formattedTime}',
                      style: const TextStyle(fontSize: 12, color: AppConstants.textSecondary),
                    ),
                  ],
                ),
                if (addedBy != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.person, size: 14, color: AppConstants.warningColor),
                      const SizedBox(width: 4),
                      Text(
                        'Added by: $addedBy',
                        style: const TextStyle(fontSize: 11, color: AppConstants.warningColor, fontStyle: FontStyle.italic),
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
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: modeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(modeIcon, size: 14, color: modeColor),
                    const SizedBox(width: 4),
                    Text(
                      modeText.toUpperCase(),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: modeColor),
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
                  color: attendance.isCheckIn ? AppConstants.successColor : AppConstants.errorColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
