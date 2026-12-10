import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../juegos/datos_juegos.dart';
import 'estadisticas_progreso.dart';

/// Estado de un reto entre amigos.
enum EstadoReto { pendiente, aceptado, ganado, perdido, rechazado, vencido }

/// Un reto de DiverKoru: superar la marca de un amigo en un juego.
///
/// "ganado" y "perdido" se cuentan desde el retado: ganado = el retado
/// superó la marca. [loGane] lo traduce a quien mira.
@immutable
class RetoAmigo {
  const RetoAmigo({
    required this.id,
    required this.juego,
    required this.marca,
    required this.estado,
    required this.enviado,
    required this.otroUsuario,
    required this.otroNombre,
    this.respuesta,
    this.vence,
  });

  factory RetoAmigo.desdeJson(Map<String, dynamic> j) => RetoAmigo(
    id: (j['id'] as num).toInt(),
    juego: JuegoDiverKoru.values.firstWhere(
      (g) => g.clave == j['juego'],
      orElse: () => JuegoDiverKoru.clasifica,
    ),
    marca: (j['marca'] as num).toInt(),
    estado: EstadoReto.values.firstWhere(
      (e) => e.name == j['estado'],
      orElse: () => EstadoReto.vencido,
    ),
    enviado: j['enviado'] == true,
    otroUsuario: j['otro_usuario'] as String? ?? '',
    otroNombre: j['otro_nombre'] as String? ?? '',
    respuesta: (j['respuesta'] as num?)?.toInt(),
    vence: DateTime.tryParse(j['vence'] as String? ?? '')?.toLocal(),
  );

  final int id;
  final JuegoDiverKoru juego;
  final int marca;
  final EstadoReto estado;

  /// True si lo envié yo.
  final bool enviado;
  final String otroUsuario;
  final String otroNombre;
  final int? respuesta;
  final DateTime? vence;

  bool get abierto =>
      estado == EstadoReto.pendiente || estado == EstadoReto.aceptado;

  /// ¿Gané yo este reto? null si aún no se decide.
  bool? get loGane => switch (estado) {
    EstadoReto.ganado => !enviado,
    EstadoReto.perdido => enviado,
    _ => null,
  };
}

/// Retos entre amigos (supabase/migrations/20261206000000_misiones_retos_tareas.sql).
abstract final class ServicioRetos {
  static SupabaseClient get _db => Supabase.instance.client;

  static Future<List<RetoAmigo>> misRetos() async {
    final data = await _db.rpc('mis_retos');
    return [
      for (final r in data as List)
        RetoAmigo.desdeJson(Map<String, dynamic>.from(r as Map)),
    ];
  }

  /// Reta a [amigo] a superar tu última partida de [juego].
  /// Devuelve null si salió bien o el mensaje de error.
  static Future<String?> crear(String amigo, JuegoDiverKoru juego) async {
    try {
      await _db.rpc(
        'crear_reto',
        params: {'p_amigo': amigo, 'p_juego': juego.clave},
      );
      return null;
    } on PostgrestException catch (e) {
      return e.message;
    } catch (_) {
      return 'No se pudo enviar el reto. Revisa tu conexión.';
    }
  }

  static Future<String?> responder(int id, {required bool aceptar}) async {
    try {
      await _db.rpc(
        'responder_reto',
        params: {'p_id': id, 'p_aceptar': aceptar},
      );
      return null;
    } on PostgrestException catch (e) {
      return e.message;
    } catch (_) {
      return 'No se pudo responder. Revisa tu conexión.';
    }
  }

  /// Decide los retos aceptados con las partidas ya jugadas. Se llama al
  /// terminar una partida. Devuelve los que se acaban de decidir.
  static Future<List<({JuegoDiverKoru juego, bool supere, int premio})>>
  resolver() async {
    try {
      final data = await _db.rpc('resolver_mis_retos');
      final decididos = [
        for (final r in data as List)
          (
            juego: JuegoDiverKoru.values.firstWhere(
              (g) => g.clave == (r as Map)['juego'],
              orElse: () => JuegoDiverKoru.clasifica,
            ),
            supere: (r as Map)['superado'] == true,
            premio: ((r)['premio'] as num?)?.toInt() ?? 0,
          ),
      ];
      if (decididos.any((d) => d.premio > 0)) {
        await progressStats.refrescarEconomia();
      }
      return decididos;
    } catch (e) {
      debugPrint('No se pudieron resolver los retos: $e');
      return const [];
    }
  }
}
