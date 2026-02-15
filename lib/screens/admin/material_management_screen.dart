import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/material_issue.dart';
import '../../models/employee.dart';
import '../../services/material_service.dart';
import '../../services/auth_service.dart';
import '../../utils/constants.dart';

class MaterialManagementScreen extends StatefulWidget {
  const MaterialManagementScreen({super.key});

  @override
  State<MaterialManagementScreen> createState() => _MaterialManagementScreenState();
}

class _MaterialManagementScreenState extends State<MaterialManagementScreen> {
  MaterialCategory? _selectedCategory;
  List<MaterialIssue> _materials = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMaterials();
  }

  Future<void> _loadMaterials() async {
    setState(() => _isLoading = true);
    try {
      final materialService = Provider.of<MaterialService>(context, listen: false);
      final materials = await materialService.getAllMaterials(category: _selectedCategory);
      setState(() {
        _materials = materials;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading materials: $e'),
            backgroundColor: AppConstants.errorColor,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    final canManageMaterials = authService.canManageMaterials;
    final canRemoveMaterials =
        authService.currentEmployee?.canRemoveMaterials ?? false;
    
    // Calculate summary
    final issuedMaterials = _materials.where((m) => m.status == 'issued').toList();
    final totalValue = issuedMaterials.fold<double>(0, (total, m) => total + (m.totalValue ?? 0));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Material Management'),
        backgroundColor: AppConstants.primaryColor,
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
      ),
      body: Column(
        children: [
          // Filter header
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.grey.shade100,
            child: Row(
              children: [
                const Text('Filter: ', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButton<MaterialCategory?>(
                    value: _selectedCategory,
                    isExpanded: true,
                    hint: const Text('All Categories'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('All Categories')),
                      ...MaterialCategory.values.map((cat) {
                        return DropdownMenuItem(value: cat, child: Text(cat.displayName));
                      }),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedCategory = value);
                      _loadMaterials();
                    },
                  ),
                ),
              ],
            ),
          ),

          // Summary cards
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: _SummaryCard(
                    title: 'Total Items',
                    value: issuedMaterials.length.toString(),
                    icon: Icons.inventory,
                    color: AppConstants.primaryColor,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _SummaryCard(
                    title: 'Total Value',
                    value: '\$${totalValue.toStringAsFixed(2)}',
                    icon: Icons.attach_money,
                    color: AppConstants.successColor,
                  ),
                ),
              ],
            ),
          ),

          // Materials list
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _materials.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey),
                            SizedBox(height: 16),
                            Text('No materials found', style: TextStyle(color: Colors.grey)),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadMaterials,
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _materials.length,
                          itemBuilder: (context, index) {
                            return _MaterialCard(
                              material: _materials[index],
                              canRemove: canRemoveMaterials,
                              onUpdate: _loadMaterials,
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: canManageMaterials
          ? FloatingActionButton.extended(
              onPressed: () => _showIssueMaterialSheet(context),
              backgroundColor: AppConstants.primaryColor,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Issue Material'),
            )
          : null,
    );
  }

  void _showIssueMaterialSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => _IssueMaterialSheet(onIssued: _loadMaterials),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
                Text(title, style: TextStyle(color: Colors.grey.shade600)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MaterialCard extends StatelessWidget {
  final MaterialIssue material;
  final bool canRemove;
  final VoidCallback onUpdate;

  const _MaterialCard({
    required this.material,
    required this.canRemove,
    required this.onUpdate,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: material.category.color.withOpacity(0.2),
          child: Icon(material.category.icon, color: material.category.color),
        ),
        title: Text(material.itemName, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('To: ${material.employeeName}'),
            if (material.totalValue != null)
              Text('Value: \$${material.totalValue!.toStringAsFixed(2)}'),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: _getStatusColor(material.status).withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            material.status.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: _getStatusColor(material.status),
            ),
          ),
        ),
        onTap: () => _showActions(context),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'issued':
        return AppConstants.successColor;
      case 'returned':
        return AppConstants.primaryColor;
      case 'damaged':
        return AppConstants.errorColor;
      default:
        return Colors.grey;
    }
  }

  void _showActions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('View Details'),
              onTap: () {
                Navigator.pop(ctx);
                _showDetails(context);
              },
            ),
            if (material.status == 'issued')
              ListTile(
                leading: const Icon(Icons.assignment_return, color: AppConstants.primaryColor),
                title: const Text('Mark as Returned'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final materialService = Provider.of<MaterialService>(context, listen: false);
                  final authService = Provider.of<AuthService>(context, listen: false);
                  if (authService.currentEmployee != null) {
                    await materialService.updateMaterialStatus(
                      material.id,
                      'returned',
                      authService.currentEmployee!,
                    );
                    onUpdate();
                  }
                },
              ),
            if (canRemove)
              ListTile(
                leading: const Icon(Icons.delete, color: AppConstants.errorColor),
                title: const Text('Delete', style: TextStyle(color: AppConstants.errorColor)),
                onTap: () async {
                  Navigator.pop(ctx);
                  final materialService = Provider.of<MaterialService>(context, listen: false);
                  final authService = Provider.of<AuthService>(context, listen: false);
                  if (authService.currentEmployee != null) {
                    await materialService.deleteMaterial(
                      material.id,
                      authService.currentEmployee!,
                    );
                    onUpdate();
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showDetails(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(material.itemName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DetailRow('Category', material.category.displayName),
            _DetailRow('Quantity', '${material.quantity} ${material.unit}'),
            _DetailRow('Issued To', material.employeeName),
            _DetailRow('Status', material.status),
            if (material.serialNumber != null)
              _DetailRow('Serial No', material.serialNumber!),
            if (material.notes != null)
              _DetailRow('Notes', material.notes!),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

class _IssueMaterialSheet extends StatefulWidget {
  final VoidCallback onIssued;

  const _IssueMaterialSheet({required this.onIssued});

  @override
  State<_IssueMaterialSheet> createState() => _IssueMaterialSheetState();
}

class _IssueMaterialSheetState extends State<_IssueMaterialSheet> {
  final _formKey = GlobalKey<FormState>();
  final _itemNameController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _unitPriceController = TextEditingController();
  final _notesController = TextEditingController();
  
  String? _selectedEmployeeId;
  String? _selectedEmployeeName;
  MaterialCategory _selectedCategory = MaterialCategory.other;
  List<Employee> _employees = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadEmployees();
  }

  Future<void> _loadEmployees() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('employees')
          .where('isActive', isEqualTo: true)
          .get();
      
      setState(() {
        _employees = snapshot.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return Employee.fromJson(data);
        }).toList();
      });
    } catch (e) {
      // Handle error silently
    }
  }

  Future<void> _issueMaterial() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedEmployeeId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an employee')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final materialService = Provider.of<MaterialService>(context, listen: false);
      final authService = Provider.of<AuthService>(context, listen: false);
      
      await materialService.issueMaterial(
        employeeId: _selectedEmployeeId!,
        employeeName: _selectedEmployeeName!,
        itemName: _itemNameController.text,
        quantity: int.parse(_quantityController.text),
        category: _selectedCategory,
        issuedBy: authService.currentEmployee!,
        unitPrice: _unitPriceController.text.isNotEmpty 
            ? double.parse(_unitPriceController.text) 
            : null,
        notes: _notesController.text.isNotEmpty ? _notesController.text : null,
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Material issued successfully'),
            backgroundColor: AppConstants.successColor,
          ),
        );
        widget.onIssued();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to issue material: $e'),
            backgroundColor: AppConstants.errorColor,
          ),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Issue Material',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              
              // Employee dropdown
              DropdownButtonFormField<String>(
                value: _selectedEmployeeId,
                decoration: const InputDecoration(
                  labelText: 'Employee',
                  border: OutlineInputBorder(),
                ),
                items: _employees.map((emp) {
                  return DropdownMenuItem(
                    value: emp.id,
                    child: Text('${emp.name} (${emp.displayId})'),
                  );
                }).toList(),
                onChanged: (value) {
                  final emp = _employees.firstWhere((e) => e.id == value);
                  setState(() {
                    _selectedEmployeeId = value;
                    _selectedEmployeeName = emp.name;
                  });
                },
              ),
              const SizedBox(height: 12),
              
              // Item name
              TextFormField(
                controller: _itemNameController,
                decoration: const InputDecoration(
                  labelText: 'Item Name',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              
              // Category
              DropdownButtonFormField<MaterialCategory>(
                value: _selectedCategory,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                ),
                items: MaterialCategory.values.map((cat) {
                  return DropdownMenuItem(
                    value: cat,
                    child: Text(cat.displayName),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() => _selectedCategory = value!);
                },
              ),
              const SizedBox(height: 12),
              
              // Quantity and price row
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _quantityController,
                      decoration: const InputDecoration(
                        labelText: 'Quantity',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _unitPriceController,
                      decoration: const InputDecoration(
                        labelText: 'Unit Price (\$)',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              
              // Notes
              TextFormField(
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              
              // Submit button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _issueMaterial,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Issue Material'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _itemNameController.dispose();
    _quantityController.dispose();
    _unitPriceController.dispose();
    _notesController.dispose();
    super.dispose();
  }
}
