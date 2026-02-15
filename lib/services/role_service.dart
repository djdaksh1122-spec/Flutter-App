import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import 'dart:async';
import '../models/role.dart';
import '../utils/constants.dart';
import 'local_database_service.dart';
import 'connectivity_service.dart';

class RoleService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final LocalDatabaseService _localDb;
  final ConnectivityService _connectivityService;
  final Uuid _uuid = const Uuid();

  static const String _pendingRoleDeletesKey = 'pendingRoleDeletes';

  bool _isLoading = false;
  String? _error;
  List<AppRole> _roles = [];
  bool _isSyncing = false;
  DateTime? _lastAutoSyncAt;
  bool _connectivityListenerAttached = false;

  bool get isLoading => _isLoading;
  String? get error => _error;
  List<AppRole> get roles => _roles;
  bool get isSyncing => _isSyncing;

  RoleService({
    required LocalDatabaseService localDb,
    required ConnectivityService connectivityService,
  }) : _localDb = localDb,
       _connectivityService = connectivityService;

  void _onConnectivityChanged() {
    // In SMS mode we still have internet (just weak), so try to sync.
    if (_connectivityService.isOffline) return;

    // Avoid hammering Firestore on flappy connections.
    final now = DateTime.now();
    if (_lastAutoSyncAt != null &&
        now.difference(_lastAutoSyncAt!) < const Duration(seconds: 10)) {
      return;
    }
    _lastAutoSyncAt = now;

    unawaited(syncRoles(reloadAfter: _roles.isNotEmpty));
  }

  /// Initialize roles from Firestore and local cache
  Future<void> initialize() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Ensure we have the latest network status (online/offline/sms).
      await _connectivityService.refreshStatus(forceProbe: true);

      // Start listening so offline changes sync once internet is back.
      if (!_connectivityListenerAttached) {
        _connectivityService.addListener(_onConnectivityChanged);
        _connectivityListenerAttached = true;
      }

      // Ensure core system roles exist locally (and remotely if connected).
      // This avoids hardcoded fallbacks in UI and keeps permission mapping stable offline.
      await _ensureSystemRolesExist();

      // First, push any pending offline changes (including deletes).
      await syncRoles(reloadAfter: false);

      // Load from Firebase if connected (online OR sms mode).
      if (!_connectivityService.isOffline) {
        await _loadRolesFromFirebase();
      } else {
        // Load from local cache if offline
        _roles = _localDb.getAllRoles();
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = 'Error initializing roles: $e';
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Load roles from Firebase and cache locally
  Future<void> _loadRolesFromFirebase() async {
    try {
      final snapshot = await _firestore
          .collection('roles')
          .get()
          .timeout(AppConstants.connectionTimeout);
      _roles = snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return AppRole.fromJson(data);
      }).toList();

      // Sort by priority
      _roles.sort((a, b) => b.priority.compareTo(a.priority));

      // Cache locally
      for (final role in _roles) {
        await _localDb.saveRole(role);
      }

      // If there are pending deletes, ensure UI doesn't resurrect them.
      final pendingDeletes = _getPendingRoleDeletes();
      if (pendingDeletes.isNotEmpty) {
        _roles = _roles.where((r) => !pendingDeletes.contains(r.id)).toList();
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('RoleService: Error loading roles from Firebase: $e');
      }
      // Fallback to local cache
      _roles = _localDb.getAllRoles();
    }
  }

  Future<void> _ensureSystemRolesExist() async {
    // Use fixed IDs for system roles so existing employee docs using role="admin"/"hr"/... keep working.
    final now = DateTime.now();

    final systemRoles = <AppRole>[
      AppRole(
        id: 'admin',
        name: 'Admin',
        description: 'Full system access',
        permissions: AppPermissions.getAllPermissions(),
        createdAt: now,
        isCustom: false,
        priority: 100,
      ),
      AppRole(
        id: 'hr',
        name: 'HR',
        description: 'Human resources',
        permissions: const [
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
        ],
        createdAt: now,
        isCustom: false,
        priority: 70,
      ),
      AppRole(
        id: 'manager',
        name: 'Manager',
        description: 'Operations manager',
        permissions: const [
          AppPermissions.viewAttendance,
          AppPermissions.viewAttendanceReports,
          AppPermissions.markOthersAttendance,
          AppPermissions.viewMaterials,
          AppPermissions.addMaterials,
          AppPermissions.manageMaterials,
          AppPermissions.removeMaterials,
        ],
        createdAt: now,
        isCustom: false,
        priority: 50,
      ),
      AppRole(
        id: 'employee',
        name: 'Employee',
        description: 'Standard employee',
        permissions: const [
          AppPermissions.markOwnAttendance,
          AppPermissions.viewAttendance,
        ],
        createdAt: now,
        isCustom: false,
        priority: 10,
      ),
    ];

    for (final role in systemRoles) {
      // Cache locally only if missing (avoid overwriting customized cached roles).
      if (_localDb.getRole(role.id) == null) {
        await _localDb.saveRole(role);
      }

      // Create remotely only if missing (do not overwrite admin-defined permissions).
      if (_connectivityService.isOffline) {
        continue;
      }
      try {
        final doc = await _firestore
            .collection('roles')
            .doc(role.id)
            .get()
            .timeout(AppConstants.connectionTimeout);
        if (!doc.exists) {
          await _firestore
              .collection('roles')
              .doc(role.id)
              .set(role.toJson())
              .timeout(AppConstants.connectionTimeout);
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('RoleService: Error ensuring system role ${role.id}: $e');
        }
      }
    }
  }

  /// Create a new role
  Future<AppRole?> createRole({
    required String name,
    required String description,
    required List<String> permissions,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final role = AppRole(
        id: _uuid.v4(),
        name: name,
        description: description,
        permissions: permissions,
        createdAt: DateTime.now(),
        isCustom: true,
        priority: 0,
      );

      // Save to local cache first
      await _localDb.saveRole(role);

      _roles.add(role);
      _roles.sort((a, b) => b.priority.compareTo(a.priority));

      // Try to sync immediately if we have any connectivity (online OR sms).
      if (!_connectivityService.isOffline) {
        unawaited(syncRoles(reloadAfter: false));
      }

      _isLoading = false;
      notifyListeners();
      return role;
    } catch (e) {
      _isLoading = false;
      _error = 'Error creating role: $e';
      notifyListeners();
      return null;
    }
  }

  /// Update an existing role
  Future<AppRole?> updateRole({
    required String roleId,
    String? name,
    String? description,
    List<String>? permissions,
    int? priority,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final existingRole = _roles.firstWhere(
        (r) => r.id == roleId,
        orElse: () => throw Exception('Role not found'),
      );

      final updatedRole = existingRole.copyWith(
        name: name,
        description: description,
        permissions: permissions,
        priority: priority,
        updatedAt: DateTime.now(),
      );

      // Update local cache
      await _localDb.saveRole(updatedRole);

      // Update in memory
      _roles = _roles.map((r) => r.id == roleId ? updatedRole : r).toList();
      _roles.sort((a, b) => b.priority.compareTo(a.priority));

      // Try to sync immediately if connected.
      if (!_connectivityService.isOffline) {
        unawaited(syncRoles(reloadAfter: false));
      }

      _isLoading = false;
      notifyListeners();
      return updatedRole;
    } catch (e) {
      _isLoading = false;
      _error = 'Error updating role: $e';
      notifyListeners();
      return null;
    }
  }

  /// Delete a role (only custom roles can be deleted)
  Future<bool> deleteRole(String roleId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final role = _roles.firstWhere(
        (r) => r.id == roleId,
        orElse: () => throw Exception('Role not found'),
      );

      if (!role.isCustom) {
        throw Exception('Cannot delete system roles');
      }

      // Delete from local cache
      await _localDb.deleteRole(roleId);

      // Update in memory
      _roles.removeWhere((r) => r.id == roleId);

      // Mark for deletion sync (offline-safe).
      _addPendingRoleDelete(roleId);

      // Try to sync immediately if connected.
      if (!_connectivityService.isOffline) {
        unawaited(syncRoles(reloadAfter: true));
      }

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _error = 'Error deleting role: $e';
      notifyListeners();
      return false;
    }
  }

  /// Get a specific role
  AppRole? getRole(String roleId) {
    final trimmed = roleId.trim();
    try {
      return _roles.firstWhere((r) => r.id == trimmed);
    } catch (_) {
      // Backwards-compat: some datasets store "Admin"/"HR" etc instead of role IDs.
      final normalized = _normalizeSystemRoleId(trimmed);
      if (normalized != trimmed) {
        try {
          return _roles.firstWhere((r) => r.id == normalized);
        } catch (_) {}
      }
      return null;
    }
  }

  /// Add permission to a role
  Future<AppRole?> addPermissionToRole(String roleId, String permission) async {
    final role = getRole(roleId);
    if (role == null) return null;

    if (role.permissions.contains(permission)) {
      return role; // Already has this permission
    }

    final updatedPermissions = [...role.permissions, permission];
    return updateRole(roleId: roleId, permissions: updatedPermissions);
  }

  /// Remove permission from a role
  Future<AppRole?> removePermissionFromRole(
    String roleId,
    String permission,
  ) async {
    final role = getRole(roleId);
    if (role == null) return null;

    final updatedPermissions = role.permissions
        .where((p) => p != permission)
        .toList();
    return updateRole(roleId: roleId, permissions: updatedPermissions);
  }

  /// Check if a role has a specific permission
  bool roleHasPermission(String roleId, String permission) {
    final role = getRole(roleId);
    return role?.permissions.contains(permission) ?? false;
  }

  /// Sync pending roles with Firebase when connection is restored
  Future<void> syncRoles({bool reloadAfter = false}) async {
    if (_isSyncing || _connectivityService.isOffline) return;
    _isSyncing = true;
    _error = null;

    try {
      var failures = 0;
      String? firstError;

      // 1) Process pending deletes first (so deleted roles don't resurrect).
      final pendingDeletes = _getPendingRoleDeletes();
      if (pendingDeletes.isNotEmpty) {
        final remaining = <String>[];
        for (final roleId in pendingDeletes) {
          try {
            await _firestore
                .collection('roles')
                .doc(roleId)
                .delete()
                .timeout(AppConstants.connectionTimeout);
          } catch (e) {
            // Keep it queued for next time.
            remaining.add(roleId);
            failures += 1;
            firstError ??= 'Failed syncing role deletes. Check Firestore rules.';
            if (kDebugMode) {
              debugPrint('RoleService: Error deleting role $roleId: $e');
            }
          }
        }
        _setPendingRoleDeletes(remaining);
      }

      // 2) Upsert local roles
      final localRoles = _localDb.getAllRoles();
      for (final role in localRoles) {
        try {
          await _firestore
              .collection('roles')
              .doc(role.id)
              .set(role.toJson())
              .timeout(AppConstants.connectionTimeout);
        } catch (e) {
          failures += 1;
          firstError ??= 'Failed syncing roles. Check Firestore rules.';
          if (kDebugMode) {
            debugPrint('RoleService: Error syncing role ${role.id}: $e');
          }
        }
      }

      if (reloadAfter) {
        await _loadRolesFromFirebase();
      }

      if (failures > 0) {
        _error = firstError ?? 'Some role changes could not be synced.';
      } else {
        _error = null;
      }

      notifyListeners();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('RoleService: Error syncing roles: $e');
      }
    } finally {
      _isSyncing = false;
      notifyListeners();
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

  List<String> _getPendingRoleDeletes() {
    final value = _localDb.getSetting(_pendingRoleDeletesKey);
    if (value is List) {
      return value.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
    }
    return const [];
  }

  void _setPendingRoleDeletes(List<String> roleIds) {
    if (roleIds.isEmpty) {
      // Clear key when nothing pending.
      unawaited(_localDb.deleteSetting(_pendingRoleDeletesKey));
      return;
    }
    unawaited(_localDb.saveSetting(_pendingRoleDeletesKey, roleIds));
  }

  void _addPendingRoleDelete(String roleId) {
    final existing = _getPendingRoleDeletes();
    if (existing.contains(roleId)) return;
    _setPendingRoleDeletes([...existing, roleId]);
  }

  @override
  void dispose() {
    _connectivityService.removeListener(_onConnectivityChanged);
    super.dispose();
  }
}
