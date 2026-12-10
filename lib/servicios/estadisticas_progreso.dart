import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../datos/catalogo_cursos.dart';
import '../servicio_bd.dart';
import '../modelos/modelos_curso.dart';
import '../paginas/pagina_tienda.dart';

/// Estadísticas del usuario: lecciones, precisión, racha, ekostrellas e
/// inventario de la tienda.
///
/// Las ekostrellas, la racha y el inventario los decide el servidor
/// (supabase/migrations/20261205000000_economia_en_servidor.sql): el teléfono solo
/// guarda una copia para mostrarla rápido. Si al terminar una lección no hay
/// conexión, el resultado queda en espera y se envía la próxima vez.
class ProgressStats extends ChangeNotifier {
  static SupabaseClient get _db => Supabase.instance.client;

  int _correctAnswers = 0;
  int _totalAnswers = 0;
  int _completedLessons = 0;
  int _dailyStreak = 0;
  int _ekostrellas = 0;
  int _hintCredits = 0;
  int _streakProtectors = 0;
  int _starMultipliers = 0;
  int _secondChances = 0;
  DateTime? _lastLessonDate;
  String? _progressUsername;
  bool _courseProgressLoaded = false;
  final Set<String> _completedActivityIds = {};

  int get correctAnswers => _correctAnswers;
  int get totalAnswers => _totalAnswers;
  int get completedLessons => _completedLessons;
  int get dailyStreak => _dailyStreak;

  /// ¿Ya completó una actividad hoy? (la racha de hoy está a salvo).
  bool get estudioHoy {
    final hoy = DateTime.now();
    return _lastLessonDate == DateTime(hoy.year, hoy.month, hoy.day);
  }

  int get ekostrellas => _ekostrellas;
  int get hintCredits => _hintCredits;
  int get streakProtectors => _streakProtectors;
  int get starMultipliers => _starMultipliers;
  int get secondChances => _secondChances;
  int get completedActivities => _completedActivityIds.length;
  bool get isCourseProgressLoaded => _courseProgressLoaded;
  int get totalLessons =>
      courses.fold<int>(0, (sum, course) => sum + course.activities.length);

  int get accuracyPercent =>
      _totalAnswers > 0 ? (_correctAnswers * 100 ~/ _totalAnswers) : 0;
  double get accuracyRatio =>
      _totalAnswers > 0 ? _correctAnswers / _totalAnswers : 0.0;

  Future<int> loadCourseProgress(String username) async {
    if (_progressUsername == username) return 0;
    _progressUsername = username;
    _courseProgressLoaded = false;
    _completedActivityIds.clear();
    _correctAnswers = 0;
    _totalAnswers = 0;
    _completedLessons = 0;
    _ekostrellas = 0;
    _dailyStreak = 0;
    _hintCredits = 0;
    _streakProtectors = 0;
    _starMultipliers = 0;
    _secondChances = 0;
    _lastLessonDate = null;
    notifyListeners();

    var activatedProtectors = 0;
    try {
      await DBService.pullProgress(username);
      final preferences = await SharedPreferences.getInstance();
      if (_progressUsername == username) {
        _completedActivityIds.addAll(
          preferences.getStringList('korulab_course_progress_$username') ?? [],
        );
        _ekostrellas = preferences.getInt('korulab_eko_stars_$username') ?? 0;
        _correctAnswers =
            preferences.getInt('korulab_correct_answers_$username') ?? 0;
        _totalAnswers =
            preferences.getInt('korulab_total_answers_$username') ?? 0;
        _completedLessons =
            preferences.getInt('korulab_completed_lessons_$username') ?? 0;
        _dailyStreak =
            preferences.getInt('korulab_daily_streak_$username') ?? 0;
        _hintCredits =
            preferences.getInt('korulab_hint_credits_$username') ?? 0;
        _streakProtectors =
            preferences.getInt('korulab_streak_protectors_$username') ?? 0;
        _starMultipliers =
            preferences.getInt('korulab_star_multipliers_$username') ?? 0;
        _secondChances =
            preferences.getInt('korulab_second_chances_$username') ?? 0;
        final savedDate = preferences.getString(
          'korulab_last_lesson_$username',
        );
        _lastLessonDate = savedDate == null
            ? null
            : DateTime.tryParse(savedDate);

        // Lo que no se pudo enviar antes, y luego lo que dice el servidor.
        await _enviarPendientes(username);
        activatedProtectors = await _sincronizarEconomia() ?? 0;
      }
    } catch (_) {
    } finally {
      if (_progressUsername == username) {
        _courseProgressLoaded = true;
        notifyListeners();
      }
    }
    return activatedProtectors;
  }

  bool isCourseUnlocked(int courseIndex) {
    for (var index = 0; index < courseIndex; index++) {
      for (
        var activityIndex = 0;
        activityIndex < courses[index].activities.length;
        activityIndex++
      ) {
        if (!_completedActivityIds.contains('$index:$activityIndex')) {
          return false;
        }
      }
    }
    return true;
  }

