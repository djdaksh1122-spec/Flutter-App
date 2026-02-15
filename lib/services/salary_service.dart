import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/salary.dart';

class SalaryService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = false;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<Salary?> generateSalary({
    required String employeeId,
    required String employeeName,
    required int month,
    required int year,
    required double basicSalary,
    int workingDays = 26,
    double bonus = 0,
    double? absentDeductionPerDay,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Get attendance for the month
      final startOfMonth = DateTime(year, month, 1);
      final endOfMonth = DateTime(year, month + 1, 0, 23, 59, 59);
      
      final attendanceSnapshot = await _firestore
          .collection('attendance')
          .where('employeeId', isEqualTo: employeeId)
          .get();

      // Filter attendance for check-ins within the month
      final checkIns = attendanceSnapshot.docs.where((doc) {
        final data = doc.data();
        if (data['type'] != 'check_in') return false;
        
        final timestamp = data['timestamp'];
        DateTime? date;
        if (timestamp is Timestamp) {
          date = timestamp.toDate();
        } else if (timestamp is String) {
          date = DateTime.tryParse(timestamp);
        }
        
        if (date == null) return false;
        return date.isAfter(startOfMonth.subtract(const Duration(days: 1))) && 
               date.isBefore(endOfMonth.add(const Duration(days: 1)));
      }).toList();

      int presentDays = checkIns.length;
      int lateDays = 0;

      // Count late arrivals (after 9:30 AM)
      for (final doc in checkIns) {
        final data = doc.data();
        final timestamp = data['timestamp'];
        DateTime? date;
        if (timestamp is Timestamp) {
          date = timestamp.toDate();
        } else if (timestamp is String) {
          date = DateTime.tryParse(timestamp);
        }
        
        if (date != null) {
          final lateThreshold = DateTime(date.year, date.month, date.day, 9, 30);
          if (date.isAfter(lateThreshold)) {
            lateDays++;
          }
        }
      }

      int absentDays = workingDays - presentDays;
      if (absentDays < 0) absentDays = 0;

      // Calculate deductions
      double perDaySalary = basicSalary / workingDays;
      double deductionPerDay = absentDeductionPerDay ?? perDaySalary;
      double deductions = (absentDays * deductionPerDay) + (lateDays * deductionPerDay * 0.25);

      double netSalary = basicSalary - deductions + bonus;
      if (netSalary < 0) netSalary = 0;

      // Check if a salary for this employee & period already exists.
      // If it does, overwrite that document instead of creating a new one.
      final existingSnapshot = await _firestore
          .collection('salaries')
          .where('employeeId', isEqualTo: employeeId)
          .where('month', isEqualTo: month)
          .where('year', isEqualTo: year)
          .limit(1)
          .get();

      String salaryId;
      String status = 'draft';

      if (existingSnapshot.docs.isNotEmpty) {
        final existingDoc = existingSnapshot.docs.first;
        salaryId = existingDoc.id;
        status = (existingDoc.data()['status'] as String?) ?? 'draft';
      } else {
        salaryId = const Uuid().v4();
      }

      final salary = Salary(
        id: salaryId,
        employeeId: employeeId,
        employeeName: employeeName,
        month: month,
        year: year,
        workingDays: workingDays,
        presentDays: presentDays,
        absentDays: absentDays,
        lateDays: lateDays,
        basicSalary: basicSalary,
        deductions: deductions,
        bonus: bonus,
        netSalary: netSalary,
        status: status,
        generatedAt: DateTime.now(),
      );

      await _firestore.collection('salaries').doc(salaryId).set(salary.toJson());

      _isLoading = false;
      notifyListeners();
      return salary;
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      if (kDebugMode) {
        debugPrint('Error generating salary: $e');
      }
      return null;
    }
  }

  Future<List<Salary>> getSalariesForMonth(int month, int year) async {
    try {
      final snapshot = await _firestore
          .collection('salaries')
          .where('month', isEqualTo: month)
          .where('year', isEqualTo: year)
          .get();

      return snapshot.docs
          .map((doc) => Salary.fromJson(doc.data()))
          .toList();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error getting salaries: $e');
      }
      return [];
    }
  }

  Future<List<Salary>> getEmployeeSalaryHistory(String employeeId) async {
    try {
      final snapshot = await _firestore
          .collection('salaries')
          .where('employeeId', isEqualTo: employeeId)
          .limit(12)
          .get();

      final salaries = snapshot.docs
          .map((doc) => Salary.fromJson(doc.data()))
          .toList();

      // Sort by year and month (most recent first)
      salaries.sort((a, b) {
        final yearCompare = b.year.compareTo(a.year);
        if (yearCompare != 0) return yearCompare;
        return b.month.compareTo(a.month);
      });

      return salaries;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error getting salary history: $e');
      }
      return [];
    }
  }

  Future<bool> approveSalary(String salaryId, String approvedBy) async {
    try {
      await _firestore.collection('salaries').doc(salaryId).update({
        'status': 'approved',
        'approvedBy': approvedBy,
        'approvedAt': DateTime.now().toIso8601String(),
      });
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error approving salary: $e');
      }
      return false;
    }
  }

  Future<bool> markAsPaid(String salaryId) async {
    try {
      await _firestore.collection('salaries').doc(salaryId).update({
        'status': 'paid',
      });
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error marking salary as paid: $e');
      }
      return false;
    }
  }
}
