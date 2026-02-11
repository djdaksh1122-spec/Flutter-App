import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'providers/app_providers.dart';
import 'screens/auth/splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase with timeout and error handling
  bool firebaseInitialized = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        throw Exception('Firebase initialization timeout');
      },
    );
    firebaseInitialized = true;
  } catch (e) {
    debugPrint('Firebase init error: $e');
    // Continue without Firebase - will work in offline mode
  }
  
  // Initialize providers
  final providers = await AppProviders.createProviders();
  
  runApp(
    MultiProvider(
      providers: providers,
      child: AttendanceSyncApp(firebaseReady: firebaseInitialized),
    ),
  );
}

class AttendanceSyncApp extends StatelessWidget {
  final bool firebaseReady;
  
  const AttendanceSyncApp({super.key, this.firebaseReady = false});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Attendance Sync',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1565C0),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: SplashScreen(firebaseReady: firebaseReady),
    );
  }
}
