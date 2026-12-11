import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../juegos/datos_juegos.dart';
import '../modelos/imagen_perfil.dart';

/// Un puesto del ranking global de DiverKoru.
@immutable
class PuestoRanking {
  const PuestoRanking({
    required this.posicion,
    required this.username,
    required this.nombre,
    required this.foto,
    required this.puntos,
    required this.soyYo,
  });

  final int posicion;
  final String username;
  final String nombre;
  final ImagenPerfil? foto;
  final int puntos;
  final bool soyYo;

  factory PuestoRanking.desdeMapa(Map<String, dynamic> m) {
    final username = (m['username'] as String?) ?? '';
    final nombre = (m['display_name'] as String?)?.trim();
    return PuestoRanking(
      posicion: (m['posicion'] as num).toInt(),
      username: username,
      nombre: nombre == null || nombre.isEmpty ? username : nombre,
      foto: ImagenPerfil.desde(m['profile_photo']),
      puntos: (m['puntos'] as num).toInt(),
      soyYo: m['soy_yo'] == true,
    );
  }
}

/// Lo que devuelve el servidor al registrar una partida.
@immutable
class ResultadoPartida {
  const ResultadoPartida({
    required this.ganadas,
    required this.topeAlcanzado,
    required this.economia,
  });

  /// Ekostrellas ganadas en esta partida.
  final int ganadas;

  /// Ya se ganaron hoy las 60 ⭐ máximas de los juegos.
  final bool topeAlcanzado;

  /// Saldo, racha e inventario actualizados.
  final Map<String, dynamic> economia;
}

/// Ranking global de DiverKoru en Supabase
/// (supabase/migrations/20261130000000_diverkoru_ranking_todos.sql).
abstract final class ServicioRanking {
  static SupabaseClient get _db => Supabase.instance.client;

  /// Sube una marca; el servidor solo la guarda si mejora tu récord.
  static Future<void> registrar(JuegoDiverKoru juego, int puntos) async {
    if (puntos <= 0) return;
    await _db.rpc(
      'registrar_record_diverkoru',
      params: {'p_juego': juego.clave, 'p_puntos': puntos},
    );
  }

  /// Partida terminada: el servidor guarda el récord y paga estrellas (con
  /// tope diario). Devuelve lo que respondió, o null si no hubo conexión o
  /// la marca no fue aceptada.
  static Future<ResultadoPartida?> registrarPartida(
    JuegoDiverKoru juego,
    int valor,
  ) async {
    if (valor <= 0) return null;
    try {
      final r = await _db.rpc(
        'registrar_partida',
        params: {'p_juego': juego.clave, 'p_valor': valor},
      );
      final m = Map<String, dynamic>.from(r as Map);
      return ResultadoPartida(
        ganadas: (m['ganadas'] as num?)?.toInt() ?? 0,
        topeAlcanzado: m['tope_alcanzado'] == true,
        economia: m,
      );
    } catch (e) {
      debugPrint('No se pudo registrar la partida: $e');
      return null;
    }
  }

  /// Los mejores estudiantes del juego en el colegio o, con [grupo], en
  /// ese curso, más tu puesto si no estás entre ellos (al final).
  static Future<List<PuestoRanking>> ranking(
    JuegoDiverKoru juego, {
    int limite = 10,
    int? grupo,
  }) async {
    final filas = await _db.rpc(
      'ranking_diverkoru',
      params: {'p_juego': juego.clave, 'p_limite': limite, 'p_grupo': grupo},
    );
    return [
      for (final fila in (filas as List).cast<Map<String, dynamic>>())
        PuestoRanking.desdeMapa(fila),
    ];
  }
}
