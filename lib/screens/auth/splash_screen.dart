import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../utils/constants.dart';
import 'login_screen.dart';
import '../employee/home_screen.dart';
import '../admin/admin_dashboard_screen.dart';

class SplashScreen extends StatefulWidget {
  final bool firebaseReady;

  const SplashScreen({super.key, this.firebaseReady = true});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  String _statusMessage = 'Loading...';
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    if (!mounted) return;

    try {
      final authService = Provider.of<AuthService>(context, listen: false);

      if (kDebugMode) {
        debugPrint('SplashScreen: Checking auth status...');
        debugPrint(
          'SplashScreen: initializationComplete = ${authService.initializationComplete}',
        );
      }

      // Wait for auth service to complete initialization
      int attempts = 0;
      while (!authService.initializationComplete && attempts < 50) {
        await Future.delayed(const Duration(milliseconds: 100));
        attempts++;
      }

      if (kDebugMode) {
        debugPrint(
          'SplashScreen: Initialization check complete after $attempts attempts',
        );
        debugPrint(
          'SplashScreen: isAuthenticated = ${authService.isAuthenticated}',
        );
        debugPrint(
          'SplashScreen: currentEmployee = ${authService.currentEmployee?.id}',
        );
      }

      // Show splash for at least 2 seconds
      await Future.delayed(const Duration(seconds: 2));

      if (!mounted) return;

      if (!widget.firebaseReady) {
        setState(() {
          _statusMessage = 'Firebase not configured';
          _hasError = true;
        });

        // Wait a moment then go to login anyway
        await Future.delayed(const Duration(seconds: 1));
        if (!mounted) return;

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
        return;
      }

      Widget destination;
      if (authService.isAuthenticated && authService.currentEmployee != null) {
        if (kDebugMode) {
          debugPrint(
            'SplashScreen: User is authenticated, navigating to ${authService.canAccessAdminPanel ? "admin" : "home"} screen',
          );
        }
        if (authService.canAccessAdminPanel) {
          destination = const AdminDashboardScreen();
        } else {
          destination = const HomeScreen();
        }
      } else {
        if (kDebugMode) {
          debugPrint(
            'SplashScreen: User is not authenticated, navigating to login screen',
          );
        }
        destination = const LoginScreen();
      }

      if (!mounted) return;
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => destination));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('SplashScreen: Error during auth check: $e');
      }
      setState(() {
        _statusMessage = 'Error: ${e.toString()}';
        _hasError = true;
      });

      // Navigate to login on error
      await Future.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppConstants.primaryColor, AppConstants.primaryDark],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Icon(
                  Icons.fingerprint,
                  size: 70,
                  color: AppConstants.primaryColor,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Attendance Sync',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Hybrid Attendance System',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.8),
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 48),
              if (!_hasError)
                const CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation(Colors.white),
                )
              else
                Column(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.amber.shade300,
                      size: 40,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _statusMessage,
                      style: const TextStyle(color: Colors.white70),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Continuing to login...',
                      style: TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
