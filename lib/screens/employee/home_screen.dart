import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../services/attendance_service.dart';
import '../../services/connectivity_service.dart';
import '../../utils/constants.dart';
import '../auth/login_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _isCheckingIn = false;

  Future<void> _markAttendance(String type) async {
    setState(() => _isCheckingIn = true);
    
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final attendanceService = Provider.of<AttendanceService>(context, listen: false);
      final connectivityService = Provider.of<ConnectivityService>(context, listen: false);
      
      final employee = authService.currentEmployee;
      if (employee == null) {
        _showMessage('No employee data found', isError: true);
        return;
      }
      
      final mode = connectivityService.isOnline 
          ? AppConstants.modeOnline 
          : AppConstants.modeOffline;
      
      await attendanceService.markAttendance(
        employeeId: employee.id,
        employeeName: employee.name,
        type: type,
        mode: mode,
        branch: employee.branch,
      );
      
      _showMessage(
        type == AppConstants.checkIn 
            ? 'Check-in recorded successfully!' 
            : 'Check-out recorded successfully!',
      );
    } catch (e) {
      _showMessage('Failed to record attendance: $e', isError: true);
    } finally {
      setState(() => _isCheckingIn = false);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppConstants.errorColor : AppConstants.successColor,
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
    final employee = authService.currentEmployee;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Attendance Sync'),
        backgroundColor: AppConstants.primaryColor,
        foregroundColor: Colors.white,
        actions: [
          // Connectivity indicator
          Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: connectivityService.isOnline 
                  ? AppConstants.successColor.withValues(alpha: 0.2)
                  : AppConstants.offlineColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  connectivityService.isOnline ? Icons.wifi : Icons.wifi_off,
                  size: 16,
                  color: connectivityService.isOnline 
                      ? AppConstants.successColor 
                      : AppConstants.offlineColor,
                ),
                const SizedBox(width: 4),
                Text(
                  connectivityService.isOnline ? 'Online' : 'Offline',
                  style: TextStyle(
                    fontSize: 12,
                    color: connectivityService.isOnline 
                        ? AppConstants.successColor 
                        : AppConstants.offlineColor,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      body: SafeArea(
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
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey.shade600,
                      ),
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
              if (_isCheckingIn)
                const Center(
                  child: CircularProgressIndicator(),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 
                    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 
                  'Friday', 'Saturday', 'Sunday'];
    
    return '${days[date.weekday - 1]}, ${date.day} ${months[date.month - 1]} ${date.year}';
  }
}
