import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'servicio_bd.dart';
import 'datos/catalogo_cursos.dart';
import 'modelos/modelos_curso.dart';
import 'servicios/estadisticas_progreso.dart';
import 'widgets/boton_inicio.dart';

const _typeLabels = {
  'quiz': 'Quiz de opción múltiple',
  'matching': 'Relacionar términos',
  'memory': 'Memoria',
  'fillBlank': 'Completar espacios',
  'sorting': 'Ordenar pasos',
};

const _typeIcons = {
  'quiz': Icons.quiz_outlined,
  'matching': Icons.compare_arrows,
  'memory': Icons.grid_view,
  'fillBlank': Icons.edit_note,
  'sorting': Icons.format_list_numbered,
};

List<Map<String, dynamic>> decodeActivities(String? source) {
  try {
    final decoded = jsonDecode(source ?? '[]') as List;
    return [for (final a in decoded) Map<String, dynamic>.from(a as Map)];
  } catch (_) {
    return [];
  }
}

String encodeCourseActivities(Course course) => jsonEncode([
  for (final activity in course.activities) _activityToJson(activity),
]);

Map<String, dynamic> _activityToJson(LessonActivity activity) {
  final common = {
    'title': activity.title,
    if (activity.explanation != null) 'explanation': activity.explanation,
  };
  if (activity is QuizActivity) {
    return {
      ...common,
      'type': 'quiz',
      'questions': [
        for (final question in activity.questions)
          {
            'prompt': question.prompt,
            'options': question.options,
            'answer': question.answerIndex,
            if (question.explanation != null)
              'explanation': question.explanation,
          },
      ],
    };
  }
  if (activity is MatchingActivity) {
    return {
      ...common,
      'type': 'matching',
      'pairs': [
        for (final pair in activity.pairs)
          {'term': pair.term, 'definition': pair.definition},
      ],
    };
  }
  if (activity is MemoryActivity) {
    return {
      ...common,
      'type': 'memory',
      'cards': [
        for (final card in activity.cards)
          {'emoji': card.emoji, 'label': card.label},
      ],
    };
  }
  if (activity is FillBlankActivity) {
    return {
      ...common,
      'type': 'fillBlank',
      'questions': [
        for (final question in activity.questions)
          {
            'sentence': question.sentence,
            'options': question.options,
            'answer': question.answerIndex,
            if (question.explanation != null)
              'explanation': question.explanation,
          },
      ],
    };
  }
  if (activity is SortingActivity) {
    return {
      ...common,
      'type': 'sorting',
      'instruction': activity.instruction,
      'items': [
        for (final text in activity.correctOrder) {'text': text},
      ],
    };
  }
  throw UnsupportedError('Tipo de actividad no compatible: ${activity.type}');
}

// ─────────────────────────────────────────────
//  Explicaciones del contenido inicial
// ─────────────────────────────────────────────

/// Explicaciones de las unidades base, por texto de pregunta y por título de
/// actividad. Los cursos base ya están guardados en la base de datos sin
/// explicaciones; así las reciben sin tener que reescribir esas filas.
final Map<String, String> _explicacionesBase = () {
  final mapa = <String, String>{};
  for (final course in courses) {
    for (final activity in course.activities) {
      if (activity.explanation != null) {
        mapa['actividad:${activity.title}'] = activity.explanation!;
      }
      if (activity is QuizActivity) {
        for (final q in activity.questions) {
          if (q.explanation != null) mapa['texto:${q.prompt}'] = q.explanation!;
        }
      } else if (activity is FillBlankActivity) {
        for (final q in activity.questions) {
          if (q.explanation != null) {
            mapa['texto:${q.sentence}'] = q.explanation!;
          }
        }
      }
    }
  }
  return mapa;
}();

String? _textoNoVacio(dynamic value) {
  final text = (value as String?)?.trim();
  return text == null || text.isEmpty ? null : text;
}

/// Explicación de una pregunta: la guardada o, si no tiene, la del contenido
/// base con el mismo texto.
String? explicacionDePregunta(Map<String, dynamic> item, String texto) =>
    _textoNoVacio(item['explanation']) ?? _explicacionesBase['texto:$texto'];

/// Explicación general de una actividad, con el mismo respaldo.
String? explicacionDeActividad(Map<String, dynamic> j) =>
    _textoNoVacio(j['explanation']) ??
    _explicacionesBase['actividad:${j['title']}'];

