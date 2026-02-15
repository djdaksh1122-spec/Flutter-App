import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/employee.dart';
import '../../services/auth_service.dart';
import '../../services/employee_service.dart';
import '../../services/role_service.dart';
import '../../utils/constants.dart';

class EmployeeManagementScreen extends StatefulWidget {
  const EmployeeManagementScreen({super.key});

  @override
  State<EmployeeManagementScreen> createState() =>
      _EmployeeManagementScreenState();
}

class _EmployeeManagementScreenState extends State<EmployeeManagementScreen> {
  List<Employee> _employees = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String? _filterRoleId; // null = All roles

  @override
  void initState() {
    super.initState();
    _loadEmployees();
  }

  Future<void> _loadEmployees() async {
    setState(() => _isLoading = true);
    final employeeService = Provider.of<EmployeeService>(
      context,
      listen: false,
    );
    final employees = await employeeService.getAllEmployees();
    setState(() {
      _employees = employees;
      _isLoading = false;
    });
  }

  List<Employee> get _filteredEmployees {
    return _employees.where((e) {
      final matchesSearch =
          _searchQuery.isEmpty ||
          e.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          e.email.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          (e.employeeCode?.toLowerCase().contains(_searchQuery.toLowerCase()) ??
              false);
      final matchesRole = _filterRoleId == null || e.role == _filterRoleId;
      return matchesSearch && matchesRole;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    final canManage = authService.canManageEmployees;
    final roleService = Provider.of<RoleService>(context);

    final roleOptions = roleService.roles
        .map((r) => MapEntry(r.id, r.name))
        .toList();

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: AppConstants.primaryColor,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(24),
                bottomRight: Radius.circular(24),
              ),
            ),
            child: Column(
              children: [
                // Search bar
                TextField(
                  decoration: InputDecoration(
                    hintText: 'Search employees...',
                    prefixIcon: const Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v),
                ),
                const SizedBox(height: 12),
                // Filter chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: const Text('All'),
                          selected: _filterRoleId == null,
                          onSelected: (_) =>
                              setState(() => _filterRoleId = null),
                          backgroundColor: Colors.white.withOpacity(0.3),
                          selectedColor: const Color.fromARGB(
                            255,
                            255,
                            255,
                            255,
                          ),
                          labelStyle: TextStyle(
                            color: _filterRoleId == null
                                ? AppConstants.primaryColor
                                : Colors.grey.shade700,
                          ),
                        ),
                      ),
                      ...roleOptions.map((entry) {
                        final roleId = entry.key;
                        final roleLabel = entry.value;
                        final isSelected = _filterRoleId == roleId;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(roleLabel),
                            selected: isSelected,
                            onSelected: (_) =>
                                setState(() => _filterRoleId = roleId),
                            backgroundColor: Colors.white.withOpacity(0.3),
                            selectedColor: const Color.fromARGB(
                              255,
                              255,
                              255,
                              255,
                            ),
                            labelStyle: TextStyle(
                              color: isSelected
                                  ? AppConstants.primaryColor
                                  : Colors.grey.shade700,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredEmployees.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.people_outline,
                          size: 64,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(height: 16),
                        const Text('No employees found'),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadEmployees,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _filteredEmployees.length,
                      itemBuilder: (context, index) {
                        final employee = _filteredEmployees[index];
                        return _EmployeeCard(
                          employee: employee,
                          canManage: canManage,
                          onTap: () => _showEmployeeDetails(employee),
                          onEdit: canManage
                              ? () => _showEditDialog(employee)
                              : null,
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: _showAddEmployeeDialog,
              icon: const Icon(Icons.person_add),
              label: const Text('Add Employee'),
              backgroundColor: AppConstants.primaryColor,
              foregroundColor: Colors.white,
            )
          : null,
    );
  }

  void _showEmployeeDetails(Employee employee) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            EmployeeDetailScreen(employee: employee, onUpdate: _loadEmployees),
      ),
    );
  }

  void _showEditDialog(Employee employee) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            EditEmployeeScreen(employee: employee, onSave: _loadEmployees),
      ),
    );
  }

  void _showAddEmployeeDialog() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddEmployeeScreen(onSave: _loadEmployees),
      ),
    );
  }
}

