part of '../pagina_inicio.dart';

/// Pestañas Ekonsejos (notas de Korucol) y Korublog (espacios de
/// discusión: crear, editar, fijar y borrar).
extension _KorublogInicio on _HomePageState {
  Widget _buildKorucolSection(ThemeData theme) {
    final koru = context.koru;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(
            title: 'Ekonsejos',
            subtitle:
                'Ideas y consejos prácticos para cuidar el planeta en casa y en tu comunidad.',
          ),
          const SectionTitle('Contenido destacado'),
          _buildInfoCard(
            theme,
            'Cómo cuidar el agua',
            icon: Icons.water_drop_rounded,
            color: koru.agua,
            'Acciones sencillas para gastar menos agua cada día.',
            'Cierra el grifo mientras te cepillas los dientes o enjabonas los platos.\n\nPrefiere duchas cortas y reutiliza el agua limpia que dejas correr mientras se calienta para regar las plantas.\n\nRevisa si hay fugas: una llave que gotea puede desperdiciar muchos litros con el tiempo.',
          ),
          _buildInfoCard(
            theme,
            'Ahorro de energía',
            icon: Icons.bolt_rounded,
            color: koru.oro,
            'Reduce el consumo eléctrico sin complicar tu rutina.',
            'Aprovecha la luz natural y apaga las luces al salir de una habitación.\n\nDesconecta cargadores y aparatos que no estés usando; algunos siguen consumiendo energía en espera.\n\nCuando puedas, lava con cargas completas y seca la ropa al aire libre.',
          ),
          _buildInfoCard(
            theme,
            'Reciclaje creativo',
            icon: Icons.recycling_rounded,
            color: koru.hoja,
            'Reutiliza materiales antes de convertirlos en residuos.',
            'Usa frascos limpios para guardar alimentos u organizar objetos pequeños.\n\nConvierte cajas de cartón en organizadores y transforma una camiseta vieja en una bolsa reutilizable.\n\nAntes de reciclar, separa los materiales y sigue las normas de recolección de tu localidad. Pilas y electrónicos deben llevarse a puntos especiales.',
          ),
          ..._korucolNotes.map((note) => _buildKorucolNoteCard(theme, note)),
        ],
      ),
    );
  }

  Widget _buildKorucolNoteCard(ThemeData theme, Map<String, dynamic> note) {
    final author = note['teacher_name'] ?? 'Profesor';
    final card = _buildInfoCard(
      theme,
      note['title'] as String,
      icon: Icons.school_rounded,
      color: context.koru.tierra,
      '${note['summary']}\nPor $author',
      note['content'] as String,
    );
    if (note['can_manage'] != true) return card;
    return Stack(
      children: [
        card,
        Positioned(
          top: 0,
          right: 36,
          child: TeacherLessonMenu(
            lesson: note,
            username: _currentUsername,
            onChanged: _loadKorucolNotes,
          ),
        ),
      ],
    );
  }

  Widget _buildKorublogSection(ThemeData theme) {
    return RefreshIndicator(
      onRefresh: _loadDiscussionSpaces,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const PageHeader(
            title: 'Korublog',
            subtitle: 'Lecturas, historias y noticias del mundo Korulab.',
          ),
          if (ServicioInstitucion.esSuperadmin) ...[
            // El equipo KORULAB elige de qué colegio ve el Korublog.
            DropdownButtonFormField<int>(
              key: ValueKey(_colegiosKorublog.length),
              initialValue: _colegioKorublog,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Korublog del colegio',
                prefixIcon: Icon(Icons.school_rounded),
              ),
              items: [
                for (final c in _colegiosKorublog)
                  DropdownMenuItem(value: c.id, child: Text(c.nombre)),
              ],
              onChanged: _cambiarColegioKorublog,
            ),
            const SizedBox(height: 8),
          ],
          SectionTitle(
            'Discusiones',
            trailing: FilledButton.icon(
              onPressed: _showCreateDiscussionDialog,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('Nueva'),
            ),
          ),
          // Las publicaciones de personas que bloqueaste no se ven.
          ValueListenableBuilder<Set<String>>(
            valueListenable: ServicioSeguridad.bloqueados,
            builder: (context, bloqueados, _) => Column(
              children: [
                for (final space in _discussionSpaces)
                  if (!bloqueados.contains(
                    DBService.normalizeUsername(space.authorHandle),
                  ))
                    _buildDiscussionCard(theme, space),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editDiscussionSpace(DiscussionSpace space) async {
    if (space.id == null) return;
    final titleController = TextEditingController(text: space.title);
    final descriptionController = TextEditingController(
      text: space.description,
    );
    final result = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Editar publicación'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Título'),
            ),
            TextField(
              controller: descriptionController,
              maxLength: 180,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Descripción'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final title = titleController.text.trim();
              final description = descriptionController.text.trim();
              if (title.isEmpty || description.isEmpty) return;
              Navigator.pop(dialogContext, [title, description]);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (!mounted || result == null) return;

    final updated = await DBService.updateDiscussionSpace(
      discussionId: space.id!,
      requesterUsername: _currentUsername,
      title: result[0],
      description: result[1],
    );
    if (!mounted) return;
    if (!updated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No tienes permiso para editar esta publicación.'),
        ),
      );
      return;
    }
    await _loadDiscussionSpaces();
  }

  Future<void> _deleteDiscussionSpace(DiscussionSpace space) async {
    if (space.id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar publicación'),
        content: const Text(
          'También se eliminarán sus comentarios. ¿Continuar?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final deleted = await DBService.deleteDiscussionSpace(
      discussionId: space.id!,
      requesterUsername: _currentUsername,
    );
    if (!mounted) return;
    if (!deleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No tienes permiso para eliminar esta publicación.'),
        ),
      );
      return;
    }
    await _loadDiscussionSpaces();
  }

  Future<void> _toggleDiscussionPin(DiscussionSpace space) async {
    if (space.id == null || !_moderaKorublog) return;
    try {
      final updated = await DBService.setDiscussionPinned(
        adminUsername: _currentUsername,
        discussionId: space.id!,
        isPinned: !space.isPinned,
      );
      if (!mounted) return;
      if (!updated) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo fijar la discusión.')),
        );
        return;
      }
      await _loadDiscussionSpaces();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            space.isPinned
                ? 'Discusión desfijada.'
                : 'Discusión fijada en Korublog.',
          ),
        ),
      );
    } catch (error) {
      debugPrint('No se pudo cambiar el fijado de la discusión: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo actualizar la discusión.')),
      );
    }
  }

  Widget _buildDiscussionCard(ThemeData theme, DiscussionSpace space) {
    final canManage =
        _moderaKorublog ||
        _isTeacher ||
        DBService.normalizeUsername(space.authorHandle) == _currentUsername;
    final muted = theme.colorScheme.onSurfaceVariant;
    final replies = space.replies.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: InkWell(
          onTap: () => _openDiscussion(space),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => openPublicProfile(
                        context,
                        handle: space.authorHandle,
                        name: space.author,
                        photo: space.authorPhoto,
                      ),
                      child: Semantics(
                        button: true,
                        label: 'Ver perfil de ${space.author}',
                        excludeSemantics: true,
                        child: KoruAvatar(
                          image: space.authorPhoto?.provider,
                          name: space.author,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  space.author,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              RoleBadge(space.authorRole),
                            ],
                          ),
                          if (space.authorHandle.isNotEmpty)
                            Text(
                              '@${space.authorHandle}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (space.isPinned)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Tooltip(
                          message: 'Fijada',
                          child: Icon(
                            Icons.push_pin_rounded,
                            size: 18,
                            color: context.koru.oro,
                          ),
                        ),
                      ),
                    if (canManage)
                      PopupMenuButton<String>(
                        tooltip: 'Administrar publicación',
                        icon: Icon(Icons.more_horiz_rounded, color: muted),
                        onSelected: (action) {
                          if (action == 'pin') _toggleDiscussionPin(space);
                          if (action == 'edit') _editDiscussionSpace(space);
                          if (action == 'delete') _deleteDiscussionSpace(space);
                        },
                        itemBuilder: (_) => [
                          if (_moderaKorublog)
                            PopupMenuItem(
                              value: 'pin',
                              child: Text(
                                space.isPinned
                                    ? 'Desfijar discusión'
                                    : 'Fijar discusión',
                              ),
                            ),
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Editar'),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Eliminar'),
                          ),
                        ],
                      )
                    else
                      const SizedBox(width: 8),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 12),
                      Text(
                        space.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        space.description,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                            color: muted,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            replies == 1
                                ? '1 respuesta'
                                : '$replies respuestas',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: muted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'Abrir',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            color: theme.colorScheme.primary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showCreateDiscussionDialog() async {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    final result = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Crear espacio de discusión'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              autofocus: true,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Título',
                hintText: 'Ej. Huertos en casa',
              ),
            ),
            TextField(
              controller: descriptionController,
              maxLength: 180,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Descripción',
                hintText: '¿Sobre qué quieres conversar?',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              final title = titleController.text.trim();
              final description = descriptionController.text.trim();
              if (title.isEmpty || description.isEmpty) return;
              Navigator.pop(dialogContext, [title, description]);
            },
            child: const Text('Publicar'),
          ),
        ],
      ),
    );
    if (!mounted || result == null) return;
    var wasSaved = false;
    try {
      await DBService.createDiscussionSpace(
        title: result[0],
        description: result[1],
        author: _currentDisplayName,
        authorHandle: _currentUsername,
        institucion: ServicioInstitucion.esSuperadmin ? _colegioKorublog : null,
      );
      wasSaved = true;
      await _loadDiscussionSpaces();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Publicación creada.')));
      }
    } catch (_) {
      if (!mounted) return;
      if (wasSaved) {
        try {
          await _loadDiscussionSpaces();
        } catch (_) {}
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            wasSaved
                ? 'La publicación se guardó, pero no se pudo actualizar la lista.'
                : 'No se pudo publicar. Comprueba los datos e inténtalo de nuevo.',
          ),
        ),
      );
    }
  }

  Future<void> _openDiscussion(DiscussionSpace space) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DiscussionPage(
          space: space,
          username: _currentUsername,
          displayName: _currentDisplayName,
          userRole: _userRole,
          authorPhoto: _profilePhoto,
          isAdmin: _moderaKorublog,
          isTeacher: _isTeacher,
        ),
      ),
    );
    if (mounted) await _loadDiscussionSpaces();
  }

  Widget _buildInfoCard(
    ThemeData theme,
    String title,
    String subtitle,
    String details, {
    required IconData icon,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FeatureCard(
        title: title,
        subtitle: subtitle,
        icon: icon,
        color: color,
        onTap: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (sheetContext) => DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.6,
            maxChildSize: 0.92,
            builder: (context, controller) => ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              children: [
                Row(
                  children: [
                    IconTile(icon: icon, color: color, size: 44),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(title, style: theme.textTheme.titleLarge),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(details, style: theme.textTheme.bodyLarge),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
