import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../juegos/datos_juegos.dart';
import '../juegos/records_diverkoru.dart';
import '../servicio_bd.dart';
import 'estadisticas_progreso.dart';
import 'servicio_misiones.dart';
import 'servicio_retos.dart';
import 'servicio_sonidos.dart';

/// Datos con los que se decide cada logro.
@immutable
class DatosLogros {
  const DatosLogros({
    this.actividades = 0,
    this.racha = 0,
    this.ekostrellas = 0,
    this.respuestas = 0,
    this.precision = 0,
    this.records = const {},
    this.misiones = 0,
    this.retosGanados = 0,
    this.diario = 0,
  });

  final int actividades;
  final int racha;
  final int ekostrellas;
  final int respuestas;

  /// Precisión de 0 a 100.
  final int precision;
  final Map<JuegoDiverKoru, int> records;
  final int misiones;
  final int retosGanados;
  final int diario;

  int record(JuegoDiverKoru juego) => records[juego] ?? 0;
}

/// Un logro (insignia). [progreso] devuelve cuánto lleva, de 0 a [meta].
@immutable
class Logro {
  const Logro({
    required this.id,
    required this.titulo,
    required this.descripcion,
    required this.icono,
    required this.nivel,
    required this.meta,
    required this.progreso,
  });

  final String id;
  final String titulo;
  final String descripcion;
  final IconData icono;

  /// 1 bronce, 2 plata, 3 oro: decide el color de la insignia.
  final int nivel;
  final int meta;
  final int Function(DatosLogros d) progreso;

  bool cumplido(DatosLogros d) => progreso(d) >= meta;
}

int _juegosConRecord(DatosLogros d) => [
  d.record(JuegoDiverKoru.clasifica),
  d.record(JuegoDiverKoru.trivia),
  d.record(JuegoDiverKoru.gotas),
  [
        d.record(JuegoDiverKoru.sopaFacil),
        d.record(JuegoDiverKoru.sopaMedio),
        d.record(JuegoDiverKoru.sopaDificil),
      ].any((r) => r > 0)
      ? 1
      : 0,
].where((r) => r > 0).length;

/// Todos los logros, en el orden en que se muestran.
final List<Logro> catalogoLogros = [
  Logro(
    id: 'primeros_pasos',
    titulo: 'Primeros pasos',
    descripcion: 'Completa tu primera actividad.',
    icono: Icons.directions_walk_rounded,
    nivel: 1,
    meta: 1,
    progreso: (d) => d.actividades,
  ),
  Logro(
    id: 'aprendiz',
    titulo: 'Aprendiz verde',
    descripcion: 'Completa 10 actividades.',
    icono: Icons.eco_rounded,
    nivel: 1,
    meta: 10,
    progreso: (d) => d.actividades,
  ),
  Logro(
    id: 'sabio',
    titulo: 'Sabio del bosque',
    descripcion: 'Completa 25 actividades.',
    icono: Icons.park_rounded,
    nivel: 2,
    meta: 25,
    progreso: (d) => d.actividades,
  ),
  Logro(
    id: 'maestro',
    titulo: 'Maestro Eko',
    descripcion: 'Completa 50 actividades.',
    icono: Icons.workspace_premium_rounded,
    nivel: 3,
    meta: 50,
    progreso: (d) => d.actividades,
  ),
  Logro(
    id: 'racha_3',
    titulo: 'Buen ritmo',
    descripcion: 'Llega a una racha de 3 días.',
    icono: Icons.local_fire_department_rounded,
    nivel: 1,
    meta: 3,
    progreso: (d) => d.racha,
  ),
  Logro(
    id: 'racha_7',
    titulo: 'Semana perfecta',
    descripcion: 'Llega a una racha de 7 días.',
    icono: Icons.local_fire_department_rounded,
    nivel: 2,
    meta: 7,
    progreso: (d) => d.racha,
  ),
  Logro(
    id: 'racha_30',
    titulo: 'Imparable',
    descripcion: 'Llega a una racha de 30 días.',
    icono: Icons.whatshot_rounded,
    nivel: 3,
    meta: 30,
    progreso: (d) => d.racha,
  ),
  Logro(
    id: 'punteria',
    titulo: 'Puntería',
    descripcion: 'Responde 50 preguntas con 90 % de precisión o más.',
    icono: Icons.track_changes_rounded,
    nivel: 2,
    meta: 50,
    progreso: (d) => d.precision >= 90 ? d.respuestas : 0,
  ),
  Logro(
    id: 'ahorrador',
    titulo: 'Ahorrador',
    descripcion: 'Junta 500 ekostrellas.',
    icono: Icons.savings_rounded,
    nivel: 2,
    meta: 500,
    progreso: (d) => d.ekostrellas,
  ),
  Logro(
    id: 'explorador',
    titulo: 'Explorador de DiverKoru',
    descripcion: 'Consigue un récord en los 4 juegos.',
    icono: Icons.sports_esports_rounded,
    nivel: 1,
    meta: 4,
    progreso: _juegosConRecord,
  ),
  Logro(
    id: 'sopa_dificil',
    titulo: 'Ojo de águila',
    descripcion: 'Completa la sopa de letras en modo difícil.',
    icono: Icons.grid_on_rounded,
    nivel: 2,
    meta: 1,
    progreso: (d) => d.record(JuegoDiverKoru.sopaDificil) > 0 ? 1 : 0,
  ),
  Logro(
    id: 'gotas_100',
    titulo: 'Guardián del agua',
    descripcion: 'Salva 100 gotas en una partida.',
    icono: Icons.water_drop_rounded,
    nivel: 3,
    meta: 100,
    progreso: (d) => d.record(JuegoDiverKoru.gotas),
  ),
  Logro(
    id: 'misiones_5',
    titulo: 'En misión',
    descripcion: 'Cumple 5 misiones.',
    icono: Icons.flag_rounded,
    nivel: 1,
    meta: 5,
    progreso: (d) => d.misiones,
  ),
  Logro(
    id: 'misiones_25',
    titulo: 'Agente ecológico',
    descripcion: 'Cumple 25 misiones.',
    icono: Icons.military_tech_rounded,
    nivel: 3,
    meta: 25,
    progreso: (d) => d.misiones,
  ),
  Logro(
    id: 'reto_1',
    titulo: 'Retador',
    descripcion: 'Gana un reto contra un amigo.',
    icono: Icons.sports_kabaddi_rounded,
    nivel: 1,
    meta: 1,
    progreso: (d) => d.retosGanados,
  ),
  Logro(
    id: 'reto_5',
    titulo: 'Campeón',
    descripcion: 'Gana 5 retos contra amigos.',
    icono: Icons.emoji_events_rounded,
    nivel: 3,
    meta: 5,
    progreso: (d) => d.retosGanados,
  ),
  Logro(
    id: 'diario_3',
    titulo: 'Manos a la obra',
    descripcion: 'Registra 3 retos ecológicos en tu diario.',
    icono: Icons.volunteer_activism_rounded,
    nivel: 2,
    meta: 3,
    progreso: (d) => d.diario,
  ),
];

