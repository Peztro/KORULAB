import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'estadisticas_progreso.dart';
import 'servicio_sonidos.dart';

/// Una misión diaria o semanal. El servidor decide cuáles hay, cuánto
/// lleva cada uno y si ya la cobró
/// (supabase/migrations/20261206000000_misiones_retos_tareas.sql).
@immutable
class Mision {
  const Mision({
    required this.id,
    required this.semanal,
    required this.titulo,
    required this.descripcion,
    required this.meta,
    required this.progreso,
    required this.recompensa,
    required this.reclamada,
    this.vence,
  });

  factory Mision.desdeJson(Map<String, dynamic> j) => Mision(
    id: j['id'] as String,
    semanal: j['periodo'] == 'semanal',
    titulo: j['titulo'] as String? ?? '',
    descripcion: j['descripcion'] as String? ?? '',
    meta: (j['meta'] as num?)?.toInt() ?? 1,
    progreso: (j['progreso'] as num?)?.toInt() ?? 0,
    recompensa: (j['recompensa'] as num?)?.toInt() ?? 0,
    reclamada: j['reclamada'] == true,
    vence: DateTime.tryParse(j['vence'] as String? ?? ''),
  );

  final String id;
  final bool semanal;
  final String titulo;
  final String descripcion;
  final int meta;
  final int progreso;
  final int recompensa;
  final bool reclamada;

  /// Día en que se renueva (en hora de Colombia).
  final DateTime? vence;

  bool get cumplida => progreso >= meta;
  bool get porReclamar => cumplida && !reclamada;
  double get avance => meta == 0 ? 1 : (progreso / meta).clamp(0, 1);
}

/// Misiones del usuario, con estado compartido para Inicio y la página de
/// misiones.
class ServicioMisiones extends ChangeNotifier {
  ServicioMisiones._();

  static final ServicioMisiones instancia = ServicioMisiones._();

  static SupabaseClient get _db => Supabase.instance.client;

  List<Mision> _misiones = const [];
  bool _cargando = false;
  String? _error;

  List<Mision> get misiones => _misiones;
  List<Mision> get diarias => [
    for (final m in _misiones)
      if (!m.semanal) m,
  ];
  List<Mision> get semanales => [
    for (final m in _misiones)
      if (m.semanal) m,
  ];
  bool get cargando => _cargando;

  /// Mensaje si no se pudieron cargar (sin conexión, o falta la migración).
  String? get error => _error;

  int get porReclamar => _misiones.where((m) => m.porReclamar).length;

  Future<void> cargar() async {
    if (_cargando) return;
    _cargando = true;
    notifyListeners();
    try {
      final data = await _db.rpc('mis_misiones');
      _misiones = [
        for (final m in data as List)
          Mision.desdeJson(Map<String, dynamic>.from(m as Map)),
      ];
      _error = null;
    } catch (e) {
      debugPrint('No se pudieron cargar las misiones: $e');
      _error = 'No se pudieron cargar las misiones. Revisa tu conexión.';
    } finally {
      _cargando = false;
      notifyListeners();
    }
  }

  /// Cobra una misión cumplida. Devuelve las estrellas ganadas o un error.
  Future<({int ganadas, String? error})> reclamar(Mision mision) async {
    try {
      final e = Map<String, dynamic>.from(
        await _db.rpc('reclamar_mision', params: {'p_id': mision.id}) as Map,
      );
      progressStats.aplicarEconomia(e);
      sonar(SonidoKoru.mision);
      await cargar();
      return (ganadas: (e['ganadas'] as num?)?.toInt() ?? 0, error: null);
    } on PostgrestException catch (e) {
      await cargar();
      return (ganadas: 0, error: e.message);
    } catch (_) {
      return (ganadas: 0, error: 'No se pudo reclamar. Revisa tu conexión.');
    }
  }

  /// Cuántas misiones ha cobrado en total (para los logros).
  static Future<int> cumplidas() async {
    try {
      return ((await _db.rpc('misiones_cumplidas')) as num).toInt();
    } catch (_) {
      return 0;
    }
  }
}