LessonActivity? activityFromJson(Map<String, dynamic> j) {
  try {
    final title = (j['title'] as String?) ?? 'Actividad';
    final explanation = explicacionDeActividad(j);
    List<Map<String, dynamic>> list(String key) => [
      for (final e in (j[key] as List)) Map<String, dynamic>.from(e as Map),
    ];
    switch (j['type']) {
      case 'quiz':
        return QuizActivity(
          title: title,
          explanation: explanation,
          questions: [
            for (final q in list('questions'))
              Question(
                prompt: q['prompt'] as String,
                options: List<String>.from(q['options'] as List),
                answerIndex: q['answer'] as int,
                explanation: explicacionDePregunta(q, q['prompt'] as String),
              ),
          ],
        );
      case 'matching':
        return MatchingActivity(
          title: title,
          explanation: explanation,
          pairs: [
            for (final p in list('pairs'))
              MatchPair(
                term: p['term'] as String,
                definition: p['definition'] as String,
              ),
          ],
        );
      case 'memory':
        return MemoryActivity(
          title: title,
          explanation: explanation,
          cards: [
            for (final c in list('cards'))
              MemoryCard(
                emoji: c['emoji'] as String,
                label: c['label'] as String,
              ),
          ],
        );
      case 'fillBlank':
        return FillBlankActivity(
          title: title,
          explanation: explanation,
          questions: [
            for (final q in list('questions'))
              FillBlankQuestion(
                sentence: q['sentence'] as String,
                options: List<String>.from(q['options'] as List),
                answerIndex: q['answer'] as int,
                explanation: explicacionDePregunta(q, q['sentence'] as String),
              ),
          ],
        );
      case 'sorting':
        return SortingActivity(
          title: title,
          explanation: explanation,
          instruction: j['instruction'] as String? ?? 'Ordena los pasos.',
          correctOrder: [for (final i in list('items')) i['text'] as String],
        );
    }
  } catch (_) {}
  return null;
}

// Convierte una fila de la base de datos en un curso jugable.
Course courseFromRow(Map<String, dynamic> row) {
  final courseId = row['id'] as int;
  final isMigratedBuiltIn =
      DBService.normalizeUsername(row['teacher_username'] as String? ?? '') ==
      'p.yuli';
  final builtInIndex = isMigratedBuiltIn
      ? courses.indexWhere((course) => course.title == row['title'])
      : -1;
  final activities = <LessonActivity>[];
  final raw = decodeActivities(row['activities'] as String?);
  for (var i = 0; i < raw.length; i++) {
    final activity = activityFromJson(raw[i]);
    if (activity == null) continue;
    progressStats.customActivityIds[activity] =
        builtInIndex >= 0 && i < courses[builtInIndex].activities.length
        ? '$builtInIndex:$i'
        : 'custom:$courseId:$i';
    activities.add(activity);
  }
  return Course(
    title: row['title'] as String,
    subtitle: (row['subtitle'] as String?) ?? '',
    icon: Icons.school_outlined,
    activities: activities,
  );
}

/// Menú de opciones (editar / eliminar) de un curso para quien lo administra.
class TeacherCourseMenu extends StatelessWidget {
  final Map<String, dynamic> row;
  final String username;
  final Future<void> Function() onChanged;

  const TeacherCourseMenu({
    super.key,
    required this.row,
    required this.username,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Opciones',
      icon: const Icon(Icons.more_horiz_rounded),
      onSelected: (value) async {
        if (value == 'edit') {
          final saved = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  TeacherCourseEditorPage(username: username, course: row),
            ),
          );
          if (saved == true) await onChanged();
        } else {
          await _delete(context);
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'edit', child: Text('Editar')),
        PopupMenuItem(value: 'delete', child: Text('Eliminar')),
      ],
    );
  }

  Future<void> _delete(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar curso'),
        content: Text('¿Eliminar "${row['title']}"? No se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final deleted = await DBService.deleteTeacherCourse(
      requesterUsername: username,
      courseId: row['id'] as int,
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          deleted ? 'Curso eliminado.' : 'No se pudo eliminar el curso.',
        ),
      ),
    );
    if (deleted) await onChanged();
  }
}

Future<List<Map<String, dynamic>>> loadManageableCourses(
  String username,
) async {
  final rows = await DBService.getTeacherCourses();
  return [
    for (final row in rows)
      {...row, 'can_manage': await DBService.canManageCourse(username, row)},
  ];
}

