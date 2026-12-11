import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../modelos/modelos_discusion.dart' show openPublicProfile;
import '../servicios/servicio_seguridad.dart';
import '../servicios/servicio_institucion.dart';
import '../tema/tema_korulab.dart';
import '../widgets/boton_inicio.dart';
import '../widgets/ui_koru.dart';

/// Reportes de chats y Korublog para que profes y admins los revisen.
class ModeracionPage extends StatefulWidget {
  const ModeracionPage({super.key});

  @override
  State<ModeracionPage> createState() => _ModeracionPageState();
}

/// Mensaje del servidor, para saber qué falló.
String _textoError(Object e) => switch (e) {
  PostgrestException(:final message, :final code) =>
    code == null ? message : '$message ($code)',
  _ => '$e',
};

class _ModeracionPageState extends State<ModeracionPage> {
  String _estado = 'pendiente';
  late Future<List<ReporteModeracion>> _carga = _cargar();
  final _ocupados = <int>{};

  Future<List<ReporteModeracion>> _cargar() =>
      ServicioSeguridad.reportes(estado: _estado);

  void _recargar() => setState(() {
    _carga = _cargar();
  });

  Future<void> _moderar(ReporteModeracion r, String accion) async {
    if (accion == 'eliminar') {
      final si = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.delete_forever_rounded),
          title: Text(switch (r.tipo) {
            TipoReporte.mensaje => '¿Eliminar el mensaje?',
            TipoReporte.publicacion => '¿Eliminar la publicación?',
            TipoReporte.respuesta => '¿Eliminar el comentario?',
            TipoReporte.usuario => '¿Marcar como resuelto?',
          }),
          content: Text(
            r.tipo == TipoReporte.usuario
                ? 'El reporte quedará como resuelto.'
                : 'Se borrará para todos y no se puede deshacer.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      );
      if (si != true) return;
    }
    setState(() => _ocupados.add(r.id));
    try {
      await ServicioSeguridad.moderar(r.id, accion);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              accion == 'eliminar'
                  ? 'Listo: reporte resuelto.'
                  : 'Reporte descartado.',
            ),
          ),
        );
      _recargar();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text('No se pudo aplicar la acción: ${_textoError(e)}'),
        ),
      );
    } finally {
      if (mounted) setState(() => _ocupados.remove(r.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Moderación'),
        actions: const [BotonInicio()],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'pendiente', label: Text('Pendientes')),
                ButtonSegment(value: 'resuelto', label: Text('Resueltos')),
                ButtonSegment(value: 'descartado', label: Text('Descartados')),
              ],
              selected: {_estado},
              onSelectionChanged: (s) {
                _estado = s.first;
                _recargar();
              },
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                _recargar();
                await _carga;
              },
              child: FutureBuilder<List<ReporteModeracion>>(
                future: _carga,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return ListView(
                      padding: const EdgeInsets.all(24),
                      children: [
                        const SizedBox(height: 56),
                        const Center(child: Text('No se pudieron cargar.')),
                        const SizedBox(height: 8),
                        Text(
                          _textoError(snap.error!),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    );
                  }
                  final lista = snap.data!;
                  if (lista.isEmpty) {
                    return ListView(
                      children: [
                        const SizedBox(height: 80),
                        Icon(
                          Icons.verified_user_rounded,
                          size: 56,
                          color: context.koru.hoja,
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: Text(
                            _estado == 'pendiente'
                                ? '¡Todo en orden! No hay reportes pendientes.'
                                : 'No hay reportes aquí.',
                          ),
                        ),
                      ],
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    itemCount: lista.length,
                    itemBuilder: (context, i) => _TarjetaReporte(
                      reporte: lista[i],
                      ocupado: _ocupados.contains(lista[i].id),
                      pendiente: _estado == 'pendiente',
                      onAccion: (a) => _moderar(lista[i], a),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaReporte extends StatelessWidget {
  const _TarjetaReporte({
    required this.reporte,
    required this.ocupado,
    required this.pendiente,
    required this.onAccion,
  });

  final ReporteModeracion reporte;
  final bool ocupado;
  final bool pendiente;
  final ValueChanged<String> onAccion;

  String _hace(DateTime? f) {
    if (f == null) return '';
    final d = DateTime.now().difference(f);
    if (d.inMinutes < 1) return 'hace un momento';
    if (d.inHours < 1) return 'hace ${d.inMinutes} min';
    if (d.inDays < 1) return 'hace ${d.inHours} h';
    return 'hace ${d.inDays} ${d.inDays == 1 ? 'día' : 'días'}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final koru = context.koru;
    final r = reporte;
    final (icono, tipo) = switch (r.tipo) {
      TipoReporte.mensaje => (Icons.chat_bubble_rounded, 'Mensaje privado'),
      TipoReporte.publicacion => (Icons.forum_rounded, 'Publicación'),
      TipoReporte.respuesta => (Icons.comment_rounded, 'Comentario'),
      TipoReporte.usuario => (Icons.person_rounded, 'Usuario'),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconTile(icon: icono, color: koru.fuego, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tipo, style: theme.textTheme.titleSmall),
                      Text(
                        '${r.motivo.texto} · ${_hace(r.fecha)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Quién fue reportado (tocar abre su perfil).
            InkWell(
              borderRadius: BorderRadius.circular(KoruRadius.s),
              onTap: r.reportado.isEmpty
                  ? null
                  : () => openPublicProfile(
                      context,
                      handle: r.reportado,
                      name: r.reportadoNombre,
                      photo: r.reportadoFoto,
                    ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    KoruAvatar(
                      image: r.reportadoFoto?.provider,
                      name: r.reportadoNombre.replaceFirst('@', ''),
                      radius: 16,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        r.reportado.isEmpty
                            ? 'Cuenta eliminada'
                            : '${r.reportadoNombre} (@${r.reportado})',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (r.vecesReportado > 1)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: koru.fuego.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${r.vecesReportado} reportes',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: koru.fuego,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (r.contenido.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(KoruRadius.s),
                ),
                child: Text(
                  '“${r.contenido}”',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
            if (r.detalle.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Comentario de quien reportó: ${r.detalle}',
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 4),
            Text(
              ServicioInstitucion.esSuperadmin && r.colegio != null
                  ? 'Reportado por ${r.reportante} · ${r.colegio}'
                  : 'Reportado por ${r.reportante}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (pendiente) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: ocupado ? null : () => onAccion('descartar'),
                    child: const Text('Descartar'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: koru.fuego),
                    onPressed: ocupado ? null : () => onAccion('eliminar'),
                    icon: Icon(
                      r.tipo == TipoReporte.usuario
                          ? Icons.check_rounded
                          : Icons.delete_rounded,
                    ),
                    label: Text(
                      r.tipo == TipoReporte.usuario ? 'Resuelto' : 'Eliminar',
                    ),
                  ),
                ],
              ),
            ] else if (r.accion != null) ...[
              const SizedBox(height: 6),
              Text(
                r.accion == 'eliminado'
                    ? 'Se eliminó el contenido.'
                    : 'Se descartó.',
                style: theme.textTheme.labelMedium?.copyWith(color: koru.hoja),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