  // Actividades de cursos de profesores -> id de progreso.
  final Map<LessonActivity, String> customActivityIds = {};

  bool isActivityUnlocked(LessonActivity activity) {
    final customId = customActivityIds[activity];
    if (customId != null) {
      final parts = customId.split(':');
      if (parts.length != 2) return true;
      final targetCourse = int.tryParse(parts[0]);
      final targetActivity = int.tryParse(parts[1]);
      if (targetCourse == null ||
          targetActivity == null ||
          targetCourse >= courses.length) {
        return true;
      }
      for (var courseIndex = 0; courseIndex <= targetCourse; courseIndex++) {
        final end = courseIndex == targetCourse
            ? targetActivity
            : courses[courseIndex].activities.length;
        for (var activityIndex = 0; activityIndex < end; activityIndex++) {
          if (!_completedActivityIds.contains('$courseIndex:$activityIndex')) {
            return false;
          }
        }
      }
      return true;
    }
    for (var courseIndex = 0; courseIndex < courses.length; courseIndex++) {
      for (
        var activityIndex = 0;
        activityIndex < courses[courseIndex].activities.length;
        activityIndex++
      ) {
        final currentActivity = courses[courseIndex].activities[activityIndex];
        if (identical(currentActivity, activity)) return true;
        if (!_completedActivityIds.contains('$courseIndex:$activityIndex')) {
          return false;
        }
      }
    }
    return false;
  }

  String referenciaDe(LessonActivity activity) {
    final customId = customActivityIds[activity];
    if (customId != null) return customId;
    for (var courseIndex = 0; courseIndex < courses.length; courseIndex++) {
      final activityIndex = courses[courseIndex].activities.indexOf(activity);
      if (activityIndex >= 0) return '$courseIndex:$activityIndex';
    }
    return activity.title;
  }

