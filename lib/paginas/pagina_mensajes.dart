import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../modelos/chat.dart';
import '../paginas_soporte.dart' show MessagesPage;
import '../servicio_notificaciones.dart';
import '../servicios/servicio_chat.dart';
import '../tema/tema_korulab.dart';
import '../widgets/selector_emojis.dart';
import '../widgets/ui_koru.dart';
import '../widgets/boton_inicio.dart';
import '../modelos/modelos_discusion.dart' show openPublicProfile;
import '../servicios/servicio_seguridad.dart';
import '../servicios/servicio_privacidad.dart';
import '../widgets/seguridad_ui.dart';

part 'mensajes/anadir_amigo.dart';
part 'mensajes/chat.dart';
part 'mensajes/imagenes_chat.dart';
part 'mensajes/acciones_sociales.dart';

/// Por qué no se puede escribir en un chat.
String _motivoSinChat() => ServicioPrivacidad.puedeSocializar.value
    ? 'Solo puedes escribir a tus amigos y a profesores.'
    : textoSinAutorizacionAcudiente;

String _hora(DateTime fecha) {
  final ahora = DateTime.now();
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final dia = DateTime(fecha.year, fecha.month, fecha.day);
  final hh = fecha.hour.toString().padLeft(2, '0');
  final mm = fecha.minute.toString().padLeft(2, '0');
  if (dia == hoy) return '$hh:$mm';
  if (hoy.difference(dia).inDays == 1) return 'Ayer';
  return '${fecha.day.toString().padLeft(2, '0')}/'
      '${fecha.month.toString().padLeft(2, '0')}';
}

void _aviso(BuildContext context, String texto) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));
}

String _error(Object e) => switch (e) {
  PostgrestException(:final message) => message,
  StateError(:final message) => message,
  _ => 'Algo salió mal. Inténtalo de nuevo.',
};

// ─────────────────────────────────────────────────────────────────────────
//  Mensajes: chats, amigos y avisos
// ─────────────────────────────────────────────────────────────────────────

class MensajesPage extends StatefulWidget {
  const MensajesPage({super.key, required this.username, this.pestana = 0});

  final String username;

  /// 0 = Chats, 1 = Amigos, 2 = Avisos.
  final int pestana;

  @override
  State<MensajesPage> createState() => _MensajesPageState();
}

class _MensajesPageState extends State<MensajesPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: 3,
    vsync: this,
    initialIndex: widget.pestana,
  )..addListener(() => setState(() {}));

  List<Conversacion> _chats = [];
  List<Amistad> _amistades = [];
  bool _cargando = true;
  String? _errorCarga;
  RealtimeChannel? _canal;

  @override
  void initState() {
    super.initState();
    _cargar();
    _canal = ServicioChat.escuchar('mensajes-${widget.username}', (_) {
      if (mounted) _cargar(silencioso: true);
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    final canal = _canal;
    if (canal != null) unawaited(ServicioChat.dejarDeEscuchar(canal));
    super.dispose();
  }

  Future<void> _cargar({bool silencioso = false}) async {
    if (!silencioso) {
      setState(() {
        _cargando = true;
        _errorCarga = null;
      });
    }
    try {
      final resultados = await Future.wait([
        ServicioChat.misConversaciones(),
        ServicioChat.misAmistades(),
      ]);
      if (!mounted) return;
      setState(() {
        _chats = resultados[0] as List<Conversacion>;
        _amistades = resultados[1] as List<Amistad>;
        _cargando = false;
        _errorCarga = null;
      });
    } catch (e) {
      debugPrint('No se pudieron cargar los mensajes: $e');
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _errorCarga =
            'No se pudieron cargar tus chats. Revisa tu conexión e '
            'inténtalo de nuevo.';
      });
    }
  }

  Future<void> _abrirChat(Contacto contacto) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ChatPage(contacto: contacto)),
    );
    if (mounted) _cargar(silencioso: true);
  }

  Future<void> _nuevo() async {
    final opcion = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: IconTile(
                  icon: Icons.person_add_alt_1_rounded,
                  color: sheetContext.koru.hoja,
                  size: 44,
                ),
                title: const Text('Añadir un amigo'),
                subtitle: const Text('Búscalo por su @usuario o nombre'),
                onTap: () => Navigator.pop(sheetContext, 'amigo'),
              ),
              const SizedBox(height: 4),
              ListTile(
                leading: IconTile(
                  icon: Icons.school_rounded,
                  color: sheetContext.koru.agua,
                  size: 44,
                ),
                title: const Text('Escribir a un profesor'),
                subtitle: const Text('Pregunta tus dudas sobre las lecciones'),
                onTap: () => Navigator.pop(sheetContext, 'profesor'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || opcion == null) return;
    if (opcion == 'amigo') {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const AnadirAmigoPage()),
      );
      if (mounted) _cargar(silencioso: true);
    } else {
      final profesor = await Navigator.push<Contacto>(
        context,
        MaterialPageRoute(builder: (_) => const ProfesoresPage()),
      );
      if (profesor != null && mounted) await _abrirChat(profesor);
    }
  }

  @override
  Widget build(BuildContext context) {
    final noLeidos = _chats.fold<int>(0, (t, c) => t + c.noLeidos);
    final solicitudes = _amistades
        .where((a) => !a.aceptada && a.entrante)
        .length;

    Tab pestana(String texto, int contador) => Tab(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(texto),
          if (contador > 0) ...[
            const SizedBox(width: 6),
            Badge(label: Text('$contador')),
          ],
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mensajes'),
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            pestana('Chats', noLeidos),
            pestana('Amigos', solicitudes),
            const Tab(text: 'Avisos'),
          ],
        ),
        actions: const [BotonInicio()],
      ),
      floatingActionButton: _tabs.index == 2
          ? null
          : FloatingActionButton.extended(
              onPressed: _nuevo,
              icon: const Icon(Icons.edit_rounded),
              label: const Text('Nuevo'),
            ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _contenido(
            () => _ChatsTab(
              chats: _chats,
              onAbrir: _abrirChat,
              onRefrescar: _cargar,
              onNuevo: _nuevo,
            ),
          ),
          _contenido(
            () => _AmigosTab(
              amistades: _amistades,
              onAbrirChat: _abrirChat,
              onCambio: () => _cargar(silencioso: true),
            ),
          ),
          MessagesPage(username: widget.username, embedded: true),
        ],
      ),
    );
  }

  Widget _contenido(Widget Function() construir) {
    if (_cargando) return const Center(child: CircularProgressIndicator());
    if (_errorCarga != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorCarga!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _cargar, child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    }
    return construir();
  }
}

