import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../cursos_docentes.dart';
import '../modelos/modelos_curso.dart';
import '../servicio_bd.dart';
import 'estadisticas_progreso.dart';

/// Tarea que un profe asigna a un curso: terminar una unidad de Ruta Eko o
/// una lección (de Ruta Eko o Ekonsejos) antes de una fecha.
@immutable
class Tarea {
  const Tarea({
    required this.id,
    required this.profesor,
    required this.cursoId,
    required this.titulo,
    this.leccionId,
    this.grupoId,
    required this.instrucciones,
    required this.fechaLimite,
  });

  factory Tarea.desdeFila(Map<String, dynamic> f) => Tarea(
    id: (f['id'] as num).toInt(),
    profesor: f['profesor_username'] as String? ?? '',
    cursoId: (f['curso_id'] as num?)?.toInt(),
    leccionId: (f['leccion_id'] as num?)?.toInt(),
    grupoId: (f['grupo_id'] as num?)?.toInt(),
    titulo: f['titulo'] as String? ?? '',
    instrucciones: f['instrucciones'] as String? ?? '',
    fechaLimite: DateTime.parse(f['fecha_limite'] as String),
  );

  final int id;
  final String profesor;

  /// La unidad que pide (o null si pide una lección).
  final int? cursoId;

  /// La lección que pide (o null si pide una unidad).
  final int? leccionId;

  /// Curso (grupo) al que va. null = tareas antiguas, de todo el colegio.
  final int? grupoId;
  final String titulo;
  final String instrucciones;

  /// Último día para entregar (incluido).
  final DateTime fechaLimite;

  /// Días que faltan contando hoy (0 = vence hoy; negativo = vencida).
  int diasRestantes([DateTime? ahora]) {
    final hoy = _soloFecha(ahora ?? DateTime.now());
    return _soloFecha(fechaLimite).difference(hoy).inDays;
  }
}

DateTime _soloFecha(DateTime d) => DateTime(d.year, d.month, d.day);

/// Tarea con su unidad o lección ya armada y cuánto lleva el estudiante.
@immutable
class TareaConCurso {
  const TareaConCurso({
    required this.tarea,
    required this.curso,
    required this.fila,
    this.leccion,
  });

  final Tarea tarea;

  /// La unidad (null si se borró, no se pudo leer o la tarea es una lección).
  final Course? curso;
  final Map<String, dynamic>? fila;

  /// La lección (fila de teacher_lessons) si la tarea pide una.
  final Map<String, dynamic>? leccion;

  /// false si lo que pedía se borró.
  bool get existe => curso != null || leccion != null;

  bool get esLeccion => leccion != null;

  String get nombre =>
      curso?.title ?? leccion?['title'] as String? ?? 'Contenido eliminado';

  /// "Unidad", "Lección" o "Ekonsejo".
  String get tipo => curso != null
      ? 'Unidad'
      : leccion?['destination'] == DBService.lessonDestinationKorucol
      ? 'Ekonsejo'
      : 'Lección';

  /// Referencias de lo que hay que completar (las que guarda el servidor).
  List<String> get referencias => curso != null
      ? ServicioTareas.referencias(curso!)
      : leccion != null
      ? ['teacher:${leccion!['id']}']
      : const [];

  int get total => curso?.activities.length ?? (leccion != null ? 1 : 0);
  int get hechas => curso != null
      ? curso!.activities.where(progressStats.isActivityCompleted).length
      : leccion != null &&
            progressStats.isTeacherLessonCompleted(
              (leccion!['id'] as num).toInt(),
            )
      ? 1
      : 0;
  bool get completa => total > 0 && hechas >= total;
}

/// Avance de un estudiante en un curso (panel del profe).
@immutable
class AvanceEstudiante {
  const AvanceEstudiante({
    required this.username,
    required this.nombre,
    required this.completadas,
    this.completoEl,
    this.ultima,
  });

  factory AvanceEstudiante.desdeJson(Map<String, dynamic> j) =>
      AvanceEstudiante(
        username: j['username'] as String? ?? '',
        nombre: j['nombre'] as String? ?? '',
        completadas: (j['completadas'] as num?)?.toInt() ?? 0,
        completoEl: DateTime.tryParse(j['completo_el'] as String? ?? ''),
        ultima: DateTime.tryParse(j['ultima'] as String? ?? ''),
      );

  final String username;
  final String nombre;
  final int completadas;

  /// Día en que terminó todas las actividades (null si le faltan).
  final DateTime? completoEl;

  /// Último día en que hizo alguna actividad del curso.
  final DateTime? ultima;
}

/// Una pregunta con sus intentos y fallos (panel del profe).
@immutable
class PreguntaDificil {
  const PreguntaDificil({
    required this.referencia,
    required this.pregunta,
    required this.intentos,
    required this.fallos,
    required this.estudiantes,
  });

  factory PreguntaDificil.desdeJson(Map<String, dynamic> j) => PreguntaDificil(
    referencia: j['referencia'] as String? ?? '',
    pregunta: j['pregunta'] as String? ?? '',
    intentos: (j['intentos'] as num?)?.toInt() ?? 0,
    fallos: (j['fallos'] as num?)?.toInt() ?? 0,
    estudiantes: (j['estudiantes'] as num?)?.toInt() ?? 0,
  );

