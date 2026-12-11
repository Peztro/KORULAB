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
  Map<int, String> _colegios = {};
  List<CursoBasico> _cursos = [];
  Map<String, Set<int>> _cursosPorUsuario = {};

  /// Colegio que se está viendo (el superadmin puede cambiarlo).
  int? _colegioElegido;
  bool _colegioFijado = false;
  String _busqueda = '';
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
      // Sin cursos la lista igual sirve: todo queda en "Sin curso".
      var mapa = (
        colegios: <int, String>{},
        cursos: <CursoBasico>[],
        cursosPorUsuario: <String, Set<int>>{},
      );
      try {
        mapa = await ServicioInstitucion.mapaDeCursos();
      } catch (e) {
        debugPrint('No se pudieron cargar los cursos: $e');
      }
      if (!mounted) return;
      setState(() {
        _users = List.of(users);
        _colegios = mapa.colegios;
        _cursos = mapa.cursos;
        _cursosPorUsuario = mapa.cursosPorUsuario;
        // Empieza en el colegio propio; el superadmin, que no tiene, en el
        // primer colegio de la lista.
        if (!_colegioFijado && ServicioInstitucion.id != null) {
          _colegioElegido = ServicioInstitucion.id;
          _colegioFijado = true;
        }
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

  Widget _tituloSeccion(ThemeData theme, String texto, int cantidad) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 4),
    child: Text(
      '${texto.toUpperCase()} · $cantidad',
      style: theme.textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w900,
        letterSpacing: 0.8,
        color: theme.colorScheme.onSurfaceVariant,
      ),
    ),
  );

  String? _cursosDe(Map<String, dynamic> user) {
    final ids = _cursosPorUsuario[user['id']] ?? const <int>{};
    final nombres = [
      for (final c in _cursos)
        if (ids.contains(c.id)) c.nombre,
    ];
    return nombres.isEmpty ? null : nombres.join(' · ');
  }

  Widget _cuenta(
    ThemeData theme,
    Map<String, dynamic> user, {
    bool mostrarCursos = false,
  }) {
    final username = user['username'] as String;
    final role = user['role'] as String? ?? DBService.roleStudent;
    final displayName = (user['display_name'] as String?)?.trim();
    final isSystemAdmin =
        username == DBService.adminUsername ||
        username == DBService.koruColUsername;
    final isCurrentAdmin =
        username == DBService.normalizeUsername(widget.adminUsername);
    final canDeleteTeacher =
        role == DBService.roleTeacher && !isSystemAdmin && !isCurrentAdmin;
    final canResetPassword =
        role != DBService.roleAdmin && !isSystemAdmin && !isCurrentAdmin;
    final cursos = mostrarCursos ? _cursosDe(user) : null;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(nombreDeCuenta(user)),
      subtitle: Text(
        [
          if (displayName != null && displayName.isNotEmpty) '@$username',
          ?cursos,
          if (mostrarCursos && cursos == null) 'Sin curso',
        ].join('\n'),
      ),
      isThreeLine:
          cursos != null && displayName != null && displayName.isNotEmpty,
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
                  : () => _deleteTeacherAccount(username, displayName),
              icon: _deletingUsers.contains(username)
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(Icons.delete_outline, color: theme.colorScheme.error),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final buscando = _busqueda.trim().isNotEmpty;
    final visibles = _users.where((u) => cuentaCoincide(u, _busqueda)).toList();
    final grupos = agruparCuentas(
      cuentas: visibles,
      colegios: _colegios,
      cursos: _cursos,
      cursosPorUsuario: _cursosPorUsuario,
    );
    // Todos los colegios con cuentas (sin filtrar), para el selector.
    final todos = agruparCuentas(
      cuentas: _users,
      colegios: _colegios,
      cursos: _cursos,
      cursosPorUsuario: _cursosPorUsuario,
    );
    final varios = todos.length > 1;
    final elegido = _colegioFijado && todos.any((c) => c.id == _colegioElegido)
        ? _colegioElegido
        : (todos.where((c) => c.esColegio).firstOrNull ?? todos.firstOrNull)
              ?.id;
    final colegio = grupos.where((c) => c.id == elegido).firstOrNull;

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
          : RefreshIndicator(
              onRefresh: _loadUsers,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  if (varios) ...[
                    DropdownButtonFormField<int?>(
                      key: ValueKey(elegido),
                      initialValue: elegido,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Colegio',
                        prefixIcon: Icon(Icons.school_rounded),
                      ),
                      items: [
                        for (final c in todos)
                          DropdownMenuItem(
                            value: c.id,
                            child: Text(
                              '${c.nombre} (${c.total})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() {
                        _colegioElegido = v;
                        _colegioFijado = true;
                      }),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Buscar por nombre o usuario',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                    onChanged: (v) => setState(() => _busqueda = v),
                  ),
                  const SizedBox(height: 4),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    leading: const Icon(Icons.info_outline_rounded),
                    title: const Text('¿Qué puede hacer cada rol?'),
                    childrenPadding: const EdgeInsets.only(bottom: 8),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        '• Administrador: crea los cursos del colegio, '
                        'gestiona cuentas, avisos, PQRS y moderación.',
                      ),
                      SizedBox(height: 4),
                      Text(
                        '• Profesor: crea contenido y tareas, ve el avance '
                        'de sus estudiantes y modera.',
                      ),
                      SizedBox(height: 4),
                      Text(
                        '• Estudiante: aprende, juega y participa en '
                        'Korublog.',
                      ),
                    ],
                  ),
                  if (colegio == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 32),
                      child: Center(
                        child: Text(
                          buscando
                              ? 'Nadie coincide con "${_busqueda.trim()}".'
                              : 'No hay cuentas en este colegio.',
                        ),
                      ),
                    )
                  else ...[
                    if (colegio.administradores.isNotEmpty) ...[
                      _tituloSeccion(
                        theme,
                        'Administradores',
                        colegio.administradores.length,
                      ),
                      for (final u in colegio.administradores)
                        _cuenta(theme, u),
                    ],
                    if (colegio.profes.isNotEmpty) ...[
                      _tituloSeccion(theme, 'Profes', colegio.profes.length),
                      for (final u in colegio.profes)
                        _cuenta(theme, u, mostrarCursos: true),
                    ],
                    if (colegio.totalEstudiantes > 0) ...[
                      _tituloSeccion(
                        theme,
                        'Estudiantes',
                        colegio.totalEstudiantes,
                      ),
                      for (final curso in colegio.estudiantesPorCurso)
                        if (curso.cuentas.isNotEmpty)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ExpansionTile(
                              // Al buscar se abren para ver los resultados.
                              key: ValueKey(
                                'curso-${curso.id}-$elegido-$buscando',
                              ),
                              initiallyExpanded: buscando,
                              shape: const Border(),
                              leading: Icon(
                                curso.id == null
                                    ? Icons.help_outline_rounded
                                    : Icons.groups_rounded,
                              ),
                              title: Text(curso.nombre),
                              subtitle: Text(
                                curso.cuentas.length == 1
                                    ? '1 estudiante'
                                    : '${curso.cuentas.length} estudiantes',
                              ),
                              childrenPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              children: [
                                for (final u in curso.cuentas)
                                  _cuenta(theme, u),
                              ],
                            ),
                          ),
                    ],
                  ],
                ],
              ),
            ),
    );
  }
}
