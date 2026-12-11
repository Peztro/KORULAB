import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Un grupo (curso) de la institución.
class Grupo {
  const Grupo({
    required this.id,
    required this.nombre,
    required this.activo,
    required this.soyMiembro,
    required this.estudiantes,
    this.codigo,
  });

  factory Grupo.desdeJson(Map<String, dynamic> json) => Grupo(
    id: (json['id'] as num).toInt(),
    nombre: json['nombre'] as String,
    codigo: json['codigo'] as String?,
    activo: json['activo'] != false,
    soyMiembro: json['soy_miembro'] == true,
    estudiantes: (json['estudiantes'] as num?)?.toInt() ?? 0,
  );

  final int id;
  final String nombre;

  /// Solo lo reciben profes y administradores.
  final String? codigo;
  final bool activo;
  final bool soyMiembro;
  final int estudiantes;

  /// El código con un guion en la mitad, más fácil de dictar: ABCD-EF23.
  String? get codigoLegible => codigo == null || codigo!.length != 8
      ? codigo
      : '${codigo!.substring(0, 4)}-${codigo!.substring(4)}';
}

/// Alguien que pertenece a un grupo.
class MiembroGrupo {
  const MiembroGrupo({
    required this.username,
    required this.rol,
    this.nombre,
    this.foto,
  });

  factory MiembroGrupo.desdeJson(Map<String, dynamic> json) => MiembroGrupo(
    username: json['username'] as String,
    nombre: json['display_name'] as String?,
    foto: json['profile_photo'] as String?,
    rol: json['role'] as String? ?? 'student',
  );

  final String username;
  final String? nombre;
  final String? foto;
  final String rol;

  String get nombreVisible =>
      (nombre == null || nombre!.trim().isEmpty) ? '@$username' : nombre!;
}

/// Instituciones y grupos: cada colegio es un espacio aparte.
///
/// Ver documentacion/BASE_DE_DATOS.md#instituciones-y-grupos.
class ServicioInstitucion {
  ServicioInstitucion._();

  static SupabaseClient get _db => Supabase.instance.client;

  /// Nombre de la institución de la sesión actual (null si aún no tiene).
  static final nombre = ValueNotifier<String?>(null);
  static bool _superadmin = false;
  static bool get esSuperadmin => _superadmin;

  /// Carga la institución de la sesión. Devuelve false si la cuenta aún no
  /// pertenece a ninguna (tiene que unirse con un código).
  static Future<bool> cargar() async {
    final datos = await _db.rpc('mi_institucion_info');
    if (datos == null) {
      nombre.value = null;
      _superadmin = false;
      return false;
    }
    final mapa = Map<String, dynamic>.from(datos as Map);
    nombre.value = mapa['nombre'] as String?;
    _superadmin = mapa['superadmin'] == true;
    return true;
  }

  static void limpiar() {
    nombre.value = null;
    _superadmin = false;
  }

  /// Quita espacios y guiones: "abcd-ef23" → "ABCDEF23".
  static String normalizarCodigo(String codigo) =>
      codigo.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

  /// A qué grupo e institución lleva un código (funciona sin sesión).
  static Future<({String grupo, String institucion})?> validarCodigo(
    String codigo,
  ) async {
    final datos = await _db.rpc(
      'validar_codigo_grupo',
      params: {'p_codigo': normalizarCodigo(codigo)},
    );
    if (datos == null) return null;
    final mapa = Map<String, dynamic>.from(datos as Map);
    return (
      grupo: mapa['grupo'] as String,
      institucion: mapa['institucion'] as String,
    );
  }

  /// Une la sesión actual a un grupo. Lanza un [StateError] con un mensaje
  /// para mostrar si el código no sirve.
  static Future<String> unirme(String codigo) async {
    try {
      final datos = await _db.rpc(
        'unirme_a_grupo',
        params: {'p_codigo': normalizarCodigo(codigo)},
      );
      await cargar();
      return (datos as Map)['nombre'] as String;
    } on PostgrestException catch (e) {
      throw StateError(e.message);
    }
  }

  static Future<List<Grupo>> misGrupos() async {
    final datos = await _db.rpc('mis_grupos');
    return [
      for (final fila in datos as List)
        Grupo.desdeJson(Map<String, dynamic>.from(fila as Map)),
    ];
  }

  static Future<void> crearGrupo(String nombre) async {
    try {
      await _db.rpc('crear_grupo', params: {'p_nombre': nombre.trim()});
    } on PostgrestException catch (e) {
      throw StateError(e.message);
    }
  }

  static Future<void> editarGrupo(
    int grupo, {
    String? nombre,
    bool? activo,
    bool codigoNuevo = false,
  }) async {
    try {
      await _db.rpc(
        'editar_grupo',
        params: {
          'p_grupo': grupo,
          'p_nombre': nombre,
          'p_activo': activo,
          'p_codigo_nuevo': codigoNuevo,
        },
      );
    } on PostgrestException catch (e) {
      throw StateError(e.message);
    }
  }

  static Future<List<MiembroGrupo>> miembros(int grupo) async {
    final datos = await _db.rpc('miembros_grupo', params: {'p_grupo': grupo});
    return [
      for (final fila in datos as List)
        MiembroGrupo.desdeJson(Map<String, dynamic>.from(fila as Map)),
    ];
  }

  static Future<void> cambiarMiembro(
    int grupo,
    String username, {
    required bool agregar,
  }) async {
    try {
      await _db.rpc(
        'cambiar_miembro_grupo',
        params: {
          'p_grupo': grupo,
          'p_username': username,
          'p_agregar': agregar,
        },
      );
    } on PostgrestException catch (e) {
      throw StateError(e.message);
    }
  }
}
