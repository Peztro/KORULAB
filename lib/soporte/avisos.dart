// Avisos: bandeja del usuario y envío de comunicados.
part of '../paginas_soporte.dart';

/// Avisos: comunicados generales y respuestas de PQRS.
/// Con [embedded] se muestra sin barra propia, como pestaña de Mensajes.
class MessagesPage extends StatefulWidget {
  final String username;
  final bool embedded;

  const MessagesPage({
    super.key,
    required this.username,
    this.embedded = false,
  });

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;
  bool _canSend = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMessages();
  }

  Future<void> _loadMessages() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final messages = await DBService.getMessages(widget.username);
      final canSend = await DBService.canSendBroadcastMessages(widget.username);
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _canSend = canSend;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudieron cargar los mensajes: $error';
        _isLoading = false;
      });
    }
  }

  Future<void> _composeBroadcast() async {
    final sent = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => BroadcastMessagePage(senderUsername: widget.username),
      ),
    );
    if (!mounted || sent != true) return;
    await _loadMessages();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Mensaje enviado a todos los usuarios.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Widget content = _isLoading
        ? const _SupportLoadingIndicator()
        : _error != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _loadMessages,
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          )
        : _messages.isEmpty
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconTile(
                  icon: Icons.mark_email_read_rounded,
                  color: context.koru.hoja,
                  size: 64,
                ),
                const SizedBox(height: 12),
                Text(
                  'Todavía no tienes mensajes',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Aquí verás avisos y respuestas a tus PQRS.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        : ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: _messages.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = _messages[index];
              final kind = item['kind'] as String? ?? 'general';
              final requestId = item['support_request_id'];
              final createdAt = DateTime.tryParse(
                item['created_at'] as String? ?? '',
              );
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconTile(
                            icon: kind == 'general'
                                ? Icons.campaign_rounded
                                : Icons.support_agent_rounded,
                            color: kind == 'general'
                                ? context.koru.oro
                                : context.koru.agua,
                            size: 40,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item['title'] as String,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        item['message'] as String,
                        style: theme.textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        [
                          '@${item['sender_username']}',
                          if (requestId != null) 'PQRS #$requestId',
                          if (createdAt != null)
                            MaterialLocalizations.of(
                              context,
                            ).formatMediumDate(createdAt),
                        ].join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_canSend)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: FilledButton.tonalIcon(
                onPressed: _composeBroadcast,
                icon: const Icon(Icons.campaign_rounded),
                label: const Text('Enviar aviso a todos'),
              ),
            ),
          Expanded(
            child: RefreshIndicator(onRefresh: _loadMessages, child: content),
          ),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Avisos'),
        actions: [
          if (_canSend)
            IconButton(
              tooltip: 'Enviar aviso a todos',
              onPressed: _composeBroadcast,
              icon: const Icon(Icons.campaign_outlined),
            ),
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _isLoading ? null : _loadMessages,
            icon: const Icon(Icons.refresh),
          ),
          const BotonInicio(),
        ],
      ),
      body: content,
    );
  }
}

class BroadcastMessagePage extends StatefulWidget {
  final String senderUsername;

  const BroadcastMessagePage({super.key, required this.senderUsername});

  @override
  State<BroadcastMessagePage> createState() => _BroadcastMessagePageState();
}

class _BroadcastMessagePageState extends State<BroadcastMessagePage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _messageController = TextEditingController();
  bool _isSending = false;

  /// El equipo KORULAB no tiene colegio: elige a cuál va el aviso.
  final bool _eligeColegio = ServicioInstitucion.esSuperadmin;
  List<ColegioResumen>? _colegios;
  int? _colegio;
  String? _errorColegios;

  Future<void> _cargarColegios() async {
    try {
      final lista = await ServicioInstitucion.colegios();
      if (!mounted) return;
      setState(() {
        _colegios = lista;
        _errorColegios = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorColegios = 'No se pudieron cargar los colegios.');
    }
  }

  String? get _nombreColegio =>
      _colegios?.where((c) => c.id == _colegio).firstOrNull?.nombre;

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSending = true);
    try {
      await DBService.sendBroadcastMessage(
        senderUsername: widget.senderUsername,
        title: _titleController.text,
        message: _messageController.text,
        institucion: _eligeColegio ? _colegio : null,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo enviar el mensaje: $error'),
          duration: const Duration(seconds: 8),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _titleController.addListener(() => setState(() {}));
    _messageController.addListener(() => setState(() {}));
    if (_eligeColegio) _cargarColegios();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final koru = context.koru;
    final titulo = _titleController.text.trim();
    final mensaje = _messageController.text.trim();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Publicar aviso'),
        actions: const [BotonInicio()],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _isSending ? null : _send,
            icon: _isSending
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                : const Icon(Icons.campaign_rounded),
            label: Text(
              _isSending
                  ? 'Publicando...'
                  : _eligeColegio
                  ? 'Publicar en ${_nombreColegio ?? 'el colegio'}'
                  : 'Publicar para todos',
            ),
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    IconTile(
                      icon: Icons.groups_rounded,
                      color: koru.oro,
                      size: 44,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        '${_eligeColegio ? 'Lo verán todos en el colegio que elijas' : 'Lo verán todos en tu colegio'}: '
                        'en Mensajes → Avisos, como tarjeta en su pantalla de '
                        'inicio y con una notificación.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_eligeColegio) ...[
              if (_errorColegios != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.error_outline_rounded),
                  title: Text(_errorColegios!),
                  trailing: TextButton(
                    onPressed: _cargarColegios,
                    child: const Text('Reintentar'),
                  ),
                )
              else if (_colegios == null)
                const LinearProgressIndicator()
              else
                DropdownButtonFormField<int>(
                  initialValue: _colegio,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Colegio',
                    prefixIcon: Icon(Icons.school_rounded),
                  ),
                  items: [
                    for (final c in _colegios!)
                      DropdownMenuItem(
                        value: c.id,
                        child: Text(c.nombre, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: _isSending
                      ? null
                      : (v) => setState(() => _colegio = v),
                  validator: (v) =>
                      v == null ? 'Elige a qué colegio va el aviso.' : null,
                ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _titleController,
              enabled: !_isSending,
              maxLength: 100,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Título',
                prefixIcon: Icon(Icons.title_rounded),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Escribe un título.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _messageController,
              enabled: !_isSending,
              minLines: 5,
              maxLines: 10,
              maxLength: 3000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Mensaje',
                alignLabelWithHint: true,
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Escribe el mensaje.'
                  : null,
            ),
            if (titulo.isNotEmpty || mensaje.isNotEmpty) ...[
              const SectionTitle('Vista previa'),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: koru.oro.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(KoruRadius.l),
                  border: Border.all(color: koru.oro.withValues(alpha: 0.5)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.campaign_rounded, color: koru.oro, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AVISO',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: koru.oro,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1,
                            ),
                          ),
                          Text(
                            titulo.isEmpty ? 'Título del aviso' : titulo,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            mensaje.isEmpty ? 'Mensaje del aviso' : mensaje,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
