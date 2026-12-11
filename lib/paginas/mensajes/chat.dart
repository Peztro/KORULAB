// Conversación privada: mensajes, burbujas y caja de texto.
part of '../pagina_mensajes.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.contacto});

  final Contacto contacto;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _texto = TextEditingController();
  final _scroll = ScrollController();
  List<MensajeDirecto> _mensajes = [];
  bool _cargando = true;
  bool _enviando = false;
  bool? _puedeEscribir;
  bool _mostrarEmojis = false;
  final _foco = FocusNode();
  final _selectorImagenes = ImagePicker();
  RealtimeChannel? _canal;

  String get _otro => widget.contacto.id;

  @override
  void initState() {
    super.initState();
    _cargar();
    _canal = ServicioChat.escuchar('chat-$_otro', _alLlegar);
    NotificationService.chatAbiertoCon = _otro;
  }

  @override
  void dispose() {
    if (NotificationService.chatAbiertoCon == _otro) {
      NotificationService.chatAbiertoCon = null;
    }
    final canal = _canal;
    if (canal != null) unawaited(ServicioChat.dejarDeEscuchar(canal));
    _texto.dispose();
    _scroll.dispose();
    _foco.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final resultados = await Future.wait([
        ServicioChat.mensajesCon(_otro),
        ServicioChat.puedeEscribirA(_otro),
      ]);
      if (!mounted) return;
      setState(() {
        _mensajes = resultados[0] as List<MensajeDirecto>;
        _puedeEscribir = resultados[1] as bool;
        _cargando = false;
      });
      unawaited(ServicioChat.marcarLeidos(_otro));
    } catch (e) {
      if (!mounted) return;
      setState(() => _cargando = false);
      _aviso(context, _error(e));
    }
  }

  void _alLlegar(MensajeDirecto? mensaje) {
    final yo = ServicioChat.miId;
    if (!mounted || yo == null) return;
    if (mensaje == null) {
      // Cambió alguna amistad: puede que ahora se pueda (o no) escribir.
      ServicioChat.puedeEscribirA(_otro).then((puede) {
        if (mounted) setState(() => _puedeEscribir = puede);
      });
      return;
    }
    if (!mensaje.esEntre(yo, _otro)) return;
    if (_mensajes.any((m) => m.id == mensaje.id)) return;
    setState(() => _mensajes = [..._mensajes, mensaje]);
    if (mensaje.remitenteId == _otro) {
      unawaited(ServicioChat.marcarLeidos(_otro));
    }
  }

  Future<void> _opcionDelChat(String opcion, Contacto contacto) async {
    switch (opcion) {
      case 'perfil':
        openPublicProfile(
          context,
          handle: contacto.username,
          name: contacto.nombreVisible,
          photo: contacto.foto,
        );
      case 'reportar':
        await mostrarDialogoReporte(
          context,
          tipo: TipoReporte.usuario,
          usuario: contacto.username,
          nombre: contacto.nombreVisible,
        );
      case 'bloquear':
        final bloqueado = await confirmarBloqueo(
          context,
          usuario: contacto.username,
          nombre: contacto.nombreVisible,
        );
        if (bloqueado && mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _enviar() async {
    final texto = _texto.text.trim();
    if (texto.isEmpty || _enviando) return;
    setState(() => _enviando = true);
    try {
      final mensaje = await ServicioChat.enviarMensaje(_otro, texto);
      if (!mounted) return;
      _texto.clear();
      setState(() {
        if (!_mensajes.any((m) => m.id == mensaje.id)) {
          _mensajes = [..._mensajes, mensaje];
        }
      });
    } on PostgrestException catch (e) {
      if (!mounted) return;
      // La base de datos rechaza el mensaje si ya no pueden escribirse.
      if (e.code == '42501') {
        setState(() => _puedeEscribir = false);
        _aviso(context, _motivoSinChat());
      } else {
        _aviso(context, _error(e));
      }
    } catch (e) {
      if (mounted) _aviso(context, _error(e));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  void _alternarEmojis() {
    if (_mostrarEmojis) {
      setState(() => _mostrarEmojis = false);
      _foco.requestFocus();
    } else {
      _foco.unfocus();
      setState(() => _mostrarEmojis = true);
    }
  }

  Future<void> _adjuntarImagen() async {
    if (!ServicioPrivacidad.puedeSocializar.value) {
      _aviso(context, textoSinAutorizacionAcudiente);
      return;
    }
    try {
      final imagen = await _selectorImagenes.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
      );
      if (imagen == null || !mounted) return;
      final bytes = await imagen.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 5 * 1024 * 1024) {
        _aviso(context, 'La imagen es muy grande (máximo 5 MB).');
        return;
      }
      final texto = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        builder: (_) =>
            _VistaPreviaImagen(bytes: bytes, textoInicial: _texto.text),
      );
      if (texto == null || !mounted) return;
      setState(() => _enviando = true);
      final mensaje = await ServicioChat.enviarImagen(
        _otro,
        bytes,
        texto: texto,
      );
      if (!mounted) return;
      _texto.clear();
      setState(() {
        if (!_mensajes.any((m) => m.id == mensaje.id)) {
          _mensajes = [..._mensajes, mensaje];
        }
      });
    } on PostgrestException catch (e) {
      if (!mounted) return;
      if (e.code == '42501') {
        setState(() => _puedeEscribir = false);
        _aviso(context, _motivoSinChat());
      } else {
        _aviso(context, _error(e));
      }
    } on StorageException catch (e) {
      if (mounted) _aviso(context, 'No se pudo subir la imagen: ${e.message}');
    } catch (e) {
      if (mounted) _aviso(context, _error(e));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final contacto = widget.contacto;
    final yo = ServicioChat.miId;
    return PopScope(
      // Atrás cierra primero el panel de emojis.
      canPop: !_mostrarEmojis,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _mostrarEmojis = false);
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          // Tocar la foto o el nombre abre el perfil de la persona.
          title: InkWell(
            borderRadius: BorderRadius.circular(KoruRadius.m),
            onTap: () => openPublicProfile(
              context,
              handle: contacto.username,
              name: contacto.nombreVisible,
              photo: contacto.foto,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
              child: Row(
                children: [
                  Hero(
                    tag: 'foto-perfil-${contacto.username}',
                    child: KoruAvatar(
                      image: contacto.foto?.provider,
                      name: contacto.nombreVisible.replaceFirst('@', ''),
                      radius: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          contacto.nombreVisible,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          contacto.esProfesor
                              ? 'Profesor · @${contacto.username}'
                              : '@${contacto.username}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            PopupMenuButton<String>(
              tooltip: 'Más opciones',
              onSelected: (opcion) => _opcionDelChat(opcion, contacto),
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'perfil',
                  child: ListTile(
                    leading: Icon(Icons.person_rounded),
                    title: Text('Ver perfil'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'reportar',
                  child: ListTile(
                    leading: Icon(Icons.flag_rounded),
                    title: Text('Reportar'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                if (!contacto.esProfesor)
                  const PopupMenuItem(
                    value: 'bloquear',
                    child: ListTile(
                      leading: Icon(Icons.block_rounded),
                      title: Text('Bloquear'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
              ],
            ),
            const BotonInicio(),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: _cargando
                  ? const Center(child: CircularProgressIndicator())
                  : _mensajes.isEmpty
                  ? _Vacio(
                      icono: Icons.waving_hand_rounded,
                      titulo: '¡Saluda a ${contacto.nombreVisible}!',
                      texto: contacto.esProfesor
                          ? 'Cuéntale tu duda sobre la lección.'
                          : 'Empieza la conversación.',
                    )
                  : ListView.builder(
                      controller: _scroll,
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      itemCount: _mensajes.length,
                      itemBuilder: (context, i) {
                        // La lista va al revés para empezar abajo del todo.
                        final indice = _mensajes.length - 1 - i;
                        final m = _mensajes[indice];
                        final anterior = indice > 0
                            ? _mensajes[indice - 1]
                            : null;
                        final nuevoDia =
                            anterior == null ||
                            !DateUtils.isSameDay(anterior.fecha, m.fecha);
                        return Column(
                          children: [
                            if (nuevoDia) _SeparadorDia(fecha: m.fecha),
                            _Burbuja(
                              mensaje: m,
                              mio: m.remitenteId == yo,
                              // Mantener presionado un mensaje recibido
                              // permite reportarlo.
                              onReportar: m.remitenteId == yo
                                  ? null
                                  : () => mostrarDialogoReporte(
                                      context,
                                      tipo: TipoReporte.mensaje,
                                      objetoId: m.id,
                                    ),
                            ),
                          ],
                        );
                      },
                    ),
            ),
            _Compositor(
              controlador: _texto,
              foco: _foco,
              enviando: _enviando,
              bloqueado: _puedeEscribir == false,
              emojisAbiertos: _mostrarEmojis,
              onEnviar: _enviar,
              onEmojis: _alternarEmojis,
              onImagen: _adjuntarImagen,
              onTocarTexto: () {
                if (_mostrarEmojis) setState(() => _mostrarEmojis = false);
              },
            ),
            if (_mostrarEmojis && _puedeEscribir != false)
              SafeArea(top: false, child: SelectorEmojis(controlador: _texto)),
          ],
        ),
      ),
    );
  }
}

class _SeparadorDia extends StatelessWidget {
  const _SeparadorDia({required this.fecha});

  final DateTime fecha;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ahora = DateTime.now();
    final texto = DateUtils.isSameDay(fecha, ahora)
        ? 'Hoy'
        : DateUtils.isSameDay(fecha, ahora.subtract(const Duration(days: 1)))
        ? 'Ayer'
        : MaterialLocalizations.of(context).formatMediumDate(fecha);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            texto,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _Burbuja extends StatelessWidget {
  const _Burbuja({required this.mensaje, required this.mio, this.onReportar});

  final MensajeDirecto mensaje;
  final bool mio;
  final VoidCallback? onReportar;

  Future<void> _menu(BuildContext context) async {
    final reportar = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListTile(
          leading: Icon(Icons.flag_rounded, color: context.koru.fuego),
          title: const Text('Reportar este mensaje'),
          subtitle: const Text('Un profe o administrador lo revisará.'),
          onTap: () => Navigator.pop(context, true),
        ),
      ),
    );
    if (reportar == true) onReportar?.call();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onLongPress: onReportar == null ? null : () => _menu(context),
    child: _contenido(context),
  );

  Widget _contenido(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fondo = mio ? scheme.primaryContainer : scheme.surfaceContainerHigh;
    final texto = mio ? scheme.onPrimaryContainer : scheme.onSurface;
    const r = Radius.circular(18);
    return Align(
      alignment: mio ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: mensaje.tieneImagen
              ? const EdgeInsets.fromLTRB(4, 4, 10, 8)
              : const EdgeInsets.fromLTRB(14, 10, 12, 8),
          decoration: BoxDecoration(
            color: fondo,
            borderRadius: BorderRadius.only(
              topLeft: r,
              topRight: r,
              bottomLeft: mio ? r : const Radius.circular(4),
              bottomRight: mio ? const Radius.circular(4) : r,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (mensaje.tieneImagen) _ImagenChat(ruta: mensaje.imagenPath!),
              if (mensaje.texto.trim().isNotEmpty)
                Padding(
                  padding: mensaje.tieneImagen
                      ? const EdgeInsets.fromLTRB(10, 8, 0, 0)
                      : EdgeInsets.zero,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      mensaje.texto,
                      style: theme.textTheme.bodyLarge?.copyWith(color: texto),
                    ),
                  ),
                ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _horaExacta(mensaje.fecha),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: texto.withValues(alpha: 0.65),
                    ),
                  ),
                  if (mio) ...[
                    const SizedBox(width: 4),
                    Icon(
                      mensaje.leido != null
                          ? Icons.done_all_rounded
                          : Icons.done_rounded,
                      size: 14,
                      color: texto.withValues(alpha: 0.65),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _horaExacta(DateTime f) =>
      '${f.hour.toString().padLeft(2, '0')}:${f.minute.toString().padLeft(2, '0')}';
}

class _Compositor extends StatelessWidget {
  const _Compositor({
    required this.controlador,
    required this.foco,
    required this.enviando,
    required this.bloqueado,
    required this.emojisAbiertos,
    required this.onEnviar,
    required this.onEmojis,
    required this.onImagen,
    required this.onTocarTexto,
  });

  final TextEditingController controlador;
  final FocusNode foco;
  final bool enviando;
  final bool bloqueado;
  final bool emojisAbiertos;
  final VoidCallback onEnviar;
  final VoidCallback onEmojis;
  final VoidCallback onImagen;
  final VoidCallback onTocarTexto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final suave = theme.colorScheme.onSurfaceVariant;
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: BorderSide.none,
    );
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        bottom: !emojisAbiertos,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
          child: bloqueado
              ? Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.lock_rounded, size: 18, color: suave),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          ServicioPrivacidad.puedeSocializar.value
                              ? 'Para escribir, primero tienen que ser amigos.'
                              : textoSinAutorizacionAcudiente,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: suave,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      tooltip: emojisAbiertos ? 'Teclado' : 'Emojis',
                      onPressed: onEmojis,
                      icon: Icon(
                        emojisAbiertos
                            ? Icons.keyboard_rounded
                            : Icons.emoji_emotions_outlined,
                        color: suave,
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: controlador,
                        focusNode: foco,
                        onTap: onTocarTexto,
                        minLines: 1,
                        maxLines: 5,
                        maxLength: 2000,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'Mensaje',
                          counterText: '',
                          contentPadding: const EdgeInsets.fromLTRB(
                            18,
                            12,
                            4,
                            12,
                          ),
                          border: borde,
                          enabledBorder: borde,
                          focusedBorder: borde.copyWith(
                            borderSide: BorderSide(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          suffixIcon: IconButton(
                            tooltip: 'Enviar imagen',
                            onPressed: enviando ? null : onImagen,
                            icon: Icon(Icons.image_outlined, color: suave),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: 'Enviar',
                      onPressed: enviando ? null : onEnviar,
                      style: IconButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      icon: enviando
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
