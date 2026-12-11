// Soporte (PQRS): enviar una solicitud y revisarlas (staff).
part of '../paginas_soporte.dart';

class SupportRequestPage extends StatefulWidget {
  final String username;
  final String displayName;

  const SupportRequestPage({
    super.key,
    required this.username,
    required this.displayName,
  });

  @override
  State<SupportRequestPage> createState() => _SupportRequestPageState();
}

class _SupportRequestPageState extends State<SupportRequestPage> {
  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  String _category = 'Petición';
  String _email = '';
  bool _isLoading = true;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _loadEmail();
  }

  Future<void> _loadEmail() async {
    final user = await DBService.getUser(widget.username);
    if (!mounted) return;
    setState(() {
      _email = user?.email ?? '';
      _isLoading = false;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSending = true);
    try {
      await DBService.createSupportRequest(
        username: widget.username,
        displayName: widget.displayName,
        email: _email,
        category: _category,
        subject: _subjectController.text.trim(),
        message: _messageController.text.trim(),
      );
    } catch (error) {
      debugPrint('Error enviando PQRS: $error');
      if (!mounted) return;
      setState(() => _isSending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo enviar la PQRS: $error'),
          duration: const Duration(seconds: 8),
        ),
      );
      return;
    }

    if (mounted) Navigator.pop(context, true);
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Enviar PQRS'),
        actions: const [BotonInicio()],
      ),
      body: _isLoading
          ? const _SupportLoadingIndicator()
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          IconTile(
                            icon: Icons.support_agent_rounded,
                            color: context.koru.agua,
                            size: 48,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ServicioInstitucion.cursoActual.value == null
                                      ? 'Para el equipo KORULAB'
                                      : 'Para los profes de '
                                            '${ServicioInstitucion.cursoActual.value!.nombre}',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'De ${widget.displayName} · @${widget.username}\n'
                                  '${ServicioInstitucion.cursoActual.value == null ? '' : 'Si no les corresponde, la pasan al equipo KORULAB.\n'}'
                                  'Te responderemos a $_email',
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
                  const SizedBox(height: 20),
                  Text('Tipo de solicitud', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (value, icon) in const [
                        ('Petición', Icons.help_outline_rounded),
                        ('Queja', Icons.sentiment_dissatisfied_rounded),
                        ('Reclamo', Icons.report_gmailerrorred_rounded),
                        ('Sugerencia', Icons.lightbulb_outline_rounded),
                      ])
                        ChoiceChip(
                          avatar: Icon(icon, size: 18),
                          label: Text(value),
                          selected: _category == value,
                          showCheckmark: false,
                          onSelected: _isSending
                              ? null
                              : (_) => setState(() => _category = value),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _subjectController,
                    enabled: !_isSending,
                    maxLength: 100,
                    decoration: const InputDecoration(labelText: 'Asunto'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Escribe un asunto.'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _messageController,
                    enabled: !_isSending,
                    minLines: 5,
                    maxLines: 9,
                    maxLength: 2000,
                    decoration: const InputDecoration(
                      labelText: 'Describe tu solicitud',
                      alignLabelWithHint: true,
                    ),
                    validator: (value) =>
                        value == null || value.trim().length < 10
                        ? 'Escribe al menos 10 caracteres.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _isSending ? null : _submit,
                    icon: _isSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_outlined),
                    label: Text(
                      _isSending ? 'Enviando...' : 'Enviar a soporte',
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class SupportReviewPage extends StatefulWidget {
  final String adminUsername;

  const SupportReviewPage({super.key, required this.adminUsername});

  @override
  State<SupportReviewPage> createState() => _SupportReviewPageState();
}

class _SupportReviewPageState extends State<SupportReviewPage> {
  List<Map<String, dynamic>> _requests = [];
  bool _isLoading = true;
  String? _error;

  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _loadRequests();
    _channel = Supabase.instance.client
        .channel('support-review-${widget.adminUsername}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: DBService.supportRequestTable,
          callback: (_) => _loadRequests(silent: true),
        )
        .subscribe();
  }

  @override
  void dispose() {
    final channel = _channel;
    if (channel != null) Supabase.instance.client.removeChannel(channel);
    super.dispose();
  }

  Future<void> _loadRequests({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final requests = await DBService.getSupportRequests(widget.adminUsername);
      if (!mounted) return;
      setState(() {
        _requests = List.of(requests);
        _isLoading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      if (silent) return;
      setState(() {
        _error = 'No se pudieron cargar las PQRS de esta cuenta.';
        _isLoading = false;
      });
    }
  }

  Future<void> _updateStatus(int id, String status) async {
    String? resolutionMessage;
    if (status == 'Resuelta') {
      resolutionMessage = await _askResolutionMessage();
      if (resolutionMessage == null) return;
    }
    try {
      await DBService.updateSupportRequestStatus(
        adminUsername: widget.adminUsername,
        requestId: id,
        status: status,
        resolutionMessage: resolutionMessage,
      );
      if (!mounted) return;
      setState(() {
        final index = _requests.indexWhere((item) => item['id'] == id);
        if (index >= 0) {
          _requests[index] = {..._requests[index], 'status': status};
        }
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo actualizar el estado: $error'),
          duration: const Duration(seconds: 8),
        ),
      );
      unawaited(_loadRequests(silent: true));
    }
  }

  void _showDetails(Map<String, dynamic> request) {
    final solution = (request['resolution'] as String?)?.trim();
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Solución dada'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cerrada el ${_formatClosedDate(request['resolved_at'])}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Text(
                solution == null || solution.isEmpty
                    ? 'No se registró la solución de esta PQRS.'
                    : solution,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Widget _dato(ThemeData theme, IconData icono, String texto) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Icon(icono, size: 16, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            texto,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  Future<void> _escalar(int id) async {
    final nota = await showDialog<String>(
      context: context,
      builder: (_) => const _ResolutionDialog(
        titulo: 'Escalar al equipo KORULAB',
        etiqueta: '¿Por qué la escalas?',
        ayuda:
            'El equipo KORULAB verá la PQRS, quién la envió, el colegio, el '
            'curso y esta nota.',
        boton: 'Escalar',
      ),
    );
    if (nota == null) return;
    try {
      await DBService.escalarPqrs(id, nota);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PQRS enviada al equipo KORULAB.')),
      );
      unawaited(_loadRequests(silent: true));
    } on StateError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<String?> _askResolutionMessage() {
    return showDialog<String>(
      context: context,
      builder: (_) => const _ResolutionDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: theme.colorScheme.surface,
        appBar: AppBar(
          title: Text(
            ServicioInstitucion.esSuperadmin
                ? 'PQRS para KORULAB'
                : 'PQRS de mis cursos',
          ),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Activas'),
              Tab(text: 'PQRS pasadas'),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Actualizar',
              onPressed: _isLoading ? null : _loadRequests,
              icon: const Icon(Icons.refresh),
            ),
            const BotonInicio(),
          ],
        ),
        body: _isLoading
            ? const _SupportLoadingIndicator()
            : _error != null
            ? Center(child: Text(_error!))
            : TabBarView(
                children: [
                  _buildList(
                    theme,
                    _requests.where((r) => r['status'] != 'Resuelta').toList(),
                    false,
                  ),
                  _buildList(
                    theme,
                    _requests.where((r) => r['status'] == 'Resuelta').toList(),
                    true,
                  ),
                ],
              ),
      ),
    );
  }

  String _formatClosedDate(dynamic value) {
    final date = value is String ? DateTime.tryParse(value) : null;
    if (date == null) return 'Fecha no registrada';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  Widget _buildList(
    ThemeData theme,
    List<Map<String, dynamic>> requests,
    bool past,
  ) {
    if (requests.isEmpty) {
      return Center(
        child: Text(past ? 'Aún no hay PQRS pasadas.' : 'No hay PQRS activas.'),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: requests.length,
      itemBuilder: (context, index) {
        final request = requests[index];
        final id = request['id'] as int;
        final status = request['status'] as String;
        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  request['subject'] as String,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text('${request['category']} · $status'),
                const SizedBox(height: 8),
                _dato(
                  theme,
                  Icons.person_rounded,
                  '${request['display_name']} · @${request['author_handle']}'
                  '${request['rol_autor'] == null ? '' : ' · ${DBService.roleLabel(request['rol_autor'] as String)}'}',
                ),
                if (request['colegio'] != null || request['curso'] != null)
                  _dato(
                    theme,
                    Icons.school_rounded,
                    [?request['colegio'], ?request['curso']].join(' · '),
                  ),
                const SizedBox(height: 12),
                Text(request['message'] as String),
                if (request['escalada_por'] != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Escalada por el profe '
                      '${request['escalada_por_nombre'] ?? request['escalada_por']}: '
                      '${request['nota_escalado'] ?? ''}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (past)
                  Row(
                    children: [
                      const Icon(Icons.lock_outline, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Cerrada el ${_formatClosedDate(request['resolved_at'])}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => _showDetails(request),
                        child: const Text('Detalles'),
                      ),
                    ],
                  )
                else if (request['puedo_atender'] == false)
                  _dato(
                    theme,
                    Icons.forward_to_inbox_rounded,
                    'La escalaste al equipo KORULAB. Ellos la responderán.',
                  )
                else ...[
                  DropdownButtonFormField<String>(
                    key: ValueKey('support-status-$id-$status'),
                    initialValue: status,
                    decoration: const InputDecoration(labelText: 'Estado'),
                    items: const [
                      DropdownMenuItem(
                        value: 'Pendiente',
                        child: Text('Pendiente'),
                      ),
                      DropdownMenuItem(
                        value: 'En revisión',
                        child: Text('En revisión'),
                      ),
                      DropdownMenuItem(
                        value: 'Resuelta',
                        child: Text('Resuelta'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null && value != status) {
                        _updateStatus(id, value);
                      }
                    },
                  ),
                  // El profe del curso decide: la responde o la escala.
                  if (request['nivel'] == 'profe') ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: () => _escalar(id),
                        icon: const Icon(Icons.forward_to_inbox_rounded),
                        label: const Text('Escalar al equipo KORULAB'),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Pide un texto de al menos 10 caracteres: la solución de la PQRS o, al
/// escalarla, la nota para el equipo KORULAB.
class _ResolutionDialog extends StatefulWidget {
  const _ResolutionDialog({
    this.titulo = '¿Cómo se resolvió?',
    this.etiqueta = 'Escribe la respuesta que recibirá el usuario.',
    this.ayuda,
    this.boton = 'Enviar y resolver',
  });

  final String titulo;
  final String etiqueta;
  final String? ayuda;
  final String boton;

  @override
  State<_ResolutionDialog> createState() => _ResolutionDialogState();
}

class _ResolutionDialogState extends State<_ResolutionDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canSend = _controller.text.trim().length >= 10;
    return AlertDialog(
      title: Text(widget.titulo),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 4,
        maxLines: 7,
        maxLength: widget.ayuda == null ? 1000 : 500,
        decoration: InputDecoration(
          hintText: widget.etiqueta,
          helperText: widget.ayuda,
          helperMaxLines: 3,
        ),
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: canSend
              ? () => Navigator.pop(context, _controller.text.trim())
              : null,
          child: Text(widget.boton),
        ),
      ],
    );
  }
}
