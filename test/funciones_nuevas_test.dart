import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:korulab/cursos_docentes.dart';
import 'package:korulab/datos/catalogo_cursos.dart';
import 'package:korulab/juegos/datos_juegos.dart';
import 'package:korulab/modelos/modelos_curso.dart';
import 'package:korulab/servicios/servicio_logros.dart';
import 'package:korulab/servicios/servicio_misiones.dart';
import 'package:korulab/servicios/servicio_retos.dart';
import 'package:korulab/servicios/servicio_tareas.dart';
import 'package:korulab/tema/tema_korulab.dart';
import 'package:korulab/widgets/aviso_conexion.dart';

void main() {
  group('Explicaciones', () {
    test('todas las preguntas y actividades base tienen explicación', () {
      for (final course in courses) {
        for (final activity in course.activities) {
          if (activity is QuizActivity) {
            for (final q in activity.questions) {
              expect(q.explanation, isNotNull, reason: q.prompt);
            }
          } else if (activity is FillBlankActivity) {
            for (final q in activity.questions) {
              expect(q.explanation, isNotNull, reason: q.sentence);
            }
          } else {
            expect(activity.explanation, isNotNull, reason: activity.title);
          }
        }
      }
    });

    test('se guardan y se leen en el JSON de los cursos', () {
      final json = encodeCourseActivities(courses.first);
      final quiz =
          activityFromJson(
                Map<String, dynamic>.from(
                  (jsonDecode(json) as List).first as Map,
                ),
              )!
              as QuizActivity;
      expect(quiz.questions.first.explanation, isNotEmpty);
    });

    test('las filas viejas sin explicación la toman del contenido base', () {
      final original = courses.first.activities.first as QuizActivity;
      final sinExplicacion = {
        'type': 'quiz',
        'title': original.title,
        'questions': [
          {
            'prompt': original.questions.first.prompt,
            'options': original.questions.first.options,
            'answer': 0,
          },
        ],
      };
      final leida = activityFromJson(sinExplicacion)! as QuizActivity;
      expect(
        leida.questions.first.explanation,
        original.questions.first.explanation,
      );
    });

    test('una explicación propia del profe tiene prioridad', () {
      final leida =
          activityFromJson({
                'type': 'quiz',
                'title': 'Mío',
                'questions': [
                  {
                    'prompt': '¿Qué produce la energía solar?',
                    'options': ['Electricidad', 'Humo'],
                    'answer': 0,
                    'explanation': 'Explicación del profe',
                  },
                ],
              })!
              as QuizActivity;
      expect(leida.questions.first.explanation, 'Explicación del profe');
    });
  });

  group('Logros', () {
    Logro logro(String id) => catalogoLogros.firstWhere((l) => l.id == id);

    test('ids únicos', () {
      final ids = catalogoLogros.map((l) => l.id).toSet();
      expect(ids.length, catalogoLogros.length);
    });

    test('se cumplen con los datos correctos', () {
      expect(logro('primeros_pasos').cumplido(const DatosLogros()), isFalse);
      expect(
        logro('primeros_pasos').cumplido(const DatosLogros(actividades: 1)),
        isTrue,
      );
      expect(logro('racha_7').cumplido(const DatosLogros(racha: 6)), isFalse);
      expect(logro('racha_7').cumplido(const DatosLogros(racha: 7)), isTrue);
    });

    test('puntería exige 90 % de precisión', () {
      final l = logro('punteria');
      expect(
        l.cumplido(const DatosLogros(respuestas: 80, precision: 85)),
        isFalse,
      );
      expect(
        l.cumplido(const DatosLogros(respuestas: 80, precision: 92)),
        isTrue,
      );
    });

    test('explorador cuenta la sopa una sola vez', () {
      final l = logro('explorador');
      expect(
        l.progreso(
          const DatosLogros(
            records: {
              JuegoDiverKoru.sopaFacil: 100,
              JuegoDiverKoru.sopaDificil: 300,
              JuegoDiverKoru.gotas: 5,
            },
          ),
        ),
        2,
      );
    });
  });

  test('misión: lee el JSON del servidor', () {
    final m = Mision.desdeJson({
      'id': 'diaria_juego',
      'periodo': 'diaria',
      'titulo': 'Un rato en DiverKoru',
      'descripcion': '',
      'meta': 1,
      'progreso': 1,
      'recompensa': 10,
      'reclamada': false,
    });
    expect(m.semanal, isFalse);
    expect(m.porReclamar, isTrue);
    expect(m.avance, 1);
  });

  test('reto: "ganado" se cuenta desde el retado', () {
    RetoAmigo reto(String estado, bool enviado) => RetoAmigo.desdeJson({
      'id': 1,
      'juego': 'trivia',
      'marca': 10,
      'estado': estado,
      'enviado': enviado,
    });
    expect(reto('ganado', false).loGane, isTrue);
    expect(reto('ganado', true).loGane, isFalse);
    expect(reto('perdido', true).loGane, isTrue);
    expect(reto('aceptado', true).loGane, isNull);
    expect(reto('pendiente', false).abierto, isTrue);
  });

  test('tarea: días restantes', () {
    final t = Tarea.desdeFila({
      'id': 1,
      'profesor_username': 'p.yuli',
      'curso_id': 3,
      'titulo': 'Terminar',
      'fecha_limite': '2026-12-10',
    });
    expect(t.diasRestantes(DateTime(2026, 12, 10, 18)), 0);
    expect(t.diasRestantes(DateTime(2026, 12, 8)), 2);
    expect(t.diasRestantes(DateTime(2026, 12, 12)), -2);
  });

  test('tarea de una lección para un curso', () {
    final t = Tarea.desdeFila({
      'id': 2,
      'profesor_username': 'p.yuli',
      'curso_id': null,
      'leccion_id': 7,
      'grupo_id': 901,
      'titulo': 'Leer',
      'fecha_limite': '2026-12-10',
    });
    expect(t.cursoId, isNull);
    expect(t.leccionId, 7);
    expect(t.grupoId, 901);

    final leccion = TareaConCurso(
      tarea: t,
      curso: null,
      fila: null,
      leccion: const {'id': 7, 'title': 'El agua', 'destination': 'korucol'},
    );
    expect(leccion.existe, isTrue);
    expect(leccion.esLeccion, isTrue);
    expect(leccion.tipo, 'Ekonsejo');
    expect(leccion.nombre, 'El agua');
    expect(leccion.referencias, ['teacher:7']);
    expect(leccion.total, 1);

    final borrada = TareaConCurso(tarea: t, curso: null, fila: null);
    expect(borrada.existe, isFalse);
    expect(borrada.nombre, 'Contenido eliminado');
    expect(borrada.total, 0);
  });

  testWidgets('la franja aparece sin conexión y avisa al volver', (
    tester,
  ) async {
    final conexion = ValueNotifier(true);
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTemaKorulab(Brightness.light),
        home: AvisoConexion(
          conexion: conexion,
          child: const Scaffold(body: Text('contenido')),
        ),
      ),
    );
    expect(find.textContaining('Sin conexión'), findsNothing);

    conexion.value = false;
    await tester.pumpAndSettle();
    expect(find.textContaining('Sin conexión'), findsOneWidget);
    expect(find.text('contenido'), findsOneWidget);

    conexion.value = true;
    await tester.pumpAndSettle();
    expect(find.text('¡Conexión restablecida!'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('¡Conexión restablecida!'), findsNothing);
  });
}