  Future<void> _saveUserProgress() async {
    final username = _progressUsername;
    if (username == null) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setStringList(
        'korulab_course_progress_$username',
        _completedActivityIds.toList(),
      );
      await preferences.setInt(
        'korulab_correct_answers_$username',
        _correctAnswers,
      );
      await preferences.setInt(
        'korulab_total_answers_$username',
        _totalAnswers,
      );
      await preferences.setInt(
        'korulab_completed_lessons_$username',
        _completedLessons,
      );
      await preferences.setInt('korulab_eko_stars_$username', _ekostrellas);
      await preferences.setInt('korulab_daily_streak_$username', _dailyStreak);
      await preferences.setInt('korulab_hint_credits_$username', _hintCredits);
      await preferences.setInt(
        'korulab_streak_protectors_$username',
        _streakProtectors,
      );
      await preferences.setInt(
        'korulab_star_multipliers_$username',
        _starMultipliers,
      );
      await preferences.setInt(
        'korulab_second_chances_$username',
        _secondChances,
      );
      final lastLesson = _lastLessonDate;
      if (lastLesson != null) {
        await preferences.setString(
          'korulab_last_lesson_$username',
          lastLesson.toIso8601String(),
        );
      }
    } catch (_) {}
    unawaited(DBService.pushProgress(username));
  }

  // --- Economía en el servidor -----------------------------------------

  /// Copia lo que dice el servidor (saldo, racha e inventario).
  void aplicarEconomia(Map<String, dynamic> e) {
    int n(String k) => (e[k] as num?)?.toInt() ?? 0;
    _ekostrellas = n('ekostrellas');
    _dailyStreak = n('racha');
    _hintCredits = n('pistas');
    _streakProtectors = n('protectores');
    _starMultipliers = n('multiplicadores');
    _secondChances = n('segundos_intentos');
    final dia = e['ultimo_dia'] as String?;
    _lastLessonDate = dia == null ? null : DateTime.tryParse(dia);
    unawaited(_saveUserProgress());
    notifyListeners();
  }

  /// Pide el estado al servidor. Devuelve cuántos protectores de racha se
  /// usaron hoy, o null si no hubo conexión.
  Future<int?> _sincronizarEconomia() async {
    try {
      final e = Map<String, dynamic>.from(await _db.rpc('mi_economia') as Map);
      aplicarEconomia(e);
      return (e['protectores_usados'] as num?)?.toInt() ?? 0;
    } catch (e) {
      debugPrint('No se pudo leer la economía: $e');
      return null;
    }
  }

  String _clavePendientes(String username) => 'korulab_pendientes_$username';

  /// Envía una actividad terminada. Si falla, la deja en espera.
  Future<void> _registrarActividad(String ref, int correctas, int total) async {
    // El servidor acepta hasta 100 preguntas: se escala si hay más.
    var t = total < 1 ? 1 : total;
    var c = correctas.clamp(0, t);
    if (t > 100) {
      c = c * 100 ~/ t;
      t = 100;
    }
    try {
      final e = await _db.rpc(
        'registrar_actividad',
        params: {'p_referencia': ref, 'p_correctas': c, 'p_total': t},
      );
      aplicarEconomia(Map<String, dynamic>.from(e as Map));
    } catch (e) {
      debugPrint('Actividad en espera (sin conexión): $e');
      final username = _progressUsername;
      if (username == null) return;
      final prefs = await SharedPreferences.getInstance();
      final lista = prefs.getStringList(_clavePendientes(username)) ?? [];
      lista.add('$ref|$c|$t');
      await prefs.setStringList(_clavePendientes(username), lista);
    }
  }

  Future<void> _enviarPendientes(String username) async {
    final prefs = await SharedPreferences.getInstance();
    final lista = prefs.getStringList(_clavePendientes(username)) ?? [];
    if (lista.isEmpty) return;
    final quedan = <String>[];
    for (final item in lista) {
      final partes = item.split('|');
      if (partes.length != 3) continue;
      try {
        await _db.rpc(
          'registrar_actividad',
          params: {
            'p_referencia': partes[0],
            'p_correctas': int.parse(partes[1]),
            'p_total': int.parse(partes[2]),
          },
        );
      } catch (_) {
        quedan.add(item);
      }
    }
    await prefs.setStringList(_clavePendientes(username), quedan);
  }

  /// Vuelve a leer saldo, racha e inventario del servidor (p. ej. tras
  /// ganar un reto, que paga a quien no estaba jugando).
  Future<void> refrescarEconomia() async {
    if (_progressUsername == null) return;
    await _sincronizarEconomia();
  }

  /// Vuelve a enviar las lecciones que quedaron en espera y actualiza el
  /// saldo. Se llama cuando regresa la conexión.
  Future<void> reintentarPendientes() async {
    final username = _progressUsername;
    if (username == null) return;
    try {
      await _enviarPendientes(username);
      await _sincronizarEconomia();
    } catch (e) {
      debugPrint('No se pudo reintentar lo pendiente: $e');
    }
  }

  Future<bool> _comprar(String producto, int precio) async {
    if (!_courseProgressLoaded || _ekostrellas < precio) return false;
    try {
      final e = await _db.rpc('comprar', params: {'p_producto': producto});
      aplicarEconomia(Map<String, dynamic>.from(e as Map));
      return true;
    } catch (e) {
      debugPrint('No se pudo comprar $producto: $e');
      await _sincronizarEconomia();
      return false;
    }
  }

  Future<bool> buyHint() => _comprar('pista', RewardShopPage.hintPrice);

  Future<bool> buyStreakProtector() =>
      _comprar('protector', RewardShopPage.streakProtectorPrice);

  Future<bool> buyStarMultiplier() =>
      _comprar('multiplicador', RewardShopPage.starMultiplierPrice);

  Future<bool> buySecondChance() =>
      _comprar('segundo_intento', RewardShopPage.secondChancePrice);

  /// Usa una ayuda al instante y le avisa al servidor por detrás.
  bool _usarAyuda(String producto) {
    if (producto == 'pista') {
      if (_hintCredits <= 0) return false;
      _hintCredits--;
    } else {
      if (_secondChances <= 0) return false;
      _secondChances--;
    }
    unawaited(_saveUserProgress());
    notifyListeners();
    unawaited(_avisarAyuda(producto));
    return true;
  }

  Future<void> _avisarAyuda(String producto) async {
    try {
      await _db.rpc('usar_ayuda', params: {'p_producto': producto});
    } catch (e) {
      debugPrint('No se pudo registrar la ayuda: $e');
    }
  }

  bool useHint() => _usarAyuda('pista');

  bool useSecondChance() => _usarAyuda('segundo_intento');

  bool isTeacherLessonCompleted(int lessonId) {
    return _completedActivityIds.contains('teacher:$lessonId');
  }

  bool isActivityCompleted(LessonActivity activity) {
    return _completedActivityIds.contains(referenciaDe(activity));
  }

  bool completeTeacherLesson(int lessonId) {
    if (!_courseProgressLoaded ||
        !_completedActivityIds.add('teacher:$lessonId')) {
      return false;
    }
    _correctAnswers++;
    _totalAnswers++;
    _completedLessons++;
    unawaited(_saveUserProgress());
    notifyListeners();
    unawaited(_registrarActividad('teacher:$lessonId', 1, 1));
    return true;
  }

  void reportLessonResult(
    int correct,
    int total, {
    required LessonActivity activity,
    int incorrectAttempts = 0,
  }) {
    _correctAnswers += correct;
    _totalAnswers += correct + incorrectAttempts;
    _completedLessons += 1;
    final ref = referenciaDe(activity);
    _completedActivityIds.add(ref);
    unawaited(_saveUserProgress());
    notifyListeners();
    unawaited(_registrarActividad(ref, correct, total));
  }
}

final progressStats = ProgressStats();
