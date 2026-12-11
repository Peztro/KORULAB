// Ajustes: tema, Koru, sonido, notificaciones, seguridad y contraseña.
part of '../paginas_soporte.dart';

class SettingsPage extends StatelessWidget {
  final String username;

  const SettingsPage({super.key, required this.username});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ajustes'),
        actions: const [BotonInicio()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const Card(
            child: Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: _AppearanceSection(),
            ),
          ),
          const SizedBox(height: 12),
          const _KoruSection(),
          const SizedBox(height: 12),
          const _SonidosSection(),
          const SizedBox(height: 12),
          const _NotificacionesSection(),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Text(
                      'Seguridad',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  ListTile(
                    leading: IconTile(
                      icon: Icons.lock_reset_rounded,
                      color: context.koru.agua,
                      size: 40,
                    ),
                    title: const Text('Cambiar contraseña'),
                    subtitle: const Text('Actualiza tu contraseña de ingreso.'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => _ChangePasswordDialog(username: username),
                    ),
                  ),
                  AjusteBiometria(username: username),
                  ListTile(
                    leading: IconTile(
                      icon: Icons.block_rounded,
                      color: context.koru.fuego,
                      size: 40,
                    ),
                    title: const Text('Personas bloqueadas'),
                    subtitle: const Text(
                      'Revisa o desbloquea a quien bloqueaste.',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const BloqueadosPage()),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const _PrivacidadSection(),
        ],
      ),
    );
  }
}

/// Política de datos y eliminación de la cuenta (solo estudiantes; las de
/// profes las elimina un administrador).
class _PrivacidadSection extends StatelessWidget {
  const _PrivacidadSection();

  Future<void> _eliminarCuenta(BuildContext context) async {
    final usuario = SesionActual.instancia.username ?? '';
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmarEliminacionDialog(usuario: usuario),
    );
    if (confirmado != true || !context.mounted) return;

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      // Mientras la sesión sigue activa: este teléfono deja de recibir avisos.
      await ServicioPush.olvidar();
      await ServicioPrivacidad.eliminarMiCuenta();
    } catch (e) {
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'No se pudo eliminar la cuenta. Revisa tu conexión e inténtalo '
            'de nuevo.',
          ),
        ),
      );
      return;
    }
    await DBService.logout();
    navigator.pushNamedAndRemoveUntil('/login', (_) => false);
    messenger.showSnackBar(
      const SnackBar(content: Text('Tu cuenta y tus datos fueron eliminados.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final esEstudiante =
        SesionActual.instancia.perfil?.role == DBService.roleStudent;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text('Privacidad', style: theme.textTheme.titleMedium),
            ),
            ListTile(
              leading: IconTile(
                icon: Icons.policy_rounded,
                color: context.koru.hoja,
                size: 40,
              ),
              title: const Text('Política de tratamiento de datos'),
              subtitle: const Text('Qué datos guardamos y tus derechos.'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PaginaPolitica()),
              ),
            ),
            if (esEstudiante)
              ListTile(
                leading: IconTile(
                  icon: Icons.delete_forever_rounded,
                  color: context.koru.fuego,
                  size: 40,
                ),
                title: const Text('Eliminar mi cuenta'),
                subtitle: const Text(
                  'Borra tu cuenta, tu progreso, tus mensajes y tus fotos.',
                ),
                onTap: () => _eliminarCuenta(context),
              )
            else
              const ListTile(
                leading: Icon(Icons.info_outline_rounded),
                title: Text('Eliminar la cuenta'),
                subtitle: Text(
                  'Las cuentas de profes las elimina un administrador. '
                  'Pídelo en Soporte (PQRS).',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pide escribir el @usuario para confirmar, porque no se puede deshacer.
class _ConfirmarEliminacionDialog extends StatefulWidget {
  const _ConfirmarEliminacionDialog({required this.usuario});

  final String usuario;

  @override
  State<_ConfirmarEliminacionDialog> createState() =>
      _ConfirmarEliminacionDialogState();
}

class _ConfirmarEliminacionDialogState
    extends State<_ConfirmarEliminacionDialog> {
  final _texto = TextEditingController();

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  bool get _coincide =>
      DBService.normalizeUsername(_texto.text) == widget.usuario &&
      widget.usuario.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error),
      title: const Text('¿Eliminar tu cuenta?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Se borrarán para siempre tu perfil, tu progreso, tus '
            'ekostrellas, tus logros, tus mensajes, tus publicaciones y tus '
            'fotos. Esto no se puede deshacer.',
          ),
          const SizedBox(height: 16),
          Text('Para confirmar, escribe tu usuario: @${widget.usuario}'),
          const SizedBox(height: 8),
          TextField(
            controller: _texto,
            autofocus: true,
            decoration: const InputDecoration(prefixText: '@'),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: _coincide ? () => Navigator.pop(context, true) : null,
          child: const Text('Eliminar'),
        ),
      ],
    );
  }
}

