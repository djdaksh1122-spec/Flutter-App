import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/role.dart';
import '../../services/auth_service.dart';
import '../../services/role_service.dart';
import '../../utils/constants.dart';

class RoleManagementScreen extends StatefulWidget {
  const RoleManagementScreen({super.key});

  @override
  State<RoleManagementScreen> createState() => _RoleManagementScreenState();
}

class _RoleManagementScreenState extends State<RoleManagementScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      Provider.of<RoleService>(context, listen: false).initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    final canManageRoles = authService.hasAnyPermission(const [
      AppPermissions.manageRoles,
      AppPermissions.manageSystem,
    ]);
    final canManageSystem = authService.hasPermission(AppPermissions.manageSystem);

    return Consumer<RoleService>(
      builder: (context, roleService, _) {
        Widget content;
        if (roleService.isLoading) {
          content = const Center(child: CircularProgressIndicator());
        } else if (roleService.roles.isEmpty) {
          content = const Center(child: Text('No roles available'));
        } else {
          content = ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: roleService.roles.length,
            itemBuilder: (context, index) {
              final role = roleService.roles[index];
              return _RoleCard(
                role: role,
                canManage: canManageRoles,
                canManageSystem: canManageSystem,
              );
            },
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Manage Roles'),
            backgroundColor: AppConstants.primaryColor,
            foregroundColor: Colors.white,
            actions: [
              if (roleService.isSyncing)
                const Padding(
                  padding: EdgeInsets.only(right: 12),
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Sync roles',
                onPressed: roleService.isSyncing
                    ? null
                    : () => roleService.syncRoles(reloadAfter: true),
                icon: const Icon(Icons.sync),
              ),
            ],
          ),
          body: roleService.isLoading
              ? content
              : Column(
                  children: [
                    if (roleService.error != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        color: AppConstants.errorColor.withOpacity(0.12),
                        child: Text(
                          roleService.error!,
                          style: const TextStyle(color: AppConstants.errorColor),
                        ),
                      ),
                    Expanded(child: content),
                  ],
                ),
          floatingActionButton: canManageRoles
              ? FloatingActionButton(
                  onPressed: () => _showAddRoleDialog(context),
                  backgroundColor: AppConstants.primaryColor,
                  child: const Icon(Icons.add),
                )
              : null,
        );
      },
    );
  }

  void _showAddRoleDialog(BuildContext context) {
    final authService = Provider.of<AuthService>(context, listen: false);
    final showSystemPermissions = authService.hasPermission(
      AppPermissions.manageSystem,
    );

    showDialog(
      context: context,
      builder: (context) => _AddRoleDialog(
        showSystemPermissions: showSystemPermissions,
        onAdd: (name, description, permissions) {
          Provider.of<RoleService>(context, listen: false).createRole(
            name: name,
            description: description,
            permissions: permissions,
          );
        },
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final AppRole role;
  final bool canManage;
  final bool canManageSystem;

  const _RoleCard({
    required this.role,
    required this.canManage,
    required this.canManageSystem,
  });

  static const _deleteTextStyle = TextStyle(color: Colors.red);

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        role.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        role.description,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (canManage && (role.isCustom || canManageSystem))
                  PopupMenuButton<_RoleMenuAction>(
                    onSelected: (action) {
                      switch (action) {
                        case _RoleMenuAction.edit:
                          _showEditDialog(context);
                          break;
                        case _RoleMenuAction.delete:
                          _showDeleteConfirmation(context);
                          break;
                      }
                    },
                    itemBuilder: (context) {
                      final items = <PopupMenuEntry<_RoleMenuAction>>[
                        const PopupMenuItem(
                          value: _RoleMenuAction.edit,
                          child: Text('Edit'),
                        ),
                      ];

                      if (role.isCustom) {
                        items.add(
                          const PopupMenuItem(
                            value: _RoleMenuAction.delete,
                            child: Text('Delete', style: _deleteTextStyle),
                          ),
                        );
                      }

                      return items;
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: role.permissions.map((permission) {
                return Chip(
                  label: Text(
                    AppPermissions.getPermissionLabel(permission),
                    style: const TextStyle(fontSize: 12),
                  ),
                  backgroundColor: AppConstants.primaryColor.withOpacity(0.2),
                  labelStyle: const TextStyle(color: AppConstants.primaryColor),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => _EditRoleDialog(
        role: role,
        showSystemPermissions: canManageSystem,
        onUpdate: (name, description, permissions) {
          Provider.of<RoleService>(context, listen: false).updateRole(
            roleId: role.id,
            name: name,
            description: description,
            permissions: permissions,
          );
        },
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Role'),
        content: Text('Are you sure you want to delete "${role.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Provider.of<RoleService>(
                context,
                listen: false,
              ).deleteRole(role.id);
              Navigator.pop(context);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

enum _RoleMenuAction { edit, delete }

class _AddRoleDialog extends StatefulWidget {
  final Function(String name, String description, List<String> permissions)
  onAdd;
  final bool showSystemPermissions;

  const _AddRoleDialog({
    required this.onAdd,
    required this.showSystemPermissions,
  });

  @override
  State<_AddRoleDialog> createState() => _AddRoleDialogState();
}

class _AddRoleDialogState extends State<_AddRoleDialog> {
  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  final List<String> _selectedPermissions = [];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _descriptionController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              color: AppConstants.primaryColor,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Add New Role',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      hintText: 'Role Name',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _descriptionController,
                    decoration: InputDecoration(
                      hintText: 'Role Description',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Permissions',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  _buildPermissionSelector(),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _selectedPermissions.isEmpty
                                || _nameController.text.trim().isEmpty
                            ? null
                            : () {
                                widget.onAdd(
                                  _nameController.text.trim(),
                                  _descriptionController.text.trim(),
                                  _selectedPermissions,
                                );
                                Navigator.pop(context);
                              },
                        child: const Text('Create'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionSelector() {
    return Column(
      children: [
        ExpansionTile(
          title: const Text('Attendance Permissions'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _permissionToggle(
                    AppPermissions.viewAttendance,
                    'View Attendance',
                  ),
                  _permissionToggle(
                    AppPermissions.markOwnAttendance,
                    'Mark Own Attendance',
                  ),
                  _permissionToggle(
                    AppPermissions.markOthersAttendance,
                    'Mark Others Attendance',
                  ),
                  _permissionToggle(
                    AppPermissions.viewAttendanceReports,
                    'View Reports',
                  ),
                  _permissionToggle(
                    AppPermissions.editAttendance,
                    'Edit Attendance',
                  ),
                  _permissionToggle(
                    AppPermissions.exportAttendance,
                    'Export Attendance',
                  ),
                ],
              ),
            ),
          ],
        ),
        ExpansionTile(
          title: const Text('Employee Permissions'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _permissionToggle(
                    AppPermissions.viewEmployees,
                    'View Employees',
                  ),
                  _permissionToggle(
                    AppPermissions.addEmployees,
                    'Add Employees',
                  ),
                  _permissionToggle(
                    AppPermissions.editEmployees,
                    'Edit Employees',
                  ),
                  _permissionToggle(
                    AppPermissions.removeEmployees,
                    'Remove Employees',
                  ),
                  _permissionToggle(
                    AppPermissions.viewSensitiveData,
                    'View Sensitive Data',
                  ),
                ],
              ),
            ),
          ],
        ),
        ExpansionTile(
          title: const Text('Salary Permissions'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _permissionToggle(
                    AppPermissions.viewSalary,
                    'View Own Salary',
                  ),
                  _permissionToggle(
                    AppPermissions.viewOthersSalary,
                    'View Others Salary',
                  ),
                  _permissionToggle(
                    AppPermissions.manageSalary,
                    'Manage Salary',
                  ),
                ],
              ),
            ),
          ],
        ),
        ExpansionTile(
          title: const Text('Material Permissions'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _permissionToggle(
                    AppPermissions.viewMaterials,
                    'View Materials',
                  ),
                  _permissionToggle(
                    AppPermissions.addMaterials,
                    'Add Materials',
                  ),
                  _permissionToggle(
                    AppPermissions.manageMaterials,
                    'Manage Materials',
                  ),
                  _permissionToggle(
                    AppPermissions.removeMaterials,
                    'Remove Materials',
                  ),
                ],
              ),
            ),
          ],
        ),
        ExpansionTile(
          title: const Text('Role Permissions'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _permissionToggle(
                    AppPermissions.viewRoles,
                    'View Roles',
                  ),
                  _permissionToggle(
                    AppPermissions.manageRoles,
                    'Manage Roles',
                  ),
                  _permissionToggle(
                    AppPermissions.managePermissions,
                    'Manage Permissions',
                  ),
                ],
              ),
            ),
          ],
        ),
        if (widget.showSystemPermissions)
          ExpansionTile(
            title: const Text('System Permissions'),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _permissionToggle(
                      AppPermissions.viewSystemLogs,
                      'View System Logs',
                    ),
                    _permissionToggle(
                      AppPermissions.manageSystem,
                      'Manage System',
                    ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _permissionToggle(String permission, String label) {
    final selected = _selectedPermissions.contains(permission);
    return FilterChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      backgroundColor: Colors.grey.shade100,
      selectedColor: AppConstants.primaryColor,
      side: BorderSide(
        color: selected ? AppConstants.primaryColor : Colors.grey.shade300,
      ),
      shape: const StadiumBorder(),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : Colors.black87,
      ),
      onSelected: (checked) {
        setState(() {
          if (checked) {
            if (!_selectedPermissions.contains(permission)) {
              _selectedPermissions.add(permission);
            }
          } else {
            _selectedPermissions.remove(permission);
          }
        });
      },
    );
  }
}

