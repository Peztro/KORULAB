import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../servicio_notificaciones.dart';

/// Push que llega con la app cerrada o en segundo plano. Los chats llegan
/// solo con datos (de quién y qué dice) y aquí se arma la notificación:
/// plegada dice "Mensaje nuevo" y desplegada muestra remitente y mensaje.
/// Android la ejecuta aparte, así que debe ser una función de primer nivel.
@pragma('vm:entry-point')
Future<void> manejarPushEnSegundoPlano(RemoteMessage m) async {
  if (m.data['tipo'] != 'chat') return;
  await NotificationService.mostrarMensajeNuevo(
    remitente: m.data['remitente_nombre'] ?? 'Alguien',
    texto: m.data['texto'] ?? '',
    mensajeId: int.tryParse(m.data['mensaje_id'] ?? ''),
  );
}

/// Notificaciones push con Firebase Cloud Messaging (FCM).
///
/// Cada teléfono tiene un ID de instalación de Firebase (FID), que es su
/// dirección de notificaciones. Al iniciar sesión se pide con [registrar] y,
/// cuando Firebase lo entrega por `onRegistered`, se guarda en Supabase
/// (tabla `push_tokens`, plataforma `android_fid`); cuando llega un
/// mensaje privado o un aviso, la Edge Function `enviar-push` manda la
/// notificación a esos tokens y Android la muestra aunque Korulab esté
/// cerrada. Al cerrar sesión, [olvidar] borra el FID para que ese
/// teléfono deje de recibir lo de la cuenta.
///
/// Con la app abierta, Firebase no muestra nada por su cuenta. Los chats y
/// avisos los muestra `NotificationService` (que escucha en vivo); las
/// solicitudes de amistad y los comentarios de Korublog los muestra
/// [_enPrimerPlano].
abstract final class ServicioPush {
  static bool _listo = false;
  static StreamSubscription<String>? _registrado;
  static StreamSubscription<String>? _desregistrado;

  /// Marca con la que se guardan los FID (los tokens antiguos usan
  /// 'android'). La Edge Function la usa para saber cómo enviar.
  static const _plataforma = 'android_fid';

  /// Último FID de este teléfono, para poder borrarlo al cerrar sesión.
  static const _claveFid = 'korulab_push_fid';
  static StreamSubscription<RemoteMessage>? _primerPlano;
  static final _locales = FlutterLocalNotificationsPlugin();
  static int _siguienteId = 50000;

  /// Tipos que solo llegan por push (nadie más los muestra con la app
  /// abierta).
  static const _soloPorPush = {'amistad', 'korublog'};

  /// Solo Android tiene Firebase configurado (google-services.json).
  static bool get _soportado =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Arranca Firebase. Se llama una vez al abrir la app.
  static Future<void> iniciar() async {
    if (!_soportado || _listo) return;
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(manejarPushEnSegundoPlano);
      // El canal "messages" debe existir antes de que llegue el primer push
      // con la app cerrada.
      await _locales
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              'messages',
              'Mensajes',
              description: 'Avisos y comunicados de Korulab',
              importance: Importance.high,
            ),
          );
      _primerPlano ??= FirebaseMessaging.onMessage.listen(_enPrimerPlano);
      _listo = true;
    } catch (e) {
      debugPrint('No se pudo iniciar Firebase: $e');
    }
  }

  static Future<void> _enPrimerPlano(RemoteMessage m) async {
    final notificacion = m.notification;
    if (notificacion == null || !_soloPorPush.contains(m.data['tipo'])) return;
    try {
      await _locales.show(
        id: _siguienteId++,
        title: notificacion.title,
        body: notificacion.body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'messages',
            'Mensajes',
            channelDescription: 'Avisos y comunicados de Korulab',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (e) {
      debugPrint('No se pudo mostrar la notificación: $e');
    }
  }

  /// Pide el FID de este teléfono y lo guarda para la cuenta con sesión
  /// iniciada. Firebase lo entrega por `onRegistered` (también cuando
  /// cambia), así que se escucha antes de llamar a `register()`.
  static Future<void> registrar() async {
    if (!_soportado) return;
    await iniciar();
    if (!_listo) return;
    try {
      final mensajeria = FirebaseMessaging.instance;
      await mensajeria.requestPermission();
      _registrado ??= mensajeria.onRegistered.listen(
        (fid) => unawaited(_alRegistrar(fid)),
      );
      _desregistrado ??= mensajeria.onUnregistered.listen(
        (fid) => unawaited(_borrar(fid)),
      );
      // Si ya se conocía, se vuelve a asociar a la cuenta actual sin
      // esperar a Firebase (por si se cambió de cuenta).
      final conocido = await _fidGuardado();
      if (conocido != null) await _guardar(conocido);
      await mensajeria.register();
    } catch (e) {
      debugPrint('No se pudo registrar el teléfono para notificaciones: $e');
    }
  }

  static Future<void> _alRegistrar(String fid) async {
    try {
      final anterior = await _fidGuardado();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_claveFid, fid);
      if (anterior != null && anterior != fid) await _borrar(anterior);
      await _guardar(fid);
    } catch (e) {
      debugPrint('No se pudo guardar el FID de notificaciones: $e');
    }
  }

  static Future<String?> _fidGuardado() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_claveFid);
    } catch (_) {
      return null;
    }
  }

  static Future<void> _guardar(String fid) async {
    if (Supabase.instance.client.auth.currentUser == null) return;
    await Supabase.instance.client.rpc(
      'registrar_token_push',
      params: {'p_token': fid, 'p_plataforma': _plataforma},
    );
  }

  static Future<void> _borrar(String fid) async {
    if (Supabase.instance.client.auth.currentUser == null) return;
    await Supabase.instance.client.rpc(
      'borrar_token_push',
      params: {'p_token': fid},
    );
  }

  /// Al cerrar sesión: este teléfono deja de recibir notificaciones de la
  /// cuenta. Debe llamarse antes de cerrar la sesión en Supabase. No
  /// desregistra el teléfono en Firebase: al entrar con otra cuenta se
  /// reutiliza el mismo FID.
  static Future<void> olvidar() async {
    if (!_soportado || !_listo) return;
    try {
      final fid = await _fidGuardado();
      if (fid != null) await _borrar(fid);
    } catch (e) {
      debugPrint('No se pudo olvidar el FID de notificaciones: $e');
    }
  }
}
