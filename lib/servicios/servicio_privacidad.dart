import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Aviso cuando el colegio aún no registra la autorización del acudiente.
const textoSinAutorizacionAcudiente =
    'Tu acudiente aún no ha autorizado los chats y las fotos. '
    'Pregúntale a tu profe.';

/// Lo que la app sabe de la privacidad de la sesión actual.
class EstadoPrivacidad {
  const EstadoPrivacidad({
    required this.versionAceptada,
    required this.autorizacionAcudiente,
    required this.exigeAutorizacion,
    required this.puedeSocializar,
  });

  factory EstadoPrivacidad.desdeJson(Map<String, dynamic> json) =>
      EstadoPrivacidad(
        versionAceptada: json['version_aceptada'] as String?,
        autorizacionAcudiente: json['autorizacion_acudiente'] == true,
        exigeAutorizacion: json['exige_autorizacion'] == true,
        puedeSocializar: json['puede_socializar'] != false,
      );

  final String? versionAceptada;
  final bool autorizacionAcudiente;
  final bool exigeAutorizacion;
  final bool puedeSocializar;

  bool get aceptoVersionActual =>
      versionAceptada == ServicioPrivacidad.versionPolitica;
}

/// Estado de la autorización de un estudiante, para su ficha.
class AutorizacionAcudiente {
  const AutorizacionAcudiente({
    required this.recibida,
    required this.exigeAutorizacion,
    this.registradaEn,
    this.registradaPor,
    this.nota,
  });

  factory AutorizacionAcudiente.desdeJson(Map<String, dynamic> json) =>
      AutorizacionAcudiente(
        recibida: json['recibida'] == true,
        exigeAutorizacion: json['exige_autorizacion'] == true,
        registradaEn: DateTime.tryParse('${json['registrada_en']}')?.toLocal(),
        registradaPor: json['registrada_por'] as String?,
        nota: json['nota'] as String?,
      );

  final bool recibida;
  final bool exigeAutorizacion;
  final DateTime? registradaEn;
  final String? registradaPor;
  final String? nota;
}

/// Política de tratamiento de datos, autorización del acudiente y
/// eliminación de la cuenta (Ley 1581 de 2012).
///
/// Ver documentacion/legal/README.md.
class ServicioPrivacidad {
  ServicioPrivacidad._();

  /// Versión de assets/legal/politica_tratamiento_datos.md. Si cambia,
  /// todos tendrán que aceptar la política otra vez al entrar.
  static const versionPolitica = '2026-12-10';
  static const rutaPolitica = 'assets/legal/politica_tratamiento_datos.md';

  static const _clavePendiente = 'korulab_politica_pendiente_';

  static SupabaseClient get _db => Supabase.instance.client;

  /// Si la sesión actual puede usar chats y subir fotos. Empieza en true y
  /// se actualiza con [cargar]; la base de datos lo hace cumplir igual.
  static final puedeSocializar = ValueNotifier<bool>(true);

  static Future<EstadoPrivacidad> cargar() async {
    final datos = await _db.rpc('mi_privacidad');
    final estado = EstadoPrivacidad.desdeJson(
      Map<String, dynamic>.from(datos as Map),
    );
    puedeSocializar.value = estado.puedeSocializar;
    return estado;
  }

  static Future<void> aceptar() async {
    await _db.rpc('aceptar_politica', params: {'p_version': versionPolitica});
  }

  /// Al registrarse aún no hay sesión, así que la aceptación se guarda en el
  /// teléfono y se envía la primera vez que la persona entra.
  static Future<void> recordarAceptacionAlRegistrarse(String username) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_clavePendiente$username', versionPolitica);
  }

  /// Revisa si la persona ya aceptó la versión actual. Envía la aceptación
  /// guardada al registrarse, si la hay. Devuelve false si todavía falta
  /// aceptarla.
  static Future<bool> revisarAlEntrar(String username) async {
    try {
      var estado = await cargar();
      if (estado.aceptoVersionActual) return true;

      final prefs = await SharedPreferences.getInstance();
      final clave = '$_clavePendiente$username';
      if (prefs.getString(clave) == versionPolitica) {
        await aceptar();
        await prefs.remove(clave);
        estado = await cargar();
      }
      return estado.aceptoVersionActual;
    } catch (e) {
      // Sin conexión no se bloquea la entrada; se revisa la próxima vez.
      debugPrint('No se pudo revisar la política: $e');
      return true;
    }
  }

  static Future<AutorizacionAcudiente> autorizacionDe(String username) async {
    final datos = await _db.rpc(
      'estado_autorizacion_acudiente',
      params: {'p_username': username},
    );
    return AutorizacionAcudiente.desdeJson(
      Map<String, dynamic>.from(datos as Map),
    );
  }

  static Future<void> marcarAutorizacion(
    String username, {
    required bool recibida,
    String? nota,
  }) async {
    await _db.rpc(
      'marcar_autorizacion_acudiente',
      params: {'p_username': username, 'p_recibida': recibida, 'p_nota': nota},
    );
  }

  /// Borra las fotos del estudiante en Storage y luego su cuenta con todos
  /// sus datos. Después hay que cerrar la sesión local.
  static Future<void> eliminarMiCuenta() async {
    final userId = _db.auth.currentUser?.id;
    if (userId == null) throw StateError('Debes iniciar sesión.');
    for (final bucket in ['profile-images', 'chat-images']) {
      try {
        final archivos = await _db.storage.from(bucket).list(path: userId);
        if (archivos.isEmpty) continue;
        await _db.storage.from(bucket).remove([
          for (final a in archivos) '$userId/${a.name}',
        ]);
      } catch (e) {
        debugPrint('No se pudieron borrar las fotos de $bucket: $e');
      }
    }
    await _db.rpc('eliminar_mi_cuenta');
  }
}