class TeacherCourseEditorPage extends StatefulWidget {
  final String username;
  final Map<String, dynamic>? course;

  /// Se llama con el id de la unidad recién creada (no al editar).
  final void Function(int id)? alCrear;

  const TeacherCourseEditorPage({
    super.key,
    required this.username,
    this.course,
    this.alCrear,
  });

  @override
  State<TeacherCourseEditorPage> createState() =>
      _TeacherCourseEditorPageState();
}

class _TeacherCourseEditorPageState extends State<TeacherCourseEditorPage> {
  late final _title = TextEditingController(
    text: widget.course?['title'] as String?,
  );
  late final _subtitle = TextEditingController(
    text: widget.course?['subtitle'] as String?,
  );
  late final List<Map<String, dynamic>> _activities = decodeActivities(
    widget.course?['activities'] as String?,
  );
  bool _saving = false;

  bool get _isEditing => widget.course != null;

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    super.dispose();
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _addActivity() async {
    final type = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in _typeLabels.entries)
              ListTile(
                leading: Icon(_typeIcons[entry.key]),
                title: Text(entry.value),
                onTap: () => Navigator.pop(sheetContext, entry.key),
              ),
          ],
        ),
      ),
    );
    if (type == null || !mounted) return;
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => ActivityEditorPage(type: type)),
    );
    if (result != null) setState(() => _activities.add(result));
  }

  Future<void> _editActivity(int index) async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => ActivityEditorPage(
          type: _activities[index]['type'] as String,
          initial: _activities[index],
        ),
      ),
    );
    if (result != null) setState(() => _activities[index] = result);
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      _message('Escribe un título para el curso.');
      return;
    }
    if (_activities.isEmpty) {
      _message('Agrega al menos una actividad.');
      return;
    }
    setState(() => _saving = true);
    try {
      final json = jsonEncode(_activities);
      if (_isEditing) {
        final ok = await DBService.updateTeacherCourse(
          requesterUsername: widget.username,
          courseId: widget.course!['id'] as int,
          title: _title.text,
          subtitle: _subtitle.text,
          activitiesJson: json,
        );
        if (!ok) throw StateError('Sin permiso');
      } else {
        final id = await DBService.createTeacherCourse(
          teacherUsername: widget.username,
          title: _title.text,
          subtitle: _subtitle.text,
          activitiesJson: json,
        );
        widget.alCrear?.call(id);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        _message('No se pudo guardar el curso.');
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Text(_isEditing ? 'Editar curso' : 'Crear curso'),
        actions: const [BotonInicio()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          TextField(
            controller: _title,
            enabled: !_saving,
            maxLength: 60,
            decoration: const InputDecoration(labelText: 'Título del curso'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _subtitle,
            enabled: !_saving,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Descripción corta'),
          ),
          const SizedBox(height: 8),
          Text('Actividades', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final entry in _activities.indexed)
            Card(
              key: ObjectKey(entry.$2),
              child: ListTile(
                leading: Icon(_typeIcons[entry.$2['type']]),
                title: Text(entry.$2['title'] as String? ?? 'Actividad'),
                subtitle: Text(_typeLabels[entry.$2['type']] ?? ''),
                onTap: _saving ? null : () => _editActivity(entry.$1),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Subir',
                      icon: const Icon(Icons.arrow_upward),
                      onPressed: entry.$1 == 0
                          ? null
                          : () => setState(() {
                              final item = _activities.removeAt(entry.$1);
                              _activities.insert(entry.$1 - 1, item);
                            }),
                    ),
                    IconButton(
                      tooltip: 'Eliminar',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () =>
                          setState(() => _activities.removeAt(entry.$1)),
                    ),
                  ],
                ),
              ),
            ),
          OutlinedButton.icon(
            onPressed: _saving ? null : _addActivity,
            icon: const Icon(Icons.add),
            label: const Text('Agregar actividad'),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.save_outlined),
            label: Text(_saving ? 'Guardando...' : 'Guardar curso'),
          ),
        ],
      ),
    );
  }
}

class ActivityEditorPage extends StatefulWidget {
  final String type;
  final Map<String, dynamic>? initial;

  const ActivityEditorPage({super.key, required this.type, this.initial});

  @override
  State<ActivityEditorPage> createState() => _ActivityEditorPageState();
}

