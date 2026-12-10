// Gestión de roles (administrador).
part of '../paginas_soporte.dart';

class RoleManagementPage extends StatefulWidget {
  final String adminUsername;

  const RoleManagementPage({super.key, required this.adminUsername});

  @override
  State<RoleManagementPage> createState() => _RoleManagementPageState();
}

class _RoleManagementPageState extends State<RoleManagementPage> {
  List<Map<String, dynamic>> _users = [];
  bool _isLoading = true;
  String? _error;
  final Set<String> _updatingUsers = {};
  final Set<String> _deletingUsers = {};

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    try {
      final users = await DBService.getUsersForRoleManagement(
        widget.adminUsername,
      );
      if (!mounted) return;
      setState(() {
        _users = List.of(users);
        _isLoading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'No se pudieron cargar las cuentas.';
      });
    }
  }

  Future<void> _changeRole(String username, String role) async {
    setState(() => _updatingUsers.add(username));
    try {
      final updated = await DBService.updateUserRole(
        adminUsername: widget.adminUsername,
        targetUsername: username,
        role: role,
      );
      if (!mounted) return;
      if (!updated) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo cambiar el rol de la cuenta.'),
          ),
        );
        return;
      }
      setState(() {
        final index = _users.indexWhere((item) => item['username'] == username);
        if (index >= 0) {
          _users[index] = {
            ..._users[index],
            'role': role,
            'is_admin': role == DBService.roleAdmin ? 1 : 0,
          };
        }
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Error al guardar el rol.')));
    } finally {
      if (mounted) setState(() => _updatingUsers.remove(username));
    }
  }

  Future<void> _deleteTeacherAccount(
    String username,
    String? displayName,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Eliminar cuenta de profesor?'),
        content: Text(
          'Se eliminará ${displayName?.isNotEmpty == true ? displayName : '@$username'} '
          'junto con sus unidades, contenidos de Ekonsejos y datos asociados. '
          'Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Eliminar cuenta'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deletingUsers.add(username));
    try {
      await DBService.deleteManagedAccount(
        adminUsername: widget.adminUsername,
        targetUsername: username,
      );
      if (!mounted) return;
      setState(() {
        _users.removeWhere((user) => user['username'] == username);
        _deletingUsers.remove(username);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('La cuenta @$username fue eliminada.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _deletingUsers.remove(username));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo eliminar la cuenta: $error')),
      );
      await _loadUsers();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Cuentas y roles'),
        actions: const [BotonInicio()],
      ),
      body: _isLoading
          ? const _SupportLoadingIndicator()
          : _error != null
          ? Center(child: Text(_error!))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'ADMINISTRADORES',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                const Text('Gestionan cuentas, PQRS y todo el contenido.'),
                const SizedBox(height: 16),
                Text(
                  'PROFESORES',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Pueden moderar cualquier publicación o comentario de Korublog.',
                ),
                const SizedBox(height: 16),
                Text(
                  'ESTUDIANTES',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Participan y gestionan sus propias publicaciones y comentarios.',
                ),
                const SizedBox(height: 24),
                Text(
                  'Cuentas',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                ..._users.map((user) {
                  final username = user['username'] as String;
                  final role = user['role'] as String? ?? DBService.roleStudent;
                  final displayName = (user['display_name'] as String?)?.trim();
                  final isSystemAdmin =
                      username == DBService.adminUsername ||
                      username == DBService.koruColUsername;
                  final isCurrentAdmin =
                      username ==
                      DBService.normalizeUsername(widget.adminUsername);
                  final canDeleteTeacher =
                      role == DBService.roleTeacher &&
                      !isSystemAdmin &&
                      !isCurrentAdmin;
                  final canResetPassword =
                      role != DBService.roleAdmin &&
                      !isSystemAdmin &&
                      !isCurrentAdmin;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      displayName == null || displayName.isEmpty
                          ? '@$username'
                          : displayName,
                    ),
                    subtitle: Text('@$username'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isSystemAdmin || isCurrentAdmin)
                          Text(DBService.roleLabel(role))
                        else
                          DropdownButton<String>(
                            value: role,
                            onChanged:
                                _updatingUsers.contains(username) ||
                                    _deletingUsers.contains(username)
                                ? null
                                : (value) {
                                    if (value != null && value != role) {
                                      _changeRole(username, value);
                                    }
                                  },
                            items: const [
                              DropdownMenuItem(
                                value: DBService.roleAdmin,
                                child: Text('Administrador'),
                              ),
                              DropdownMenuItem(
                                value: DBService.roleTeacher,
                                child: Text('Profesor'),
                              ),
                              DropdownMenuItem(
                                value: DBService.roleStudent,
                                child: Text('Estudiante'),
                              ),
                            ],
                          ),
                        if (canResetPassword)
                          IconButton(
                            tooltip: 'Restablecer contraseña',
                            onPressed: _deletingUsers.contains(username)
                                ? null
                                : () => restablecerContrasena(
                                    context,
                                    solicitante: widget.adminUsername,
                                    username: username,
                                    nombre: displayName,
                                  ),
                            icon: const Icon(Icons.lock_reset_rounded),
                          ),
                        if (canDeleteTeacher)
                          IconButton(
                            tooltip: 'Eliminar cuenta de profesor',
                            onPressed: _deletingUsers.contains(username)
                                ? null
                                : () => _deleteTeacherAccount(
                                    username,
                                    displayName,
                                  ),
                            icon: _deletingUsers.contains(username)
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    Icons.delete_outline,
                                    color: theme.colorScheme.error,
                                  ),
                          ),
                      ],
                    ),
                  );
                }),
              ],
            ),
    );
  }
}
