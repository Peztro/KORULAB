import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import '../servicio_bd.dart';
import '../servicios/servicio_privacidad.dart';

/// Muestra la Política de tratamiento de datos.
///
/// Con [paraAceptar], no se puede salir sin aceptarla o cerrar sesión: se
/// usa al entrar cuando la persona no ha aceptado la versión actual.
class PaginaPolitica extends StatefulWidget {
  const PaginaPolitica({super.key, this.paraAceptar = false});

  final bool paraAceptar;

  @override
  State<PaginaPolitica> createState() => _PaginaPoliticaState();
}

class _PaginaPoliticaState extends State<PaginaPolitica> {
  late final Future<String> _texto = rootBundle.loadString(
    ServicioPrivacidad.rutaPolitica,
  );
  bool _enviando = false;

  Future<void> _aceptar() async {
    setState(() => _enviando = true);
    try {
      await ServicioPrivacidad.aceptar();
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _enviando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo guardar. Revisa tu conexión.'),
        ),
      );
    }
  }

  Future<void> _cerrarSesion() async {
    final navigator = Navigator.of(context);
    await DBService.logout();
    navigator.pushNamedAndRemoveUntil('/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: !widget.paraAceptar,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.paraAceptar,
          title: const Text('Tratamiento de datos'),
        ),
        body: FutureBuilder<String>(
          future: _texto,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                if (widget.paraAceptar)
                  Card(
                    color: theme.colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Para seguir usando Korulab, lee y acepta la Política '
                        'de tratamiento de datos. Si eres menor de edad, '
                        'léela con tu familia.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                TextoLegal(snapshot.data!),
              ],
            );
          },
        ),
        bottomNavigationBar: widget.paraAceptar
            ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _enviando ? null : _cerrarSesion,
                          child: const Text('Cerrar sesión'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: _enviando ? null : _aceptar,
                          child: _enviando
                              ? const SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Acepto'),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

/// Pinta el Markdown sencillo de los documentos legales: títulos (#, ##),
/// viñetas (-) y **negritas**.
class TextoLegal extends StatelessWidget {
  const TextoLegal(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cuerpo = theme.textTheme.bodyMedium?.copyWith(height: 1.45);
    final hijos = <Widget>[];
    for (final linea in texto.split('\n')) {
      final l = linea.trimRight();
      if (l.trim().isEmpty) {
        hijos.add(const SizedBox(height: 8));
      } else if (l.startsWith('## ')) {
        hijos.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Text(
              l.substring(3),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      } else if (l.startsWith('# ')) {
        hijos.add(
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              l.substring(2),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      } else {
        final sangria = l.length - l.trimLeft().length;
        final contenido = l.trimLeft();
        final esVineta = contenido.startsWith('- ');
        final spans = _negritas(esVineta ? contenido.substring(2) : contenido);
        final parrafo = Text.rich(TextSpan(children: spans), style: cuerpo);
        hijos.add(
          esVineta
              ? Padding(
                  padding: EdgeInsets.only(left: 4.0 + sangria * 6, top: 2),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('•  ', style: cuerpo),
                      Expanded(child: parrafo),
                    ],
                  ),
                )
              : parrafo,
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: hijos,
    );
  }

  static List<TextSpan> _negritas(String texto) {
    final partes = texto.split('**');
    return [
      for (var i = 0; i < partes.length; i++)
        TextSpan(
          text: partes[i].replaceAll('*', ''),
          style: i.isOdd ? const TextStyle(fontWeight: FontWeight.bold) : null,
        ),
    ];
  }
}