/// Recordatorios de racha y sugerencias (se programan en el teléfono).
class _NotificacionesSection extends StatefulWidget {
  const _NotificacionesSection();

  @override
  State<_NotificacionesSection> createState() => _NotificacionesSectionState();
}

class _NotificacionesSectionState extends State<_NotificacionesSection> {
  bool? _activados;

  @override
  void initState() {
    super.initState();
    Recordatorios.activados().then((v) {
      if (mounted) setState(() => _activados = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text('Notificaciones', style: theme.textTheme.titleMedium),
            ),
            SwitchListTile(
              secondary: IconTile(
                icon: Icons.notifications_active_rounded,
                color: context.koru.oro,
                size: 40,
              ),
              title: const Text('Recordatorios y sugerencias'),
              subtitle: const Text(
                'Racha diaria a las 7 p. m. e ideas para usar Korulab a las '
                '9 a. m. y 5 p. m.',
              ),
              value: _activados ?? true,
              onChanged: _activados == null
                  ? null
                  : (v) {
                      setState(() => _activados = v);
                      Recordatorios.cambiar(v);
                    },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Los mensajes, avisos, solicitudes de amistad y comentarios '
                'en Korublog siempre te llegan.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Efectos de sonido de lecciones, juegos y logros.
class _SonidosSection extends StatelessWidget {
  const _SonidosSection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: ValueListenableBuilder<bool>(
          valueListenable: ServicioSonidos.instancia,
          builder: (context, activos, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text('Sonido', style: theme.textTheme.titleMedium),
              ),
              SwitchListTile(
                secondary: IconTile(
                  icon: activos
                      ? Icons.volume_up_rounded
                      : Icons.volume_off_rounded,
                  color: context.koru.agua,
                  size: 40,
                ),
                title: const Text('Efectos de sonido'),
                subtitle: const Text(
                  'Aciertos, errores, logros y récords. No pausan tu música '
                  'y en iPhone respetan el modo silencio.',
                ),
                value: activos,
                onChanged: ServicioSonidos.instancia.cambiar,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opciones de Koru: mostrarlo en Inicio y repetir su guía.
class _KoruSection extends StatelessWidget {
  const _KoruSection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final koru = KoruControlador.instancia;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: ListenableBuilder(
          listenable: koru,
          builder: (context, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text('Koru', style: theme.textTheme.titleMedium),
              ),
              SwitchListTile(
                secondary: const KoruMascota(tamano: 40, animar: false),
                title: const Text('Mostrar a Koru'),
                subtitle: const Text('El caracol en la esquina de Inicio.'),
                value: koru.activo,
                onChanged: koru.cambiarActivo,
              ),
              ListTile(
                leading: IconTile(
                  icon: Icons.menu_book_rounded,
                  color: context.koru.hoja,
                  size: 40,
                ),
                title: const Text('Ver la guía de Koru'),
                subtitle: const Text('Repite la presentación de la app.'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => MascotaGuia.mostrar(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Selector de tema: sigue al sistema, claro u oscuro. Se guarda en el
/// dispositivo y se aplica al momento.
class _AppearanceSection extends StatelessWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: PreferenciaTema.instancia,
      builder: (context, mode, _) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Apariencia', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Elige cómo quieres ver Korulab.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto_rounded),
                    label: Text('Sistema'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_rounded),
                    label: Text('Claro'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_rounded),
                    label: Text('Oscuro'),
                  ),
                ],
                selected: {mode},
                showSelectedIcon: false,
                onSelectionChanged: (selection) =>
                    PreferenciaTema.instancia.cambiar(selection.first),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  final String username;
  const _ChangePasswordDialog({required this.username});

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_new.text.length < 6) {
      setState(
        () => _error = 'La nueva contraseña debe tener al menos 6 caracteres.',
      );
      return;
    }
    if (_new.text != _confirm.text) {
      setState(() => _error = 'Las contraseñas nuevas no coinciden.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    bool ok;
    try {
      ok = await DBService.changeOwnPassword(
        username: widget.username,
        currentPassword: _current.text,
        newPassword: _new.text,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'No se pudo cambiar la contraseña: $e';
      });
      return;
    }
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _saving = false;
        _error = 'La contraseña actual es incorrecta.';
      });
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(
      const SnackBar(content: Text('Contraseña actualizada.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cambiar contraseña'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _current,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Contraseña actual'),
            ),
            TextField(
              controller: _new,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Nueva contraseña'),
            ),
            TextField(
              controller: _confirm,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirmar nueva contraseña',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
