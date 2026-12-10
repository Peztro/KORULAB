import 'package:material_ui/material_ui.dart';

import '../tema/tema_korulab.dart';

/// Barra superior de una actividad: progreso redondeado y contador.
class ActivityProgressHeader extends StatelessWidget {
  const ActivityProgressHeader({
    super.key,
    required this.current,
    required this.total,
    this.label = 'Pregunta',
    this.trailing,
  });

  /// Paso actual empezando en 1.
  final int current;
  final int total;
  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final koru = context.koru;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: total == 0 ? 0 : current / total),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) => LinearProgressIndicator(
              value: value,
              minHeight: 10,
              color: koru.hoja,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              '$label $current de $total',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const Spacer(),
            ?trailing,
          ],
        ),
      ],
    );
  }
}

/// Estado visual de una opción de respuesta.
enum EstadoOpcion { normal, seleccionada, correcta, incorrecta, descartada }

/// Opción de respuesta con letra (A, B, C...) y color según el resultado.
class AnswerOption extends StatelessWidget {
  const AnswerOption({
    super.key,
    required this.index,
    required this.text,
    required this.estado,
    required this.onTap,
  });

  final int index;
  final String text;
  final EstadoOpcion estado;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final koru = context.koru;

    final (
      Color fondo,
      Color borde,
      Color acento,
      IconData? icono,
    ) = switch (estado) {
      EstadoOpcion.correcta => (
        koru.hoja.withValues(alpha: 0.16),
        koru.hoja,
        koru.hoja,
        Icons.check_circle_rounded,
      ),
      EstadoOpcion.incorrecta => (
        scheme.error.withValues(alpha: 0.14),
        scheme.error,
        scheme.error,
        Icons.cancel_rounded,
      ),
      EstadoOpcion.seleccionada => (
        scheme.primaryContainer,
        koru.hoja,
        koru.hoja,
        null,
      ),
      EstadoOpcion.descartada => (
        scheme.surfaceContainerHigh,
        scheme.outlineVariant,
        scheme.onSurfaceVariant,
        Icons.block_rounded,
      ),
      EstadoOpcion.normal => (
        scheme.surfaceContainer,
        scheme.outlineVariant,
        scheme.onSurfaceVariant,
        null,
      ),
    };

