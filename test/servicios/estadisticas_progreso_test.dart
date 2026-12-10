import 'package:flutter_test/flutter_test.dart';
import 'package:korulab/datos/catalogo_cursos.dart';
import 'package:korulab/paginas/pagina_tienda.dart';
import 'package:korulab/servicios/estadisticas_progreso.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Supabase no está iniciado en los tests: el servidor "no responde". Así se
// prueba lo que hace el teléfono sin conexión: muestra lo guardado y deja
// en espera las actividades para enviarlas después. Las reglas de
// estrellas, racha y protectores viven en el servidor
// (supabase/migrations/20261205_economia_en_servidor.sql).

DateTime _hoy() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

Future<ProgressStats> _cargar(Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final stats = ProgressStats();
  await stats.loadCourseProgress('ana');
  return stats;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('carga el progreso guardado del usuario', () async {
    final stats = await _cargar({
      'korulab_eko_stars_ana': 120,
      'korulab_correct_answers_ana': 8,
      'korulab_total_answers_ana': 10,
      'korulab_course_progress_ana': ['0:0', '0:1'],
    });
    expect(stats.isCourseProgressLoaded, isTrue);
    expect(stats.ekostrellas, 120);
    expect(stats.accuracyPercent, 80);
    expect(stats.accuracyRatio, closeTo(0.8, 1e-9));
    expect(stats.completedActivities, 2);
  });

  test('sin respuestas la precisión es 0', () async {
    final stats = await _cargar({});
    expect(stats.accuracyPercent, 0);
    expect(stats.accuracyRatio, 0);
  });

  Future<List<String>> pendientes() async {
    await pumpEventQueue();
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList('korulab_pendientes_ana') ?? [];
  }

  test('sin conexión se conserva lo guardado (el servidor aplica los '
      'protectores al volver)', () async {
    final stats = await _cargar({
      'korulab_daily_streak_ana': 5,
      'korulab_streak_protectors_ana': 2,
      'korulab_last_lesson_ana': _hoy()
          .subtract(const Duration(days: 3))
          .toIso8601String(),
    });
    expect(stats.streakProtectors, 2);
    expect(stats.dailyStreak, 5);
  });

  test('aplica lo que responde el servidor', () async {
    final stats = await _cargar({});
    final hoy = _hoy();
    stats.aplicarEconomia({
      'ekostrellas': 230,
      'racha': 4,
      'ultimo_dia':
          '${hoy.year}-${hoy.month.toString().padLeft(2, '0')}-'
          '${hoy.day.toString().padLeft(2, '0')}',
      'pistas': 2,
      'protectores': 1,
      'multiplicadores': 3,
      'segundos_intentos': 0,
    });
    expect(stats.ekostrellas, 230);
    expect(stats.dailyStreak, 4);
    expect(stats.estudioHoy, isTrue);
    expect(stats.hintCredits, 2);
    expect(stats.streakProtectors, 1);
    expect(stats.starMultipliers, 3);
    expect(stats.secondChances, 0);
  });

  group('reportLessonResult', () {
    test(
      'suma respuestas, marca la actividad y la envía al servidor',
      () async {
        final stats = await _cargar({});
        final actividad = courses[0].activities[0];

        stats.reportLessonResult(
          4,
          5,
          activity: actividad,
          incorrectAttempts: 1,
        );

        expect(stats.correctAnswers, 4);
        expect(stats.totalAnswers, 5);
        expect(stats.completedLessons, 1);
        expect(stats.isActivityCompleted(actividad), isTrue);
        // Las estrellas las da el servidor: el teléfono no se las suma solo.
        expect(stats.ekostrellas, 0);
        // Sin conexión queda en espera, con el resultado correcto.
        expect(await pendientes(), ['0:0|4|5']);
      },
    );

    test('más de 100 preguntas se escalan para el servidor', () async {
      final stats = await _cargar({});
      stats.reportLessonResult(150, 200, activity: courses[0].activities[0]);
      expect(await pendientes(), ['0:0|75|100']);
    });
  });

  group('tienda', () {
    test('sin conexión no se puede comprar', () async {
      final stats = await _cargar({
        'korulab_eko_stars_ana': RewardShopPage.hintPrice + 5,
      });
      expect(await stats.buyHint(), isFalse);
      expect(stats.ekostrellas, RewardShopPage.hintPrice + 5);
    });

    test('no se puede comprar antes de cargar el progreso', () async {
      final stats = ProgressStats();
      expect(await stats.buyHint(), isFalse);
      expect(await stats.buyStreakProtector(), isFalse);
      expect(await stats.buyStarMultiplier(), isFalse);
      expect(await stats.buySecondChance(), isFalse);
    });

    test('usar una ayuda la descuenta al instante', () async {
      final stats = await _cargar({'korulab_hint_credits_ana': 1});
      expect(stats.useHint(), isTrue);
      expect(stats.hintCredits, 0);
      expect(stats.useHint(), isFalse);
    });
  });

  test('un curso se desbloquea al completar todos los anteriores', () async {
    final stats = await _cargar({});
    expect(stats.isCourseUnlocked(0), isTrue);
    expect(stats.isCourseUnlocked(1), isFalse);

    for (final actividad in courses[0].activities) {
      stats.reportLessonResult(1, 1, activity: actividad);
    }
    expect(stats.isCourseUnlocked(1), isTrue);
    expect(stats.isActivityUnlocked(courses[1].activities[0]), isTrue);
  });

  test('las lecciones de profesor solo se completan una vez', () async {
    final stats = await _cargar({});
    expect(stats.completeTeacherLesson(7), isTrue);
    expect(stats.completeTeacherLesson(7), isFalse);
    expect(stats.isTeacherLessonCompleted(7), isTrue);
    expect(await pendientes(), ['teacher:7|1|1']);
  });
}