  final String referencia;
  final String pregunta;
  final int intentos;
  final int fallos;
  final int estudiantes;

  double get tasaFallo => intentos == 0 ? 0 : fallos / intentos;
}

/// Tareas, avance por curso y respuestas por pregunta
/// (supabase/migrations/20261206000000_misiones_retos_tareas.sql).
abstract final class ServicioTareas {
  static SupabaseClient get _db => Supabase.instance.client;

  static String _fecha(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static Future<List<Tarea>> listar() async {
    final data = await _db
        .from('tareas')
        .select()
        .order('fecha_limite', ascending: true);
    return [
      for (final f in data as List)
        Tarea.desdeFila(Map<String, dynamic>.from(f as Map)),
    ];
  }

  /// Tareas con su unidad o lección armada. Con [grupo], solo las de ese
  /// curso y las antiguas de todo el colegio (lo que ve el estudiante en
  /// su curso actual).
  static Future<List<TareaConCurso>> listarConCursos({int? grupo}) async {
    final tareas = [
      for (final t in await listar())
        if (grupo == null || t.grupoId == null || t.grupoId == grupo) t,
    ];
    if (tareas.isEmpty) return const [];
    final filas = await DBService.getTeacherCourses();
    final porId = {for (final f in filas) (f['id'] as num).toInt(): f};
    final lecciones = tareas.any((t) => t.leccionId != null)
        ? {
            for (final l in await DBService.getTeacherLessons())
              (l['id'] as num).toInt(): l,
          }
        : const <int, Map<String, dynamic>>{};
    return [
      for (final t in tareas)
        TareaConCurso(
          tarea: t,
          fila: porId[t.cursoId],
          curso: porId[t.cursoId] == null
              ? null
              : courseFromRow(porId[t.cursoId]!),
          leccion: lecciones[t.leccionId],
        ),
    ];
  }

  /// Crea la tarea en cada curso de [grupos] (una por curso) o, con [id],
  /// edita esa tarea (sin cambiarle el curso). Pide [cursoId] (una unidad)
  /// o [leccionId] (una lección).
  static Future<void> guardar({
    int? id,
    required String profesor,
    int? cursoId,
    int? leccionId,
    List<int> grupos = const [],
    required String titulo,
    required String instrucciones,
    required DateTime fechaLimite,
  }) async {
    assert((cursoId == null) != (leccionId == null));
    final datos = {
      'curso_id': cursoId,
      'leccion_id': leccionId,
      'titulo': titulo.trim(),
      'instrucciones': instrucciones.trim(),
      'fecha_limite': _fecha(fechaLimite),
    };
    if (id != null) {
      await _db.from('tareas').update(datos).eq('id', id);
      return;
    }
    if (grupos.isEmpty) throw ArgumentError('Elige al menos un curso.');
    await _db.from('tareas').insert([
      for (final g in grupos)
        {
          ...datos,
          'grupo_id': g,
          'profesor_username': DBService.normalizeUsername(profesor),
        },
    ]);
  }

  static Future<void> borrar(int id) =>
      _db.from('tareas').delete().eq('id', id);

  /// Referencias (las que usa el servidor) de las actividades de un curso.
  static List<String> referencias(Course curso) => [
    for (final a in curso.activities) progressStats.referenciaDe(a),
  ];

  /// Avance en esas actividades de los estudiantes de [grupo] (o de todo
  /// el colegio si es null).
  static Future<List<AvanceEstudiante>> avance(
    List<String> referencias, {
    int? grupo,
  }) async {
    final data = await _db.rpc(
      'avance_curso',
      params: {'p_referencias': referencias, 'p_grupo': grupo},
    );
    return [
      for (final j in data as List)
        AvanceEstudiante.desdeJson(Map<String, dynamic>.from(j as Map)),
    ];
  }

  static Future<List<PreguntaDificil>> preguntasDificiles(
    List<String> referencias, {
    int? grupo,
  }) async {
    final data = await _db.rpc(
      'resumen_respuestas',
      params: {'p_referencias': referencias, 'p_grupo': grupo},
    );
    return [
      for (final j in data as List)
        PreguntaDificil.desdeJson(Map<String, dynamic>.from(j as Map)),
    ];
  }

  /// Anota una respuesta para el panel del profe. Nunca interrumpe la
  /// actividad: si falla (sin conexión), simplemente no se anota.
  static void registrarRespuesta(
    LessonActivity actividad,
    String pregunta,
    bool correcta,
  ) {
    final usuario = _db.auth.currentUser?.id;
    if (usuario == null) return;
    final texto = pregunta.length > 400 ? pregunta.substring(0, 400) : pregunta;
    unawaited(
      _db
          .from('respuestas_actividad')
          .insert({
            'user_id': usuario,
            'referencia': progressStats.referenciaDe(actividad),
            'pregunta': texto,
            'correcta': correcta,
          })
          .then((_) {}, onError: (_) {}),
    );
  }
}