/// Mensaje centrado cuando una lista está vacía.
class _Vacio extends StatelessWidget {
  const _Vacio({
    required this.icono,
    required this.titulo,
    required this.texto,
    this.accion,
  });

  final IconData icono;
  final String titulo;
  final String texto;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 40),
        Center(
          child: IconTile(icon: icono, color: context.koru.hoja, size: 72),
        ),
        const SizedBox(height: 16),
        Text(
          titulo,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Text(
          texto,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (accion != null) ...[
          const SizedBox(height: 20),
          Center(child: accion),
        ],
      ],
    );
  }
}

// ── Pestaña Chats ───────────────────────────────────────────────────────

class _ChatsTab extends StatelessWidget {
  const _ChatsTab({
    required this.chats,
    required this.onAbrir,
    required this.onRefrescar,
    required this.onNuevo,
  });

  final List<Conversacion> chats;
  final void Function(Contacto) onAbrir;
  final Future<void> Function() onRefrescar;
  final VoidCallback onNuevo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final koru = context.koru;
    return RefreshIndicator(
      onRefresh: onRefrescar,
      child: chats.isEmpty
          ? _Vacio(
              icono: Icons.chat_bubble_rounded,
              titulo: 'Aún no tienes chats',
              texto:
                  'Escríbele a un amigo o a un profesor. Tus conversaciones '
                  'aparecerán aquí.',
              accion: FilledButton.icon(
                onPressed: onNuevo,
                icon: const Icon(Icons.edit_rounded),
                label: const Text('Empezar un chat'),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
              itemCount: chats.length,
              separatorBuilder: (_, _) => const SizedBox(height: 2),
              itemBuilder: (context, i) {
                final chat = chats[i];
                final sinLeer = chat.noLeidos > 0;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  leading: KoruAvatar(
                    image: chat.contacto.foto?.provider,
                    name: chat.contacto.nombreVisible.replaceFirst('@', ''),
                    radius: 24,
                  ),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(
                          chat.contacto.nombreVisible,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: sinLeer
                                ? FontWeight.w900
                                : FontWeight.w700,
                          ),
                        ),
                      ),
                      if (chat.contacto.esProfesor) ...[
                        const SizedBox(width: 6),
                        RoleBadge(chat.contacto.role),
                      ],
                    ],
                  ),
                  subtitle: Text(
                    '${chat.ultimoEsMio ? 'Tú: ' : ''}${chat.ultimoMensaje}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: sinLeer
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: sinLeer ? FontWeight.w700 : null,
                    ),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _hora(chat.ultimaFecha),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: sinLeer
                              ? koru.hoja
                              : theme.colorScheme.onSurfaceVariant,
                          fontWeight: sinLeer ? FontWeight.w800 : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (sinLeer)
                        Badge(
                          label: Text('${chat.noLeidos}'),
                          backgroundColor: koru.hoja,
                          textColor: theme.colorScheme.onPrimary,
                        )
                      else
                        const SizedBox(height: 16),
                    ],
                  ),
                  onTap: () => onAbrir(chat.contacto),
                );
              },
            ),
    );
  }
}

