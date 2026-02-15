import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../services/attendance_service.dart';
import '../../services/connectivity_service.dart';
import '../../utils/constants.dart';
import '../auth/login_screen.dart';
import 'attendance_history_screen.dart';
import 'my_materials_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isCheckingIn = false;
  bool _isSyncing = false;
  int _selectedIndex = 0;

  Future<void> _markAttendance(String type) async {
    setState(() => _isCheckingIn = true);

    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final attendanceService = Provider.of<AttendanceService>(
        context,
        listen: false,
      );
      final connectivityService = Provider.of<ConnectivityService>(
        context,
        listen: false,
      );

      final employee = authService.currentEmployee;
      if (employee == null) {
        _showMessage('No employee data found', color: AppConstants.errorColor);
        return;
      }

      final attendance = await attendanceService.markAttendance(
        employeeId: employee.id,
        employeeName: employee.name,
        type: type,
        branch: employee.branch,
      );

      if (attendance == null) {
        _showMessage(
          attendanceService.error ?? 'Failed to record attendance',
          color: AppConstants.errorColor,
        );
        return;
      }

      if (connectivityService.isOffline) {
        _showMessage(
          'Saved locally. Will sync when internet is back.',
          color: AppConstants.warningColor,
        );
      } else if (connectivityService.isWeakInternet) {
        _showMessage(
          'Saved locally. Weak internet detected. Will sync automatically when possible.',
          color: AppConstants.warningColor,
        );
      } else {
        if (attendance.isSynced) {
          _showMessage(
            type == AppConstants.checkIn
                ? 'Check-in recorded successfully!'
                : 'Check-out recorded successfully!',
            color: AppConstants.successColor,
          );
        } else {
          _showMessage(
            'Saved locally. Will sync automatically when possible.',
            color: AppConstants.warningColor,
          );
        }
      }
    } catch (e) {
      _showMessage(
        'Failed to record attendance: $e',
        color: AppConstants.errorColor,
      );
    } finally {
      setState(() => _isCheckingIn = false);
    }
  }

  Future<void> _manualSync() async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);

    try {
      final connectivityService = Provider.of<ConnectivityService>(
        context,
        listen: false,
      );
      if (connectivityService.isOffline) {
        _showMessage('No internet connection', color: AppConstants.errorColor);
        return;
      }

      final attendanceService = Provider.of<AttendanceService>(
        context,
        listen: false,
      );
      final before = attendanceService.pendingSyncCount;
      final success = await attendanceService.syncPendingAttendance();
      final after = attendanceService.pendingSyncCount;
      final synced = (before - after).clamp(0, before).toInt();

      final message = success
          ? 'Synced $synced record${synced == 1 ? '' : 's'}'
          : 'Synced $synced of $before. Some failed';
      _showMessage(
        message,
        color: success ? AppConstants.successColor : AppConstants.warningColor,
      );
    } catch (e) {
      _showMessage('Sync failed: $e', color: AppConstants.errorColor);
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  void _showMessage(String message, {Color? color}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color ?? AppConstants.successColor,
      ),
    );
  }

  Future<void> _logout() async {
    final authService = Provider.of<AuthService>(context, listen: false);
    await authService.logout();
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    final connectivityService = Provider.of<ConnectivityService>(context);
    final attendanceService = Provider.of<AttendanceService>(context);
    final employee = authService.currentEmployee;
    final connectionStatus = connectivityService.status;

    final Color statusColor;
    final IconData statusIcon;
    switch (connectionStatus) {
      case ConnectionStatus.online:
        statusColor = AppConstants.successColor;
        statusIcon = Icons.wifi;
        break;
      case ConnectionStatus.offline:
        statusColor = AppConstants.offlineColor;
        statusIcon = Icons.wifi_off;
        break;
      case ConnectionStatus.sms:
        statusColor = AppConstants.smsColor;
        statusIcon = Icons.network_check;
        break;
    }

    final screens = [
      _buildAttendanceTab(employee, attendanceService, connectivityService),
      const AttendanceHistoryScreen(),
      const MyMaterialsScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: AppBar(
        title: Text(
          ['Attendance', 'History', 'Materials', 'Profile'][_selectedIndex],
        ),
        backgroundColor: AppConstants.primaryColor,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        actions: [
          // Connectivity indicator
          Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(statusIcon, size: 16, color: statusColor),
                const SizedBox(width: 4),
                Text(
                  connectionStatus.displayName,
                  style: TextStyle(fontSize: 12, color: statusColor),
                ),
              ],
            ),
          ),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: screens[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        backgroundColor: Colors.white,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: AppConstants.primaryColor),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history, color: AppConstants.primaryColor),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(
              Icons.inventory_2,
              color: AppConstants.primaryColor,
            ),
            label: 'Materials',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outlined),
            selectedIcon: Icon(Icons.person, color: AppConstants.primaryColor),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceTab(
    employee,
    AttendanceService attendanceService,
    ConnectivityService connectivityService,
  ) {
    final pending = attendanceService.pendingSyncCount;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Employee info card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: AppConstants.primaryLight,
                      child: Text(
                        employee?.initials ?? '?',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            employee?.name ?? 'Unknown',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            employee?.displayId ?? '',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${employee?.department ?? ''} • ${employee?.branch ?? ''}',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (pending > 0) ...[
              const SizedBox(height: 12),
              Card(
                color: Colors.blue.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(Icons.cloud_sync, color: Colors.blue.shade700),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Pending Sync',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$pending record(s) waiting to sync',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      if (!connectivityService.isOffline)
                        TextButton.icon(
                          onPressed: _isSyncing ? null : _manualSync,
                          icon: _isSyncing
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.refresh, size: 18),
                          label: const Text('Sync'),
                        ),
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 32),

            // Current time display
            Center(
              child: Column(
                children: [
                  StreamBuilder(
                    stream: Stream.periodic(const Duration(seconds: 1)),
                    builder: (context, snapshot) {
                      final now = DateTime.now();
                      return Text(
                        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}',
                        style: const TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.bold,
                          color: AppConstants.primaryColor,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _formatDate(DateTime.now()),
                    style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),

            const Spacer(),

            // Attendance buttons
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 80,
                    child: ElevatedButton.icon(
                      onPressed: _isCheckingIn
                          ? null
                          : () => _markAttendance(AppConstants.checkIn),
                      icon: const Icon(Icons.login, size: 28),
                      label: const Text(
                        'Check In',
                        style: TextStyle(fontSize: 18),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppConstants.successColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: SizedBox(
                    height: 80,
                    child: ElevatedButton.icon(
                      onPressed: _isCheckingIn
                          ? null
                          : () => _markAttendance(AppConstants.checkOut),
                      icon: const Icon(Icons.logout, size: 28),
                      label: const Text(
                        'Check Out',
                        style: TextStyle(fontSize: 18),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppConstants.errorColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Loading indicator
            if (_isCheckingIn) const Center(child: CircularProgressIndicator()),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];

    return '${days[date.weekday - 1]}, ${date.day} ${months[date.month - 1]} ${date.year}';
  }
}
