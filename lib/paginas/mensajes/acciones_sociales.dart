// Botones de amistad y mensaje en un perfil público.
part of '../pagina_mensajes.dart';

/// "Agregar amigo" y "Mensaje" para el perfil de otra persona.
/// No muestra nada en tu propio perfil.
class AccionesSociales extends StatefulWidget {
  const AccionesSociales({super.key, required this.username});

  final String username;

  @override
  State<AccionesSociales> createState() => _AccionesSocialesState();
}

class _AccionesSocialesState extends State<AccionesSociales> {
  Contacto? _contacto;
  RelacionAmistad _relacion = RelacionAmistad.ninguna;
  bool _puedeEscribir = false;
  bool _cargando = true;
  bool _ocupado = false;

  /// Yo bloqueé a esta persona.
  bool _bloqueado = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _opcion(String opcion) async {
    final contacto = _contacto;
    if (contacto == null) return;
    switch (opcion) {
      case 'reportar':
        await mostrarDialogoReporte(
          context,
          tipo: TipoReporte.usuario,
          usuario: contacto.username,
          nombre: contacto.nombreVisible,
        );
      case 'bloquear':
        if (await confirmarBloqueo(
          context,
          usuario: contacto.username,
          nombre: contacto.nombreVisible,
        )) {
          await _cargar();
        }
      case 'desbloquear':
        try {
          await ServicioSeguridad.desbloquear(contacto.username);
          if (mounted) {
            _aviso(context, 'Desbloqueaste a ${contacto.nombreVisible}.');
          }
          await _cargar();
        } catch (e) {
          if (mounted) _aviso(context, _error(e));
        }
    }
  }

  Future<void> _cargar() async {
    try {
      final contacto = await ServicioChat.contactoPorUsuario(widget.username);
      if (contacto == null || contacto.id == ServicioChat.miId) {
        if (mounted) setState(() => _cargando = false);
        return;
      }
      final resultados = await Future.wait([
        ServicioChat.misAmistades(),
        ServicioChat.puedeEscribirA(contacto.id),
        ServicioSeguridad.cargarBloqueados(),
      ]);
      if (!mounted) return;
      setState(() {
        _contacto = contacto;
        _bloqueado = ServicioSeguridad.estaBloqueado(contacto.username);
        _relacion = ServicioChat.relacionCon(
          contacto.id,
          resultados[0] as List<Amistad>,
        );
        _puedeEscribir = resultados[1] as bool;
        _cargando = false;
      });
    } catch (e) {
      debugPrint('No se pudo cargar la relación: $e');
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _agregar() async {
    final contacto = _contacto;
    if (contacto == null) return;
    setState(() => _ocupado = true);
    try {
      final mensaje = await ServicioChat.enviarSolicitud(contacto.username);
      if (mounted) _aviso(context, mensaje);
      await _cargar();
    } catch (e) {
      if (mounted) _aviso(context, _error(e));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contacto = _contacto;
    if (_cargando || contacto == null) return const SizedBox.shrink();

    final Widget amistad = switch (_relacion) {
      RelacionAmistad.amigos => OutlinedButton.icon(
        onPressed: null,
        icon: const Icon(Icons.how_to_reg_rounded),
        label: const Text('Amigos'),
      ),
      RelacionAmistad.enviada => OutlinedButton.icon(
        onPressed: null,
        icon: const Icon(Icons.schedule_rounded),
        label: const Text('Solicitud enviada'),
      ),
      RelacionAmistad.recibida => FilledButton.icon(
        onPressed: _ocupado ? null : _agregar,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Aceptar solicitud'),
      ),
      RelacionAmistad.ninguna => FilledButton.icon(
        onPressed: _ocupado ? null : _agregar,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Agregar amigo'),
      ),
    };

    // Menú con reportar y bloquear (a profes y admins no se los bloquea).
    final menu = PopupMenuButton<String>(
      tooltip: 'Más opciones',
      icon: const Icon(Icons.more_vert_rounded),
      onSelected: _opcion,
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'reportar',
          child: ListTile(
            leading: Icon(Icons.flag_rounded),
            title: Text('Reportar'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        if (_bloqueado)
          const PopupMenuItem(
            value: 'desbloquear',
            child: ListTile(
              leading: Icon(Icons.lock_open_rounded),
              title: Text('Desbloquear'),
              contentPadding: EdgeInsets.zero,
            ),
          )
        else if (!contacto.esProfesor)
          const PopupMenuItem(
            value: 'bloquear',
            child: ListTile(
              leading: Icon(Icons.block_rounded),
              title: Text('Bloquear'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
      ],
    );

    if (_bloqueado) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _opcion('desbloquear'),
                icon: const Icon(Icons.lock_open_rounded),
                label: const Text('Bloqueado · Desbloquear'),
              ),
            ),
            menu,
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          Expanded(child: amistad),
          if (_puedeEscribir) ...[
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatPage(contacto: contacto),
                  ),
                ),
                icon: const Icon(Icons.chat_bubble_rounded),
                label: const Text('Mensaje'),
              ),
            ),
          ],
          menu,
        ],
      ),
    );
  }
}
