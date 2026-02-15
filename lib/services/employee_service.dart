import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:uuid/uuid.dart';
import '../models/employee.dart';

class EmployeeService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  static const String _secondaryAppName = 'employee_creator_secondary';
  FirebaseApp? _secondaryApp;
  FirebaseAuth? _secondaryAuth;

  bool _isLoading = false;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;

  String _digitsOnly(String value) => value.replaceAll(RegExp(r'\\D'), '');

  String _phoneLookupId(String phoneE164) {
    final digits = _digitsOnly(phoneE164);
    return digits.isEmpty ? '' : 'phone_$digits';
  }

  String _employeeCodeLookupId(String code) {
    final normalized = code.trim().toUpperCase();
    return normalized.isEmpty ? '' : 'code_$normalized';
  }

  Future<FirebaseAuth> _getSecondaryAuth() async {
    if (_secondaryAuth != null) return _secondaryAuth!;

    // Reuse existing secondary app if it was already initialized.
    for (final app in Firebase.apps) {
      if (app.name == _secondaryAppName) {
        _secondaryApp = app;
        _secondaryAuth = FirebaseAuth.instanceFor(app: app);
        return _secondaryAuth!;
      }
    }

    final app = await Firebase.initializeApp(
      name: _secondaryAppName,
      options: Firebase.app().options,
    );
    _secondaryApp = app;
    _secondaryAuth = FirebaseAuth.instanceFor(app: app);
    return _secondaryAuth!;
  }

  Future<void> _upsertLoginLookups({
    required String uid,
    required String email,
    required String phoneE164,
    required String employeeCode,
    required bool isActive,
  }) async {
    final now = DateTime.now().toIso8601String();

    final phoneId = _phoneLookupId(phoneE164);
    if (phoneId.isNotEmpty) {
      await _firestore.collection('login_lookup').doc(phoneId).set({
        'type': 'phone',
        'uid': uid,
        'email': email,
        'isActive': isActive,
        'updatedAt': now,
      }, SetOptions(merge: true));
    }

    final codeId = _employeeCodeLookupId(employeeCode);
    if (codeId.isNotEmpty) {
      await _firestore.collection('login_lookup').doc(codeId).set({
        'type': 'code',
        'uid': uid,
        'email': email,
        'isActive': isActive,
        'updatedAt': now,
      }, SetOptions(merge: true));
    }
  }

  Future<void> _deleteLoginLookups({
    required String phoneE164,
    required String employeeCode,
  }) async {
    final phoneId = _phoneLookupId(phoneE164);
    if (phoneId.isNotEmpty) {
      await _firestore.collection('login_lookup').doc(phoneId).delete();
    }

    final codeId = _employeeCodeLookupId(employeeCode);
    if (codeId.isNotEmpty) {
      await _firestore.collection('login_lookup').doc(codeId).delete();
    }
  }

  // Get all employees
  Future<List<Employee>> getAllEmployees({bool activeOnly = false}) async {
    try {
      Query query = _firestore.collection('employees');
      if (activeOnly) {
        query = query.where('isActive', isEqualTo: true);
      }

      final snapshot = await query.get();
      final employees = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return Employee.fromJson(data);
      }).toList();

      employees.sort((a, b) => a.name.compareTo(b.name));
      return employees;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('EmployeeService: Error getting employees: $e');
      }
      return [];
    }
  }

  // Get single employee by ID
  Future<Employee?> getEmployeeById(String id) async {
    try {
      final doc = await _firestore.collection('employees').doc(id).get();
      if (!doc.exists) return null;

      final data = doc.data()!;
      data['id'] = doc.id;
      return Employee.fromJson(data);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('EmployeeService: Error getting employee: $e');
      }
      return null;
    }
  }

  // Create new employee with Firebase Auth account
  Future<Employee?> createEmployee({
    required String email,
    required String password,
    required String name,
    required String phone,
    required String branch,
    required String role,
    String? employeeCode,
    double? basicSalary,
    String? department,
    String? designation,
    DateTime? joiningDate,
    List<String>? permissions,
    String? address,
    String? emergencyContact,
    String? bloodGroup,
    DateTime? dateOfBirth,
    String? gender,
    String? bankAccountNumber,
    String? bankName,
    String? ifscCode,
    String? panNumber,
    String? aadharNumber,
    String? profileImageUrl,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Generate employee code if not provided
      final code = employeeCode ?? await _generateEmployeeCode();

      // Create Firebase Auth user WITHOUT switching the current admin session.
      final secondaryAuth = await _getSecondaryAuth();
      final userCredential = await secondaryAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final userId = userCredential.user!.uid;
      // Ensure the secondary auth doesn't stay signed-in.
      await secondaryAuth.signOut();

      // Create employee document
      final employee = Employee(
        id: userId,
        name: name,
        email: email,
        phone: phone,
        branch: branch,
        role: role,
        registeredDevices: [],
        createdAt: DateTime.now(),
        isActive: true,
        employeeCode: code,
        basicSalary: basicSalary,
        department: department,
        designation: designation,
        joiningDate: joiningDate ?? DateTime.now(),
        permissions: permissions ?? [],
        address: address,
        emergencyContact: emergencyContact,
        bloodGroup: bloodGroup,
        dateOfBirth: dateOfBirth,
        gender: gender,
        bankAccountNumber: bankAccountNumber,
        bankName: bankName,
        ifscCode: ifscCode,
        panNumber: panNumber,
        aadharNumber: aadharNumber,
        profileImageUrl: profileImageUrl,
      );

      await _firestore
          .collection('employees')
          .doc(userId)
          .set(employee.toJson());

      // Maintain login lookup docs for phone + employee code login.
      await _upsertLoginLookups(
        uid: userId,
        email: email,
        phoneE164: phone,
        employeeCode: code,
        isActive: true,
      );

      _isLoading = false;
      notifyListeners();
      return employee;
    } catch (e) {
      _isLoading = false;
      _error = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return null;
    }
  }

  // Update employee details
  Future<bool> updateEmployee({
    required String employeeId,
    String? name,
    String? phone,
    String? branch,
    String? role,
    String? employeeCode,
    double? basicSalary,
    String? department,
    String? designation,
    DateTime? joiningDate,
    List<String>? permissions,
    String? address,
    String? emergencyContact,
    String? bloodGroup,
    DateTime? dateOfBirth,
    String? gender,
    String? bankAccountNumber,
    String? bankName,
    String? ifscCode,
    String? panNumber,
    String? aadharNumber,
    String? profileImageUrl,
    bool? isActive,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final existingDoc = await _firestore
          .collection('employees')
          .doc(employeeId)
          .get();
      if (!existingDoc.exists) {
        throw Exception('Employee not found');
      }
      final existing = existingDoc.data() as Map<String, dynamic>;
      final existingPhone = (existing['phone'] as String?) ?? '';
      final existingCode = (existing['employeeCode'] as String?) ?? '';
      final existingEmail = (existing['email'] as String?) ?? '';
      final existingIsActive = (existing['isActive'] as bool?) ?? true;

      final updates = <String, dynamic>{};

      if (name != null) updates['name'] = name;
      if (phone != null) updates['phone'] = phone;
      if (branch != null) updates['branch'] = branch;
      if (role != null) updates['role'] = role;
      if (employeeCode != null) updates['employeeCode'] = employeeCode;
      if (basicSalary != null) updates['basicSalary'] = basicSalary;
      if (department != null) updates['department'] = department;
      if (designation != null) updates['designation'] = designation;
      if (joiningDate != null)
        updates['joiningDate'] = joiningDate.toIso8601String();
      if (permissions != null) updates['permissions'] = permissions;
      if (address != null) updates['address'] = address;
      if (emergencyContact != null)
        updates['emergencyContact'] = emergencyContact;
      if (bloodGroup != null) updates['bloodGroup'] = bloodGroup;
      if (dateOfBirth != null)
        updates['dateOfBirth'] = dateOfBirth.toIso8601String();
      if (gender != null) updates['gender'] = gender;
      if (bankAccountNumber != null)
        updates['bankAccountNumber'] = bankAccountNumber;
      if (bankName != null) updates['bankName'] = bankName;
      if (ifscCode != null) updates['ifscCode'] = ifscCode;
      if (panNumber != null) updates['panNumber'] = panNumber;
      if (aadharNumber != null) updates['aadharNumber'] = aadharNumber;
      if (profileImageUrl != null) updates['profileImageUrl'] = profileImageUrl;
      if (isActive != null) updates['isActive'] = isActive;

      await _firestore.collection('employees').doc(employeeId).update(updates);

      // Update login lookup docs if key fields changed.
      final newPhone = phone ?? existingPhone;
      final newCode = employeeCode ?? existingCode;
      final newIsActive = isActive ?? existingIsActive;

      if (newPhone != existingPhone || newCode != existingCode) {
        // Delete old lookups first to prevent duplicates.
        await _deleteLoginLookups(
          phoneE164: existingPhone,
          employeeCode: existingCode,
        );
      }

      // Upsert new lookups (also refresh isActive).
      await _upsertLoginLookups(
        uid: employeeId,
        email: existingEmail,
        phoneE164: newPhone,
        employeeCode: newCode,
        isActive: newIsActive,
      );

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _error = 'Error updating employee: $e';
      notifyListeners();
      return false;
    }
  }

  // Reset employee password
  Future<bool> resetEmployeePassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
      return true;
    } catch (e) {
      _error = 'Error sending password reset: $e';
      return false;
    }
  }

  // Update employee password (admin)
  // Note: This requires Firebase Admin SDK on backend
  Future<bool> updateEmployeePassword(
    String employeeId,
    String newPassword,
  ) async {
    _error =
        'Password update requires backend API. Use password reset instead.';
    return false;
  }

  // Deactivate employee (soft delete)
  Future<bool> deactivateEmployee(String employeeId) async {
    return updateEmployee(employeeId: employeeId, isActive: false);
  }

  // Activate employee
  Future<bool> activateEmployee(String employeeId) async {
    return updateEmployee(employeeId: employeeId, isActive: true);
  }

  // Delete employee (hard delete)
  Future<bool> deleteEmployee(String employeeId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final existingDoc = await _firestore
          .collection('employees')
          .doc(employeeId)
          .get();
      if (existingDoc.exists) {
        final existing = existingDoc.data() as Map<String, dynamic>;
        await _deleteLoginLookups(
          phoneE164: (existing['phone'] as String?) ?? '',
          employeeCode: (existing['employeeCode'] as String?) ?? '',
        );
      }

      // Delete from Firestore
      await _firestore.collection('employees').doc(employeeId).delete();

      // Note: Firebase Auth user deletion requires Admin SDK
      // The user won't be able to login but auth record remains

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _error = 'Error deleting employee: $e';
      notifyListeners();
      return false;
    }
  }

  // Generate unique employee code
  Future<String> _generateEmployeeCode() async {
    final snapshot = await _firestore.collection('employees').get();
    final count = snapshot.docs.length + 1;
    return 'EMP${count.toString().padLeft(3, '0')}';
  }

  // Search employees
  Future<List<Employee>> searchEmployees(String query) async {
    final allEmployees = await getAllEmployees();
    final lowerQuery = query.toLowerCase();

    return allEmployees
        .where(
          (e) =>
              e.name.toLowerCase().contains(lowerQuery) ||
              e.email.toLowerCase().contains(lowerQuery) ||
              (e.employeeCode?.toLowerCase().contains(lowerQuery) ?? false) ||
              e.phone.contains(query),
        )
        .toList();
  }

  // Get employees by department
  Future<List<Employee>> getEmployeesByDepartment(String department) async {
    try {
      final snapshot = await _firestore
          .collection('employees')
          .where('department', isEqualTo: department)
          .where('isActive', isEqualTo: true)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return Employee.fromJson(data);
      }).toList();
    } catch (e) {
      return [];
    }
  }

  // Get employees by branch
  Future<List<Employee>> getEmployeesByBranch(String branch) async {
    try {
      final snapshot = await _firestore
          .collection('employees')
          .where('branch', isEqualTo: branch)
          .where('isActive', isEqualTo: true)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return Employee.fromJson(data);
      }).toList();
    } catch (e) {
      return [];
    }
  }
}
