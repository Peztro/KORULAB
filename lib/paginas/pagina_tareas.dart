import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../servicio_bd.dart';
import '../servicios/servicio_institucion.dart';
import '../servicios/servicio_tareas.dart';
import '../tema/tema_korulab.dart';
import '../widgets/boton_inicio.dart';
import '../widgets/ui_koru.dart';
import 'pagina_curso.dart';
import 'pagina_panel_curso.dart';
import 'pagina_ruta_eko.dart' show TeacherLessonPage;

const _meses = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];
const _dias = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];

/// "vie 5 dic".
String fechaCorta(DateTime d) =>
    '${_dias[d.weekday - 1]} ${d.day} ${_meses[d.month - 1]}';

/// "Vence hoy", "Vence mañana", "Faltan 3 días", "Venció hace 2 días".
String textoVencimiento(Tarea t) {
  final dias = t.diasRestantes();
  if (dias == 0) return 'Vence hoy';
  if (dias == 1) return 'Vence mañana';
  if (dias > 1) return 'Faltan $dias días · ${fechaCorta(t.fechaLimite)}';
  if (dias == -1) return 'Venció ayer';
  return 'Venció hace ${-dias} días';
}

// ─────────────────────────────────────────────
//  Estudiante
// ─────────────────────────────────────────────

/// Tareas pendientes en Inicio. No ocupa espacio si no hay ninguna.
class TarjetaTareas extends StatefulWidget {
  const TarjetaTareas({super.key, required this.username});

  final String username;

  @override
  State<TarjetaTareas> createState() => _TarjetaTareasState();
}

class _TarjetaTareasState extends State<TarjetaTareas> {
  List<TareaConCurso> _tareas = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
    // Al cambiar de curso cambian sus tareas.
    ServicioInstitucion.cursoActual.addListener(_cargar);
  }

  @override
  void dispose() {
    ServicioInstitucion.cursoActual.removeListener(_cargar);
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final tareas = await ServicioTareas.listarConCursos(
        grupo: ServicioInstitucion.cursoActual.value?.id,
      );
      if (mounted) setState(() => _tareas = tareas);
    } catch (_) {
      // Sin conexión o sin la migración: la tarjeta no aparece.
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendientes = [
      for (final t in _tareas)
        if (!t.completa && t.existe && t.tarea.diasRestantes() >= -7) t,
    ];
    if (pendientes.isEmpty) return const SizedBox.shrink();
    final proxima = pendientes.first.tarea;
    final urgente = proxima.diasRestantes() <= 1;
    final koru = context.koru;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FeatureCard(
        title: pendientes.length == 1
            ? 'Tienes 1 tarea'
            : 'Tienes ${pendientes.length} tareas',
        subtitle: '${proxima.titulo} · ${textoVencimiento(proxima)}',
        icon: Icons.assignment_rounded,
        color: urgente ? koru.fuego : koru.agua,
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => PaginaTareas(username: widget.username),
            ),
          );
          unawaited(_cargar());
        },
      ),
    );
  }
}

/// Todas las tareas del estudiante con su avance.
class PaginaTareas extends StatefulWidget {
  const PaginaTareas({super.key, required this.username});

  final String username;

  @override
  State<PaginaTareas> createState() => _PaginaTareasState();
}

class _PaginaTareasState extends State<PaginaTareas> {
  late Future<List<TareaConCurso>> _futuro = _cargar();

  Future<List<TareaConCurso>> _cargar() => ServicioTareas.listarConCursos(
    grupo: ServicioInstitucion.cursoActual.value?.id,
  );

  Future<void> _recargar() async {
    setState(() => _futuro = _cargar());
    await _futuro;
  }

