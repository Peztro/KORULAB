// Perfiles de estudiantes: lista y detalle con su progreso.
part of '../paginas_soporte.dart';

class StudentProfilesPage extends StatefulWidget {
  final String requesterUsername;

  const StudentProfilesPage({super.key, required this.requesterUsername});

  @override
  State<StudentProfilesPage> createState() => _StudentProfilesPageState();
}

class _StudentProfilesPageState extends State<StudentProfilesPage> {
  List<Map<String, dynamic>> _students = [];
  bool _isLoading = true;
  bool _isAdmin = false;
  String? _error;
  final Set<String> _deletingStudents = {};

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  Future<void> _loadStudents() async {
    try {
      final isAdmin = await DBService.isAdmin(widget.requesterUsername);
      final students = await DBService.getStudentLearningProfiles(
        widget.requesterUsername,
      );
      if (!mounted) return;
      setState(() {
        _students = students;
        _isAdmin = isAdmin;
        _isLoading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudieron cargar los perfiles.';
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteStudent(String username, String? displayName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Eliminar cuenta de estudiante?'),
        content: Text(
          'Se eliminará ${displayName?.isNotEmpty == true ? displayName : '@$username'} '
          'y sus datos asociados. Esta acción no se puede deshacer.',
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

    setState(() => _deletingStudents.add(username));
    try {
      await DBService.deleteManagedAccount(
        adminUsername: widget.requesterUsername,
        targetUsername: username,
      );
      if (!mounted) return;
      setState(() {
        _students.removeWhere((student) => student['username'] == username);
        _deletingStudents.remove(username);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('La cuenta @$username fue eliminada.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _deletingStudents.remove(username));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo eliminar la cuenta: $error')),
      );
      await _loadStudents();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Text(
          _isAdmin
              ? 'Gestión de perfiles de estudiantes'
              : 'Perfiles de estudiantes',
        ),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _isLoading ? null : _loadStudents,
            icon: const Icon(Icons.refresh),
          ),
          const BotonInicio(),
        ],
      ),
      body: _isLoading
          ? const _SupportLoadingIndicator()
          : _error != null
          ? Center(child: Text(_error!))
          : _students.isEmpty
          ? const Center(child: Text('Todavía no hay estudiantes registrados.'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _students.length,
              itemBuilder: (context, index) {
                final student = _students[index];
                final name = (student['display_name'] as String?)?.trim();
                final username = student['username'] as String;
                final photo = student['profile_photo'] as ImagenPerfil?;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                    leading: KoruAvatar(
                      image: photo?.provider,
                      name: name == null || name.isEmpty ? username : name,
                      radius: 22,
                    ),
                    title: Text(
                      name == null || name.isEmpty ? '@$username' : name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(
                        spacing: 10,
                        children: [
                          for (final (icon, color, text) in [
                            (
                              Icons.school_rounded,
                              context.koru.hoja,
                              '${student['completed_lessons']}',
                            ),
                            (
                              Icons.local_fire_department_rounded,
                              context.koru.fuego,
                              '${student['daily_streak']}',
                            ),
                            (
                              Icons.track_changes_rounded,
                              context.koru.agua,
                              '${student['accuracy_percent']}%',
                            ),
                          ])
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(icon, size: 16, color: color),
                                const SizedBox(width: 3),
                                Text(
                                  text,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isAdmin)
                          IconButton(
                            tooltip: 'Eliminar cuenta de estudiante',
                            onPressed: _deletingStudents.contains(username)
                                ? null
                                : () => _deleteStudent(username, name),
                            icon: _deletingStudents.contains(username)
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
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StudentProfileDetailsPage(
                          student: student,
                          requesterUsername: widget.requesterUsername,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class StudentProfileDetailsPage extends StatefulWidget {
  final Map<String, dynamic> student;
  final String requesterUsername;

  const StudentProfileDetailsPage({
    super.key,
    required this.student,
    required this.requesterUsername,
  });

  @override
  State<StudentProfileDetailsPage> createState() =>
      _StudentProfileDetailsPageState();
}

class _StudentProfileDetailsPageState extends State<StudentProfileDetailsPage> {
  late final Future<Map<String, List<Map<String, dynamic>>>> _activity =
      DBService.getStudentCommunityActivity(
        widget.requesterUsername,
        widget.student['username'] as String,
      );
  late final Future<List<String>> _lessons = _loadLessonTitles();

  Future<List<String>> _loadLessonTitles() async {
    final ids =
        (widget.student['completed_ids'] as List?)?.cast<String>() ?? [];
    final teacherLessons = await DBService.getTeacherLessons();
    final teacherTitles = {
      for (final l in teacherLessons)
        'teacher:${l['id']}': l['title'] as String,
    };
    for (final course in await DBService.getTeacherCourses()) {
      final activities = decodeActivities(course['activities'] as String?);
      for (var i = 0; i < activities.length; i++) {
        teacherTitles['custom:${course['id']}:$i'] =
            '${course['title']} · ${activities[i]['title']}';
      }
    }
    return [for (final id in ids) teacherTitles[id] ?? describeActivityId(id)];
  }

  Future<void> _resetPassword() => restablecerContrasena(
    context,
    solicitante: widget.requesterUsername,
    username: widget.student['username'] as String,
    nombre: widget.student['display_name'] as String?,
  );

  Widget _section(ThemeData theme, String title) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 8),
    child: Text(
      title,
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final student = widget.student;
    final theme = Theme.of(context);
    final photo = student['profile_photo'] as ImagenPerfil?;
    final displayName = (student['display_name'] as String?)?.trim();
    final username = student['username'] as String;
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Perfil del estudiante'),
        actions: const [BotonInicio()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: KoruAvatar(
              image: photo?.provider,
              name: displayName == null || displayName.isEmpty
                  ? username
                  : displayName,
              radius: 48,
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              displayName == null || displayName.isEmpty
                  ? '@$username'
                  : displayName,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Center(child: Text('@$username')),
          const SizedBox(height: 24),
          Wrap(
            alignment: WrapAlignment.spaceAround,
            spacing: 20,
            runSpacing: 16,
            children: [
              _StudentMetric(
                value: '${student['completed_lessons']}',
                label: 'Lecciones',
              ),
              _StudentMetric(
                value: '${student['daily_streak']}',
                label: 'Racha',
              ),
              _StudentMetric(
                value: '${student['accuracy_percent']}%',
                label: 'Precisión',
              ),
            ],
          ),
          const Divider(height: 32),
          if (student['age'] != null)
            _StudentDetail(label: 'Edad', value: '${student['age']}'),
          if (student['birth_year'] != null)
            _StudentDetail(
              label: 'Año de nacimiento',
              value: '${student['birth_year']}',
            ),
          if ((student['location'] as String? ?? '').isNotEmpty)
            _StudentDetail(
              label: 'Ubicación',
              value: student['location'] as String,
            ),
          if ((student['occupation'] as String? ?? '').isNotEmpty)
            _StudentDetail(
              label: 'Ocupación o estudios',
              value: student['occupation'] as String,
            ),
          if ((student['learning_goal'] as String? ?? '').isNotEmpty)
            _StudentDetail(
              label: 'Objetivo de aprendizaje',
              value: student['learning_goal'] as String,
            ),
          if ((student['bio'] as String? ?? '').isNotEmpty)
            _StudentDetail(
              label: 'Sobre el estudiante',
              value: student['bio'] as String,
            ),
          const Divider(height: 32),
          OutlinedButton.icon(
            onPressed: _resetPassword,
            icon: const Icon(Icons.lock_reset),
            label: const Text('Restablecer contraseña'),
          ),
          const Divider(height: 32),
          _section(theme, 'Lecciones completadas'),
          FutureBuilder<List<String>>(
            future: _lessons,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.data!.isEmpty) {
                return const Text('Aún no ha completado lecciones.');
              }
              return Column(
                children: [
                  for (final title in snapshot.data!)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.check_circle_outline),
                      title: Text(title),
                    ),
                ],
              );
            },
          ),
          FutureBuilder<Map<String, List<Map<String, dynamic>>>>(
            future: _activity,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('No se pudo cargar su actividad.');
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final posts = snapshot.data!['posts']!;
              final replies = snapshot.data!['replies']!;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _section(theme, 'Publicaciones'),
                  if (posts.isEmpty) const Text('Sin publicaciones.'),
                  for (final post in posts)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.forum_outlined),
                      title: Text(post['title'] as String),
                      subtitle: Text(
                        post['description'] as String,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  _section(theme, 'Comentarios'),
                  if (replies.isEmpty) const Text('Sin comentarios.'),
                  for (final reply in replies)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.chat_bubble_outline),
                      title: Text(reply['message'] as String),
                      subtitle: Text(
                        'En: ${reply['discussion_title'] ?? 'publicación eliminada'}',
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _StudentMetric extends StatelessWidget {
  final String value;
  final String label;

  const _StudentMetric({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primaryContainer,
          ),
        ),
        Text(label),
      ],
    );
  }
}

class _StudentDetail extends StatelessWidget {
  final String label;
  final String value;

  const _StudentDetail({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 3),
          Text(value, style: theme.textTheme.bodyLarge),
        ],
      ),
    );
  }
}