// ── Pestaña Amigos ──────────────────────────────────────────────────────

class _AmigosTab extends StatelessWidget {
  const _AmigosTab({
    required this.amistades,
    required this.onAbrirChat,
    required this.onCambio,
  });

  final List<Amistad> amistades;
  final void Function(Contacto) onAbrirChat;
  final VoidCallback onCambio;

  Future<void> _ejecutar(
    BuildContext context,
    Future<void> Function() accion,
    String exito,
  ) async {
    try {
      await accion();
      if (context.mounted) _aviso(context, exito);
    } catch (e) {
      if (context.mounted) _aviso(context, _error(e));
    }
    onCambio();
  }

  Future<void> _eliminar(BuildContext context, Amistad amistad) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Eliminar a ${amistad.contacto.nombreVisible}?'),
        content: const Text(
          'Dejarán de ser amigos y no podrán escribirse, salvo que uno de '
          'los dos sea profesor.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true || !context.mounted) return;
    await _ejecutar(
      context,
      () => ServicioChat.eliminarAmistad(amistad.id),
      'Amistad eliminada.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final recibidas = amistades
        .where((a) => !a.aceptada && a.entrante)
        .toList();
    final enviadas = amistades
        .where((a) => !a.aceptada && !a.entrante)
        .toList();
    final amigos = amistades.where((a) => a.aceptada).toList();

    return RefreshIndicator(
      onRefresh: () async => onCambio(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          FilledButton.tonalIcon(
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AnadirAmigoPage()),
              );
              onCambio();
            },
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Añadir amigo'),
          ),
          if (recibidas.isNotEmpty) ...[
            const SizedBox(height: 8),
            SectionTitle('Solicitudes recibidas (${recibidas.length})'),
            for (final a in recibidas)
              _FilaContacto(
                contacto: a.contacto,
                detalle: 'Quiere ser tu amigo',
                acciones: [
                  IconButton.filledTonal(
                    tooltip: 'Rechazar',
                    onPressed: () => _ejecutar(
                      context,
                      () =>
                          ServicioChat.responderSolicitud(a.id, aceptar: false),
                      'Solicitud rechazada.',
                    ),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: 'Aceptar',
                    onPressed: () => _ejecutar(
                      context,
                      () =>
                          ServicioChat.responderSolicitud(a.id, aceptar: true),
                      '¡Ahora son amigos!',
                    ),
                    icon: const Icon(Icons.check_rounded),
                  ),
                ],
              ),
          ],
          const SizedBox(height: 8),
          SectionTitle('Tus amigos (${amigos.length})'),
          if (amigos.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Todavía no tienes amigos en Korulab. ¡Busca a tus compañeros!',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          for (final a in amigos)
            _FilaContacto(
              contacto: a.contacto,
              detalle: a.automatica && a.contacto.esProfesor
                  ? '@${a.contacto.username} · siempre en tus amigos'
                  : null,
              onTap: () => onAbrirChat(a.contacto),
              acciones: [
                IconButton.filledTonal(
                  tooltip: 'Enviar mensaje',
                  onPressed: () => onAbrirChat(a.contacto),
                  icon: const Icon(Icons.chat_bubble_rounded, size: 20),
                ),
                if (!a.automatica)
                  PopupMenuButton<String>(
                    tooltip: 'Más opciones',
                    icon: const Icon(Icons.more_vert_rounded),
                    onSelected: (_) => _eliminar(context, a),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'eliminar',
                        child: Text('Eliminar amigo'),
                      ),
                    ],
                  ),
              ],
            ),
          if (enviadas.isNotEmpty) ...[
            const SizedBox(height: 8),
            SectionTitle('Solicitudes enviadas (${enviadas.length})'),
            for (final a in enviadas)
              _FilaContacto(
                contacto: a.contacto,
                detalle: 'Esperando respuesta',
                acciones: [
                  TextButton(
                    onPressed: () => _ejecutar(
                      context,
                      () => ServicioChat.eliminarAmistad(a.id),
                      'Solicitud cancelada.',
                    ),
                    child: const Text('Cancelar'),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _FilaContacto extends StatelessWidget {
  const _FilaContacto({
    required this.contacto,
    this.detalle,
    this.acciones = const [],
    this.onTap,
  });

  final Contacto contacto;
  final String? detalle;
  final List<Widget> acciones;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                KoruAvatar(
                  image: contacto.foto?.provider,
                  name: contacto.nombreVisible.replaceFirst('@', ''),
                  radius: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              contacto.nombreVisible,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (contacto.esProfesor) ...[
                            const SizedBox(width: 6),
                            RoleBadge(contacto.role),
                          ],
                        ],
                      ),
                      Text(
                        detalle ?? '@${contacto.username}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                ...acciones,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
//  Añadir amigo
// ─────────────────────────────────────────────────────────────────────────
