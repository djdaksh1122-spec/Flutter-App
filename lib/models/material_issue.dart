import 'package:flutter/material.dart';

enum MaterialCategory {
  equipment,
  uniform,
  tools,
  stationery,
  safety,
  electronics,
  other;

  String get displayName {
    switch (this) {
      case MaterialCategory.equipment: return 'Equipment';
      case MaterialCategory.uniform: return 'Uniform';
      case MaterialCategory.tools: return 'Tools';
      case MaterialCategory.stationery: return 'Stationery';
      case MaterialCategory.safety: return 'Safety Gear';
      case MaterialCategory.electronics: return 'Electronics';
      case MaterialCategory.other: return 'Other';
    }
  }

  IconData get icon {
    switch (this) {
      case MaterialCategory.equipment: return Icons.build;
      case MaterialCategory.uniform: return Icons.checkroom;
      case MaterialCategory.tools: return Icons.handyman;
      case MaterialCategory.stationery: return Icons.edit;
      case MaterialCategory.safety: return Icons.health_and_safety;
      case MaterialCategory.electronics: return Icons.devices;
      case MaterialCategory.other: return Icons.category;
    }
  }

  Color get color {
    switch (this) {
      case MaterialCategory.equipment: return Colors.blue;
      case MaterialCategory.uniform: return Colors.purple;
      case MaterialCategory.tools: return Colors.orange;
      case MaterialCategory.stationery: return Colors.teal;
      case MaterialCategory.safety: return Colors.red;
      case MaterialCategory.electronics: return Colors.indigo;
      case MaterialCategory.other: return Colors.grey;
    }
  }

  static MaterialCategory fromString(String? value) {
    switch (value) {
      case 'equipment': return MaterialCategory.equipment;
      case 'uniform': return MaterialCategory.uniform;
      case 'tools': return MaterialCategory.tools;
      case 'stationery': return MaterialCategory.stationery;
      case 'safety': return MaterialCategory.safety;
      case 'electronics': return MaterialCategory.electronics;
      default: return MaterialCategory.other;
    }
  }
}

class MaterialIssue {
  final String id;
  final String employeeId;
  final String employeeName;
  final String itemName;
  final String itemDescription;
  final int quantity;
  final String unit;
  final double? unitPrice;
  final double? totalValue;
  final DateTime issuedAt;
  final String issuedBy;
  final String issuedByName;
  final String status;
  final String? serialNumber;
  final MaterialCategory category;
  final String? notes;
  final DateTime? returnedAt;

  MaterialIssue({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.itemName,
    this.itemDescription = '',
    required this.quantity,
    this.unit = 'pieces',
    this.unitPrice,
    this.totalValue,
    required this.issuedAt,
    required this.issuedBy,
    required this.issuedByName,
    this.status = 'issued',
    this.serialNumber,
    this.category = MaterialCategory.other,
    this.notes,
    this.returnedAt,
  });

  factory MaterialIssue.fromJson(Map<String, dynamic> json) {
    return MaterialIssue(
      id: json['id'] as String? ?? '',
      employeeId: json['employeeId'] as String? ?? '',
      employeeName: json['employeeName'] as String? ?? '',
      itemName: json['itemName'] as String? ?? '',
      itemDescription: json['itemDescription'] as String? ?? '',
      quantity: json['quantity'] as int? ?? 1,
      unit: json['unit'] as String? ?? 'pieces',
      unitPrice: (json['unitPrice'] as num?)?.toDouble(),
      totalValue: (json['totalValue'] as num?)?.toDouble(),
      issuedAt: json['issuedAt'] != null
          ? DateTime.parse(json['issuedAt'].toString())
          : DateTime.now(),
      issuedBy: json['issuedBy'] as String? ?? '',
      issuedByName: json['issuedByName'] as String? ?? '',
      status: json['status'] as String? ?? 'issued',
      serialNumber: json['serialNumber'] as String?,
      category: MaterialCategory.fromString(json['category'] as String?),
      notes: json['notes'] as String?,
      returnedAt: json['returnedAt'] != null
          ? DateTime.parse(json['returnedAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employeeId': employeeId,
      'employeeName': employeeName,
      'itemName': itemName,
      'itemDescription': itemDescription,
      'quantity': quantity,
      'unit': unit,
      'unitPrice': unitPrice,
      'totalValue': totalValue,
      'issuedAt': issuedAt.toIso8601String(),
      'issuedBy': issuedBy,
      'issuedByName': issuedByName,
      'status': status,
      'serialNumber': serialNumber,
      'category': category.name,
      'notes': notes,
      'returnedAt': returnedAt?.toIso8601String(),
    };
  }
}
