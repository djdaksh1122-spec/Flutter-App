import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/local_database_service.dart';
import '../services/connectivity_service.dart';
import '../services/device_service.dart';
import '../services/auth_service.dart';
import '../services/attendance_service.dart';
import '../services/salary_service.dart';
import '../services/material_service.dart';
import '../services/employee_service.dart';
import '../services/role_service.dart';

class AppProviders extends StatelessWidget {
  final Widget child;

  const AppProviders({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Services>(
      future: _initializeServices(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          // Show loading while services initialize
          return const MaterialApp(
            home: Scaffold(body: Center(child: CircularProgressIndicator())),
          );
        }

        final services = snapshot.data!;

        return MultiProvider(
          providers: [
            ChangeNotifierProvider<ConnectivityService>.value(
              value: services.connectivityService,
            ),
            ChangeNotifierProvider<AuthService>.value(
              value: services.authService,
            ),
            ChangeNotifierProvider<AttendanceService>(
              create: (_) {
                final attendanceService = AttendanceService(
                  localDb: services.localDb,
                  deviceService: services.deviceService,
                  connectivityService: services.connectivityService,
                );
                // Initialize sync listener for auto-sync on connectivity change
                attendanceService.initializeSyncListener();
                return attendanceService;
              },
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
            // Pre-initialized so roles are available for employee-role dropdowns + permission checks.
            ChangeNotifierProvider<RoleService>.value(
              value: services.roleService,
            ),
          ],
          child: child,
        );
      },
    );
  }

  Future<_Services> _initializeServices() async {
    // Initialize core services
    final localDb = LocalDatabaseService();
    await localDb.initialize();

    final deviceService = DeviceService();
    await deviceService.initialize();

    final connectivityService = ConnectivityService();
    await connectivityService.initialize();

    // Initialize RoleService early so roles are available app-wide (including offline cache).
    final roleService = RoleService(
      localDb: localDb,
      connectivityService: connectivityService,
    );
    await roleService.initialize();

    // Initialize AuthService and wait for it to restore session
    final authService = AuthService(
      localDb: localDb,
      deviceService: deviceService,
    );
    await authService.initialize();

    return _Services(
      localDb: localDb,
      deviceService: deviceService,
      connectivityService: connectivityService,
      authService: authService,
      roleService: roleService,
    );
  }
}

class _Services {
  final LocalDatabaseService localDb;
  final DeviceService deviceService;
  final ConnectivityService connectivityService;
  final AuthService authService;
  final RoleService roleService;

  _Services({
    required this.localDb,
    required this.deviceService,
    required this.connectivityService,
    required this.authService,
    required this.roleService,
  });
}
