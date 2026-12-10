import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Efectos de sonido de Korulab (assets/sonidos/). Son originales,
/// sintetizados con timbre de marimba y campanitas.
enum SonidoKoru {
  correcto,
  incorrecto,
  toque,
  pareja,
  completado,
  perfecto,
  estrellas,
  logro,
  record,
  mision,
  fin,
}

/// Reproduce los efectos de sonido respetando el ajuste del usuario.
///
/// Los sonidos se mezclan con la música de otras apps (no piden el foco de
/// audio) y en iPhone respetan el modo silencio (categoría "ambient"). Si
/// algo falla, la app sigue sin sonido.
class ServicioSonidos extends ValueNotifier<bool> {
  ServicioSonidos._() : super(true);

  static final ServicioSonidos instancia = ServicioSonidos._();

  static const String _clave = 'korulab_sonidos_activos';
  static const double _volumen = 0.6;

  /// Reproductores por sonido; hasta 3 a la vez del mismo efecto.
  static const int _maxPorSonido = 3;

  final Map<SonidoKoru, List<AudioPlayer>> _reproductores = {};
  bool _sesionLista = false;

  /// ¿Están activados los sonidos?
  bool get activos => value;

  Future<void> cargarPreferencia() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      value = prefs.getBool(_clave) ?? true;
    } catch (_) {}
  }

  Future<void> cambiar(bool activos) async {
    value = activos;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_clave, activos);
    } catch (_) {}
    if (activos) unawaited(tocar(SonidoKoru.toque));
  }

  Future<void> _prepararSesion() async {
    if (_sesionLista) return;
    _sesionLista = true;
    final sesion = await AudioSession.instance;
    await sesion.configure(
      const AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.ambient,
        avAudioSessionCategoryOptions:
            AVAudioSessionCategoryOptions.mixWithOthers,
        androidAudioAttributes: AndroidAudioAttributes(
          contentType: AndroidAudioContentType.sonification,
          usage: AndroidAudioUsage.game,
        ),
        androidWillPauseWhenDucked: false,
      ),
    );
  }

  Future<AudioPlayer> _nuevoReproductor(SonidoKoru sonido) async {
    // Sin manejar la sesión: no pide el foco de audio ni pausa la música.
    final reproductor = AudioPlayer(
      handleAudioSessionActivation: false,
      handleInterruptions: false,
    );
    await reproductor.setAsset('assets/sonidos/${sonido.name}.wav');
    await reproductor.setVolume(_volumen);
    return reproductor;
  }

  /// Reproduce un sonido si están activados. No espera a que termine.
  Future<void> tocar(SonidoKoru sonido) async {
    if (!value) return;
    try {
      await _prepararSesion();
      final lista = _reproductores.putIfAbsent(sonido, () => []);
      var reproductor = lista.cast<AudioPlayer?>().firstWhere(
        (r) => !r!.playing,
        orElse: () => null,
      );
      if (reproductor == null) {
        if (lista.length < _maxPorSonido) {
          reproductor = await _nuevoReproductor(sonido);
          lista.add(reproductor);
        } else {
          reproductor = lista.first;
          await reproductor.stop();
        }
      }
      await reproductor.seek(Duration.zero);
      // play() termina cuando acaba el sonido: no se espera.
      unawaited(
        reproductor.play().then((_) => reproductor!.pause(), onError: (_) {}),
      );
    } catch (e) {
      debugPrint('No se pudo reproducir ${sonido.name}: $e');
    }
  }
}

/// Atajo: `sonar(SonidoKoru.correcto)`.
void sonar(SonidoKoru sonido) =>
    unawaited(ServicioSonidos.instancia.tocar(sonido));
