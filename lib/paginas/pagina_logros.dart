import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../servicios/servicio_logros.dart';
import '../tema/tema_korulab.dart';
import '../widgets/boton_inicio.dart';
import '../widgets/explora_inicio.dart';
import '../widgets/koru_mascota.dart';

/// Color de la insignia según su nivel (bronce, plata u oro).
Color colorNivelLogro(BuildContext context, int nivel) => switch (nivel) {
  3 => context.koru.oro,
  2 => context.koru.agua,
  _ => context.koru.tierra,
};

/// Todos los logros: los desbloqueados a color y el resto con su avance.
class PaginaLogros extends StatefulWidget {
  const PaginaLogros({super.key, required this.username});

  final String username;

  @override
  State<PaginaLogros> createState() => _PaginaLogrosState();
}

class _PaginaLogrosState extends State<PaginaLogros> {
  final _logros = ServicioLogros.instancia;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(revisarLogros(context, widget.username, remoto: true));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final koru = context.koru;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis logros'),
        actions: const [BotonInicio()],
      ),
      body: ListenableBuilder(
        listenable: _logros,
        builder: (context, _) {
          final ganados = _logros.desbloqueados.length;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: koru.degradadoHero,
                      borderRadius: BorderRadius.circular(KoruRadius.xl),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$ganados de ${_logros.total}',
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  color: koru.textoHero,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                ganados == 0
                                    ? 'Completa actividades, misiones y retos '
                                          'para ganar tus primeras insignias.'
                                    : 'insignias ganadas. ¡Sigue así!',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: koru.textoHero.withValues(alpha: 0.9),
                                ),
                              ),
                              const SizedBox(height: 10),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: _logros.total == 0
                                      ? 0
                                      : ganados / _logros.total,
                                  minHeight: 8,
                                  color: koru.oro,
                                  backgroundColor: koru.textoHero.withValues(
                                    alpha: 0.25,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const KoruMascota(
                          emocion: EmocionKoru.celebrando,
                          tamano: 84,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 180,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.78,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => InsigniaLogro(
                      logro: catalogoLogros[i],
                      ganado: _logros.desbloqueados.contains(
                        catalogoLogros[i].id,
                      ),
                      datos: _logros.datos,
                    ),
                    childCount: catalogoLogros.length,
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

/// Insignia de un logro: a color si se ganó; en gris con su avance si no.
class InsigniaLogro extends StatelessWidget {
  const InsigniaLogro({
    super.key,
    required this.logro,
    required this.ganado,
    required this.datos,
    this.compacta = false,
  });

  final Logro logro;
  final bool ganado;
  final DatosLogros datos;

  /// Solo el círculo con el icono (para filas pequeñas).
  final bool compacta;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = ganado
        ? colorNivelLogro(context, logro.nivel)
        : theme.colorScheme.outline;
    final avance = logro.progreso(datos).clamp(0, logro.meta);
    final circulo = Container(
      width: compacta ? 48 : 64,
      height: compacta ? 48 : 64,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: ganado ? 0.2 : 0.1),
        border: Border.all(color: color, width: ganado ? 3 : 1.5),
        boxShadow: ganado
            ? [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 12)]
            : null,
      ),
      child: Icon(
        ganado ? logro.icono : Icons.lock_outline_rounded,
        color: color,
        size: compacta ? 24 : 32,
      ),
    );
    final etiqueta = ganado
        ? 'Logro ganado: ${logro.titulo}. ${logro.descripcion}'
        : 'Logro bloqueado: ${logro.titulo}. ${logro.descripcion} '
              'Llevas $avance de ${logro.meta}.';
    if (compacta) {
      return Tooltip(
        message: logro.titulo,
        child: Semantics(
          label: etiqueta,
          excludeSemantics: true,
          child: circulo,
        ),
      );
    }
    return Semantics(
      label: etiqueta,
      excludeSemantics: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              circulo,
              const SizedBox(height: 10),
              Text(
                logro.titulo,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Text(
                  logro.descripcion,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (!ganado && logro.meta > 1) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: avance / logro.meta,
                    minHeight: 6,
                    color: context.koru.hoja,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$avance / ${logro.meta}',
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Resumen de logros para Inicio: cuántos llevas y los últimos ganados.
class TarjetaLogros extends StatelessWidget {
  const TarjetaLogros({super.key, required this.username});

  final String username;

  @override
  Widget build(BuildContext context) {
    final servicio = ServicioLogros.instancia;
    return ListenableBuilder(
      listenable: servicio,
      builder: (context, _) {
        final ganados = [
          for (final l in catalogoLogros)
            if (servicio.desbloqueados.contains(l.id)) l,
        ];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: MosaicoExplora(
            titulo: 'Mis logros',
            dato: ganados.isEmpty
                ? 'Gana insignias jugando, completando actividades, '
                      'misiones y retos'
                : '${ganados.length} de ${servicio.total} insignias ganadas'
                      ' · ¡ve por más!',
            color: context.koru.oro,
            emocion: ganados.isEmpty
                ? EmocionKoru.animando
                : EmocionKoru.celebrando,
            ancho: true,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PaginaLogros(username: username),
              ),
            ),
          ),
        );
      },
    );
  }
}