class _ActivityEditorPageState extends State<ActivityEditorPage> {
  int _nextKey = 0;
  late final TextEditingController _title = TextEditingController(
    text: widget.initial?['title'] as String?,
  );
  late String _instruction = widget.initial?['instruction'] as String? ?? '';
  late String _explanation = widget.initial == null
      ? ''
      : explicacionDeActividad(widget.initial!) ?? '';
  late final List<Map<String, dynamic>> _items = _loadItems();

  String get _listKey => switch (widget.type) {
    'matching' => 'pairs',
    'memory' => 'cards',
    'sorting' => 'items',
    _ => 'questions',
  };

  List<Map<String, dynamic>> _loadItems() {
    final source = widget.initial?[_listKey] as List?;
    if (source == null) return [_newItem()];
    return [
      for (final e in source) _withKey(Map<String, dynamic>.from(e as Map)),
    ];
  }

  Map<String, dynamic> _withKey(Map<String, dynamic> item) {
    item['_k'] = _nextKey++;
    // Las preguntas de las unidades base muestran su explicación para
    // poder revisarla o cambiarla.
    final texto = item['prompt'] ?? item['sentence'];
    if (texto is String && texto.isNotEmpty) {
      item['explanation'] = explicacionDePregunta(item, texto) ?? '';
    }
    if (item['options'] is List) {
      final options = List<String>.from(item['options'] as List);
      while (options.length < 4) {
        options.add('');
      }
      item['options'] = options;
    }
    return item;
  }

  Map<String, dynamic> _newItem() => _withKey(switch (widget.type) {
    'quiz' => {
      'prompt': '',
      'options': ['', '', '', ''],
      'answer': 0,
    },
    'fillBlank' => {
      'sentence': '',
      'options': ['', '', '', ''],
      'answer': 0,
    },
    'matching' => {'term': '', 'definition': ''},
    'memory' => {'emoji': '', 'label': ''},
    _ => {'text': ''},
  });

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _save() {
    final cleaned = <Map<String, dynamic>>[];
    for (final item in _items) {
      final copy = Map<String, dynamic>.from(item)..remove('_k');
      String value(String key) => (copy[key] as String? ?? '').trim();
      switch (widget.type) {
        case 'quiz':
        case 'fillBlank':
          final isQuiz = widget.type == 'quiz';
          final textKey = isQuiz ? 'prompt' : 'sentence';
          final raw = List<String>.from(copy['options'] as List);
          final correct = copy['answer'] as int;
          if (value(textKey).isEmpty) {
            _message('Todas las preguntas necesitan texto.');
            return;
          }
          if (!isQuiz && !value(textKey).contains('___')) {
            _message('Cada frase debe incluir ___ donde va el espacio.');
            return;
          }
          if (raw[correct].trim().isEmpty) {
            _message('Marca como correcta una opción con texto.');
            return;
          }
          final options = <String>[];
          var answer = 0;
          for (var i = 0; i < raw.length; i++) {
            if (raw[i].trim().isEmpty) continue;
            if (i == correct) answer = options.length;
            options.add(raw[i].trim());
          }
          if (options.length < 2) {
            _message('Cada pregunta necesita al menos 2 opciones.');
            return;
          }
          cleaned.add({
            textKey: value(textKey),
            'options': options,
            'answer': answer,
            if (value('explanation').isNotEmpty)
              'explanation': value('explanation'),
          });
        case 'matching':
          if (value('term').isEmpty || value('definition').isEmpty) {
            _message('Completa todos los pares.');
            return;
          }
          cleaned.add({
            'term': value('term'),
            'definition': value('definition'),
          });
        case 'memory':
          if (value('emoji').isEmpty || value('label').isEmpty) {
            _message('Cada tarjeta necesita un emoji y un nombre.');
            return;
          }
          cleaned.add({'emoji': value('emoji'), 'label': value('label')});
        default:
          if (value('text').isEmpty) {
            _message('Completa todos los pasos.');
            return;
          }
          cleaned.add({'text': value('text')});
      }
    }
    final minimum = switch (widget.type) {
      'matching' || 'memory' || 'sorting' => 2,
      _ => 1,
    };
    if (_title.text.trim().isEmpty) {
      _message('Escribe un título para la actividad.');
      return;
    }
    if (cleaned.length < minimum) {
      _message('Agrega al menos $minimum elementos.');
      return;
    }
    Navigator.pop(context, {
      'type': widget.type,
      'title': _title.text.trim(),
      if (_explanation.trim().isNotEmpty) 'explanation': _explanation.trim(),
      if (widget.type == 'sorting')
        'instruction': _instruction.trim().isEmpty
            ? 'Ordena los pasos.'
            : _instruction.trim(),
      _listKey: cleaned,
    });
  }

