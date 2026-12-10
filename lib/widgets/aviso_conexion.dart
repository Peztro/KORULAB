import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../servicios/servicio_conexion.dart';
import '../tema/tema_korulab.dart';

/// Franja que aparece arriba de toda la app cuando no hay internet y, al
/// volver, un momento con "Conexión restablecida". Empuja el contenido hacia
/// abajo en vez de taparlo.
class AvisoConexion extends StatefulWidget {
  const AvisoConexion({super.key, required this.child, this.conexion});

  final Widget child;

  /// Fuente del estado; por defecto, la de toda la app.
  final ValueNotifier<bool>? conexion;

  @override
  State<AvisoConexion> createState() => _AvisoConexionState();
}

enum _Estado { oculto, sinConexion, recuperada }

class _AvisoConexionState extends State<AvisoConexion> {
  late final ValueNotifier<bool> _conexion =
      widget.conexion ?? ServicioConexion.instancia;
  _Estado _estado = _Estado.oculto;
  Timer? _ocultar;

  @override
  void initState() {
    super.initState();
    if (!_conexion.value) _estado = _Estado.sinConexion;
    _conexion.addListener(_cambio);
  }

  void _cambio() {
    _ocultar?.cancel();
    if (!_conexion.value) {
      setState(() => _estado = _Estado.sinConexion);
      return;
    }
    if (_estado != _Estado.sinConexion) return;
    setState(() => _estado = _Estado.recuperada);
    _ocultar = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _estado = _Estado.oculto);
    });
  }

  @override
  void dispose() {
    _ocultar?.cancel();
    _conexion.removeListener(_cambio);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _estado != _Estado.oculto;
    final media = MediaQuery.of(context);
    return Column(
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: visible
              ? _Franja(estado: _estado, arriba: media.padding.top)
              : const SizedBox(width: double.infinity),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: visible,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}

class _Franja extends StatelessWidget {
  const _Franja({required this.estado, required this.arriba});

  final _Estado estado;
  final double arriba;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final koru = context.koru;
    final sinConexion = estado == _Estado.sinConexion;
    final fondo = sinConexion ? theme.colorScheme.inverseSurface : koru.hoja;
    final texto = sinConexion
        ? theme.colorScheme.onInverseSurface
        : Colors.white;
    final mensaje = sinConexion
        ? 'Sin conexión. Puedes seguir con tus lecciones: '
              'tu progreso se enviará al volver.'
        : '¡Conexión restablecida!';
    return Semantics(
      liveRegion: true,
      container: true,
      label: mensaje,
      excludeSemantics: true,
      child: Material(
        color: fondo,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, arriba + 8, 16, 10),
          child: Row(
            children: [
              Icon(
                sinConexion ? Icons.wifi_off_rounded : Icons.wifi_rounded,
                color: texto,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  mensaje,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: texto,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
