// Buscar y añadir amigos, y la lista de profesores.
part of '../pagina_mensajes.dart';

class AnadirAmigoPage extends StatefulWidget {
  const AnadirAmigoPage({super.key});

  @override
  State<AnadirAmigoPage> createState() => _AnadirAmigoPageState();
}

class _AnadirAmigoPageState extends State<AnadirAmigoPage> {
  final _busqueda = TextEditingController();
  Timer? _espera;
  List<Contacto> _resultados = [];
  List<Amistad> _amistades = [];
  bool _buscando = false;
  final Set<String> _enviando = {};

  @override
  void initState() {
    super.initState();
    _cargarAmistades();
  }

  @override
  void dispose() {
    _espera?.cancel();
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _cargarAmistades() async {
    try {
      final amistades = await ServicioChat.misAmistades();
      if (mounted) setState(() => _amistades = amistades);
    } catch (e) {
      debugPrint('No se pudieron cargar las amistades: $e');
    }
  }

  void _alEscribir(String texto) {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 350), () => _buscar(texto));
  }

  Future<void> _buscar(String texto) async {
    setState(() => _buscando = true);
    try {
      final resultados = await ServicioChat.buscar(texto);
      if (!mounted || texto != _busqueda.text) return;
      setState(() => _resultados = resultados);
    } catch (e) {
      if (mounted) _aviso(context, _error(e));
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  Future<void> _agregar(Contacto contacto) async {
    setState(() => _enviando.add(contacto.id));
    try {
      final mensaje = await ServicioChat.enviarSolicitud(contacto.username);
      await _cargarAmistades();
      if (mounted) _aviso(context, mensaje);
    } catch (e) {
      if (mounted) _aviso(context, _error(e));
    } finally {
      if (mounted) setState(() => _enviando.remove(contacto.id));
    }
  }

  Widget _boton(Contacto contacto) {
    if (_enviando.contains(contacto.id)) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return switch (ServicioChat.relacionCon(contacto.id, _amistades)) {
      RelacionAmistad.amigos => const Chip(
        avatar: Icon(Icons.check_rounded, size: 16),
        label: Text('Amigos'),
      ),
      RelacionAmistad.enviada => const Chip(label: Text('Pendiente')),
      RelacionAmistad.recibida => FilledButton(
        onPressed: () => _agregar(contacto),
        child: const Text('Aceptar'),
      ),
      RelacionAmistad.ninguna => FilledButton.icon(
        onPressed: () => _agregar(contacto),
        style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
        icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
        label: const Text('Agregar'),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final texto = _busqueda.text.trim();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Añadir amigo'),
        actions: const [BotonInicio()],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              controller: _busqueda,
              autofocus: true,
              onChanged: _alEscribir,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Busca por @usuario o nombre',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _buscando
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: texto.length < 2
                ? _Vacio(
                    icono: Icons.travel_explore_rounded,
                    titulo: 'Encuentra a tus compañeros',
                    texto: 'Escribe al menos 2 letras de su @usuario o nombre.',
                  )
                : _resultados.isEmpty && !_buscando
                ? _Vacio(
                    icono: Icons.person_search_rounded,
                    titulo: 'Sin resultados',
                    texto: 'No encontramos a nadie con "$texto".',
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    children: [
                      for (final c in _resultados)
                        _FilaContacto(contacto: c, acciones: [_boton(c)]),
                      if (_resultados.length >= 30)
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            'Mostrando los primeros 30. Escribe más para '
                            'afinar la búsqueda.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
//  Profesores
// ─────────────────────────────────────────────────────────────────────────

/// Lista de profesores; al elegir uno devuelve su [Contacto].
class ProfesoresPage extends StatelessWidget {
  const ProfesoresPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Escribir a un profesor'),
        actions: const [BotonInicio()],
      ),
      body: FutureBuilder<List<Contacto>>(
        future: ServicioChat.profesores(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _Vacio(
              icono: Icons.cloud_off_rounded,
              titulo: 'No se pudo cargar',
              texto: _error(snapshot.error!),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final profesores = snapshot.data!;
          if (profesores.isEmpty) {
            return const _Vacio(
              icono: Icons.school_rounded,
              titulo: 'Todavía no hay profesores',
              texto: 'Cuando haya profesores en Korulab aparecerán aquí.',
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              for (final p in profesores)
                _FilaContacto(
                  contacto: p,
                  onTap: () => Navigator.pop(context, p),
                  acciones: [
                    IconButton.filledTonal(
                      tooltip: 'Escribir',
                      onPressed: () => Navigator.pop(context, p),
                      icon: const Icon(Icons.chat_bubble_rounded, size: 20),
                    ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
//  Conversación
// ─────────────────────────────────────────────────────────────────────────
