import 'package:flutter_test/flutter_test.dart';
import 'package:korulab/modelos/datos_personales.dart';

void main() {
  test('la edad cuenta los años cumplidos', () {
    final nacio = DateTime(2012, 3, 15);
    expect(edadEn(nacio, DateTime(2026, 3, 14)), 13);
    expect(edadEn(nacio, DateTime(2026, 3, 15)), 14);
    expect(edadEn(nacio, DateTime(2026, 12, 11)), 14);
  });

  test('edades fuera de lo razonable no valen', () {
    final hoy = DateTime(2026, 12, 11);
    expect(edadValida(DateTime(2012, 3, 15), hoy), isTrue);
    expect(edadValida(DateTime(2025, 1, 1), hoy), isFalse);
    expect(edadValida(DateTime(1900, 1, 1), hoy), isFalse);
  });

  test('formatos de la fecha', () {
    final d = DateTime(2012, 3, 5);
    expect(fechaIso(d), '2012-03-05');
    expect(fechaLarga(d), '5 de marzo de 2012');
  });
}
