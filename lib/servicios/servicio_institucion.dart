import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../modelos/cuentas_por_colegio.dart';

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

/// Un colegio con sus números (lo ve el superadmin).
class ColegioResumen {
  const ColegioResumen({
    required this.id,
    required this.nombre,
    required this.cursos,
    required this.administradores,
    required this.profes,
    required this.estudiantes,
  });

  factory ColegioResumen.desdeJson(Map<String, dynamic> json) {
    int n(String clave) => (json[clave] as num?)?.toInt() ?? 0;
    return ColegioResumen(
      id: (json['id'] as num).toInt(),
      nombre: json['nombre'] as String,
      cursos: n('cursos'),
      administradores: n('administradores'),
      profes: n('profes'),
      estudiantes: n('estudiantes'),
    );
  }

  final int id;
  final String nombre;
  final int cursos;
  final int administradores;
  final int profes;
  final int estudiantes;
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

  /// Id de la institución de la sesión actual.
  static int? _id;
  static int? get id => _id;

  /// Carga la institución de la sesión. Devuelve false si la cuenta aún no
  /// pertenece a ninguna (tiene que unirse con un código).
  static Future<bool> cargar() async {
    final datos = await _db.rpc('mi_institucion_info');
    if (datos == null) {
      nombre.value = null;
      _superadmin = false;
      _id = null;
      return false;
    }
    final mapa = Map<String, dynamic>.from(datos as Map);
    nombre.value = mapa['nombre'] as String?;
    _id = (mapa['id'] as num?)?.toInt();
    _superadmin = mapa['superadmin'] == true;
    return true;
  }

  static void limpiar() {
    nombre.value = null;
    cursoActual.value = null;
    _id = null;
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

  // ── Curso actual del estudiante ──
  // Un estudiante puede estar en varios cursos: al entrar elige en cuál
  // trabaja. De eso dependen sus tareas, el ranking del curso y a qué profe
  // llegan sus PQRS. Se recuerda en el teléfono.

  /// Curso en el que está trabajando el estudiante (null si no tiene).
  static final cursoActual = ValueNotifier<Grupo?>(null);

  static String _claveCurso(String username) => 'curso_actual_$username';

  /// Los cursos activos de los que soy miembro.
  static Future<List<Grupo>> misCursos() async => [
    for (final g in await misGrupos())
      if (g.soyMiembro && g.activo) g,
  ];

  static Future<void> elegirCurso(String username, Grupo curso) async {
    cursoActual.value = curso;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_claveCurso(username), curso.id);
  }

  /// Pone como actual el curso guardado si sigue en [cursos]. Si no hay
  /// guardado y solo tiene uno, ese. Devuelve false si tiene que elegir.
  static Future<bool> recuperarCurso(
    String username,
    List<Grupo> cursos,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final guardado = prefs.getInt(_claveCurso(username));
    final curso =
        cursos.where((c) => c.id == guardado).firstOrNull ??
        (cursos.length == 1 ? cursos.single : null);
    cursoActual.value = curso;
    return curso != null || cursos.isEmpty;
  }

  /// Cursos de mi colegio o, para el superadmin, de [institucion].
  static Future<List<Grupo>> misGrupos({int? institucion}) async {
    final datos = await _db.rpc(
      'mis_grupos',
      params: {'p_institucion': institucion},
    );
    return [
      for (final fila in datos as List)
        Grupo.desdeJson(Map<String, dynamic>.from(fila as Map)),
    ];
  }

  static Future<void> crearGrupo(String nombre, {int? institucion}) async {
    try {
      await _db.rpc(
        'crear_grupo',
        params: {'p_nombre': nombre.trim(), 'p_institucion': institucion},
      );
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

  // Panel KORULAB (solo superadmin) ---------------------------------------

  static Future<List<ColegioResumen>> colegios() async {
    final datos = await _db.rpc('instituciones_resumen');
    return [
      for (final fila in datos as List)
        ColegioResumen.desdeJson(Map<String, dynamic>.from(fila as Map)),
    ];
  }

  /// Crea el colegio con su curso "Coordinación" y devuelve ese código.
  static Future<({int id, String codigo})> crearColegio(String nombre) async {
    try {
      final datos = Map<String, dynamic>.from(
        await _db.rpc('crear_institucion', params: {'p_nombre': nombre.trim()})
            as Map,
      );
      return (
        id: (datos['id'] as num).toInt(),
        codigo: datos['codigo'] as String,
      );
    } on PostgrestException catch (e) {
      throw StateError(e.message);
    }
  }

  static Future<void> renombrarColegio(int id, String nombre) async {
    try {
      await _db.rpc(
        'renombrar_institucion',
        params: {'p_institucion': id, 'p_nombre': nombre.trim()},
      );
      // Por si es el colegio de la sesión: se actualiza su nombre.
      await cargar();
    } on PostgrestException catch (e) {
      throw StateError(e.message);
    }
  }

  static Future<List<MiembroGrupo>> administradores(int colegio) async {
    final datos = await _db.rpc(
      'administradores_institucion',
      params: {'p_institucion': colegio},
    );
    return [
      for (final fila in datos as List)
        MiembroGrupo.desdeJson(Map<String, dynamic>.from(fila as Map)),
    ];
  }

  static Future<void> nombrarAdministrador(
    int colegio,
    String username, {
    required bool administrador,
  }) async {
    try {
      await _db.rpc(
        'nombrar_admin_institucion',
        params: {
          'p_institucion': colegio,
          'p_username': username,
          'p_admin': administrador,
        },
      );
    } on PostgrestException catch (e) {
      throw StateError(e.message);
    }
  }

  /// Colegios, cursos y quién está en cada curso, para ordenar la lista de
  /// cuentas. Lo que se ve lo decide la base de datos: un admin recibe solo
  /// lo de su colegio y un superadmin, lo de todos.
  static Future<
    ({
      Map<int, String> colegios,
      List<CursoBasico> cursos,
      Map<String, Set<int>> cursosPorUsuario,
    })
  >
  mapaDeCursos() async {
    final colegios = await _db.from('instituciones').select('id, nombre');
    final cursos = await _db
        .from('grupos')
        .select('id, nombre, institucion_id')
        .eq('activo', true)
        .order('nombre');
    final miembros = await _db
        .from('grupo_miembros')
        .select('grupo_id, user_id');
    final cursosPorUsuario = <String, Set<int>>{};
    for (final fila in miembros as List) {
      cursosPorUsuario
          .putIfAbsent(fila['user_id'] as String, () => <int>{})
          .add((fila['grupo_id'] as num).toInt());
    }
    return (
      colegios: {
        for (final fila in colegios as List)
          (fila['id'] as num).toInt(): fila['nombre'] as String,
      },
      cursos: [
        for (final fila in cursos as List)
          CursoBasico(
            id: (fila['id'] as num).toInt(),
            nombre: fila['nombre'] as String,
            colegio: (fila['institucion_id'] as num).toInt(),
          ),
      ],
      cursosPorUsuario: cursosPorUsuario,
    );
  }
}
