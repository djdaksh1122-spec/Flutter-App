import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../services/auth_service.dart';
import '../../services/attendance_service.dart';
import '../../services/connectivity_service.dart';
import '../../utils/constants.dart';

class CheckInCheckOutScreen extends StatefulWidget {
  const CheckInCheckOutScreen({super.key});

  @override
  State<CheckInCheckOutScreen> createState() => _CheckInCheckOutScreenState();
}

class _CheckInCheckOutScreenState extends State<CheckInCheckOutScreen>
    with WidgetsBindingObserver {
  bool _isLoading = false;
  String _currentStatus = 'Not Checked In';
  DateTime? _lastCheckIn;
  DateTime? _lastCheckOut;
  bool _canCheckIn = true;
  bool _canCheckOut = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadTodayAttendance();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadTodayAttendance() async {
    final authService = Provider.of<AuthService>(context, listen: false);
    final attendanceService = Provider.of<AttendanceService>(
      context,
      listen: false,
    );

    if (authService.currentEmployee == null) return;

    final todayAttendance = attendanceService.getTodayAttendance(
      authService.currentEmployee!.id,
    );

    setState(() {
      if (todayAttendance.isNotEmpty) {
        for (final attendance in todayAttendance) {
          if (attendance.type == AppConstants.checkIn) {
            _lastCheckIn = attendance.timestamp;
            _canCheckOut = true;
            _canCheckIn = false;
            _currentStatus =
                'Checked In at ${DateFormat('HH:mm').format(attendance.timestamp)}';
          } else if (attendance.type == AppConstants.checkOut) {
            _lastCheckOut = attendance.timestamp;
            _canCheckIn = false;
            _canCheckOut = false;
            _currentStatus =
                'Checked Out at ${DateFormat('HH:mm').format(attendance.timestamp)}';
          }
        }
      } else {
        _canCheckIn = true;
        _canCheckOut = false;
        _currentStatus = 'Not Checked In';
      }
    });
  }

  Future<void> _performCheckInOut(String type) async {
    setState(() => _isLoading = true);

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
      if (employee == null) throw Exception('Employee not found');

      // Mark attendance (handles online/offline automatically)
      final attendance = await attendanceService.markAttendance(
        employeeId: employee.id,
        employeeName: employee.name,
        type: type,
        branch: employee.branch,
      );

      if (attendance == null) throw Exception('Failed to mark attendance');

      // If offline/weak, show info about pending sync.
      if (!connectivityService.isOnline) {
        final isWeakConnection = connectivityService.isWeakInternet;

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Attendance saved locally',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isWeakConnection
                        ? 'Weak internet detected - saved locally and will sync automatically'
                        : 'Saved locally - will sync automatically when online',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                attendance.isSynced
                    ? '${type == AppConstants.checkIn ? 'Checked In' : 'Checked Out'} successfully'
                    : 'Saved locally. Will sync automatically when possible.',
              ),
              backgroundColor: attendance.isSynced
                  ? AppConstants.successColor
                  : AppConstants.warningColor,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }

      await _loadTodayAttendance();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppConstants.errorColor,
          ),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _manualSync() async {
    setState(() => _isLoading = true);

    try {
      final attendanceService = Provider.of<AttendanceService>(
        context,
        listen: false,
      );
      final connectivityService = Provider.of<ConnectivityService>(
        context,
        listen: false,
      );

      if (connectivityService.isOffline) {
        throw Exception('No internet connection');
      }

      final before = attendanceService.pendingSyncCount;
      final success = await attendanceService.syncPendingAttendance();
      final after = attendanceService.pendingSyncCount;
      final synced = (before - after).clamp(0, before).toInt();
      final message = success
          ? 'Synced $synced record${synced == 1 ? '' : 's'}'
          : 'Synced $synced of $before. Some failed';

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              message,
            ),
            backgroundColor: success
                ? AppConstants.successColor
                : AppConstants.warningColor,
          ),
        );
      }

      // Refresh the display
      await _loadTodayAttendance();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sync failed: $e'),
            backgroundColor: AppConstants.errorColor,
          ),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final connectivityService = Provider.of<ConnectivityService>(context);
    final attendanceService = Provider.of<AttendanceService>(context);
    final authService = Provider.of<AuthService>(context);
    final employee = authService.currentEmployee;
    final employeePendingCount = employee == null
        ? 0
        : attendanceService.getEmployeePendingCount(employee.id);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Check-in/Check-out'),
        backgroundColor: AppConstants.primaryColor,
        foregroundColor: Colors.white,
        actions: [
          // Manual sync button when not online or pending records
          if (connectivityService.status != ConnectionStatus.online ||
              attendanceService.pendingSyncCount > 0)
            Tooltip(
              message:
                  'Manual sync (${attendanceService.pendingSyncCount} pending)',
              child: IconButton(
                icon: const Icon(Icons.cloud_upload),
                onPressed: _isLoading ? null : _manualSync,
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Connection Status
            if (connectivityService.status != ConnectionStatus.online)
              Card(
                color: connectivityService.isWeakInternet
                    ? AppConstants.smsColor.withOpacity(0.12)
                    : Colors.orange.shade100,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(
                        connectivityService.isWeakInternet
                            ? Icons.network_check
                            : Icons.wifi_off,
                        color: connectivityService.isWeakInternet
                            ? AppConstants.smsColor
                            : Colors.orange.shade700,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              connectivityService.isWeakInternet
                                  ? 'Weak Internet Connection'
                                  : 'No Internet Connection',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              connectivityService.isWeakInternet
                                  ? 'Attendance is saved locally and will sync when possible'
                                  : 'Attendance is saved locally and will sync when online',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            if (connectivityService.status != ConnectionStatus.online)
              const SizedBox(height: 16),

            // Employee Info
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: AppConstants.primaryColor,
                      child: Text(
                        employee?.initials ?? '?',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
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
                            employee?.designation ?? 'Employee',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            employee?.branch ?? 'Main',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Current Status
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(
                      _canCheckOut
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      size: 64,
                      color: _canCheckOut
                          ? AppConstants.successColor
                          : Colors.grey.shade300,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _currentStatus,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Today, ${DateFormat('MMM d, yyyy').format(DateTime.now())}',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 32),

            // Check-in Button
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isLoading || !_canCheckIn
                    ? null
                    : () => _performCheckInOut(AppConstants.checkIn),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _canCheckIn
                      ? AppConstants.primaryColor
                      : Colors.grey.shade300,
                  disabledBackgroundColor: Colors.grey.shade300,
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.login),
                          SizedBox(width: 12),
                          Text(
                            'Check In',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 12),

            // Check-out Button
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isLoading || !_canCheckOut
                    ? null
                    : () => _performCheckInOut(AppConstants.checkOut),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _canCheckOut
                      ? Colors.orange
                      : Colors.grey.shade300,
                  disabledBackgroundColor: Colors.grey.shade300,
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.logout),
                          SizedBox(width: 12),
                          Text(
                            'Check Out',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 24),

            // Today's Timeline
            if (_lastCheckIn != null || _lastCheckOut != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Timeline',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_lastCheckIn != null)
                        Row(
                          children: [
                            const Icon(
                              Icons.login,
                              color: AppConstants.successColor,
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Check In'),
                                Text(
                                  DateFormat('HH:mm').format(_lastCheckIn!),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      if (_lastCheckIn != null && _lastCheckOut != null)
                        const SizedBox(height: 12),
                      if (_lastCheckOut != null)
                        Row(
                          children: [
                            const Icon(Icons.logout, color: Colors.orange),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Check Out'),
                                Text(
                                  DateFormat('HH:mm').format(_lastCheckOut!),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      if (_lastCheckIn != null && _lastCheckOut != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppConstants.primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'Duration: ${_calculateDuration()}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 24),

            // Pending Sync Status
            if (employeePendingCount > 0)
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
                              '$employeePendingCount attendance record(s) waiting to sync',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _calculateDuration() {
    if (_lastCheckIn == null || _lastCheckOut == null) return '';
    final duration = _lastCheckOut!.difference(_lastCheckIn!);
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    return '${hours}h ${minutes}m';
  }
}