class _EditRoleDialog extends StatefulWidget {
  final AppRole role;
  final Function(String name, String description, List<String> permissions)
  onUpdate;
  final bool showSystemPermissions;

  const _EditRoleDialog({
    required this.role,
    required this.onUpdate,
    required this.showSystemPermissions,
  });

  @override
  State<_EditRoleDialog> createState() => _EditRoleDialogState();
}

class _EditRoleDialogState extends State<_EditRoleDialog> {
  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  late List<String> _selectedPermissions;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.role.name);
    _descriptionController = TextEditingController(
      text: widget.role.description,
    );
    _selectedPermissions = List.from(widget.role.permissions);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              color: AppConstants.primaryColor,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Edit Role',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      hintText: 'Role Name',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _descriptionController,
                    decoration: InputDecoration(
                      hintText: 'Role Description',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Permissions',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  _buildPermissionSelector(),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed:
                            _selectedPermissions.isEmpty ||
                                _nameController.text.trim().isEmpty
                            ? null
                            : () {
                                widget.onUpdate(
                                  _nameController.text.trim(),
                                  _descriptionController.text.trim(),
                                  _selectedPermissions,
                                );
                                Navigator.pop(context);
                              },
                        child: const Text('Update'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionSelector() {
    return Column(
      children: [
        ExpansionTile(
          title: const Text('Attendance Permissions'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _permissionToggle(
                    AppPermissions.viewAttendance,
                    'View Attendance',
                  ),
                  _permissionToggle(
                    AppPermissions.markOwnAttendance,
                    'Mark Own Attendance',
                  ),
                  _permissionToggle(
                    AppPermissions.markOthersAttendance,
                    'Mark Others Attendance',
                  ),
                  _permissionToggle(
                    AppPermissions.viewAttendanceReports,
                    'View Reports',
                  ),
                  _permissionToggle(
                    AppPermissions.editAttendance,
                    'Edit Attendance',
                  ),
                  _permissionToggle(
                    AppPermissions.exportAttendance,
                    'Export Attendance',
                  ),
                ],
              ),
            ),
          ],
        ),
        ExpansionTile(
          title: const Text('Employee Permissions'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _permissionToggle(
                    AppPermissions.viewEmployees,
                    'View Employees',
                  ),
                  _permissionToggle(
                    AppPermissions.addEmployees,
                    'Add Employees',
                  ),
                  _permissionToggle(
                    AppPermissions.editEmployees,
                    'Edit Employees',
                  ),
                  _permissionToggle(
                    AppPermissions.removeEmployees,
                    'Remove Employees',
                  ),
                  _permissionToggle(
                    AppPermissions.viewSensitiveData,
                    'View Sensitive Data',
                  ),
                ],
              ),
            ),
          ],
        ),
        ExpansionTile(
          title: const Text('Salary Permissions'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _permissionToggle(
                    AppPermissions.viewSalary,
                    'View Own Salary',
                  ),
                  _permissionToggle(
                    AppPermissions.viewOthersSalary,
                    'View Others Salary',
                  ),
                  _permissionToggle(
                    AppPermissions.manageSalary,
                    'Manage Salary',
                  ),
                ],
              ),
            ),
          ],
        ),
        ExpansionTile(
          title: const Text('Material Permissions'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _permissionToggle(
                    AppPermissions.viewMaterials,
                    'View Materials',
                  ),
                  _permissionToggle(
                    AppPermissions.addMaterials,
                    'Add Materials',
                  ),
                  _permissionToggle(
                    AppPermissions.manageMaterials,
                    'Manage Materials',
                  ),
                  _permissionToggle(
                    AppPermissions.removeMaterials,
                    'Remove Materials',
                  ),
                ],
              ),
            ),
          ],
        ),
        ExpansionTile(
          title: const Text('Role Permissions'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _permissionToggle(
                    AppPermissions.viewRoles,
                    'View Roles',
                  ),
                  _permissionToggle(
                    AppPermissions.manageRoles,
                    'Manage Roles',
                  ),
                  _permissionToggle(
                    AppPermissions.managePermissions,
                    'Manage Permissions',
                  ),
                ],
              ),
            ),
          ],
        ),
        if (widget.showSystemPermissions)
          ExpansionTile(
            title: const Text('System Permissions'),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _permissionToggle(
                      AppPermissions.viewSystemLogs,
                      'View System Logs',
                    ),
                    _permissionToggle(
                      AppPermissions.manageSystem,
                      'Manage System',
                    ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _permissionToggle(String permission, String label) {
    final selected = _selectedPermissions.contains(permission);
    return FilterChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      backgroundColor: Colors.grey.shade100,
      selectedColor: AppConstants.primaryColor,
      side: BorderSide(
        color: selected ? AppConstants.primaryColor : Colors.grey.shade300,
      ),
      shape: const StadiumBorder(),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: selected ? Colors.white : Colors.black87,
      ),
      onSelected: (checked) {
        setState(() {
          if (checked) {
            if (!_selectedPermissions.contains(permission)) {
              _selectedPermissions.add(permission);
            }
          } else {
            _selectedPermissions.remove(permission);
          }
        });
      },
    );
  }
}