/// Calcula los logros, recuerda cuáles ya se desbloquearon (en el teléfono,
/// por usuario) y avisa de los nuevos.
///
/// Los logros no dan ekostrellas: solo se calculan con datos que ya
/// controla el servidor (racha, estrellas, actividades, récords, misiones,
/// retos y diario), así que no hace falta validarlos aparte.
class ServicioLogros extends ChangeNotifier {
  ServicioLogros._();

  static final ServicioLogros instancia = ServicioLogros._();

  String? _usuario;
  Set<String> _desbloqueados = {};
  DatosLogros _datos = const DatosLogros();

  // Lo que se lee del servidor se guarda para las evaluaciones rápidas.
  int _misiones = 0;
  int _retosGanados = 0;
  int _diario = 0;

  Set<String> get desbloqueados => _desbloqueados;
  DatosLogros get datos => _datos;
  int get total => catalogoLogros.length;

  String _clave(String usuario) => 'korulab_logros_$usuario';

  Future<void> _cargarUsuario(String usuario) async {
    if (_usuario == usuario) return;
    _usuario = usuario;
    _misiones = 0;
    _retosGanados = 0;
    _diario = 0;
    final prefs = await SharedPreferences.getInstance();
    _desbloqueados = (prefs.getStringList(_clave(usuario)) ?? []).toSet();
  }

  /// Revisa los logros. Con [remoto] también consulta misiones, retos y
  /// diario en el servidor. Devuelve los que se acaban de desbloquear.
  Future<List<Logro>> evaluar(String usuario, {bool remoto = false}) async {
    usuario = DBService.normalizeUsername(usuario);
    if (usuario.isEmpty) return const [];
    await _cargarUsuario(usuario);
    if (remoto) {
      try {
        final resultados = await Future.wait([
          ServicioMisiones.cumplidas(),
          ServicioRetos.misRetos()
              .then((r) => r.where((x) => x.loGane == true).length)
              .catchError((_) => _retosGanados),
          DBService.countEcoJournalEntries(usuario).catchError((_) => _diario),
        ]);
        _misiones = resultados[0];
        _retosGanados = resultados[1];
        _diario = resultados[2];
      } catch (_) {}
    }
    final records = await RecordsDiverKoru.leerTodos(usuario: usuario);
    if (_usuario != usuario) return const [];
    _datos = DatosLogros(
      actividades: progressStats.completedActivities,
      racha: progressStats.dailyStreak,
      ekostrellas: progressStats.ekostrellas,
      respuestas: progressStats.totalAnswers,
      precision: progressStats.accuracyPercent,
      records: records,
      misiones: _misiones,
      retosGanados: _retosGanados,
      diario: _diario,
    );
    final nuevos = [
      for (final logro in catalogoLogros)
        if (!_desbloqueados.contains(logro.id) && logro.cumplido(_datos)) logro,
    ];
    if (nuevos.isNotEmpty) {
      _desbloqueados = {..._desbloqueados, ...nuevos.map((l) => l.id)};
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_clave(usuario), _desbloqueados.toList());
    }
    notifyListeners();
    return nuevos;
  }
}

/// Revisa los logros y, si hay nuevos, los celebra con sonido y un aviso.
Future<void> revisarLogros(
  BuildContext context,
  String usuario, {
  bool remoto = false,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final nuevos = await ServicioLogros.instancia.evaluar(
    usuario,
    remoto: remoto,
  );
  if (nuevos.isEmpty || messenger == null) return;
  sonar(SonidoKoru.logro);
  final texto = nuevos.length == 1
      ? '🏅 ¡Logro desbloqueado! ${nuevos.first.titulo}'
      : '🏅 ¡${nuevos.length} logros desbloqueados! '
            '${nuevos.map((l) => l.titulo).join(', ')}';
  messenger.showSnackBar(
    SnackBar(content: Text(texto), duration: const Duration(seconds: 4)),
  );
}
