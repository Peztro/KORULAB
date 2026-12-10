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
        ],
      ),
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
