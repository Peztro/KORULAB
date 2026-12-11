import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../cursos_docentes.dart';
import '../modelos/modelos_curso.dart';
import '../servicio_bd.dart';
import '../servicios/servicio_institucion.dart';
import '../servicios/servicio_tareas.dart';
import '../tema/tema_korulab.dart';
import '../widgets/boton_inicio.dart';
import '../widgets/ui_koru.dart';
import 'pagina_tareas.dart';

/// Elige un curso y una unidad para ver su panel. El profe ve solo sus
/// cursos; el administrador, todos los del colegio.
class PaginaPanelCursos extends StatefulWidget {
  const PaginaPanelCursos({super.key, required this.username});

  final String username;

  @override
  State<PaginaPanelCursos> createState() => _PaginaPanelCursosState();
}

class _PaginaPanelCursosState extends State<PaginaPanelCursos> {
  late Future<(List<Grupo>, List<Map<String, dynamic>>)> _futuro = _cargar();
  int? _grupoId;

  Future<(List<Grupo>, List<Map<String, dynamic>>)> _cargar() async {
    final esAdmin = await DBService.isAdmin(widget.username);
    final grupos = [
      for (final g in await ServicioInstitucion.misGrupos())
        if (g.activo && (esAdmin || g.soyMiembro)) g,
    ];
    final unidades = await DBService.getTeacherCourses();
    return (grupos, unidades);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Avance por unidad'),
        actions: const [BotonInicio()],
      ),
      body: FutureBuilder<(List<Grupo>, List<Map<String, dynamic>>)>(
        future: _futuro,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: TextButton.icon(
                onPressed: () => setState(() => _futuro = _cargar()),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('No se pudo cargar. Reintentar'),
              ),
            );
          }
          final (grupos, filas) = snap.data!;
          if (grupos.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Aún no estás en ningún curso. Pídele al coordinador de tu '
                  'colegio que te agregue.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final grupo =
              grupos.where((g) => g.id == _grupoId).firstOrNull ?? grupos.first;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              DropdownButtonFormField<int>(
                initialValue: grupo.id,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Curso',
                  prefixIcon: Icon(Icons.groups_rounded),
                ),
                items: [
                  for (final g in grupos)
                    DropdownMenuItem(
                      value: g.id,
                      child: Text(
                        '${g.nombre} (${g.estudiantes})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _grupoId = v),
              ),
              const SizedBox(height: 12),
              Text(
                filas.isEmpty
                    ? 'Aún no hay unidades.'
                    : 'Elige una unidad para ver el avance de los estudiantes '
                          'de ${grupo.nombre} y las preguntas que más se les '
                          'dificultan.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              for (final fila in filas)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const Icon(Icons.insights_rounded),
                    title: Text(fila['title'] as String? ?? 'Unidad'),
                    subtitle: Text(
                      fila['teacher_name'] as String? ??
                          '@${fila['teacher_username']}',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PanelCurso.deUnidad(
                          curso: courseFromRow(fila),
                          grupoId: grupo.id,
                          nombreGrupo: grupo.nombre,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Estado de un estudiante frente a la unidad (y a la fecha, si hay tarea).
enum _Estado { completo, tarde, enCurso, sinEmpezar, atrasado }

/// Panel de una unidad: avance por estudiante y preguntas más falladas.
class PanelCurso extends StatefulWidget {
  const PanelCurso({
    super.key,
    required this.titulo,
    required this.referencias,
    this.etiqueta = 'Unidad',
    this.grupoId,
    this.nombreGrupo,
    this.fechaLimite,
    this.tituloTarea,
  });

  /// Panel de una unidad de Ruta Eko.
  PanelCurso.deUnidad({
    Key? key,
    required Course curso,
    int? grupoId,
    String? nombreGrupo,
    DateTime? fechaLimite,
    String? tituloTarea,
  }) : this(
         key: key,
         titulo: curso.title,
         referencias: ServicioTareas.referencias(curso),
         grupoId: grupoId,
         nombreGrupo: nombreGrupo,
         fechaLimite: fechaLimite,
         tituloTarea: tituloTarea,
       );

  /// Nombre de la unidad o lección.
  final String titulo;

  /// Actividades que cuentan (las referencias que guarda el servidor).
  final List<String> referencias;

  /// "Unidad" o "Lección".
  final String etiqueta;

  /// Solo los estudiantes de este curso (null = todo el colegio).
  final int? grupoId;
  final String? nombreGrupo;

  /// Si viene de una tarea, se marca quién entregó a tiempo.
  final DateTime? fechaLimite;
  final String? tituloTarea;

  @override
  State<PanelCurso> createState() => _PanelCursoState();
}

class _PanelCursoState extends State<PanelCurso> {
  late Future<List<AvanceEstudiante>> _avance = _cargarAvance();
  late Future<List<PreguntaDificil>> _preguntas = _cargarPreguntas();

  Future<List<AvanceEstudiante>> _cargarAvance() =>
      ServicioTareas.avance(widget.referencias, grupo: widget.grupoId);
  Future<List<PreguntaDificil>> _cargarPreguntas() =>
      ServicioTareas.preguntasDificiles(
        widget.referencias,
        grupo: widget.grupoId,
      );

  int get _total => widget.referencias.length;

  _Estado _estado(AvanceEstudiante a) {
    final limite = widget.fechaLimite;
    final vencida =
        limite != null &&
        DateTime.now().isAfter(
          DateTime(limite.year, limite.month, limite.day, 23, 59, 59),
        );
    if (a.completoEl != null) {
      if (limite != null &&
          a.completoEl!.isAfter(
            DateTime(limite.year, limite.month, limite.day),
          )) {
        return _Estado.tarde;
      }
      return _Estado.completo;
    }
    if (vencida) return _Estado.atrasado;
    return a.completadas == 0 ? _Estado.sinEmpezar : _Estado.enCurso;
  }

  String _textoEstado(_Estado e) => switch (e) {
    _Estado.completo => widget.fechaLimite == null ? 'Completó' : 'A tiempo',
    _Estado.tarde => 'Entregó tarde',
    _Estado.enCurso => 'En curso',
    _Estado.sinEmpezar => 'Sin empezar',
    _Estado.atrasado => 'No entregó',
  };

  Color _colorEstado(BuildContext context, _Estado e) => switch (e) {
    _Estado.completo => context.koru.hoja,
    _Estado.tarde => context.koru.oro,
    _Estado.enCurso => context.koru.agua,
    _Estado.sinEmpezar => Theme.of(context).colorScheme.outline,
    _Estado.atrasado => Theme.of(context).colorScheme.error,
  };

  Future<void> _recargar() async {
    setState(() {
      _avance = _cargarAvance();
      _preguntas = _cargarPreguntas();
    });
    await Future.wait([_avance, _preguntas]);
  }

  String _csvCampo(String v) => '"${v.replaceAll('"', '""')}"';

  Future<void> _copiarCsv() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final avance = await _avance;
      final preguntas = await _preguntas;
      final b = StringBuffer()
        ..writeln(
          'Estudiante,Usuario,Actividades completadas,Total,Estado,'
          'Completó el,Última actividad',
        );
      for (final a in avance) {
        b.writeln(
          [
            _csvCampo(a.nombre),
            _csvCampo('@${a.username}'),
            a.completadas,
            _total,
            _csvCampo(_textoEstado(_estado(a))),
            a.completoEl == null ? '' : fechaCorta(a.completoEl!),
            a.ultima == null ? '' : fechaCorta(a.ultima!),
          ].join(','),
        );
      }
      if (preguntas.isNotEmpty) {
        b
          ..writeln()
          ..writeln('Pregunta,Intentos,Fallos,% de fallo,Estudiantes');
        for (final p in preguntas) {
          b.writeln(
            [
              _csvCampo(p.pregunta),
              p.intentos,
              p.fallos,
              (p.tasaFallo * 100).round(),
              p.estudiantes,
            ].join(','),
          );
        }
      }
      await Clipboard.setData(ClipboardData(text: b.toString()));
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Copiado como CSV. Pégalo en Excel o Google Sheets.'),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No se pudo copiar el informe.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.tituloTarea ?? widget.titulo),
          actions: [
            IconButton(
              tooltip: 'Copiar informe (CSV)',
              icon: const Icon(Icons.copy_all_rounded),
              onPressed: _copiarCsv,
            ),
            const BotonInicio(),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Estudiantes'),
              Tab(text: 'Preguntas difíciles'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            RefreshIndicator(
              onRefresh: _recargar,
              child: FutureBuilder<List<AvanceEstudiante>>(
                future: _avance,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return _error(
                      'No se pudo cargar el avance. Revisa tu conexión o que '
                      'la migración del panel esté aplicada en Supabase.',
                    );
                  }
                  final lista = [...?snap.data]
                    ..sort((a, b) {
                      final orden = _estado(
                        a,
                      ).index.compareTo(_estado(b).index);
                      return orden != 0
                          ? -orden
                          : a.completadas.compareTo(b.completadas);
                    });
                  final conteo = <_Estado, int>{};
                  for (final a in lista) {
                    conteo.update(_estado(a), (v) => v + 1, ifAbsent: () => 1);
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: [
                      Text(
                        [
                          '${widget.etiqueta}: ${widget.titulo}',
                          if (widget.nombreGrupo != null)
                            'Curso: ${widget.nombreGrupo}',
                          if (widget.fechaLimite != null)
                            'Entrega: ${fechaCorta(widget.fechaLimite!)}',
                        ].join(' · '),
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final e in _Estado.values)
                            if ((conteo[e] ?? 0) > 0)
                              StatPill(
                                icon: Icons.circle,
                                value: '${conteo[e]} ${_textoEstado(e)}',
                                color: _colorEstado(context, e),
                              ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (lista.isEmpty)
                        const Text('Aún no hay estudiantes registrados.'),
                      for (final a in lista) _filaEstudiante(context, a),
                    ],
                  );
                },
              ),
            ),
            RefreshIndicator(
              onRefresh: _recargar,
              child: FutureBuilder<List<PreguntaDificil>>(
                future: _preguntas,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return _error('No se pudo cargar el resumen.');
                  }
                  final lista = [
                    for (final p in snap.data ?? const <PreguntaDificil>[])
                      if (p.intentos > 0) p,
                  ];
                  if (lista.isEmpty) {
                    return _error(
                      'Todavía no hay respuestas registradas en esta unidad. '
                      'Aparecerán cuando los estudiantes respondan quizzes '
                      'y frases para completar.',
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: [
                      Text(
                        'Ordenadas de la que más se falla a la que menos. '
                        'Úsalas para reforzar el tema en clase o mejorar la '
                        'explicación de la pregunta.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      for (final p in lista) _filaPregunta(context, p),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _error(String texto) => ListView(
    padding: const EdgeInsets.all(24),
    children: [Text(texto, textAlign: TextAlign.center)],
  );

  Widget _filaEstudiante(BuildContext context, AvanceEstudiante a) {
    final theme = Theme.of(context);
    final e = _estado(a);
    final color = _colorEstado(context, e);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(a.nombre),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: _total == 0 ? 0 : a.completadas / _total,
                minHeight: 6,
                color: color,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${a.completadas} de $_total actividades'
              '${a.ultima == null ? '' : ' · última: ${fechaCorta(a.ultima!)}'}',
            ),
          ],
        ),
        trailing: Text(
          _textoEstado(e),
          style: theme.textTheme.labelMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _filaPregunta(BuildContext context, PreguntaDificil p) {
    final theme = Theme.of(context);
    final pct = (p.tasaFallo * 100).round();
    final color = pct >= 50
        ? theme.colorScheme.error
        : pct >= 25
        ? context.koru.oro
        : context.koru.hoja;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 56,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(KoruRadius.s),
              ),
              child: Column(
                children: [
                  Text(
                    '$pct%',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text('fallo', style: theme.textTheme.labelSmall),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.pregunta, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 4),
                  Text(
                    '${p.fallos} fallos en ${p.intentos} intentos · '
                    '${p.estudiantes} '
                    '${p.estudiantes == 1 ? 'estudiante' : 'estudiantes'}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