  Widget _field(
    Map<String, dynamic> item,
    String key,
    String label, {
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextFormField(
        initialValue: item[key] as String? ?? '',
        maxLines: maxLines,
        onChanged: (value) => item[key] = value,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }

  Widget _options(Map<String, dynamic> item) {
    final options = item['options'] as List<String>;
    return Column(
      children: [
        for (var i = 0; i < options.length; i++)
          Row(
            children: [
              IconButton(
                tooltip: 'Marcar como correcta',
                icon: Icon(
                  item['answer'] == i
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: item['answer'] == i
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
                onPressed: () => setState(() => item['answer'] = i),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextFormField(
                    initialValue: options[i],
                    onChanged: (value) => options[i] = value,
                    decoration: InputDecoration(labelText: 'Opción ${i + 1}'),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  /// Campo de explicación de una pregunta: el estudiante lo ve al responder.
  Widget _explicacionField(Map<String, dynamic> item) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: TextFormField(
        initialValue: item['explanation'] as String? ?? '',
        minLines: 1,
        maxLines: 4,
        maxLength: 300,
        onChanged: (value) => item['explanation'] = value,
        decoration: const InputDecoration(
          labelText: 'Explicación (opcional)',
          helperText: 'El estudiante la ve al responder: por qué es correcta.',
          helperMaxLines: 2,
          prefixIcon: Icon(Icons.lightbulb_outline_rounded),
        ),
      ),
    );
  }

  Widget _itemCard(int index, Map<String, dynamic> item) {
    final fields = switch (widget.type) {
      'quiz' => [
        _field(item, 'prompt', 'Pregunta', maxLines: 2),
        _options(item),
        _explicacionField(item),
      ],
      'fillBlank' => [
        _field(
          item,
          'sentence',
          'Frase (usa ___ para el espacio)',
          maxLines: 2,
        ),
        _options(item),
        _explicacionField(item),
      ],
      'matching' => [
        _field(item, 'term', 'Término'),
        _field(item, 'definition', 'Definición'),
      ],
      'memory' => [
        _field(item, 'emoji', 'Emoji (ej. 🌳)'),
        _field(item, 'label', 'Nombre'),
      ],
      _ => [_field(item, 'text', 'Paso ${index + 1}')],
    };
    return Card(
      key: ValueKey(item['_k']),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Elemento ${index + 1}')),
                IconButton(
                  tooltip: 'Quitar',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _items.length <= 1
                      ? null
                      : () => setState(() => _items.removeAt(index)),
                ),
              ],
            ),
            ...fields,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: Text(_typeLabels[widget.type] ?? 'Actividad'),
        actions: const [BotonInicio()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _title,
            maxLength: 60,
            decoration: const InputDecoration(
              labelText: 'Título de la actividad',
            ),
          ),
          if (widget.type == 'sorting') ...[
            const SizedBox(height: 8),
            TextFormField(
              initialValue: _instruction,
              onChanged: (value) => _instruction = value,
              decoration: const InputDecoration(labelText: 'Instrucción'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Escribe los pasos en el orden correcto; se mezclarán al jugar.',
            ),
          ],
          const SizedBox(height: 8),
          TextFormField(
            initialValue: _explanation,
            minLines: 2,
            maxLines: 5,
            maxLength: 400,
            onChanged: (value) => _explanation = value,
            decoration: const InputDecoration(
              labelText: 'Explicación general (opcional)',
              helperText:
                  'Se muestra al terminar como "Lo que aprendiste". '
                  'Úsala para el dato clave o el porqué de la actividad.',
              helperMaxLines: 3,
              prefixIcon: Icon(Icons.menu_book_outlined),
            ),
          ),
          const SizedBox(height: 12),
          for (final entry in _items.indexed) _itemCard(entry.$1, entry.$2),
          OutlinedButton.icon(
            onPressed: () => setState(() => _items.add(_newItem())),
            icon: const Icon(Icons.add),
            label: const Text('Agregar elemento'),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.check),
            label: const Text('Guardar actividad'),
          ),
        ],
      ),
    );
  }
}
