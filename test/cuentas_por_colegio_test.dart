import 'package:flutter_test/flutter_test.dart';
import 'package:korulab/modelos/cuentas_por_colegio.dart';

Map<String, dynamic> cuenta(
  String usuario,
  String rol,
  int? colegio, {
  String? nombre,
}) => {
  'id': 'id-$usuario',
  'username': usuario,
  'display_name': nombre,
  'role': rol,
  'institucion_id': colegio,
};

void main() {
  final cuentas = [
    cuenta('ana', 'student', 1, nombre: 'Ana'),
    cuenta('beto', 'student', 1, nombre: 'Beto'),
    cuenta('caro', 'student', 1),
    cuenta('profe1', 'teacher', 1, nombre: 'Profe Uno'),
    cuenta('jefa', 'admin', 1),
    cuenta('zoe', 'student', 2, nombre: 'Zoe'),
    cuenta('suelto', 'student', null),
  ];
  const cursos = [
    CursoBasico(id: 10, nombre: 'Sexto B', colegio: 1),
    CursoBasico(id: 11, nombre: 'sexto A', colegio: 1),
    CursoBasico(id: 20, nombre: 'Once', colegio: 2),
  ];
  final miembros = {
    'id-ana': {10, 11},
    'id-beto': {10},
    'id-profe1': {11},
    'id-zoe': {20},
  };

  List<ColegioConCuentas> agrupar([List<Map<String, dynamic>>? lista]) =>
      agruparCuentas(
        cuentas: lista ?? cuentas,
        colegios: {1: 'Santa Inés', 2: 'Andes'},
        cursos: cursos,
        cursosPorUsuario: miembros,
      );

  test('colegios por nombre y "Sin colegio" al final', () {
    expect(agrupar().map((c) => c.nombre), [
      'Andes',
      'Santa Inés',
      'Sin colegio',
    ]);
  });

  test('separa roles y reparte estudiantes por curso', () {
    final santa = agrupar().firstWhere((c) => c.id == 1);
    expect(santa.administradores.map((c) => c['username']), ['jefa']);
    expect(santa.profes.map((c) => c['username']), ['profe1']);
    expect(santa.totalEstudiantes, 3);
    expect(santa.total, 5);
    // Cursos por nombre (sin importar mayúsculas) y "Sin curso" al final.
    expect(santa.estudiantesPorCurso.map((c) => c.nombre), [
      'sexto A',
      'Sexto B',
      'Sin curso',
    ]);
    expect(santa.estudiantesPorCurso[0].cuentas.map((c) => c['username']), [
      'ana',
    ]);
    expect(santa.estudiantesPorCurso[1].cuentas.map((c) => c['username']), [
      'ana',
      'beto',
    ]);
    expect(santa.estudiantesPorCurso[2].cuentas.map((c) => c['username']), [
      'caro',
    ]);
  });

  test('sin estudiantes sueltos no hay bloque "Sin curso"', () {
    final andes = agrupar().firstWhere((c) => c.id == 2);
    expect(andes.estudiantesPorCurso.map((c) => c.nombre), ['Once']);
  });

  test('la búsqueda ignora mayúsculas y la @', () {
    expect(cuentaCoincide(cuentas[0], 'AN'), isTrue);
    expect(cuentaCoincide(cuentas[2], '@car'), isTrue);
    expect(cuentaCoincide(cuentas[2], 'zoe'), isFalse);
    expect(cuentaCoincide(cuentas[2], '  '), isTrue);
    expect(nombreDeCuenta(cuentas[2]), '@caro');
  });

  test('el equipo KORULAB va aparte y primero, aunque tenga colegio', () {
    final grupos = agrupar([
      ...cuentas,
      {...cuenta('koruadm', 'admin', null), 'superadmin': true},
      {...cuenta('korucol', 'student', 1), 'superadmin': true},
    ]);
    expect(grupos.first.nombre, 'Equipo KORULAB');
    expect(grupos.first.id, idEquipoKorulab);
    expect(grupos.first.esColegio, isFalse);
    expect(grupos.first.total, 2);
    // No se cuentan en su colegio ni en "Sin colegio".
    expect(grupos.firstWhere((c) => c.id == 1).total, 5);
    expect(grupos.last.nombre, 'Sin colegio');
    expect(grupos.last.total, 1);
    expect(grupos.last.esColegio, isFalse);
  });
}