    final letra = String.fromCharCode(65 + index);
    final estadoTexto = switch (estado) {
      EstadoOpcion.correcta => ', correcta',
      EstadoOpcion.incorrecta => ', incorrecta',
      EstadoOpcion.seleccionada => ', seleccionada',
      EstadoOpcion.descartada => ', descartada por la pista',
      EstadoOpcion.normal => '',
    };
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: 'Opción $letra: $text$estadoTexto',
      onTap: onTap,
      excludeSemantics: true,
      child: _construir(context, fondo, borde, acento, icono, letra),
    );
  }

  Widget _construir(
    BuildContext context,
    Color fondo,
    Color borde,
    Color acento,
    IconData? icono,
    String letra,
  ) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Opacity(
        opacity: estado == EstadoOpcion.descartada ? 0.55 : 1,
        child: Material(
          color: fondo,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(KoruRadius.m),
            side: BorderSide(
              color: borde,
              width: estado == EstadoOpcion.normal ? 1 : 2,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: acento.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      letra,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: acento,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      estado == EstadoOpcion.descartada
                          ? '$text · descartada'
                          : text,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        decoration: estado == EstadoOpcion.descartada
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                  if (icono != null) ...[
                    const SizedBox(width: 10),
                    Icon(icono, color: acento),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón de ayuda (pista o segundo intento) en forma de píldora.
class HelperChip extends StatelessWidget {
  const HelperChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final koru = context.koru;
    return ActionChip(
      avatar: Icon(icon, size: 18, color: onPressed == null ? null : koru.oro),
      label: Text(label),
      onPressed: onPressed,
    );
  }
}

/// Tarjeta del enunciado de la pregunta.
class PromptCard extends StatelessWidget {
  const PromptCard({super.key, required this.child, this.icon});

  final Widget child;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final koru = context.koru;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(KoruRadius.l),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, color: koru.hoja, size: 26),
            const SizedBox(width: 12),
          ],
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// Resultado de una respuesta para mostrar en el pie de la actividad.
@immutable
class FeedbackRespuesta {
  const FeedbackRespuesta.correcta([this.detalle, this.explicacion])
    : correcta = true;
  const FeedbackRespuesta.incorrecta(this.detalle, [this.explicacion])
    : correcta = false;

  final bool correcta;

  /// Texto extra, p. ej. "Respuesta correcta: turbinas".
  final String? detalle;

  /// Por qué esa es la respuesta correcta (la escribe el profe).
  final String? explicacion;
}

/// Pie de la actividad: el panel de corrección y el botón principal van
/// juntos, así el mensaje nunca tapa el botón. El panel sube deslizándose
/// cuando hay una respuesta y desaparece al pasar a la siguiente.
class AnswerFooter extends StatelessWidget {
  const AnswerFooter({
    super.key,
    required this.feedback,
    this.label,
    this.icon,
    this.onPressed,
  });

  final FeedbackRespuesta? feedback;

  /// Texto del botón; sin él, el pie solo muestra el panel.
  final String? label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final koru = context.koru;
    final fb = feedback;
    final acento = fb == null
        ? scheme.primary
        : fb.correcta
        ? koru.hoja
        : scheme.error;

    final boton = label == null
        ? null
        : FilledButton.icon(
            onPressed: onPressed,
            style: fb == null || fb.correcta
                ? null
                : FilledButton.styleFrom(
                    backgroundColor: scheme.error,
                    foregroundColor: scheme.onError,
                  ),
            icon: Icon(icon ?? Icons.arrow_forward_rounded),
            label: Text(label!),
          );

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
      padding: fb == null ? EdgeInsets.zero : const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: fb == null ? Colors.transparent : acento.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(KoruRadius.l),
        border: Border.all(
          color: fb == null
              ? Colors.transparent
              : acento.withValues(alpha: 0.6),
          width: 1.5,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.4),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: fb == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      key: ValueKey('${fb.correcta}${fb.detalle}'),
                      padding: EdgeInsets.only(bottom: boton == null ? 0 : 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            fb.correcta
                                ? Icons.check_circle_rounded
                                : Icons.cancel_rounded,
                            color: acento,
                            size: 28,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  fb.correcta ? '¡Correcto!' : 'Incorrecto',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: acento,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (fb.detalle != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    fb.detalle!,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                                if (fb.explicacion != null) ...[
                                  const SizedBox(height: 8),
                                  ExplicacionRespuesta(texto: fb.explicacion!),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
          ?boton,
        ],
      ),
    );
  }
}

/// El "¿Por qué?" de una respuesta. Si el texto es largo, se limita a unas
/// líneas con desplazamiento para no tapar el botón principal.
class ExplicacionRespuesta extends StatelessWidget {
  const ExplicacionRespuesta({super.key, required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final koru = context.koru;
    return Semantics(
      container: true,
      label: 'Explicación: $texto',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 132),
        child: SingleChildScrollView(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lightbulb_rounded, size: 18, color: koru.oro),
              const SizedBox(width: 6),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '¿Por qué? ',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      TextSpan(text: texto),
                    ],
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.35),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta "Lo que aprendiste" con la explicación general de la actividad.
class TarjetaLoQueAprendiste extends StatelessWidget {
  const TarjetaLoQueAprendiste({super.key, required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final koru = context.koru;
    return Semantics(
      container: true,
      label: 'Lo que aprendiste: $texto',
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: koru.oro.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(KoruRadius.l),
          border: Border.all(color: koru.oro.withValues(alpha: 0.45)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.menu_book_rounded, color: koru.oro, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Lo que aprendiste',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              texto,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
