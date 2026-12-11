/// Ordena las cuentas de la pantalla "Cuentas y roles" por colegio, rol y
/// curso. Es lógica pura para poder probarla sin base de datos.
library;

/// Lo mínimo de un curso para agrupar cuentas.
class CursoBasico {
  const CursoBasico({
    required this.id,
    required this.nombre,
    required this.colegio,
  });

  final int id;
  final String nombre;
  final int colegio;
}

/// Estudiantes de un curso. [id] es null en el bloque "Sin curso".
class CursoConCuentas {
  const CursoConCuentas({
    required this.id,
    required this.nombre,
    required this.cuentas,
  });

  final int? id;
  final String nombre;
  final List<Map<String, dynamic>> cuentas;
}

/// Id del bloque con las cuentas del equipo KORULAB (no son de un colegio).
const idEquipoKorulab = 0;

/// Las cuentas de un colegio. [id] es null en el bloque "Sin colegio" y
/// [idEquipoKorulab] en el del equipo KORULAB.
class ColegioConCuentas {
  const ColegioConCuentas({
    required this.id,
    required this.nombre,
    required this.administradores,
    required this.profes,
    required this.estudiantesPorCurso,
    required this.totalEstudiantes,
  });

  final int? id;
  final String nombre;
  final List<Map<String, dynamic>> administradores;
  final List<Map<String, dynamic>> profes;

  /// Un estudiante en dos cursos sale en los dos.
  final List<CursoConCuentas> estudiantesPorCurso;
  final int totalEstudiantes;

  int get total => administradores.length + profes.length + totalEstudiantes;

  /// Un colegio de verdad (no "Equipo KORULAB" ni "Sin colegio").
  bool get esColegio => id != null && id != idEquipoKorulab;
}

const _admin = 'admin';
const _profe = 'teacher';

/// Nombre con el que se ordena y se busca una cuenta.
String nombreDeCuenta(Map<String, dynamic> cuenta) {
  final nombre = (cuenta['display_name'] as String?)?.trim() ?? '';
  return nombre.isEmpty ? '@${cuenta['username']}' : nombre;
}

/// true si [busqueda] aparece en el nombre o el usuario (sin mayúsculas).
bool cuentaCoincide(Map<String, dynamic> cuenta, String busqueda) {
  final b = busqueda.trim().toLowerCase().replaceFirst(RegExp('^@'), '');
  if (b.isEmpty) return true;
  return nombreDeCuenta(cuenta).toLowerCase().contains(b) ||
      (cuenta['username'] as String).toLowerCase().contains(b);
}

/// Agrupa [cuentas] (con `id`, `username`, `display_name`, `role` e
/// `institucion_id`) por colegio; dentro, admins, profes y estudiantes por
/// curso. Las cuentas con `superadmin` van aparte, en "Equipo KORULAB"
/// (primero). Colegios por nombre y "Sin colegio" al final; cursos por
/// nombre y "Sin curso" al final.
List<ColegioConCuentas> agruparCuentas({
  required List<Map<String, dynamic>> cuentas,
  required Map<int, String> colegios,
  required List<CursoBasico> cursos,
  required Map<String, Set<int>> cursosPorUsuario,
}) {
  int porNombre(Map<String, dynamic> a, Map<String, dynamic> b) =>
      nombreDeCuenta(
        a,
      ).toLowerCase().compareTo(nombreDeCuenta(b).toLowerCase());

  final porColegio = <int?, List<Map<String, dynamic>>>{};
  for (final c in cuentas) {
    final colegio = c['superadmin'] == true
        ? idEquipoKorulab
        : (c['institucion_id'] as num?)?.toInt();
    porColegio.putIfAbsent(colegio, () => []).add(c);
  }

  final resultado = <ColegioConCuentas>[];
  for (final entrada in porColegio.entries) {
    final colegio = entrada.key;
    final lista = List.of(entrada.value)..sort(porNombre);
    final cursosDelColegio = cursos.where((c) => c.colegio == colegio).toList()
      ..sort(
        (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
      );

    final estudiantes = lista
        .where((c) => c['role'] != _admin && c['role'] != _profe)
        .toList();
    final bloques = <CursoConCuentas>[];
    final conCurso = <String>{};
    for (final curso in cursosDelColegio) {
      final enCurso = estudiantes
          .where((e) => cursosPorUsuario[e['id']]?.contains(curso.id) ?? false)
          .toList();
      conCurso.addAll(enCurso.map((e) => e['username'] as String));
      bloques.add(
        CursoConCuentas(id: curso.id, nombre: curso.nombre, cuentas: enCurso),
      );
    }
    final sinCurso = estudiantes
        .where((e) => !conCurso.contains(e['username']))
        .toList();
    if (sinCurso.isNotEmpty) {
      bloques.add(
        CursoConCuentas(id: null, nombre: 'Sin curso', cuentas: sinCurso),
      );
    }

    resultado.add(
      ColegioConCuentas(
        id: colegio,
        nombre: switch (colegio) {
          null => 'Sin colegio',
          idEquipoKorulab => 'Equipo KORULAB',
          _ => colegios[colegio] ?? 'Colegio $colegio',
        },
        administradores: lista.where((c) => c['role'] == _admin).toList(),
        profes: lista.where((c) => c['role'] == _profe).toList(),
        estudiantesPorCurso: bloques,
        totalEstudiantes: estudiantes.length,
      ),
    );
  }

  int orden(ColegioConCuentas c) => switch (c.id) {
    idEquipoKorulab => 0,
    null => 2,
    _ => 1,
  };
  resultado.sort((a, b) {
    final porTipo = orden(a).compareTo(orden(b));
    if (porTipo != 0) return porTipo;
    return a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase());
  });
  return resultado;
}