class _EmployeeCard extends StatelessWidget {
  final Employee employee;
  final bool canManage;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  const _EmployeeCard({
    required this.employee,
    required this.canManage,
    required this.onTap,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final roleService = Provider.of<RoleService>(context, listen: false);
    final roleName = roleService.getRole(employee.role)?.name ?? employee.role;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: AppConstants.primaryColor.withOpacity(0.1),
                backgroundImage: employee.profileImageUrl != null
                    ? NetworkImage(employee.profileImageUrl!)
                    : null,
                child: employee.profileImageUrl == null
                    ? Text(
                        employee.initials,
                        style: const TextStyle(
                          color: AppConstants.primaryColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          employee.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _getRoleColor(
                              employee.role,
                            ).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            roleName.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: _getRoleColor(employee.role),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      employee.displayId,
                      style: TextStyle(
                        color: AppConstants.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      '${employee.department ?? 'No Dept'} • ${employee.branch}',
                      style: TextStyle(
                        color: AppConstants.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (!employee.isActive)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppConstants.errorColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'INACTIVE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppConstants.errorColor,
                    ),
                  ),
                ),
              if (canManage && onEdit != null)
                IconButton(
                  icon: const Icon(
                    Icons.edit,
                    color: AppConstants.primaryColor,
                  ),
                  onPressed: onEdit,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getRoleColor(String role) {
    switch (role.trim().toLowerCase()) {
      case 'admin':
        return Colors.purple;
      case 'hr':
        return Colors.orange;
      case 'manager':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }
}

// Employee Detail Screen
class EmployeeDetailScreen extends StatelessWidget {
  final Employee employee;
  final VoidCallback onUpdate;

  const EmployeeDetailScreen({
    super.key,
    required this.employee,
    required this.onUpdate,
  });

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    final canManage = authService.canManageEmployees;
    final roleService = Provider.of<RoleService>(context, listen: false);
    final roleName = roleService.getRole(employee.role)?.name ?? employee.role;

    return Scaffold(
      backgroundColor: AppConstants.backgroundColor,
      appBar: AppBar(
        title: const Text('Employee Details'),
        backgroundColor: AppConstants.primaryColor,
        foregroundColor: Colors.white,
        actions: [
          if (canManage)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => EditEmployeeScreen(
                      employee: employee,
                      onSave: () {
                        onUpdate();
                        Navigator.pop(context);
                      },
                    ),
                  ),
                );
              },
            ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Header with photo
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: AppConstants.primaryColor,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(32),
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor: Colors.white,
                    backgroundImage: employee.profileImageUrl != null
                        ? NetworkImage(employee.profileImageUrl!)
                        : null,
                    child: employee.profileImageUrl == null
                        ? Text(
                            employee.initials,
                            style: const TextStyle(
                              color: AppConstants.primaryColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 32,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    employee.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    employee.designation ?? roleName.toUpperCase(),
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: employee.isActive
                          ? AppConstants.successColor
                          : AppConstants.errorColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      employee.isActive ? 'ACTIVE' : 'INACTIVE',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Details sections
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _DetailSection(
                    title: 'Basic Information',
                    icon: Icons.person,
                    items: [
                      _DetailItem('Employee ID', employee.displayId),
                      _DetailItem('Email', employee.email),
                      _DetailItem('Phone', employee.phone),
                      _DetailItem('Gender', employee.gender ?? 'Not specified'),
                      _DetailItem(
                        'Date of Birth',
                        employee.dateOfBirth != null
                            ? '${employee.dateOfBirth!.day}/${employee.dateOfBirth!.month}/${employee.dateOfBirth!.year}'
                            : 'Not specified',
                      ),
                      _DetailItem(
                        'Blood Group',
                        employee.bloodGroup ?? 'Not specified',
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _DetailSection(
                    title: 'Work Information',
                    icon: Icons.work,
                    items: [
                      _DetailItem(
                        'Department',
                        employee.department ?? 'Not assigned',
                      ),
                      _DetailItem(
                        'Designation',
                        employee.designation ?? 'Not assigned',
                      ),
                      _DetailItem('Branch', employee.branch),
                      _DetailItem('Role', roleName.toUpperCase()),
                      _DetailItem(
                        'Joining Date',
                        employee.joiningDate != null
                            ? '${employee.joiningDate!.day}/${employee.joiningDate!.month}/${employee.joiningDate!.year}'
                            : 'Not specified',
                      ),
                      if (canManage)
                        _DetailItem(
                          'Basic Salary',
                          '₹${employee.basicSalary?.toStringAsFixed(0) ?? 'Not set'}',
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _DetailSection(
                    title: 'Contact & Address',
                    icon: Icons.location_on,
                    items: [
                      _DetailItem(
                        'Address',
                        employee.address ?? 'Not specified',
                      ),
                      _DetailItem(
                        'Emergency Contact',
                        employee.emergencyContact ?? 'Not specified',
                      ),
                    ],
                  ),
                  if (canManage) ...[
                    const SizedBox(height: 16),
                    _DetailSection(
                      title: 'Bank & ID Details',
                      icon: Icons.account_balance,
                      items: [
                        _DetailItem(
                          'Bank Name',
                          employee.bankName ?? 'Not specified',
                        ),
                        _DetailItem(
                          'Account No',
                          employee.bankAccountNumber ?? 'Not specified',
                        ),
                        _DetailItem(
                          'IFSC Code',
                          employee.ifscCode ?? 'Not specified',
                        ),
                        _DetailItem(
                          'PAN Number',
                          employee.panNumber ?? 'Not specified',
                        ),
                        _DetailItem(
                          'Aadhar Number',
                          employee.aadharNumber ?? 'Not specified',
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (canManage) ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _resetPassword(context),
                            icon: const Icon(Icons.lock_reset),
                            label: const Text('Reset Password'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _toggleStatus(context),
                            icon: Icon(
                              employee.isActive
                                  ? Icons.block
                                  : Icons.check_circle,
                            ),
                            label: Text(
                              employee.isActive ? 'Deactivate' : 'Activate',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: employee.isActive
                                  ? AppConstants.errorColor
                                  : AppConstants.successColor,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _resetPassword(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Password'),
        content: Text('Send password reset email to ${employee.email}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final employeeService = Provider.of<EmployeeService>(
        context,
        listen: false,
      );
      final success = await employeeService.resetEmployeePassword(
        employee.email,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success ? 'Password reset email sent!' : 'Failed to send email',
            ),
            backgroundColor: success
                ? AppConstants.successColor
                : AppConstants.errorColor,
          ),
        );
      }
    }
  }

  void _toggleStatus(BuildContext context) async {
    final action = employee.isActive ? 'deactivate' : 'activate';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          '${action.substring(0, 1).toUpperCase()}${action.substring(1)} Employee',
        ),
        content: Text('Are you sure you want to $action ${employee.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: employee.isActive
                  ? AppConstants.errorColor
                  : AppConstants.successColor,
            ),
            child: Text(action.toUpperCase()),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final employeeService = Provider.of<EmployeeService>(
        context,
        listen: false,
      );
      final success = employee.isActive
          ? await employeeService.deactivateEmployee(employee.id)
          : await employeeService.activateEmployee(employee.id);
      if (success) {
        onUpdate();
        if (context.mounted) Navigator.pop(context);
      }
    }
  }
}

class _DetailSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<_DetailItem> items;

  const _DetailSection({
    required this.title,
    required this.icon,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppConstants.primaryColor),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.primaryColor,
                  ),
                ),
              ],
            ),
            const Divider(),
            ...items.map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 120,
                      child: Text(
                        item.label,
                        style: TextStyle(
                          color: AppConstants.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        item.value,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailItem {
  final String label;
  final String value;
  _DetailItem(this.label, this.value);
}

// Add Employee Screen
class AddEmployeeScreen extends StatefulWidget {
  final VoidCallback onSave;
  const AddEmployeeScreen({super.key, required this.onSave});

  @override
  State<AddEmployeeScreen> createState() => _AddEmployeeScreenState();
}

class _AddEmployeeScreenState extends State<AddEmployeeScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // Form fields
  String _name = '';
  String _email = '';
  String _password = '';
  String _phone = '';
  String _branch = '';
  String _role = 'employee';
  String? _department;
  String? _designation;
  double? _basicSalary;
  String? _address;
  String? _gender;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add New Employee'),
        backgroundColor: AppConstants.primaryColor,
        foregroundColor: Colors.white,
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Basic Information',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Full Name *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            v?.isEmpty == true ? 'Required' : null,
                        onSaved: (v) => _name = v ?? '',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Email *',
                          border: OutlineInputBorder(),
                        ),
                        keyboardType: TextInputType.emailAddress,
                        validator: (v) =>
                            v?.isEmpty == true ? 'Required' : null,
                        onSaved: (v) => _email = v ?? '',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Password *',
                          border: OutlineInputBorder(),
                        ),
                        obscureText: true,
                        validator: (v) =>
                            (v?.length ?? 0) < 6 ? 'Min 6 characters' : null,
                        onSaved: (v) => _password = v ?? '',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Phone *',
                          border: OutlineInputBorder(),
                        ),
                        keyboardType: TextInputType.phone,
                        validator: (v) =>
                            v?.isEmpty == true ? 'Required' : null,
                        onSaved: (v) => _phone = v ?? '',
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        decoration: const InputDecoration(
                          labelText: 'Gender',
                          border: OutlineInputBorder(),
                        ),
                        items: ['Male', 'Female', 'Other']
                            .map(
                              (g) => DropdownMenuItem(value: g, child: Text(g)),
                            )
                            .toList(),
                        onChanged: (v) => _gender = v,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Work Information',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        decoration: const InputDecoration(
                          labelText: 'Role *',
                          border: OutlineInputBorder(),
                        ),
                        initialValue: _role,
                        items: (() {
                          final roleService = Provider.of<RoleService>(
                            context,
                            listen: false,
                          );
                          final baseOptions = roleService.roles.isNotEmpty
                              ? roleService.roles
                                    .map((r) => MapEntry(r.id, r.name))
                                    .toList()
                              : const <MapEntry<String, String>>[
                                  MapEntry('employee', 'Employee'),
                                ];

                          final hasCurrent = baseOptions.any(
                            (e) => e.key == _role,
                          );
                          final options = hasCurrent
                              ? baseOptions
                              : [
                                  MapEntry(_role, 'Unknown Role'),
                                  ...baseOptions,
                                ];

                          return options
                              .map(
                                (e) => DropdownMenuItem(
                                  value: e.key,
                                  child: Text(e.value.toUpperCase()),
                                ),
                              )
                              .toList();
                        })(),
                        onChanged: (v) =>
                            setState(() => _role = v ?? 'employee'),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Branch *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            v?.isEmpty == true ? 'Required' : null,
                        onSaved: (v) => _branch = v ?? '',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Department',
                          border: OutlineInputBorder(),
                        ),
                        onSaved: (v) => _department = v,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Designation',
                          border: OutlineInputBorder(),
                        ),
                        onSaved: (v) => _designation = v,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Basic Salary',
                          border: OutlineInputBorder(),
                          prefixText: '₹ ',
                        ),
                        keyboardType: TextInputType.number,
                        onSaved: (v) => _basicSalary = double.tryParse(v ?? ''),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Address',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Full Address',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 3,
                        onSaved: (v) => _address = v,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _saveEmployee,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          'Create Employee',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveEmployee() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    setState(() => _isLoading = true);

    final employeeService = Provider.of<EmployeeService>(
      context,
      listen: false,
    );
    final result = await employeeService.createEmployee(
      email: _email,
      password: _password,
      name: _name,
      phone: _phone.startsWith('+') ? _phone : '+91$_phone',
      branch: _branch,
      role: _role,
      department: _department,
      designation: _designation,
      basicSalary: _basicSalary,
      address: _address,
      gender: _gender,
      joiningDate: DateTime.now(),
    );

    setState(() => _isLoading = false);

    if (result != null) {
      widget.onSave();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Employee created successfully!'),
            backgroundColor: AppConstants.successColor,
          ),
        );
        if (mounted) {
          Navigator.pop(context);
        }
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(employeeService.error ?? 'Error creating employee'),
            backgroundColor: AppConstants.errorColor,
          ),
        );
      }
    }
  }
}

