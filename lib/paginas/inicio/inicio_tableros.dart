part of '../pagina_inicio.dart';

/// Contenido de la pestaña Inicio según el rol: estudiante (bienvenida,
/// "¿Qué hacemos hoy?", tareas y progreso), profe y administrador.
extension _TablerosInicio on _HomePageState {
  Widget _buildLessonsSection(ThemeData theme) {
    return ListView(
      // Abajo deja sitio para Koru, que flota en la esquina.
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      children: [
        _buildWelcomeHero(theme),
        const SizedBox(height: 12),
        _franjaCurso(theme),
        _avisoReciente(),
        // Lo primero que se ve: qué hacer ahora, con tus datos.
        const SectionTitle('¿Qué hacemos hoy?'),
        ExploraInicio(
          username: _currentUsername,
          onAbrirDiverKoru: () => _onItemTapped(2),
        ),
        const SizedBox(height: 12),
        TarjetaTareas(username: _currentUsername),
        const SizedBox(height: 8),
        // El progreso es para consultar: va después y empieza plegado.
        ProgressCard(username: _currentUsername),
      ],
    );
  }

  /// Curso en el que está el estudiante, con un toque para cambiarlo.
  Widget _franjaCurso(ThemeData theme) {
    return ValueListenableBuilder<Grupo?>(
      valueListenable: ServicioInstitucion.cursoActual,
      builder: (context, curso, _) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: theme.colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(KoruRadius.m),
          child: InkWell(
            borderRadius: BorderRadius.circular(KoruRadius.m),
            onTap: _cambiarCurso,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.groups_rounded, color: context.koru.hoja),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      curso == null
                          ? 'Elige tu curso'
                          : 'Curso: ${curso.nombre}',
                      style: theme.textTheme.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    'Cambiar',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Tarjeta de bienvenida con saludo, racha y ekostrellas.
  Widget _buildWelcomeHero(ThemeData theme) {
    final koru = context.koru;
    return AnimatedBuilder(
      animation: progressStats,
      builder: (context, _) {
        final streak = progressStats.dailyStreak;
        final onHero = koru.textoHero;
        return Container(
          decoration: BoxDecoration(
            gradient: koru.degradadoHero,
            borderRadius: BorderRadius.circular(KoruRadius.xl),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned(
                right: -24,
                bottom: -28,
                child: Icon(
                  Icons.eco_rounded,
                  size: 150,
                  color: onHero.withValues(alpha: 0.08),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$_greeting,',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: onHero.withValues(alpha: 0.85),
                      ),
                    ),
                    Text(
                      _currentDisplayName,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: onHero,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      streak > 0
                          ? 'Llevas $streak ${streak == 1 ? 'día' : 'días'} cuidando el planeta. ¡Sigue así!'
                          : 'Completa una actividad hoy y empieza tu racha.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: onHero.withValues(alpha: 0.85),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: _heroStat(
                            theme,
                            icon: Icons.local_fire_department_rounded,
                            color: const Color(0xFFFFA463),
                            value: '$streak',
                            label: streak == 1
                                ? 'día de racha'
                                : 'días de racha',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _heroStat(
                            theme,
                            icon: Icons.star_rounded,
                            color: const Color(0xFFFFD66B),
                            value: '${progressStats.ekostrellas}',
                            label: 'ekostrellas',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _heroStat(
    ThemeData theme, {
    required IconData icon,
    required Color color,
    required String value,
    required String label,
  }) {
    final onHero = context.koru.textoHero;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(KoruRadius.m),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 26),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    height: 1.1,
                    color: onHero,
                  ),
                ),
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: onHero.withValues(alpha: 0.8),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleDashboardAction({
    required ThemeData theme,
    required String title,
    required String description,
    required IconData icon,
    required VoidCallback onTap,
    Color? color,
    int contador = 0,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FeatureCard(
        title: title,
        subtitle: description,
        icon: icon,
        color: color ?? context.koru.hoja,
        onTap: onTap,
        trailing: contador > 0
            ? Badge(
                label: Text('$contador'),
                backgroundColor: context.koru.fuego,
                textColor: theme.colorScheme.onPrimary,
              )
            : null,
      ),
    );
  }

  // ── Tarjetas que comparten profes y administradores ──

  Widget _accionCursos(ThemeData theme, {required bool puedeCrear}) =>
      _buildRoleDashboardAction(
        theme: theme,
        title: 'Cursos y códigos',
        description: puedeCrear
            ? 'Crea los cursos del colegio y comparte su código de ingreso.'
            : 'Tus cursos y el código para que tus estudiantes se unan.',
        icon: Icons.groups_rounded,
        color: context.koru.hoja,
        onTap: _abrirGrupos,
      );

  Widget _accionPerfiles(ThemeData theme, {required bool puedeEliminar}) =>
      _buildRoleDashboardAction(
        theme: theme,
        title: 'Perfiles de estudiantes',
        description: puedeEliminar
            ? 'Consulta su progreso y elimina cuentas de estudiantes.'
            : 'Consulta sus perfiles y progreso de aprendizaje.',
        icon: Icons.person_search_rounded,
        color: context.koru.oro,
        onTap: _openStudentProfiles,
      );

  Widget _accionModeracion(ThemeData theme) => _buildRoleDashboardAction(
    theme: theme,
    title: 'Moderación',
    description: _reportesPendientes > 0
        ? 'Hay reportes de chats o Korublog por revisar.'
        : 'Reportes de chats y Korublog.',
    icon: Icons.shield_rounded,
    color: context.koru.fuego,
    contador: _reportesPendientes,
    onTap: _abrirModeracion,
  );

  /// Un solo botón para crear contenido; las opciones salen en una hoja.
  Future<void> _elegirContenidoNuevo() async {
    final koru = context.koru;
    Widget opcion(
      BuildContext ctx, {
      required IconData icon,
      required Color color,
      required String title,
      required String subtitle,
      required Future<void> Function() accion,
    }) => ListTile(
      leading: IconTile(icon: icon, color: color, size: 44),
      title: Text(title),
      subtitle: Text(subtitle),
      onTap: () {
        Navigator.pop(ctx);
        accion();
      },
    );

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                '¿Qué quieres crear?',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            opcion(
              ctx,
              icon: Icons.add_road,
              color: koru.hoja,
              title: 'Unidad de Ruta Eko',
              subtitle: 'Varias lecciones con actividades.',
              accion: _openCreateCourse,
            ),
            opcion(
              ctx,
              icon: Icons.library_add_rounded,
              color: koru.tierra,
              title: 'Lección de Ruta Eko',
              subtitle: 'Una lección suelta en el sendero.',
              accion: _openCreateLesson,
            ),
            opcion(
              ctx,
              icon: Icons.post_add,
              color: koru.agua,
              title: 'Ekonsejo',
              subtitle: 'Una nota o lección corta en Ekonsejos.',
              accion: _openCreateKorucolContent,
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _buildTeacherDashboard(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        PageHeader(
          title: '$_greeting, profe $_currentDisplayName',
          subtitle: 'Tus cursos, tus contenidos y el día a día de la clase.',
        ),
        _avisoReciente(),
        const SectionTitle('Mis estudiantes'),
        _accionCursos(theme, puedeCrear: false),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Tareas',
          description:
              'Asigna una unidad con fecha límite y mira quién la entregó.',
          icon: Icons.assignment_rounded,
          color: context.koru.fuego,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => PaginaGestionTareas(username: _currentUsername),
            ),
          ),
        ),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Avance por unidad',
          description:
              'Cómo va cada estudiante y qué preguntas más falla el grupo.',
          icon: Icons.insights_rounded,
          color: context.koru.agua,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => PaginaPanelCursos(username: _currentUsername),
            ),
          ),
        ),
        _accionPerfiles(theme, puedeEliminar: false),
        const SectionTitle('Contenido'),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Crear contenido',
          description: 'Unidades y lecciones de Ruta Eko, o un Ekonsejo.',
          icon: Icons.add_circle_rounded,
          color: context.koru.tierra,
          onTap: _elegirContenidoNuevo,
        ),
        const SectionTitle('Convivencia'),
        _accionModeracion(theme),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'PQRS de mis cursos',
          description:
              'Respóndelas tú o escálalas al equipo KORULAB si no te corresponden.',
          icon: Icons.inbox_rounded,
          color: context.koru.tierra,
          onTap: _openSupportReview,
        ),
      ],
    );
  }

  Widget _buildAdminDashboard(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        ValueListenableBuilder<String?>(
          valueListenable: ServicioInstitucion.nombre,
          builder: (context, colegio, _) => PageHeader(
            title: 'Consola del colegio',
            subtitle: colegio == null
                ? 'Todo lo de tu colegio en un solo lugar.'
                : 'Todo lo de $colegio en un solo lugar.',
          ),
        ),
        _avisoReciente(),
        const SectionTitle('Mi colegio'),
        _accionCursos(theme, puedeCrear: true),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Cuentas y roles',
          description: 'Decide quién es administrador, profe o estudiante.',
          icon: Icons.manage_accounts_rounded,
          color: context.koru.agua,
          onTap: _openRoleManagement,
        ),
        _accionPerfiles(theme, puedeEliminar: true),
        const SectionTitle('Comunicación'),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Publicar aviso',
          description: 'Un comunicado que todos verán al abrir la app.',
          icon: Icons.campaign_rounded,
          color: context.koru.oro,
          onTap: _publicarAviso,
        ),
        _accionModeracion(theme),
      ],
    );
  }

  /// Consola del equipo KORULAB (superadmins). No son de ningún colegio:
  /// administran todos, sea cual sea su rol (korucol es "estudiante").
  Widget _buildConsolaKorulab(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const PageHeader(
          title: 'Consola KORULAB',
          subtitle: 'Colegios, cursos y cuentas de toda la plataforma.',
        ),
        const SectionTitle('Colegios'),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Colegios y cursos',
          description: 'Crea colegios, sus cursos y nombra administradores.',
          icon: Icons.school_rounded,
          color: context.koru.hoja,
          onTap: _abrirPanelKorulab,
        ),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Cuentas y roles',
          description: 'Las cuentas de cada colegio, por curso.',
          icon: Icons.manage_accounts_rounded,
          color: context.koru.agua,
          onTap: _openRoleManagement,
        ),
        const SectionTitle('Comunicación'),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Publicar aviso',
          description: 'Un comunicado para el colegio que elijas.',
          icon: Icons.campaign_rounded,
          color: context.koru.oro,
          onTap: _publicarAviso,
        ),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Moderación',
          description: _reportesPendientes > 0
              ? 'Reportes por revisar en los colegios.'
              : 'Reportes de chats y Korublog de todos los colegios.',
          icon: Icons.shield_rounded,
          color: context.koru.fuego,
          contador: _reportesPendientes,
          onTap: _abrirModeracion,
        ),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'PQRS',
          description:
              'Las que escalan los profes y las de profes y coordinadores.',
          icon: Icons.inbox_rounded,
          color: context.koru.tierra,
          onTap: _openSupportReview,
        ),
      ],
    );
  }
}
