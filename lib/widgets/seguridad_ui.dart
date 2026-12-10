import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../servicios/servicio_seguridad.dart';
import '../tema/tema_korulab.dart';

/// Pide el motivo y envía un reporte. Devuelve true si se envió.
Future<bool> mostrarDialogoReporte(
  BuildContext context, {
  required TipoReporte tipo,
  int? objetoId,
  String? usuario,
  String? nombre,
}) async {
  final enviado = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _HojaReporte(
      tipo: tipo,
      objetoId: objetoId,
      usuario: usuario,
      nombre: nombre,
    ),
  );
  if (enviado == true && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Gracias por avisar. Un profe o administrador lo revisará.',
          ),
        ),
      );
  }
  return enviado == true;
}

/// Pregunta y bloquea. Devuelve true si quedó bloqueado.
Future<bool> confirmarBloqueo(
  BuildContext context, {
  required String usuario,
  required String nombre,
}) async {
  final si = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.block_rounded),
      title: Text('¿Bloquear a $nombre?'),
      content: const Text(
        'No podrán escribirse ni enviarse solicitudes, dejarán de ser amigos '
        'y no verás sus publicaciones en Korublog. Puedes desbloquear cuando '
        'quieras desde Ajustes.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: context.koru.fuego),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Bloquear'),
        ),
      ],
    ),
  );
  if (si != true || !context.mounted) return false;
  try {
    final texto = await ServicioSeguridad.bloquear(usuario);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(texto)));
    }
    return ServicioSeguridad.estaBloqueado(usuario);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('No se pudo bloquear. Inténtalo de nuevo.'),
          ),
        );
    }
    return false;
  }
}

class _HojaReporte extends StatefulWidget {
  const _HojaReporte({
    required this.tipo,
    required this.objetoId,
    required this.usuario,
    required this.nombre,
  });

  final TipoReporte tipo;
  final int? objetoId;
  final String? usuario;
  final String? nombre;

  @override
  State<_HojaReporte> createState() => _HojaReporteState();
}

class _HojaReporteState extends State<_HojaReporte> {
  MotivoReporte? _motivo;
  final _detalle = TextEditingController();
  bool _enviando = false;
  String? _error;

  String get _titulo => switch (widget.tipo) {
    TipoReporte.mensaje => 'Reportar mensaje',
    TipoReporte.publicacion => 'Reportar publicación',
    TipoReporte.respuesta => 'Reportar comentario',
    TipoReporte.usuario => 'Reportar a ${widget.nombre ?? 'esta persona'}',
  };

  Future<void> _enviar() async {
    final motivo = _motivo;
    if (motivo == null) return;
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await ServicioSeguridad.reportar(
        tipo: widget.tipo,
        motivo: motivo,
        objetoId: widget.objetoId,
        usuario: widget.usuario,
        detalle: _detalle.text,
      );
      if (mounted) Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      setState(() {
        _enviando = false;
        _error = e.message;
      });
    } catch (_) {
      setState(() {
        _enviando = false;
        _error = 'No se pudo enviar. Revisa tu conexión.';
      });
    }
  }

  @override
  void dispose() {
    _detalle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(Icons.flag_rounded, color: context.koru.fuego),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_titulo, style: theme.textTheme.titleLarge),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Tu reporte es anónimo: la otra persona no sabrá que fuiste tú.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            RadioGroup<MotivoReporte>(
              groupValue: _motivo,
              onChanged: (m) => setState(() => _motivo = m),
              child: Column(
                children: [
                  for (final m in MotivoReporte.values)
                    RadioListTile<MotivoReporte>(
                      contentPadding: EdgeInsets.zero,
                      value: m,
                      title: Text(m.texto),
                    ),
                ],
              ),
            ),
            TextField(
              controller: _detalle,
              maxLength: 500,
              maxLines: 3,
              minLines: 1,
              decoration: const InputDecoration(
                labelText: 'Cuéntanos más (opcional)',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            FilledButton.icon(
              onPressed: _motivo == null || _enviando ? null : _enviar,
              icon: _enviando
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_rounded),
              label: const Text('Enviar reporte'),
            ),
          ],
        ),
      ),
    );
  }
}
