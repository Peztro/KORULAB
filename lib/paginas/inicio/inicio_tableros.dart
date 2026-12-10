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
        const SizedBox(height: 16),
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
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FeatureCard(
        title: title,
        subtitle: description,
        icon: icon,
        color: color ?? context.koru.hoja,
        onTap: onTap,
      ),
    );
  }

  Widget _buildTeacherDashboard(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        PageHeader(
          title: '$_greeting, profe $_currentDisplayName',
          subtitle:
              'Crea unidades, comparte contenido y acompaña el avance de tus estudiantes.',
        ),
        _avisoReciente(),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Agregar unidad a Ruta Eko',
          description: 'Publica una nueva unidad con actividades.',
          icon: Icons.add_road,
          onTap: _openCreateCourse,
        ),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Agregar lección a Ruta Eko',
          description: 'Publica una lección suelta en el sendero.',
          icon: Icons.library_add_rounded,
          color: context.koru.tierra,
          onTap: _openCreateLesson,
        ),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Agregar contenido a Ekonsejos',
          description: 'Publica una nota o lección en Ekonsejos.',
          icon: Icons.post_add,
          color: context.koru.agua,
          onTap: _openCreateKorucolContent,
        ),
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
          title: 'Panel de cursos',
          description:
              'Avance por estudiante y preguntas que más falla el grupo.',
          icon: Icons.insights_rounded,
          color: context.koru.hoja,
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const PaginaPanelCursos())),
        ),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Perfiles de estudiantes',
          description: 'Consulta sus perfiles y progreso de aprendizaje.',
          icon: Icons.groups_outlined,
          color: context.koru.oro,
          onTap: _openStudentProfiles,
        ),
      ],
    );
  }

  Widget _buildAdminDashboard(ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const PageHeader(
          title: 'Consola de administración',
          subtitle:
              'Gestiona las solicitudes de soporte y los roles de las cuentas.',
        ),
        _avisoReciente(),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Publicar aviso para todos',
          description: 'Un comunicado que verá cada usuario al abrir la app.',
          icon: Icons.campaign_rounded,
          color: context.koru.oro,
          onTap: _publicarAviso,
        ),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Consultar PQRS',
          description:
              'Revisa las solicitudes recibidas y actualiza su estado.',
          icon: Icons.inbox_outlined,
          onTap: _openSupportReview,
        ),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Administrar roles',
          description:
              'Asigna los roles de administrador, profesor o estudiante.',
          icon: Icons.manage_accounts_outlined,
          color: context.koru.agua,
          onTap: _openRoleManagement,
        ),
        _buildRoleDashboardAction(
          theme: theme,
          title: 'Gestionar perfiles de estudiantes',
          description: 'Consulta progreso y elimina cuentas de estudiantes.',
          icon: Icons.groups_outlined,
          color: context.koru.oro,
          onTap: _openStudentProfiles,
        ),
      ],
    );
  }
}