  @override
  Widget build(BuildContext context) {
    final curso = ServicioInstitucion.cursoActual.value;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          curso == null ? 'Mis tareas' : 'Mis tareas · ${curso.nombre}',
        ),
        actions: const [BotonInicio()],
      ),
      body: FutureBuilder<List<TareaConCurso>>(
        future: _futuro,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return _Mensaje(
              texto: 'No se pudieron cargar las tareas. Revisa tu conexión.',
              onReintentar: _recargar,
            );
          }
          final tareas = [
            for (final t in snap.data ?? const <TareaConCurso>[])
              if (t.existe) t,
          ];
          if (tareas.isEmpty) {
            return const _Mensaje(
              texto: '¡Estás al día! Tus profes aún no han asignado tareas.',
            );
          }
          final pendientes = [
            for (final t in tareas)
              if (!t.completa) t,
          ];
          final hechas = [
            for (final t in tareas)
              if (t.completa) t,
          ];
          return RefreshIndicator(
            onRefresh: _recargar,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                if (pendientes.isNotEmpty) ...[
                  const SectionTitle('Pendientes'),
                  for (final t in pendientes)
                    _TarjetaTarea(item: t, onVolver: _recargar),
                ],
                if (hechas.isNotEmpty) ...[
                  const SectionTitle('Completadas'),
                  for (final t in hechas)
                    _TarjetaTarea(item: t, onVolver: _recargar),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TarjetaTarea extends StatelessWidget {
  const _TarjetaTarea({required this.item, required this.onVolver});

  final TareaConCurso item;
  final Future<void> Function() onVolver;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final koru = context.koru;
    final t = item.tarea;
    final vencida = !item.completa && t.diasRestantes() < 0;
    final color = item.completa
        ? koru.hoja
        : vencida
        ? theme.colorScheme.error
        : t.diasRestantes() <= 1
        ? koru.fuego
        : koru.agua;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconTile(
                  icon: item.completa
                      ? Icons.task_alt_rounded
                      : Icons.assignment_rounded,
                  color: color,
                  size: 40,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.titulo,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        item.completa ? '¡Completada!' : textoVencimiento(t),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${item.tipo}: ${item.nombre}',
              style: theme.textTheme.bodyMedium,
            ),
            if (t.instrucciones.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(t.instrucciones, style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: 10),
            Semantics(
              label: 'Avance: ${item.hechas} de ${item.total} actividades',
              excludeSemantics: true,
              child: Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: item.total == 0 ? 0 : item.hechas / item.total,
                        minHeight: 8,
                        color: color,
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${item.hechas}/${item.total}',
                    style: theme.textTheme.labelMedium,
                  ),
                ],
              ),
            ),
            if (!item.completa) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => item.esLeccion
                            ? TeacherLessonPage(lesson: item.leccion!)
                            : CoursePage(course: item.curso!, courseIndex: -1),
                      ),
                    );
                    await onVolver();
                  },
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    item.esLeccion ? 'Ir a la lección' : 'Ir a la unidad',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Mensaje extends StatelessWidget {
  const _Mensaje({required this.texto, this.onReintentar});

  final String texto;
  final VoidCallback? onReintentar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(texto, textAlign: TextAlign.center),
            if (onReintentar != null) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onReintentar,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Profe
// ─────────────────────────────────────────────

/// Tareas que el profe ha asignado: crear, editar, borrar y ver avance.
class PaginaGestionTareas extends StatefulWidget {
  const PaginaGestionTareas({super.key, required this.username});

  final String username;

  @override
  State<PaginaGestionTareas> createState() => _PaginaGestionTareasState();
}

class _PaginaGestionTareasState extends State<PaginaGestionTareas> {
  late Future<List<TareaConCurso>> _futuro = ServicioTareas.listarConCursos();
  bool _esAdmin = false;

  /// Nombre de cada curso, para mostrar a cuál va cada tarea.
  Map<int, String> _cursos = const {};

  @override
  void initState() {
    super.initState();
    DBService.isAdmin(widget.username).then((v) {
      if (mounted) setState(() => _esAdmin = v);
    });
    ServicioInstitucion.misGrupos().then((g) {
      if (!mounted) return;
      setState(() => _cursos = {for (final c in g) c.id: c.nombre});
    }, onError: (_) {});
  }

  Future<void> _recargar() async {
    setState(() => _futuro = ServicioTareas.listarConCursos());
    await _futuro;
  }

  Future<void> _editar([Tarea? tarea]) async {
    final guardada = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditorTarea(username: widget.username, tarea: tarea),
      ),
    );
    if (guardada == true) await _recargar();
  }

  Future<void> _borrar(Tarea tarea) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Eliminar tarea'),
        content: Text('¿Eliminar "${tarea.titulo}"? No se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ServicioTareas.borrar(tarea.id);
      await _recargar();
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo eliminar la tarea.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final yo = DBService.normalizeUsername(widget.username);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tareas asignadas'),
        actions: const [BotonInicio()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editar(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva tarea'),
      ),
      body: FutureBuilder<List<TareaConCurso>>(
        future: _futuro,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return _Mensaje(
              texto:
                  'No se pudieron cargar las tareas. Revisa tu conexión o '
                  'que la migración de tareas esté aplicada en Supabase.',
              onReintentar: _recargar,
            );
          }
          final tareas = [
            for (final t in snap.data ?? const <TareaConCurso>[])
              if (_esAdmin || t.tarea.profesor == yo) t,
          ];
          if (tareas.isEmpty) {
            return const _Mensaje(
              texto:
                  'Aún no has asignado tareas. Toca "Nueva tarea" para '
                  'pedir a uno o varios de tus cursos que terminen una '
                  'unidad o una lección antes de una fecha.',
            );
          }
          return RefreshIndicator(
            onRefresh: _recargar,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                for (final item in tareas)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const Icon(Icons.assignment_rounded),
                      title: Text(item.tarea.titulo),
                      subtitle: Text(
                        '${_cursos[item.tarea.grupoId] ?? (item.tarea.grupoId == null ? 'Todo el colegio' : 'Curso')}'
                        ' · ${item.tipo}: ${item.nombre}\n'
                        'Entrega: ${fechaCorta(item.tarea.fechaLimite)}',
                      ),
                      isThreeLine: true,
                      onTap: !item.existe
                          ? null
                          : () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PanelCurso(
                                  titulo: item.nombre,
                                  referencias: item.referencias,
                                  etiqueta: item.tipo,
                                  grupoId: item.tarea.grupoId,
                                  nombreGrupo: _cursos[item.tarea.grupoId],
                                  fechaLimite: item.tarea.fechaLimite,
                                  tituloTarea: item.tarea.titulo,
                                ),
                              ),
                            ),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Opciones de la tarea',
                        onSelected: (v) => v == 'editar'
                            ? _editar(item.tarea)
                            : _borrar(item.tarea),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'editar', child: Text('Editar')),
                          PopupMenuItem(
                            value: 'borrar',
                            child: Text('Eliminar'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Crear o editar una tarea. Al crearla se puede mandar a varios cursos a
/// la vez (queda una tarea por curso).
class EditorTarea extends StatefulWidget {
  const EditorTarea({
    super.key,
    required this.username,
    this.tarea,
    this.unidadInicial,
  });

  final String username;
  final Tarea? tarea;

  /// Unidad ya elegida (al asignar una unidad recién publicada).
  final int? unidadInicial;

  @override
  State<EditorTarea> createState() => _EditorTareaState();
}

class _EditorTareaState extends State<EditorTarea> {
  late final _titulo = TextEditingController(text: widget.tarea?.titulo);
  late final _instrucciones = TextEditingController(
    text: widget.tarea?.instrucciones,
  );
  late DateTime _fecha =
      widget.tarea?.fechaLimite ?? DateTime.now().add(const Duration(days: 7));
  late bool _esLeccion = widget.tarea?.leccionId != null;
  late int? _cursoId = widget.tarea?.cursoId ?? widget.unidadInicial;
  late int? _leccionId = widget.tarea?.leccionId;
  List<Map<String, dynamic>> _unidades = const [];
  List<Map<String, dynamic>> _lecciones = const [];
  List<Grupo> _grupos = const [];
  final Set<int> _elegidos = {};
  bool _guardando = false;

  bool get _editando => widget.tarea != null;

  @override
  void initState() {
    super.initState();
    DBService.getTeacherCourses().then((c) {
      if (!mounted) return;
      setState(() {
        _unidades = c;
        _sugerirTitulo();
      });
    }, onError: (_) {});
    DBService.getTeacherLessons().then((l) {
      if (mounted) setState(() => _lecciones = l);
    }, onError: (_) {});
    _cargarGrupos();
  }

  Future<void> _cargarGrupos() async {
    try {
      final esAdmin = await DBService.isAdmin(widget.username);
      final grupos = [
        for (final g in await ServicioInstitucion.misGrupos())
          if (g.activo && (esAdmin || g.soyMiembro)) g,
      ];
      if (!mounted) return;
      setState(() {
        _grupos = grupos;
        // Con un solo curso, ya queda marcado.
        if (grupos.length == 1) _elegidos.add(grupos.single.id);
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _titulo.dispose();
    _instrucciones.dispose();
    super.dispose();
  }

  void _sugerirTitulo() {
    if (_titulo.text.trim().isNotEmpty) return;
    final lista = _esLeccion ? _lecciones : _unidades;
    final id = _esLeccion ? _leccionId : _cursoId;
    final fila = lista.where((f) => f['id'] == id).firstOrNull;
    if (fila != null) _titulo.text = 'Terminar "${fila['title']}"';
  }

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fecha.isBefore(hoy) ? hoy : _fecha,
      firstDate: DateTime(hoy.year, hoy.month, hoy.day),
      lastDate: hoy.add(const Duration(days: 365)),
      helpText: 'Fecha límite',
    );
    if (elegida != null) setState(() => _fecha = elegida);
  }

  Future<void> _guardar() async {
    final messenger = ScaffoldMessenger.of(context);
    void aviso(String texto) =>
        messenger.showSnackBar(SnackBar(content: Text(texto)));
    if ((_esLeccion ? _leccionId : _cursoId) == null) {
      aviso(_esLeccion ? 'Elige la lección.' : 'Elige la unidad.');
      return;
    }
    if (!_editando && _elegidos.isEmpty) {
      aviso('Elige al menos un curso.');
      return;
    }
    if (_titulo.text.trim().isEmpty) {
      aviso('Escribe un título para la tarea.');
      return;
    }
    setState(() => _guardando = true);
    try {
      await ServicioTareas.guardar(
        id: widget.tarea?.id,
        profesor: widget.username,
        cursoId: _esLeccion ? null : _cursoId,
        leccionId: _esLeccion ? _leccionId : null,
        grupos: _elegidos.toList(),
        titulo: _titulo.text,
        instrucciones: _instrucciones.text,
        fechaLimite: _fecha,
      );
      if (!mounted) return;
      if (!_editando) {
        aviso(
          _elegidos.length == 1
              ? 'Tarea asignada.'
              : 'Tarea asignada a ${_elegidos.length} cursos.',
        );
      }
      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _guardando = false);
      aviso('No se pudo guardar la tarea.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lista = _esLeccion ? _lecciones : _unidades;
    final elegido = _esLeccion ? _leccionId : _cursoId;
    final cursoDeLaTarea = _grupos
        .where((g) => g.id == widget.tarea?.grupoId)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(_editando ? 'Editar tarea' : 'Nueva tarea'),
        actions: const [BotonInicio()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: false,
                label: Text('Unidad'),
                icon: Icon(Icons.route_rounded),
              ),
              ButtonSegment(
                value: true,
                label: Text('Lección'),
                icon: Icon(Icons.menu_book_rounded),
              ),
            ],
            selected: {_esLeccion},
            onSelectionChanged: _guardando
                ? null
                : (v) => setState(() {
                    _esLeccion = v.first;
                    _sugerirTitulo();
                  }),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            key: ValueKey('contenido-$_esLeccion'),
            initialValue: lista.any((c) => c['id'] == elegido) ? elegido : null,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: _esLeccion
                  ? 'Lección (Ruta Eko o Ekonsejos)'
                  : 'Unidad de Ruta Eko',
            ),
            items: [
              for (final c in lista)
                DropdownMenuItem(
                  value: (c['id'] as num).toInt(),
                  child: Text(
                    _esLeccion &&
                            c['destination'] ==
                                DBService.lessonDestinationKorucol
                        ? '${c['title']} (Ekonsejos)'
                        : c['title'] as String? ?? 'Sin título',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _guardando
                ? null
                : (v) => setState(() {
                    if (_esLeccion) {
                      _leccionId = v;
                    } else {
                      _cursoId = v;
                    }
                    _sugerirTitulo();
                  }),
          ),
          const SizedBox(height: 16),
          if (_editando)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.groups_rounded),
              title: const Text('Curso'),
              subtitle: Text(
                cursoDeLaTarea?.nombre ??
                    (widget.tarea?.grupoId == null
                        ? 'Todo el colegio'
                        : 'Curso'),
              ),
            )
          else ...[
            Text('Cursos', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              'Marca uno o varios: cada curso recibe su tarea.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            if (_grupos.isEmpty)
              const Text(
                'Aún no estás en ningún curso. Pídele al coordinador que te '
                'agregue.',
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final g in _grupos)
                    FilterChip(
                      label: Text(g.nombre),
                      selected: _elegidos.contains(g.id),
                      onSelected: _guardando
                          ? null
                          : (v) => setState(
                              () => v
                                  ? _elegidos.add(g.id)
                                  : _elegidos.remove(g.id),
                            ),
                    ),
                ],
              ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _titulo,
            enabled: !_guardando,
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'Título'),
          ),
          TextField(
            controller: _instrucciones,
            enabled: !_guardando,
            maxLength: 500,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Instrucciones (opcional)',
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_rounded),
            title: const Text('Fecha límite'),
            subtitle: Text(fechaCorta(_fecha)),
            trailing: const Icon(Icons.edit_calendar_rounded),
            onTap: _guardando ? null : _elegirFecha,
          ),
          const SizedBox(height: 8),
          Text(
            'Los estudiantes de esos cursos la verán en Inicio y recibirán '
            'una notificación. Se marca como hecha cuando terminan '
            '${_esLeccion ? 'la lección' : 'todas las actividades de la unidad'}.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _guardando ? null : _guardar,
            icon: const Icon(Icons.save_outlined),
            label: Text(
              _guardando
                  ? 'Guardando...'
                  : !_editando && _elegidos.length > 1
                  ? 'Asignar a ${_elegidos.length} cursos'
                  : 'Guardar tarea',
            ),
          ),
        ],
      ),
    );
  }
}
