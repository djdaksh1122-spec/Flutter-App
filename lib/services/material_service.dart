import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import '../models/material_issue.dart';
import '../models/employee.dart';

class MaterialService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final Uuid _uuid = const Uuid();

  bool _isLoading = false;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<MaterialIssue?> issueMaterial({
    required String employeeId,
    required String employeeName,
    required String itemName,
    required int quantity,
    required MaterialCategory category,
    required Employee issuedBy,
    String itemDescription = '',
    String unit = 'pieces',
    double? unitPrice,
    String? serialNumber,
    String? notes,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      if (!issuedBy.canManageMaterials) {
        throw Exception('You do not have permission to issue materials');
      }

      final totalValue = unitPrice != null ? unitPrice * quantity : null;

      final material = MaterialIssue(
        id: _uuid.v4(),
        employeeId: employeeId,
        employeeName: employeeName,
        itemName: itemName,
        itemDescription: itemDescription,
        quantity: quantity,
        unit: unit,
        unitPrice: unitPrice,
        totalValue: totalValue,
        issuedAt: DateTime.now(),
        issuedBy: issuedBy.id,
        issuedByName: issuedBy.name,
        status: 'issued',
        serialNumber: serialNumber,
        category: category,
        notes: notes,
      );

      await _firestore.collection('materials').doc(material.id).set(material.toJson());

      _isLoading = false;
      notifyListeners();
      return material;
    } catch (e) {
      _isLoading = false;
      _error = e.toString().replaceAll('Exception: ', '');
      notifyListeners();
      return null;
    }
  }

  Future<List<MaterialIssue>> getEmployeeMaterials(String employeeId) async {
    try {
      final snapshot = await _firestore
          .collection('materials')
          .where('employeeId', isEqualTo: employeeId)
          .get();

      final materials = snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return MaterialIssue.fromJson(data);
      }).toList();
      
      materials.sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
      return materials;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('MaterialService: Error getting employee materials: $e');
      }
      return [];
    }
  }

  Future<List<MaterialIssue>> getAllMaterials({MaterialCategory? category, String? status}) async {
    try {
      Query query = _firestore.collection('materials');
      
      if (category != null) {
        query = query.where('category', isEqualTo: category.name);
      }
      
      if (status != null && status.isNotEmpty) {
        query = query.where('status', isEqualTo: status);
      }

      final snapshot = await query.limit(100).get();

      final materials = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return MaterialIssue.fromJson(data);
      }).toList();
      
      materials.sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
      return materials;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('MaterialService: Error getting all materials: $e');
      }
      return [];
    }
  }

  Future<bool> updateMaterialStatus(String materialId, String status, Employee updatedBy) async {
    try {
      if (!updatedBy.canManageMaterials) {
        _error = 'You do not have permission to update materials';
        return false;
      }

      final updates = <String, dynamic>{'status': status};

      if (status == 'returned') {
        updates['returnedAt'] = DateTime.now().toIso8601String();
      }

      await _firestore.collection('materials').doc(materialId).update(updates);
      return true;
    } catch (e) {
      _error = 'Error updating material: $e';
      return false;
    }
  }

  Future<bool> deleteMaterial(String materialId, Employee deletedBy) async {
    try {
      if (!deletedBy.canRemoveMaterials) {
        _error = 'Only administrators can delete material records';
        return false;
      }

      await _firestore.collection('materials').doc(materialId).delete();
      return true;
    } catch (e) {
      _error = 'Error deleting material: $e';
      return false;
    }
  }

  Future<double> getEmployeeMaterialsValue(String employeeId) async {
    try {
      final materials = await getEmployeeMaterials(employeeId);
      return materials
          .where((m) => m.status == 'issued' && m.totalValue != null)
          .fold<double>(0, (s, m) => s + (m.totalValue ?? 0));
    } catch (e) {
      return 0;
    }
  }
}
