import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:korulab/paginas/pagina_politica.dart';
import 'package:korulab/servicios/servicio_privacidad.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('la política dice la misma versión que la app pide aceptar', () {
    final texto = File(ServicioPrivacidad.rutaPolitica).readAsStringSync();
    expect(texto, contains('Versión ${ServicioPrivacidad.versionPolitica}'));
  });

  test('aceptoVersionActual compara con la versión vigente', () {
    EstadoPrivacidad con(String? v) =>
        EstadoPrivacidad.desdeJson({'version_aceptada': v});
    expect(con(ServicioPrivacidad.versionPolitica).aceptoVersionActual, isTrue);
    expect(con('2020-01-01').aceptoVersionActual, isFalse);
    expect(con(null).aceptoVersionActual, isFalse);
    expect(con(null).puedeSocializar, isTrue);
  });

  testWidgets('TextoLegal pinta títulos, viñetas y negritas', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TextoLegal(
              '# Título\n\n## Sección\n- **Uno:** dos\n  - tres',
            ),
          ),
        ),
      ),
    );
    expect(find.text('Título'), findsOneWidget);
    expect(find.text('Sección'), findsOneWidget);
    expect(find.text('•  '), findsNWidgets(2));
    expect(find.textContaining('**'), findsNothing);
    expect(find.textContaining('Uno: dos', findRichText: true), findsOneWidget);
  });
}
