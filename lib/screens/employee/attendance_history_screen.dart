import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/attendance.dart';
import '../../services/auth_service.dart';
import '../../services/attendance_service.dart';
import '../../utils/constants.dart';

class AttendanceHistoryScreen extends StatelessWidget {
  const AttendanceHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    final attendanceService = Provider.of<AttendanceService>(context);
    final employee = authService.currentEmployee;

    if (employee == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return FutureBuilder<List<Attendance>>(
      future: attendanceService.getEmployeeHistory(employee.id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Failed to load attendance history',
              style: TextStyle(color: AppConstants.textSecondary),
            ),
          );
        }

        final history = snapshot.data ?? <Attendance>[];

        if (history.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.history, size: 80, color: Colors.grey.shade300),
                const SizedBox(height: 16),
                Text(
                  'No attendance records yet',
                  style: TextStyle(
                    fontSize: 18,
                    color: AppConstants.textSecondary,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: history.length,
          itemBuilder: (context, index) {
            final attendance = history[index];
            Color modeColor;
            IconData modeIcon;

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
                          attendance.isCheckIn ? 'Check In' : 'Check Out',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${attendance.formattedDate} • ${attendance.formattedTime}',
                          style: TextStyle(
                            color: AppConstants.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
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
                          attendance.mode.toUpperCase(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: modeColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
