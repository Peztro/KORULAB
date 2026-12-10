import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../cursos_docentes.dart';
import '../modelos/modelos_curso.dart';
import '../servicio_bd.dart';
import 'estadisticas_progreso.dart';

/// Tarea que un profe asigna: terminar una unidad (curso) antes de una fecha.
@immutable
class Tarea {
  const Tarea({
    required this.id,
    required this.profesor,
    required this.cursoId,
    required this.titulo,
    required this.instrucciones,
    required this.fechaLimite,
  });

  factory Tarea.desdeFila(Map<String, dynamic> f) => Tarea(
    id: (f['id'] as num).toInt(),
    profesor: f['profesor_username'] as String? ?? '',
    cursoId: (f['curso_id'] as num).toInt(),
    titulo: f['titulo'] as String? ?? '',
    instrucciones: f['instrucciones'] as String? ?? '',
    fechaLimite: DateTime.parse(f['fecha_limite'] as String),
  );

  final int id;
  final String profesor;
  final int cursoId;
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

/// Tarea con su curso ya armado y cuánto lleva el estudiante.
@immutable
class TareaConCurso {
  const TareaConCurso({
    required this.tarea,
    required this.curso,
    required this.fila,
  });

  final Tarea tarea;

  /// null si el curso se borró o no se pudo leer.
  final Course? curso;
  final Map<String, dynamic>? fila;

  int get total => curso?.activities.length ?? 0;
  int get hechas => curso == null
      ? 0
      : curso!.activities.where(progressStats.isActivityCompleted).length;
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

  /// Tareas con su curso armado, para el estudiante.
  static Future<List<TareaConCurso>> listarConCursos() async {
    final tareas = await listar();
    if (tareas.isEmpty) return const [];
    final filas = await DBService.getTeacherCourses();
    final porId = {for (final f in filas) (f['id'] as num).toInt(): f};
    return [
      for (final t in tareas)
        TareaConCurso(
          tarea: t,
          fila: porId[t.cursoId],
          curso: porId[t.cursoId] == null
              ? null
              : courseFromRow(porId[t.cursoId]!),
        ),
    ];
  }

  static Future<void> guardar({
    int? id,
    required String profesor,
    required int cursoId,
    required String titulo,
    required String instrucciones,
    required DateTime fechaLimite,
  }) async {
    final datos = {
      'curso_id': cursoId,
      'titulo': titulo.trim(),
      'instrucciones': instrucciones.trim(),
      'fecha_limite': _fecha(fechaLimite),
    };
    if (id == null) {
      await _db.from('tareas').insert({
        ...datos,
        'profesor_username': DBService.normalizeUsername(profesor),
      });
    } else {
      await _db.from('tareas').update(datos).eq('id', id);
    }
  }

  static Future<void> borrar(int id) =>
      _db.from('tareas').delete().eq('id', id);

  /// Referencias (las que usa el servidor) de las actividades de un curso.
  static List<String> referencias(Course curso) => [
    for (final a in curso.activities) progressStats.referenciaDe(a),
  ];

  static Future<List<AvanceEstudiante>> avanceCurso(Course curso) async {
    final data = await _db.rpc(
      'avance_curso',
      params: {'p_referencias': referencias(curso)},
    );
    return [
      for (final j in data as List)
        AvanceEstudiante.desdeJson(Map<String, dynamic>.from(j as Map)),
    ];
  }

  static Future<List<PreguntaDificil>> preguntasDificiles(Course curso) async {
    final data = await _db.rpc(
      'resumen_respuestas',
      params: {'p_referencias': referencias(curso)},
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
