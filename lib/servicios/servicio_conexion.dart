import 'dart:async';
import 'dart:io' show InternetAddress;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// Estado de la conexión a internet de la app.
///
/// Combina dos señales: si el teléfono tiene una red (wifi o datos) y si de
/// verdad llega a internet (una red sin salida, como un wifi con portal de
/// acceso, cuenta como "sin conexión"). Mientras está sin conexión vuelve a
/// comprobar cada cierto tiempo para notar cuando regresa.
class ServicioConexion extends ValueNotifier<bool> {
  ServicioConexion._() : super(true);

  static final ServicioConexion instancia = ServicioConexion._();

  /// Host que se usa para comprobar la salida a internet.
  static const String _hostPrueba = 'rnsxdjmywwweqkrxasjg.supabase.co';

  /// Cada cuánto se vuelve a comprobar mientras no hay conexión.
  static const Duration _reintento = Duration(seconds: 15);

  final List<VoidCallback> _alVolver = [];
  StreamSubscription<List<ConnectivityResult>>? _cambios;
  Timer? _temporizador;
  bool _iniciado = false;

  /// ¿Hay conexión ahora mismo? (true mientras no se sepa lo contrario).
  bool get enLinea => value;

  /// Registra algo que debe hacerse cuando vuelve la conexión, como enviar
  /// el progreso que quedó en espera.
  void alRecuperar(VoidCallback accion) => _alVolver.add(accion);

  Future<void> iniciar() async {
    if (_iniciado) return;
    _iniciado = true;
    try {
      final conectividad = Connectivity();
      _cambios = conectividad.onConnectivityChanged.listen(_alCambiarRed);
      await _alCambiarRed(await conectividad.checkConnectivity());
    } catch (e) {
      // Si el plugin no está disponible (p. ej. en pruebas), se asume conexión.
      debugPrint('No se pudo vigilar la conexión: $e');
    }
  }

  Future<void> _alCambiarRed(List<ConnectivityResult> redes) async {
    final sinRed =
        redes.isEmpty || redes.every((r) => r == ConnectivityResult.none);
    if (sinRed) {
      _actualizar(false);
      return;
    }
    await comprobar();
  }

  /// Comprueba si se llega a internet y actualiza el estado.
  Future<bool> comprobar() async {
    var llega = true;
    if (!kIsWeb) {
      try {
        final r = await InternetAddress.lookup(
          _hostPrueba,
        ).timeout(const Duration(seconds: 5));
        llega = r.isNotEmpty && r.first.rawAddress.isNotEmpty;
      } catch (_) {
        llega = false;
      }
    }
    _actualizar(llega);
    return llega;
  }

  void _actualizar(bool enLinea) {
    _temporizador?.cancel();
    _temporizador = null;
    if (!enLinea) {
      _temporizador = Timer.periodic(_reintento, (_) => comprobar());
    }
    if (value == enLinea) return;
    value = enLinea;
    if (enLinea) {
      for (final accion in List.of(_alVolver)) {
        try {
          accion();
        } catch (e) {
          debugPrint('Error al recuperar la conexión: $e');
        }
      }
    }
  }

  /// Solo para pruebas: fija el estado sin tocar la red.
  @visibleForTesting
  void fijarParaPruebas(bool enLinea) => _actualizar(enLinea);

  @override
  void dispose() {
    _cambios?.cancel();
    _temporizador?.cancel();
    super.dispose();
  }
}
