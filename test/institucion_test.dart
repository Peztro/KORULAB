import 'package:flutter_test/flutter_test.dart';
import 'package:korulab/paginas/pagina_grupos.dart';
import 'package:korulab/servicios/servicio_institucion.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('normalizarCodigo quita espacios y guiones y pasa a mayúsculas', () {
    expect(ServicioInstitucion.normalizarCodigo(' abcd-ef23 '), 'ABCDEF23');
    expect(ServicioInstitucion.normalizarCodigo('ab cd ef 23'), 'ABCDEF23');
  });

  test('Grupo lee el JSON del servidor y muestra el código con guion', () {
    final grupo = Grupo.desdeJson({
      'id': 7,
      'nombre': '7A',
      'codigo': 'ABCDEF23',
      'activo': true,
      'soy_miembro': true,
      'estudiantes': 3,
    });
    expect(grupo.codigoLegible, 'ABCD-EF23');
    expect(grupo.estudiantes, 3);
    expect(Grupo.desdeJson({'id': 1, 'nombre': 'x'}).codigoLegible, isNull);
  });

  test('ColegioResumen lee los números del panel', () {
    final c = ColegioResumen.desdeJson({
      'id': 3,
      'nombre': 'Colegio Tres',
      'cursos': 2,
      'administradores': 1,
      'estudiantes': 40,
    });
    expect(c.nombre, 'Colegio Tres');
    expect(c.cursos, 2);
    expect(c.profes, 0);
    expect(c.estudiantes, 40);
  });

  testWidgets('unirse con un código corto avisa sin llamar al servidor', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PaginaUnirseGrupo()));
    await tester.enterText(find.byType(TextField), 'abc');
    await tester.tap(find.text('Unirme'));
    await tester.pump();
    expect(find.text('El código tiene 8 letras y números.'), findsOneWidget);
  });
}