// Edit Employee Screen
class EditEmployeeScreen extends StatefulWidget {
  final Employee employee;
  final VoidCallback onSave;
  const EditEmployeeScreen({
    super.key,
    required this.employee,
    required this.onSave,
  });

  @override
  State<EditEmployeeScreen> createState() => _EditEmployeeScreenState();
}

class _EditEmployeeScreenState extends State<EditEmployeeScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late TextEditingController _branchController;
  late TextEditingController _departmentController;
  late TextEditingController _designationController;
  late TextEditingController _salaryController;
  late TextEditingController _addressController;
  late String _role;
  String? _gender;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.employee.name);
    _phoneController = TextEditingController(text: widget.employee.phone);
    _branchController = TextEditingController(text: widget.employee.branch);
    _departmentController = TextEditingController(
      text: widget.employee.department ?? '',
    );
    _designationController = TextEditingController(
      text: widget.employee.designation ?? '',
    );
    _salaryController = TextEditingController(
      text: widget.employee.basicSalary?.toString() ?? '',
    );
    _addressController = TextEditingController(
      text: widget.employee.address ?? '',
    );
    _role = widget.employee.role;
    _gender = widget.employee.gender;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Employee'),
        backgroundColor: AppConstants.primaryColor,
        foregroundColor: Colors.white,
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            v?.isEmpty == true ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _phoneController,
                        decoration: const InputDecoration(
                          labelText: 'Phone',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        decoration: const InputDecoration(
                          labelText: 'Role',
                          border: OutlineInputBorder(),
                        ),
                        initialValue: _role,
                        items: (() {
                          final roleService = Provider.of<RoleService>(
                            context,
                            listen: false,
                          );
                          final baseOptions = roleService.roles.isNotEmpty
                              ? roleService.roles
                                    .map((r) => MapEntry(r.id, r.name))
                                    .toList()
                              : const <MapEntry<String, String>>[
                                  MapEntry('employee', 'Employee'),
                                ];

                          final hasCurrent = baseOptions.any(
                            (e) => e.key == _role,
                          );
                          final options = hasCurrent
                              ? baseOptions
                              : [
                                  MapEntry(_role, 'Unknown Role'),
                                  ...baseOptions,
                                ];

                          return options
                              .map(
                                (e) => DropdownMenuItem(
                                  value: e.key,
                                  child: Text(e.value.toUpperCase()),
                                ),
                              )
                              .toList();
                        })(),
                        onChanged: (v) =>
                            setState(() => _role = v ?? 'employee'),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _branchController,
                        decoration: const InputDecoration(
                          labelText: 'Branch',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _departmentController,
                        decoration: const InputDecoration(
                          labelText: 'Department',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _designationController,
                        decoration: const InputDecoration(
                          labelText: 'Designation',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _salaryController,
                        decoration: const InputDecoration(
                          labelText: 'Basic Salary',
                          border: OutlineInputBorder(),
                          prefixText: '₹ ',
                        ),
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _addressController,
                        decoration: const InputDecoration(
                          labelText: 'Address',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 3,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _updateEmployee,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                          'Save Changes',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _updateEmployee() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final employeeService = Provider.of<EmployeeService>(
      context,
      listen: false,
    );
    final success = await employeeService.updateEmployee(
      employeeId: widget.employee.id,
      name: _nameController.text,
      phone: _phoneController.text,
      branch: _branchController.text,
      role: _role,
      department: _departmentController.text.isEmpty
          ? null
          : _departmentController.text,
      designation: _designationController.text.isEmpty
          ? null
          : _designationController.text,
      basicSalary: double.tryParse(_salaryController.text),
      address: _addressController.text.isEmpty ? null : _addressController.text,
    );

    setState(() => _isLoading = false);

    if (success) {
      widget.onSave();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Employee updated successfully!'),
            backgroundColor: AppConstants.successColor,
          ),
        );
        Navigator.pop(context);
      }
    }
  }
}
