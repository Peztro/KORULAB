part of '../pagina_inicio.dart';

/// Menú lateral y cierre de sesión.
extension _MenuInicio on _HomePageState {
  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          Icons.logout_rounded,
          color: Theme.of(ctx).colorScheme.error,
        ),
        title: const Text('¿Cerrar sesión?'),
        content: const Text(
          'Tendrás que volver a entrar con tu usuario y contraseña.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final navigator = Navigator.of(context);
    await DBService.logout();
    navigator.pushNamedAndRemoveUntil('/login', (_) => false);
  }

  /// Ejecuta [action] después de cerrar el menú lateral.
  void _fromDrawer(VoidCallback action) {
    Navigator.pop(context);
    action();
  }

  Widget _buildDrawer(ThemeData theme) {
    final koru = context.koru;
    final isAdmin = _role == DBService.roleAdmin;

    Widget item({
      required IconData icon,
      required Color color,
      required String title,
      String? subtitle,
      int contador = 0,
      required VoidCallback onTap,
    }) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
          leading: IconTile(icon: icon, color: color, size: 40),
          title: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: subtitle == null
              ? null
              : Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
          trailing: contador > 0
              ? Badge(
                  label: Text('$contador'),
                  backgroundColor: koru.hoja,
                  textColor: theme.colorScheme.onPrimary,
                )
              : null,
          onTap: () => _fromDrawer(onTap),
        ),
      );
    }

    Widget section(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 6),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w900,
          letterSpacing: 0.9,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );

    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Tarjeta de perfil: tocarla abre "Mi perfil".
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Material(
                clipBehavior: Clip.antiAlias,
                borderRadius: BorderRadius.circular(KoruRadius.l),
                child: Ink(
                  decoration: BoxDecoration(
                    gradient: koru.degradadoHero,
                    image: _banner == null
                        ? null
                        : DecorationImage(
                            image: _banner!.provider,
                            fit: BoxFit.cover,
                            colorFilter: const ColorFilter.mode(
                              Colors.black54,
                              BlendMode.darken,
                            ),
                          ),
                  ),
                  child: InkWell(
                    onTap: () => _fromDrawer(_openProfilePage),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: koru.textoHero,
                                    width: 2,
                                  ),
                                ),
                                child: KoruAvatar(
                                  image: _profilePhoto?.provider,
                                  name: _currentDisplayName,
                                  radius: 30,
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: 'Cambiar de cuenta',
                                onPressed: () =>
                                    _fromDrawer(_showAccountSwitcher),
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.black.withValues(
                                    alpha: 0.25,
                                  ),
                                  foregroundColor: koru.textoHero,
                                ),
                                icon: const Icon(Icons.swap_horiz_rounded),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _currentDisplayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: koru.textoHero,
                            ),
                          ),
                          Text(
                            '@$_currentUsername',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: koru.textoHero.withValues(alpha: 0.8),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  DBService.roleLabel(_role),
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: koru.textoHero,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'Ver perfil',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: koru.textoHero,
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: koru.textoHero,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  section('Comunicación'),
                  item(
                    icon: Icons.mail_rounded,
                    color: koru.agua,
                    title: 'Mensajes',
                    subtitle: 'Chats, amigos y avisos',
                    contador: _pendientesMensajes,
                    onTap: _openMessages,
                  ),
                  if (_role == DBService.roleTeacher || isAdmin)
                    item(
                      icon: Icons.shield_rounded,
                      color: koru.fuego,
                      title: 'Moderación',
                      subtitle: 'Reportes de chats y Korublog',
                      contador: _reportesPendientes,
                      onTap: _abrirModeracion,
                    ),
                  if (!isAdmin)
                    item(
                      icon: Icons.support_agent_rounded,
                      color: koru.oro,
                      title: 'Ayuda y PQRS',
                      subtitle: 'Escríbele al equipo de Korulab',
                      onTap: _openSupportPage,
                    ),
                  if (_role == DBService.roleTeacher || isAdmin) ...[
                    section('Mi colegio'),
                    item(
                      icon: Icons.groups_rounded,
                      color: koru.hoja,
                      title: 'Cursos',
                      subtitle: isAdmin
                          ? 'Crear cursos y ver sus códigos'
                          : 'Códigos para que tus estudiantes se unan',
                      onTap: _abrirGrupos,
                    ),
                  ],
                  if (ServicioInstitucion.esSuperadmin) ...[
                    section('KORULAB'),
                    item(
                      icon: Icons.school_rounded,
                      color: koru.agua,
                      title: 'Panel KORULAB',
                      subtitle: 'Colegios, cursos y administradores',
                      onTap: _abrirPanelKorulab,
                    ),
                  ],
                  section('Cuenta'),
                  item(
                    icon: Icons.settings_rounded,
                    color: koru.tierra,
                    title: 'Ajustes',
                    subtitle: 'Apariencia y contraseña',
                    onTap: _openSettings,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                leading: IconTile(
                  icon: Icons.logout_rounded,
                  color: theme.colorScheme.error,
                  size: 40,
                ),
                title: Text(
                  'Cerrar sesión',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.error,
                  ),
                ),
                onTap: () => _fromDrawer(_confirmLogout),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
