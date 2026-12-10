// Crear y editar lecciones sueltas del profe.
part of '../paginas_soporte.dart';

class CreateTeacherLessonPage extends StatefulWidget {
  final String teacherUsername;
  final Map<String, dynamic>? lesson;
  final String initialDestination;

  const CreateTeacherLessonPage({
    super.key,
    required this.teacherUsername,
    this.lesson,
    this.initialDestination = DBService.lessonDestinationKoruclases,
  });

  @override
  State<CreateTeacherLessonPage> createState() =>
      _CreateTeacherLessonPageState();
}

class _CreateTeacherLessonPageState extends State<CreateTeacherLessonPage> {
  final _formKey = GlobalKey<FormState>();
  late final _titleController = TextEditingController(
    text: widget.lesson?['title'] as String?,
  );
  late final _summaryController = TextEditingController(
    text: widget.lesson?['summary'] as String?,
  );
  late final _contentController = TextEditingController(
    text: widget.lesson?['content'] as String?,
  );
  late String _destination =
      widget.lesson?['destination'] as String? ?? widget.initialDestination;
  bool _isSaving = false;

  bool get _isEditing => widget.lesson != null;

  Future<void> _saveLesson() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      if (_isEditing) {
        final updated = await DBService.updateTeacherLesson(
          requesterUsername: widget.teacherUsername,
          lessonId: widget.lesson!['id'] as int,
          title: _titleController.text,
          summary: _summaryController.text,
          content: _contentController.text,
          destination: _destination,
        );
        if (!updated) throw StateError('Sin permiso');
      } else {
        await DBService.createTeacherLesson(
          teacherUsername: widget.teacherUsername,
          title: _titleController.text.trim(),
          summary: _summaryController.text.trim(),
          content: _contentController.text.trim(),
          destination: _destination,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo guardar la lección.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _summaryController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar lección' : 'Crear lección'),
        actions: const [BotonInicio()],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('¿Dónde se publicará?', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: DBService.lessonDestinationKoruclases,
                  label: Text('Ruta Eko'),
                  icon: Icon(Icons.school_outlined),
                ),
                ButtonSegment(
                  value: DBService.lessonDestinationKorucol,
                  label: Text('Nota en Ekonsejos'),
                  icon: Icon(Icons.sticky_note_2_outlined),
                ),
              ],
              selected: {_destination},
              onSelectionChanged: _isSaving
                  ? null
                  : (value) => setState(() => _destination = value.first),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _titleController,
              enabled: !_isSaving,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Título'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Escribe un título.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _summaryController,
              enabled: !_isSaving,
              maxLength: 180,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Resumen'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Escribe un resumen.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _contentController,
              enabled: !_isSaving,
              minLines: 8,
              maxLines: 16,
              maxLength: 6000,
              decoration: const InputDecoration(
                labelText: 'Contenido de la lección',
                alignLabelWithHint: true,
              ),
              validator: (value) => value == null || value.trim().length < 20
                  ? 'Escribe al menos 20 caracteres.'
                  : null,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _isSaving ? null : _saveLesson,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.publish_outlined),
              label: Text(
                _isSaving
                    ? 'Guardando...'
                    : _isEditing
                    ? 'Guardar cambios'
                    : 'Publicar lección',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
