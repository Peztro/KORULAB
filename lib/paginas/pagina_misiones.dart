import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../servicios/servicio_logros.dart';
import '../servicios/servicio_misiones.dart';
import '../tema/tema_korulab.dart';
import '../widgets/boton_inicio.dart';
import '../widgets/explora_inicio.dart';
import '../widgets/koru_mascota.dart';
import '../widgets/ui_koru.dart';

/// Misiones diarias y semanales con su progreso y el botón para cobrarlas.
class PaginaMisiones extends StatefulWidget {
  const PaginaMisiones({super.key, required this.username});

  final String username;

  @override
  State<PaginaMisiones> createState() => _PaginaMisionesState();
}

class _PaginaMisionesState extends State<PaginaMisiones> {
  final _servicio = ServicioMisiones.instancia;
  final Set<String> _reclamando = {};

  @override
  void initState() {
    super.initState();
    unawaited(_servicio.cargar());
  }

  Future<void> _reclamar(Mision mision) async {
    setState(() => _reclamando.add(mision.id));
    final r = await _servicio.reclamar(mision);
    if (!mounted) return;
    setState(() => _reclamando.remove(mision.id));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          r.error ?? '¡Misión cumplida! +${r.ganadas} ekostrellas ⭐',
        ),
      ),
    );
    if (r.error == null) {
      unawaited(revisarLogros(context, widget.username, remoto: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Misiones'),
        actions: const [BotonInicio()],
      ),
      body: ListenableBuilder(
        listenable: _servicio,
        builder: (context, _) {
          if (_servicio.misiones.isEmpty) {
            return Center(
              child: _servicio.cargando
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _servicio.error ?? 'No hay misiones por ahora.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _servicio.cargar,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
            );
          }
          return RefreshIndicator(
            onRefresh: _servicio.cargar,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                const SectionTitle('Hoy'),
                Text(
                  'Se renuevan cada día a medianoche.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                for (final m in _servicio.diarias)
                  _TarjetaMision(
                    mision: m,
                    reclamando: _reclamando.contains(m.id),
                    onReclamar: () => _reclamar(m),
                  ),
                const SizedBox(height: 12),
                const SectionTitle('Esta semana'),
                Text(
                  'Se renuevan cada lunes.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                for (final m in _servicio.semanales)
                  _TarjetaMision(
                    mision: m,
                    reclamando: _reclamando.contains(m.id),
                    onReclamar: () => _reclamar(m),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TarjetaMision extends StatelessWidget {
  const _TarjetaMision({
    required this.mision,
    required this.reclamando,
    required this.onReclamar,
  });

  final Mision mision;
  final bool reclamando;
  final VoidCallback onReclamar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final koru = context.koru;
    final color = mision.reclamada
        ? theme.colorScheme.outline
        : mision.cumplida
        ? koru.oro
        : koru.hoja;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            IconTile(
              icon: mision.reclamada
                  ? Icons.check_circle_rounded
                  : mision.semanal
                  ? Icons.calendar_month_rounded
                  : Icons.flag_rounded,
              color: color,
              size: 44,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    mision.titulo,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(mision.descripcion, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Semantics(
                    label: 'Progreso ${mision.progreso} de ${mision.meta}',
                    excludeSemantics: true,
                    child: Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: mision.avance,
                              minHeight: 8,
                              color: color,
                              backgroundColor:
                                  theme.colorScheme.surfaceContainerHighest,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${mision.progreso}/${mision.meta}',
                          style: theme.textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (mision.reclamada)
              Text(
                'Cobrada',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              )
            else
              FilledButton(
                onPressed: mision.cumplida && !reclamando ? onReclamar : null,
                style: FilledButton.styleFrom(
                  backgroundColor: koru.oro,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: reclamando
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text('+${mision.recompensa} ⭐'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Resumen de las misiones del día para Inicio.
class TarjetaMisiones extends StatefulWidget {
  const TarjetaMisiones({super.key, required this.username});

  final String username;

  @override
  State<TarjetaMisiones> createState() => _TarjetaMisionesState();
}

class _TarjetaMisionesState extends State<TarjetaMisiones> {
  final _servicio = ServicioMisiones.instancia;

  @override
  void initState() {
    super.initState();
    unawaited(_servicio.cargar());
  }

  Future<void> _abrir() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PaginaMisiones(username: widget.username),
      ),
    );
    unawaited(_servicio.cargar());
  }

  @override
  Widget build(BuildContext context) {
    final koru = context.koru;
    return ListenableBuilder(
      listenable: _servicio,
      builder: (context, _) {
        final diarias = _servicio.diarias;
        // Sin misiones (sin conexión o sin migración): no ocupa espacio.
        if (diarias.isEmpty) return const SizedBox.shrink();
        final hechas = diarias.where((m) => m.cumplida).length;
        final porCobrar = _servicio.porReclamar;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: MosaicoExplora(
            titulo: 'Misiones del día',
            dato: porCobrar > 0
                ? '¡Tienes $porCobrar ${porCobrar == 1 ? 'recompensa' : 'recompensas'} por cobrar!'
                : '$hechas de ${diarias.length} cumplidas hoy · '
                      'también hay misiones semanales',
            color: porCobrar > 0 ? koru.oro : koru.hoja,
            emocion: porCobrar > 0
                ? EmocionKoru.celebrando
                : EmocionKoru.animando,
            ancho: true,
            onTap: _abrir,
          ),
        );
      },
    );
  }
}
