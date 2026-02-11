import 'package:provider/provider.dart';
import '../services/local_database_service.dart';
import '../services/connectivity_service.dart';
import '../services/device_service.dart';
import '../services/auth_service.dart';
import '../services/attendance_service.dart';
import '../services/sync_service.dart';
import '../services/salary_service.dart';
import '../services/material_service.dart';
import '../services/employee_service.dart';

class AppProviders {
  static Future<List<ChangeNotifierProvider>> createProviders() async {
    // Initialize core services
    final localDb = LocalDatabaseService();
    await localDb.initialize();

    final deviceService = DeviceService();
    await deviceService.initialize();

    final connectivityService = ConnectivityService();
    await connectivityService.initialize();

    return [
      ChangeNotifierProvider<ConnectivityService>.value(value: connectivityService),
      ChangeNotifierProvider<AuthService>(
        create: (_) => AuthService(
          localDb: localDb,
          deviceService: deviceService,
        )..initialize(),
      ),
      ChangeNotifierProvider<AttendanceService>(
        create: (_) => AttendanceService(
          localDb: localDb,
          deviceService: deviceService,
          connectivityService: connectivityService,
        ),
      ),
      ChangeNotifierProvider<SyncService>(
        create: (_) => SyncService(
          localDb: localDb,
          connectivityService: connectivityService,
        ),
      ),
      ChangeNotifierProvider<SalaryService>(
        create: (_) => SalaryService(),
      ),
      ChangeNotifierProvider<MaterialService>(
        create: (_) => MaterialService(),
      ),
      ChangeNotifierProvider<EmployeeService>(
        create: (_) => EmployeeService(),
      ),
    ];
  }
}
