import 'package:material_ui/material_ui.dart';

import '../modelos/chat.dart';
import '../servicios/servicio_seguridad.dart';
import '../widgets/boton_inicio.dart';
import '../widgets/ui_koru.dart';

/// Personas que bloqueaste, con la opción de desbloquearlas.
class BloqueadosPage extends StatefulWidget {
  const BloqueadosPage({super.key});

  @override
  State<BloqueadosPage> createState() => _BloqueadosPageState();
}

class _BloqueadosPageState extends State<BloqueadosPage> {
  late Future<List<Contacto>> _carga = ServicioSeguridad.misBloqueados();

  Future<void> _desbloquear(Contacto c) async {
    try {
      await ServicioSeguridad.desbloquear(c.username);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Desbloqueaste a ${c.nombreVisible}.')),
        );
      setState(() {
        _carga = ServicioSeguridad.misBloqueados();
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No se pudo desbloquear.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Personas bloqueadas'),
        actions: const [BotonInicio()],
      ),
      body: FutureBuilder<List<Contacto>>(
        future: _carga,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return const Center(child: Text('No se pudo cargar la lista.'));
          }
          final lista = snap.data!;
          if (lista.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'No has bloqueado a nadie.',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Con estas personas no pueden escribirse ni enviarse '
                'solicitudes, y no ves sus publicaciones en Korublog.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              for (final c in lista)
                Card(
                  child: ListTile(
                    leading: KoruAvatar(
                      image: c.foto?.provider,
                      name: c.nombreVisible.replaceFirst('@', ''),
                    ),
                    title: Text(c.nombreVisible),
                    subtitle: Text('@${c.username}'),
                    trailing: TextButton(
                      onPressed: () => _desbloquear(c),
                      child: const Text('Desbloquear'),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
