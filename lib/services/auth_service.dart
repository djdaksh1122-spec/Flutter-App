import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/employee.dart';
import 'local_database_service.dart';
import 'device_service.dart';

enum LoginMethod { email, phone, employeeId }

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final LocalDatabaseService _localDb;
  final DeviceService _deviceService;

  Employee? _currentEmployee;
  bool _isLoading = false;
  String? _error;
  bool _isAuthenticated = false;

  Employee? get currentEmployee => _currentEmployee;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _isAuthenticated;
  bool get isAdmin => _currentEmployee?.isAdmin ?? false;
  bool get canViewSalary => _currentEmployee?.canViewSalary ?? false;
  bool get canManageMaterials => _currentEmployee?.canManageMaterials ?? false;
  bool get canManageEmployees => _currentEmployee?.canManageEmployees ?? false;

  AuthService({
    required LocalDatabaseService localDb,
    required DeviceService deviceService,
  })  : _localDb = localDb,
        _deviceService = deviceService;

  Future<void> initialize() async {
    try {
      final storedEmployeeId = _localDb.getCurrentEmployeeId();
      if (storedEmployeeId != null) {
        final localEmployee = _localDb.getEmployee(storedEmployeeId);
        if (localEmployee != null) {
          _currentEmployee = localEmployee;
          _isAuthenticated = true;
          notifyListeners();
          _refreshEmployeeData(storedEmployeeId);
        }
      }
      _auth.authStateChanges().listen(_onAuthStateChanged);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AuthService: Error initializing: $e');
      }
    }
  }

  void _onAuthStateChanged(User? user) {
    if (user == null && _isAuthenticated) {
      _currentEmployee = null;
      _isAuthenticated = false;
      notifyListeners();
    }
  }

  LoginMethod detectLoginMethod(String input) {
    if (input.contains('@') && input.contains('.')) {
      return LoginMethod.email;
    }
    if (input.startsWith('+') || RegExp(r'^\d{10,}$').hasMatch(input.replaceAll(' ', ''))) {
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

      final employee = await _getEmployeeByField('email', email);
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

      final employee = await _getEmployeeByField('phone', normalizedPhone);
      if (employee == null) {
        throw Exception('No account found with this phone number');
      }

      try {
        await _auth.signInWithEmailAndPassword(
          email: employee.email,
          password: password,
        );
      } catch (e) {
        throw Exception('Invalid password');
      }

      return await _completeLogin(employee);
    } catch (e) {
      _isLoading = false;
      _error = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return AuthResult(success: false, message: _error!);
    }
  }

  Future<AuthResult> loginWithEmployeeId(String employeeId, String password) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final employee = await _getEmployeeByField('employeeCode', employeeId.toUpperCase());
      if (employee == null) {
        throw Exception('No account found with this Employee ID');
      }

      try {
        await _auth.signInWithEmailAndPassword(
          email: employee.email,
          password: password,
        );
      } catch (e) {
        throw Exception('Invalid password');
      }

      return await _completeLogin(employee);
    } catch (e) {
      _isLoading = false;
      _error = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return AuthResult(success: false, message: _error!);
    }
  }

  Future<Employee?> _getEmployeeByField(String field, String value) async {
    final snapshot = await _firestore
        .collection('employees')
        .where(field, isEqualTo: value)
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) return null;

    final data = snapshot.docs.first.data();
    data['id'] = snapshot.docs.first.id;
    return Employee.fromJson(data);
  }

  Future<AuthResult> _completeLogin(Employee employee) async {
    if (!employee.isActive) {
      await _auth.signOut();
      _isLoading = false;
      _error = 'Your account is inactive. Please contact admin.';
      notifyListeners();
      return AuthResult(success: false, message: _error!);
    }

    await _registerDeviceIfNeeded(employee);
    await _localDb.saveEmployee(employee);
    await _localDb.saveCurrentEmployeeId(employee.id);

    _currentEmployee = employee;
    _isAuthenticated = true;
    _isLoading = false;
    notifyListeners();

    return AuthResult(success: true, message: 'Login successful', employee: employee);
  }

  Future<void> _registerDeviceIfNeeded(Employee employee) async {
    final deviceId = _deviceService.deviceId;
    if (deviceId == null) return;

    if (!employee.registeredDevices.contains(deviceId)) {
      final updatedDevices = [...employee.registeredDevices, deviceId];
      await _firestore.collection('employees').doc(employee.id).update({
        'registeredDevices': updatedDevices,
      });
      final updatedEmployee = employee.copyWith(registeredDevices: updatedDevices);
      await _localDb.saveEmployee(updatedEmployee);
      _currentEmployee = updatedEmployee;
    }

    await _firestore.collection('devices').doc(deviceId).set({
      'deviceId': deviceId,
      'employeeId': employee.id,
      'platform': _deviceService.platform,
      'model': _deviceService.deviceModel,
      'lastSeen': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _refreshEmployeeData(String employeeId) async {
    try {
      final doc = await _firestore.collection('employees').doc(employeeId).get();
      if (doc.exists) {
        final data = doc.data()!;
        data['id'] = doc.id;
        final employee = Employee.fromJson(data);
        await _localDb.saveEmployee(employee);
        _currentEmployee = employee;
        notifyListeners();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AuthService: Error refreshing employee data: $e');
      }
    }
  }

  Future<void> logout() async {
    try {
      await _auth.signOut();
      await _localDb.deleteSetting('currentEmployeeId');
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
    return _currentEmployee != null && _localDb.getEmployee(_currentEmployee!.id) != null;
  }
}

class AuthResult {
  final bool success;
  final String message;
  final Employee? employee;

  AuthResult({required this.success, required this.message, this.employee});
}
