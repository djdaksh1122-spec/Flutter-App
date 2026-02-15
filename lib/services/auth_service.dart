import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import '../models/employee.dart';
import '../models/role.dart';
import 'local_database_service.dart';
import 'device_service.dart';

enum LoginMethod { email, phone, employeeId }

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final LocalDatabaseService _localDb;
  final DeviceService _deviceService;

  Employee? _currentEmployee;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
  _employeeDocSubscription;
  String? _listeningEmployeeId;
  bool _isLoading = false;
  String? _error;
  bool _isAuthenticated = false;
  bool _initializationComplete = false;

  Employee? get currentEmployee => _currentEmployee;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _isAuthenticated;
  bool get isAdmin => _currentEmployee?.isAdmin ?? false;
  bool get canViewSalary => _currentEmployee?.canViewSalary ?? false;
  bool get canManageMaterials => _currentEmployee?.canManageMaterials ?? false;
  bool get canManageEmployees => _currentEmployee?.canManageEmployees ?? false;
  bool get initializationComplete => _initializationComplete;

  bool hasPermission(String permission) {
    return _currentEmployee?.hasPermission(permission) ?? false;
  }

  bool hasAnyPermission(Iterable<String> permissions) {
    for (final p in permissions) {
      if (hasPermission(p)) return true;
    }
    return false;
  }

  /// Admin panel should be accessible for HR+, Manager+, or Admin roles.
  /// Only check for manager-level and higher permissions, not basic employee permissions.
  bool get canAccessAdminPanel {
    final employee = _currentEmployee;
    if (employee == null) return false;

    // Check by role first (most reliable)
    final role = employee.role.toLowerCase();
    if (role == 'admin' || role == 'hr' || role == 'manager') {
      return true;
    }

    // Fallback: check for manager+ level permissions (not basic employee permissions)
    final perms = employee.permissions ?? const <String>[];
    return perms.any(
      (p) => const {
        AppPermissions.viewAttendanceReports, // Manager+ only
        AppPermissions.viewEmployees, // Manager+ only
        AppPermissions.viewSalary, // HR+ only
        AppPermissions.viewOthersSalary, // HR+ only
        AppPermissions.manageSalary, // HR+ only
        AppPermissions.viewMaterials, // Manager+ only
        AppPermissions.manageMaterials, // Manager+ only
        AppPermissions.exportAttendance, // HR+ only
        AppPermissions.viewRoles, // Admin+ only
        AppPermissions.manageRoles, // Admin+ only
        AppPermissions.manageSystem, // Admin only
      }.contains(p),
    );
  }

  AuthService({
    required LocalDatabaseService localDb,
    required DeviceService deviceService,
  }) : _localDb = localDb,
       _deviceService = deviceService;

  Future<void> initialize() async {
    try {
      _initializationComplete = false;

      if (kDebugMode) {
        debugPrint('AuthService: Starting initialization...');
      }

      // Enable persistence for Firebase Auth
      // This ensures the auth session persists across app restarts
      if (kIsWeb) {
        try {
          await _auth.setPersistence(Persistence.LOCAL);
          if (kDebugMode) {
            debugPrint('AuthService: Firebase persistence enabled');
          }
        } catch (e) {
          if (kDebugMode) {
            debugPrint('AuthService: Could not set persistence: $e');
          }
        }
      }

      // Small delay to ensure Firebase is fully ready
      await Future.delayed(const Duration(milliseconds: 500));

      // Check if there's a currently signed-in Firebase user
      final currentUser = _auth.currentUser;
      if (kDebugMode) {
        debugPrint(
          'AuthService: Current Firebase user: ${currentUser?.email ?? "null"}',
        );
      }

      if (currentUser != null) {
        // Firebase user exists, try to load employee profile
        if (kDebugMode) {
          debugPrint(
            'AuthService: Firebase user found, loading employee profile',
          );
        }
        final storedEmployeeId = _localDb.getCurrentEmployeeId();
        if (storedEmployeeId != null) {
          final localEmployee = _localDb.getEmployee(storedEmployeeId);
          if (localEmployee != null) {
            _currentEmployee = _enrichEmployeeWithRolePermissions(
              localEmployee,
            );
            _isAuthenticated = true;
            if (kDebugMode) {
              debugPrint(
                'AuthService: Employee loaded from cache: ${localEmployee.id}',
              );
            }
            // Refresh data from Firebase in background
            unawaited(_refreshEmployeeData(storedEmployeeId));
            _startEmployeeDocListener(storedEmployeeId);
          }
        }
      } else {
        // No Firebase user, check if we have cached data for offline use
        if (kDebugMode) {
          debugPrint('AuthService: No Firebase user, checking cache');
        }
        final storedEmployeeId = _localDb.getCurrentEmployeeId();
        if (storedEmployeeId != null) {
          final localEmployee = _localDb.getEmployee(storedEmployeeId);
          if (localEmployee != null) {
            // Load from cache for offline capability
            _currentEmployee = _enrichEmployeeWithRolePermissions(
              localEmployee,
            );
            _isAuthenticated = true;
            if (kDebugMode) {
              debugPrint(
                'AuthService: Employee loaded from cache (offline): ${localEmployee.id}',
              );
            }
            // Try to refresh in background if online
            unawaited(_refreshEmployeeData(storedEmployeeId));
          } else {
            if (kDebugMode) {
              debugPrint(
                'AuthService: No employee found in cache for ID: $storedEmployeeId',
              );
            }
          }
        } else {
          if (kDebugMode) {
            debugPrint('AuthService: No stored employee ID found');
          }
        }
      }

      // Listen to auth state changes
      _auth.authStateChanges().listen(_onAuthStateChanged);

      _initializationComplete = true;
      notifyListeners();
      if (kDebugMode) {
        debugPrint(
          'AuthService: Initialization complete. Authenticated: $_isAuthenticated',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AuthService: Error initializing: $e');
      }
      _initializationComplete = true;
      notifyListeners();
    }
  }

  void _onAuthStateChanged(User? user) {
    if (user == null && _isAuthenticated) {
      _stopEmployeeDocListener();
      _currentEmployee = null;
      _isAuthenticated = false;
      notifyListeners();
    }
  }

  LoginMethod detectLoginMethod(String input) {
    final trimmed = input.trim();
    if (trimmed.contains('@') && trimmed.contains('.')) {
      return LoginMethod.email;
    }

    // If the identifier contains any letters, treat it as an employee code/ID.
    // (Phone numbers might include separators like '-', '(', ')' etc.)
    if (RegExp(r'[A-Za-z]').hasMatch(trimmed)) {
      return LoginMethod.employeeId;
    }

    final digitsOnly = trimmed.replaceAll(RegExp(r'\D'), '');
    if (trimmed.startsWith('+') || digitsOnly.length >= 10) {
      return LoginMethod.phone;
    }
    return LoginMethod.employeeId;
  }

  Future<AuthResult> login(String identifier, String password) async {
    final method = detectLoginMethod(identifier);
    switch (method) {
      case LoginMethod.email:
        return loginWithEmail(identifier, password);
      case LoginMethod.phone:
        return loginWithPhone(identifier, password);
      case LoginMethod.employeeId:
        return loginWithEmployeeId(identifier, password);
    }
  }

  Future<AuthResult> loginWithEmail(String email, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (userCredential.user == null) {
        throw Exception('Authentication failed');
      }

      final employee = await _getEmployeeById(userCredential.user!.uid);
      if (employee == null) {
        await _auth.signOut();
        throw Exception('Employee profile not found');
      }

      return await _completeLogin(employee);
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      _error = _getFirebaseAuthError(e.code);
      notifyListeners();
      return AuthResult(success: false, message: _error!);
    } catch (e) {
      _isLoading = false;
      _error = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return AuthResult(success: false, message: _error!);
    }
  }

  Future<AuthResult> loginWithPhone(String phone, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      String normalizedPhone = phone.replaceAll(' ', '').replaceAll('-', '');
      if (!normalizedPhone.startsWith('+')) {
        normalizedPhone = '+91$normalizedPhone';
      }

      final lookupId = _phoneLookupId(normalizedPhone);
      final lookup = await _getLoginLookup(lookupId);
      if (lookup == null) {
        throw Exception('No account found with this phone number');
      }
      if (lookup['isActive'] == false) {
        throw Exception('Your account is inactive. Please contact admin.');
      }

      final email = (lookup['email'] as String?)?.trim() ?? '';
      if (email.isEmpty) {
        throw Exception('Login lookup missing email (contact admin)');
      }

      UserCredential userCredential;
      try {
        userCredential = await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } on FirebaseAuthException catch (e) {
        // Keep error messaging consistent with email login (and avoid masking
        // network / rate-limit / disabled-account failures as "Invalid password").
        if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
          throw Exception('Invalid password');
        }
        throw Exception(_getFirebaseAuthError(e.code));
      }

      final employee = await _getEmployeeById(userCredential.user!.uid);
      if (employee == null) {
        await _auth.signOut();
        throw Exception('Employee profile not found');
      }

      // Optional safety check (don't block due to formatting differences)
      if (employee.phone.isNotEmpty &&
          employee.phone.replaceAll(RegExp(r'\D'), '') !=
              normalizedPhone.replaceAll(RegExp(r'\D'), '')) {
        if (kDebugMode) {
          debugPrint(
            'AuthService: Phone mismatch for lookup login. '
            'Lookup=$normalizedPhone, EmployeeDoc=${employee.phone}',
          );
        }
      }

      return await _completeLogin(employee);
    } catch (e) {
      _isLoading = false;
      _error = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return AuthResult(success: false, message: _error!);
    }
  }

  Future<AuthResult> loginWithEmployeeId(
    String employeeId,
    String password,
  ) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final normalizedCode = employeeId.trim().toUpperCase();
      final lookupId = _employeeCodeLookupId(normalizedCode);
      final lookup = await _getLoginLookup(lookupId);
      if (lookup == null) {
        throw Exception('No account found with this Employee ID');
      }
      if (lookup['isActive'] == false) {
        throw Exception('Your account is inactive. Please contact admin.');
      }

      final email = (lookup['email'] as String?)?.trim() ?? '';
      if (email.isEmpty) {
        throw Exception('Login lookup missing email (contact admin)');
      }

      UserCredential userCredential;
      try {
        userCredential = await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } on FirebaseAuthException catch (e) {
        if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
          throw Exception('Invalid password');
        }
        throw Exception(_getFirebaseAuthError(e.code));
      }

      final employee = await _getEmployeeById(userCredential.user!.uid);
      if (employee == null) {
        await _auth.signOut();
        throw Exception('Employee profile not found');
      }

      return await _completeLogin(employee);
    } catch (e) {
      _isLoading = false;
      _error = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return AuthResult(success: false, message: _error!);
    }
  }

  String _phoneLookupId(String phoneE164) {
    final digits = phoneE164.replaceAll(RegExp(r'\\D'), '');
    return digits.isEmpty ? '' : 'phone_$digits';
  }

  String _employeeCodeLookupId(String code) {
    final normalized = code.trim().toUpperCase();
    return normalized.isEmpty ? '' : 'code_$normalized';
  }

  Future<Map<String, dynamic>?> _getLoginLookup(String lookupId) async {
    if (lookupId.isEmpty) return null;
    try {
      final doc = await _firestore
          .collection('login_lookup')
          .doc(lookupId)
          .get();
      if (!doc.exists) return null;
      return doc.data();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AuthService: Login lookup failed: $e');
      }
      return null;
    }
  }

  Future<Employee?> _getEmployeeById(String id) async {
    try {
      final doc = await _firestore.collection('employees').doc(id).get();
      if (!doc.exists) return null;
      final data = doc.data()!;
      data['id'] = doc.id;
      return Employee.fromJson(data);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AuthService: Error getting employee by id: $e');
      }
      return null;
    }
  }

  // Removed unused helper: _getEmployeeByField (not referenced anywhere)

  Future<AuthResult> _completeLogin(Employee employee) async {
    if (!employee.isActive) {
      await _auth.signOut();
      _isLoading = false;
      _error = 'Your account is inactive. Please contact admin.';
      notifyListeners();
      return AuthResult(success: false, message: _error!);
    }

    final updatedEmployee = await _registerDeviceIfNeeded(employee);
    final enriched = _enrichEmployeeWithRolePermissions(updatedEmployee);

    // Save employee data locally for offline access (Hive persistence)
    await _localDb.saveEmployee(enriched);
    await _localDb.saveCurrentEmployeeId(enriched.id);

    _currentEmployee = enriched;
    _isAuthenticated = true;
    _isLoading = false;
    notifyListeners();

    _startEmployeeDocListener(enriched.id);

    return AuthResult(
      success: true,
      message: 'Login successful',
      employee: employee,
    );
  }

  Future<Employee> _registerDeviceIfNeeded(Employee employee) async {
    final deviceId = _deviceService.deviceId;
    if (deviceId == null) return employee;

    var current = employee;
    if (!employee.registeredDevices.contains(deviceId)) {
      final updatedDevices = [...employee.registeredDevices, deviceId];
      await _firestore.collection('employees').doc(employee.id).update({
        'registeredDevices': updatedDevices,
      });
      final updatedEmployee = employee.copyWith(
        registeredDevices: updatedDevices,
      );
      await _localDb.saveEmployee(updatedEmployee);
      _currentEmployee = updatedEmployee;
      current = updatedEmployee;
    }

    await _firestore.collection('devices').doc(deviceId).set({
      'deviceId': deviceId,
      'employeeId': employee.id,
      'platform': _deviceService.platform,
      'model': _deviceService.deviceModel,
      'lastSeen': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    return current;
  }

  Future<void> _refreshEmployeeData(String employeeId) async {
    try {
      final doc = await _firestore
          .collection('employees')
          .doc(employeeId)
          .get();
      if (doc.exists) {
        final data = doc.data()!;
        data['id'] = doc.id;
        final employee = Employee.fromJson(data);
        final enriched = _enrichEmployeeWithRolePermissions(employee);
        await _localDb.saveEmployee(enriched);
        _currentEmployee = enriched;
        notifyListeners();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AuthService: Error refreshing employee data: $e');
      }
    }
  }

  void _startEmployeeDocListener(String employeeId) {
    // For offline-cached sessions without an authenticated Firebase user, don't
    // attempt to attach Firestore listeners.
    if (_auth.currentUser == null) return;

    if (_employeeDocSubscription != null &&
        _listeningEmployeeId == employeeId) {
      return;
    }

    _stopEmployeeDocListener();
    _listeningEmployeeId = employeeId;

    _employeeDocSubscription = _firestore
        .collection('employees')
        .doc(employeeId)
        .snapshots()
        .listen(
          (doc) async {
            if (!doc.exists) return;
            final data = doc.data();
            if (data == null) return;

            data['id'] = doc.id;
            final employee = Employee.fromJson(data);
            final enriched = _enrichEmployeeWithRolePermissions(employee);

            await _localDb.saveEmployee(enriched);
            _currentEmployee = enriched;
            notifyListeners();
          },
          onError: (e) {
            if (kDebugMode) {
              debugPrint('AuthService: Employee listener error: $e');
            }
          },
        );
  }

  void _stopEmployeeDocListener() {
    _employeeDocSubscription?.cancel();
    _employeeDocSubscription = null;
    _listeningEmployeeId = null;
  }

  Future<void> logout() async {
    try {
      // Sign out from Firebase
      await _auth.signOut();

      // Clear local data
      await _localDb.deleteSetting('currentEmployeeId');

      _stopEmployeeDocListener();
      _currentEmployee = null;
      _isAuthenticated = false;
      notifyListeners();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AuthService: Error during logout: $e');
      }
    }
  }

  String _getFirebaseAuthError(String code) {
    switch (code) {
      case 'user-not-found':
        return 'No account found with this email.';
      case 'wrong-password':
        return 'Incorrect password.';
      case 'invalid-email':
        return 'Invalid email address.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many login attempts. Please try again later.';
      case 'invalid-credential':
        return 'Invalid email or password.';
      default:
        return 'Login failed. Please try again.';
    }
  }

  bool canWorkOffline() {
    return _currentEmployee != null &&
        _localDb.getEmployee(_currentEmployee!.id) != null;
  }

  Employee _enrichEmployeeWithRolePermissions(Employee employee) {
    // Merge role permissions (from local roles cache) with any employee-level permissions.
    final rawRoleId = employee.role;
    final roleId = _normalizeSystemRoleId(rawRoleId);
    final role =
        _localDb.getRole(rawRoleId) ??
        (roleId != rawRoleId ? _localDb.getRole(roleId) : null);

    final rolePermissions =
        role?.permissions ?? _fallbackPermissionsForRole(roleId);
    final extraPermissions = employee.permissions ?? const <String>[];

    final merged = <String>{...rolePermissions, ...extraPermissions}.toList();

    // Keep deterministic order for easier debugging.
    merged.sort();

    return employee.copyWith(permissions: merged);
  }

  List<String> _fallbackPermissionsForRole(String roleId) {
    // If roles aren't cached yet, keep basic behavior for built-in role IDs.
    switch (roleId) {
      case 'admin':
        return AppPermissions.getAllPermissions();
      case 'hr':
        return const [
          AppPermissions.viewAttendance,
          AppPermissions.viewAttendanceReports,
          AppPermissions.editAttendance,
          AppPermissions.exportAttendance,
          AppPermissions.viewEmployees,
          AppPermissions.addEmployees,
          AppPermissions.editEmployees,
          AppPermissions.removeEmployees,
          AppPermissions.viewSensitiveData,
          AppPermissions.viewSalary,
          AppPermissions.viewOthersSalary,
          AppPermissions.manageSalary,
        ];
      case 'manager':
        return const [
          AppPermissions.viewAttendance,
          AppPermissions.viewAttendanceReports,
          AppPermissions.markOthersAttendance,
          AppPermissions.viewMaterials,
          AppPermissions.addMaterials,
          AppPermissions.manageMaterials,
          AppPermissions.removeMaterials,
        ];
      case 'employee':
        return const [
          AppPermissions.markOwnAttendance,
          AppPermissions.viewAttendance,
        ];
      default:
        return const [];
    }
  }

  String _normalizeSystemRoleId(String roleId) {
    final lower = roleId.trim().toLowerCase();
    switch (lower) {
      case 'admin':
      case 'hr':
      case 'manager':
      case 'employee':
        return lower;
      default:
        return roleId.trim();
    }
  }

  @override
  void dispose() {
    _stopEmployeeDocListener();
    super.dispose();
  }
}

class AuthResult {
  final bool success;
  final String message;
  final Employee? employee;

  AuthResult({required this.success, required this.message, this.employee});
}
