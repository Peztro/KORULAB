import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../juegos/datos_juegos.dart';
import '../../modelos/chat.dart';
import '../../servicios/servicio_chat.dart';
import '../../servicios/servicio_retos.dart';
import '../../servicios/servicio_sonidos.dart';
import '../../tema/tema_korulab.dart';
import '../../widgets/ui_koru.dart';

/// Abre la lista de amigos para retarlos a superar la última partida.
Future<void> elegirAmigoParaRetar(
  BuildContext context,
  JuegoDiverKoru juego,
  int marca,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final amigo = await showModalBottomSheet<Contacto>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SelectorAmigo(juego: juego, marca: marca),
  );
  if (amigo == null) return;
  final error = await ServicioRetos.crear(amigo.username, juego);
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        error ??
            '¡Reto enviado a ${amigo.nombreVisible}! Tiene 3 días para '
                'superar tu marca de ${juego.formatear(marca)}.',
      ),
    ),
  );
  if (error == null) sonar(SonidoKoru.toque);
}

class _SelectorAmigo extends StatelessWidget {
  const _SelectorAmigo({required this.juego, required this.marca});

  final JuegoDiverKoru juego;
  final int marca;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      builder: (context, scroll) => FutureBuilder<List<Amistad>>(
        future: ServicioChat.misAmistades(),
        builder: (context, snap) {
          final amigos = [
            for (final a in snap.data ?? const <Amistad>[])
              if (a.aceptada) a.contacto,
          ];
          return ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text('¿A quién retas?', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Tendrá que superar tu marca de ${juego.formatear(marca)} '
                '${juego.unidad}. Quien gane se lleva 10 ⭐.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              if (snap.connectionState != ConnectionState.done)
                const Center(child: CircularProgressIndicator())
              else if (snap.hasError)
                const Text('No se pudo cargar tu lista de amigos.')
              else if (amigos.isEmpty)
                const Text(
                  'Aún no tienes amigos en Korulab. Agrégalos desde Chats.',
                )
              else
                for (final c in amigos)
                  ListTile(
                    leading: KoruAvatar(
                      image: c.foto?.provider,
                      name: c.nombreVisible,
                    ),
                    title: Text(c.nombreVisible),
                    subtitle: Text('@${c.username}'),
                    trailing: const Icon(Icons.sports_kabaddi_rounded),
                    onTap: () => Navigator.pop(context, c),
                  ),
            ],
          );
        },
      ),
    );
  }
}

/// Sección "Retos de amigos" de DiverKoru: retos recibidos por responder o
/// jugar, enviados en espera y resultados recientes.
class SeccionRetosAmigos extends StatefulWidget {
  const SeccionRetosAmigos({super.key, required this.jugar});

  /// Abre el juego indicado; vuelve cuando termina la partida.
  final Future<void> Function(JuegoDiverKoru juego) jugar;

  @override
  State<SeccionRetosAmigos> createState() => _SeccionRetosAmigosState();
}

class _SeccionRetosAmigosState extends State<SeccionRetosAmigos> {
  List<RetoAmigo> _retos = const [];
  bool _disponible = true;

  @override
  void initState() {
    super.initState();
    unawaited(_cargar());
  }

  Future<void> _cargar() async {
    try {
      await ServicioRetos.resolver();
      final retos = await ServicioRetos.misRetos();
      if (mounted) {
        setState(() {
          _retos = retos;
          _disponible = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _disponible = false);
    }
  }

  Future<void> _responder(RetoAmigo r, bool aceptar) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await ServicioRetos.responder(r.id, aceptar: aceptar);
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
    }
    await _cargar();
    if (error == null && aceptar && mounted) await _jugar(r);
  }

  Future<void> _jugar(RetoAmigo r) async {
    await widget.jugar(r.juego);
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    if (!_disponible) return const SizedBox.shrink();
    final recibidos = [
      for (final r in _retos)
        if (!r.enviado && r.abierto) r,
    ];
    final enviados = [
      for (final r in _retos)
        if (r.enviado && r.abierto) r,
    ];
    final resultados = [
      for (final r in _retos)
        if (r.loGane != null) r,
    ].take(5).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Retos de amigos'),
        if (_retos.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Termina una partida y toca "Retar a un amigo" para '
                'desafiarlo a superar tu marca. ¡Quien gane se lleva 10 ⭐!',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
        for (final r in recibidos)
          _TarjetaReto(
            reto: r,
            acciones: r.estado == EstadoReto.pendiente
                ? [
                    TextButton(
                      onPressed: () => _responder(r, false),
                      child: const Text('Rechazar'),
                    ),
                    FilledButton(
                      onPressed: () => _responder(r, true),
                      child: const Text('Aceptar y jugar'),
                    ),
                  ]
                : [
                    FilledButton.icon(
                      onPressed: () => _jugar(r),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Jugar'),
                    ),
                  ],
          ),
        for (final r in enviados) _TarjetaReto(reto: r),
        for (final r in resultados) _TarjetaReto(reto: r),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _TarjetaReto extends StatelessWidget {
  const _TarjetaReto({required this.reto, this.acciones = const []});

  final RetoAmigo reto;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final koru = context.koru;
    final r = reto;
    final marca = r.juego.formatear(r.marca);
    final (String texto, Color color, IconData icono) = switch (r.loGane) {
      true => (
        r.enviado
            ? '${r.otroNombre} no superó tu marca de $marca. ¡Ganaste!'
            : 'Superaste la marca de ${r.otroNombre} '
                  '(${r.juego.formatear(r.respuesta ?? 0)} vs $marca). ¡Ganaste!',
        koru.hoja,
        Icons.emoji_events_rounded,
      ),
      false => (
        r.enviado
            ? '${r.otroNombre} superó tu marca '
                  '(${r.juego.formatear(r.respuesta ?? 0)} vs $marca).'
            : 'No superaste la marca de ${r.otroNombre} ($marca).',
        theme.colorScheme.outline,
        Icons.sentiment_neutral_rounded,
      ),
      null when r.enviado => (
        r.estado == EstadoReto.pendiente
            ? 'Esperando a que ${r.otroNombre} acepte tu reto de $marca.'
            : '${r.otroNombre} aceptó tu reto de $marca. ¡A ver si lo supera!',
        koru.agua,
        Icons.hourglass_top_rounded,
      ),
      null => (
        '${r.otroNombre} te reta a superar $marca ${r.juego.unidad}.',
        koru.oro,
        Icons.sports_kabaddi_rounded,
      ),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconTile(icon: icono, color: color, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nombreJuego(r.juego),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: color,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(texto, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
            if (acciones.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: acciones,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Nombre del juego para mostrar.
String nombreJuego(JuegoDiverKoru juego) => switch (juego) {
  JuegoDiverKoru.clasifica => 'Clasifica la basura',
  JuegoDiverKoru.trivia => 'Trivia relámpago',
  JuegoDiverKoru.sopaFacil => 'Sopa de letras · Fácil',
  JuegoDiverKoru.sopaMedio => 'Sopa de letras · Media',
  JuegoDiverKoru.sopaDificil => 'Sopa de letras · Difícil',
  JuegoDiverKoru.gotas => 'Salva las gotas',
};
