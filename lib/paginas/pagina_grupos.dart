import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../servicio_bd.dart';
import '../servicios/servicio_institucion.dart';
import '../tema/tema_korulab.dart';
import '../widgets/boton_inicio.dart';
import '../widgets/ui_koru.dart';

void _aviso(BuildContext context, String texto) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));

Future<void> _copiarCodigo(BuildContext context, Grupo grupo) async {
  final codigo = grupo.codigoLegible;
  if (codigo == null) return;
  await Clipboard.setData(ClipboardData(text: codigo));
  if (context.mounted) _aviso(context, 'Código $codigo copiado.');
}

/// Cursos de un colegio. Por defecto, los del colegio de la sesión; el
/// superadmin la abre con [institucionId] para ver los de otro.
/// Con [puedeAdministrar] se crean y editan cursos (administradores y
/// superadmin); los profes solo los ven y copian los códigos.
class PaginaGrupos extends StatefulWidget {
  const PaginaGrupos({
    super.key,
    this.institucionId,
    this.nombreColegio,
    this.puedeAdministrar = false,
  });

  final int? institucionId;
  final String? nombreColegio;
  final bool puedeAdministrar;

  @override
  State<PaginaGrupos> createState() => _PaginaGruposState();
}

class _PaginaGruposState extends State<PaginaGrupos> {
  late Future<List<Grupo>> _grupos = _cargar();
  bool _verArchivados = false;

  Future<List<Grupo>> _cargar() =>
      ServicioInstitucion.misGrupos(institucion: widget.institucionId);

  void _recargar() => setState(() => _grupos = _cargar());

  Future<void> _crear() async {
    final nombre = await pedirTextoCorto(context, titulo: 'Nuevo curso');
    if (nombre == null || !mounted) return;
    try {
      await ServicioInstitucion.crearGrupo(
        nombre,
        institucion: widget.institucionId,
      );
      _recargar();
    } on StateError catch (e) {
      if (mounted) _aviso(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: ValueListenableBuilder<String?>(
          valueListenable: ServicioInstitucion.nombre,
          builder: (_, nombre, _) {
            final colegio = widget.nombreColegio ?? nombre;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Cursos'),
                if (colegio != null)
                  Text(colegio, style: theme.textTheme.bodySmall),
              ],
            );
          },
        ),
        actions: const [BotonInicio()],
      ),
      floatingActionButton: widget.puedeAdministrar
          ? FloatingActionButton.extended(
              onPressed: _crear,
              icon: const Icon(Icons.group_add_rounded),
              label: const Text('Nuevo curso'),
            )
          : null,
      body: FutureBuilder<List<Grupo>>(
        future: _grupos,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton.icon(
                onPressed: _recargar,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('No se pudieron cargar. Reintentar'),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final todos = snapshot.data!;
          final archivados = todos.where((g) => !g.activo).length;
          final grupos = todos
              .where((g) => g.activo || _verArchivados)
              .toList();
          return RefreshIndicator(
            onRefresh: () async => _recargar(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                Text(
                  'Comparte el código de cada curso con sus estudiantes: lo '
                  'escriben al crear su cuenta y quedan en el curso.'
                  '${widget.puedeAdministrar ? '' : ' Los cursos los crea el administrador del colegio.'}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                if (grupos.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: Text('Aún no hay cursos.')),
                  ),
                for (final grupo in grupos)
                  _TarjetaGrupo(
                    grupo: grupo,
                    onAbrir: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PaginaGrupo(
                            grupo: grupo,
                            institucionId: widget.institucionId,
                            puedeAdministrar: widget.puedeAdministrar,
                          ),
                        ),
                      );
                      _recargar();
                    },
                  ),
                if (archivados > 0)
                  TextButton(
                    onPressed: () =>
                        setState(() => _verArchivados = !_verArchivados),
                    child: Text(
                      _verArchivados
                          ? 'Ocultar archivados'
                          : 'Ver archivados ($archivados)',
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TarjetaGrupo extends StatelessWidget {
  const _TarjetaGrupo({required this.grupo, required this.onAbrir});

  final Grupo grupo;
  final VoidCallback onAbrir;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        onTap: onAbrir,
        leading: IconTile(
          icon: grupo.activo ? Icons.groups_rounded : Icons.archive_rounded,
          color: grupo.activo ? context.koru.hoja : context.koru.tierra,
          size: 44,
        ),
        title: Text(
          grupo.nombre,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          [
            '${grupo.estudiantes} '
                '${grupo.estudiantes == 1 ? 'estudiante' : 'estudiantes'}',
            if (grupo.soyMiembro) 'eres profe del curso',
            if (!grupo.activo) 'archivado',
          ].join(' · '),
        ),
        trailing: grupo.activo && grupo.codigo != null
            ? ActionChip(
                avatar: const Icon(Icons.copy_rounded, size: 16),
                label: Text(
                  grupo.codigoLegible!,
                  style: const TextStyle(
                    fontFeatures: [FontFeature.tabularFigures()],
                    letterSpacing: 1,
                  ),
                ),
                onPressed: () => _copiarCodigo(context, grupo),
              )
            : const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

/// Detalle de un curso: código, personas y, para quien administra, opciones.
class PaginaGrupo extends StatefulWidget {
  const PaginaGrupo({
    super.key,
    required this.grupo,
    this.institucionId,
    this.puedeAdministrar = false,
  });

  final Grupo grupo;
  final int? institucionId;
  final bool puedeAdministrar;

  @override
  State<PaginaGrupo> createState() => _PaginaGrupoState();
}

class _PaginaGrupoState extends State<PaginaGrupo> {
  late Grupo _grupo = widget.grupo;
  late Future<List<MiembroGrupo>> _miembros = ServicioInstitucion.miembros(
    widget.grupo.id,
  );

  Future<void> _refrescar() async {
    final grupos = await ServicioInstitucion.misGrupos(
      institucion: widget.institucionId,
    );
    if (!mounted) return;
    setState(() {
      _grupo = grupos.firstWhere(
        (g) => g.id == _grupo.id,
        orElse: () => _grupo,
      );
      _miembros = ServicioInstitucion.miembros(_grupo.id);
    });
  }

  Future<void> _ejecutar(Future<void> Function() accion) async {
    try {
      await accion();
      await _refrescar();
    } on StateError catch (e) {
      if (mounted) _aviso(context, e.message);
    } catch (_) {
      if (mounted) _aviso(context, 'No se pudo guardar. Revisa tu conexión.');
    }
  }

  Future<void> _renombrar() async {
    final nombre = await pedirTextoCorto(
      context,
      titulo: 'Cambiar nombre',
      inicial: _grupo.nombre,
    );
    if (nombre == null) return;
    await _ejecutar(
      () => ServicioInstitucion.editarGrupo(_grupo.id, nombre: nombre),
    );
  }

  Future<void> _codigoNuevo() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Cambiar el código?'),
        content: const Text(
          'El código actual dejará de funcionar. Quienes ya están en el curso '
          'siguen en él. Úsalo si el código llegó a quien no debía.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cambiar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _ejecutar(
      () => ServicioInstitucion.editarGrupo(_grupo.id, codigoNuevo: true),
    );
  }

  Future<void> _agregarPersona() async {
    final usuario = await pedirTextoCorto(
      context,
      titulo: 'Agregar al curso',
      etiqueta: '@usuario',
      ayuda: 'Un profe o estudiante del colegio.',
    );
    if (usuario == null) return;
    await _ejecutar(
      () => ServicioInstitucion.cambiarMiembro(
        _grupo.id,
        DBService.normalizeUsername(usuario),
        agregar: true,
      ),
    );
  }

  Future<void> _quitar(MiembroGrupo m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('¿Quitar a ${m.nombreVisible} del curso?'),
        content: const Text(
          'Sigue en el colegio con su cuenta y su progreso; solo sale de '
          'este curso.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _ejecutar(
      () => ServicioInstitucion.cambiarMiembro(
        _grupo.id,
        m.username,
        agregar: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_grupo.nombre),
        actions: [
          if (widget.puedeAdministrar)
            PopupMenuButton<String>(
              onSelected: (opcion) => switch (opcion) {
                'nombre' => _renombrar(),
                'codigo' => _codigoNuevo(),
                'archivar' => _ejecutar(
                  () => ServicioInstitucion.editarGrupo(
                    _grupo.id,
                    activo: !_grupo.activo,
                  ),
                ),
                _ => null,
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'nombre',
                  child: Text('Cambiar nombre'),
                ),
                if (_grupo.activo)
                  const PopupMenuItem(
                    value: 'codigo',
                    child: Text('Generar código nuevo'),
                  ),
                PopupMenuItem(
                  value: 'archivar',
                  child: Text(_grupo.activo ? 'Archivar curso' : 'Reactivar'),
                ),
              ],
            ),
        ],
      ),
      floatingActionButton: widget.puedeAdministrar
          ? FloatingActionButton.extended(
              onPressed: _agregarPersona,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Agregar'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (_grupo.activo && _grupo.codigo != null)
            Card(
              color: theme.colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      'Código para unirse',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      _grupo.codigoLegible!,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: () => _copiarCodigo(context, _grupo),
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Copiar'),
                    ),
                  ],
                ),
              ),
            )
          else if (!_grupo.activo)
            const Card(
              child: ListTile(
                leading: Icon(Icons.archive_rounded),
                title: Text('Curso archivado'),
                subtitle: Text(
                  'Nadie nuevo puede unirse. Reactívalo desde el menú.',
                ),
              ),
            ),
          const SizedBox(height: 12),
          FutureBuilder<List<MiembroGrupo>>(
            future: _miembros,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('No se pudieron cargar las personas.');
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final miembros = snapshot.data!;
              final profes = miembros
                  .where((m) => m.rol != DBService.roleStudent)
                  .toList();
              final estudiantes = miembros
                  .where((m) => m.rol == DBService.roleStudent)
                  .toList();
              Widget fila(MiembroGrupo m) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: KoruAvatar(
                  image: m.foto == null ? null : NetworkImage(m.foto!),
                  name: m.nombreVisible,
                ),
                title: Text(m.nombreVisible),
                subtitle: Text('@${m.username}'),
                trailing: widget.puedeAdministrar
                    ? IconButton(
                        tooltip: 'Quitar del curso',
                        icon: const Icon(Icons.person_remove_rounded),
                        onPressed: () => _quitar(m),
                      )
                    : null,
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Profes (${profes.length})',
                    style: theme.textTheme.titleMedium,
                  ),
                  for (final m in profes) fila(m),
                  const SizedBox(height: 16),
                  Text(
                    'Estudiantes (${estudiantes.length})',
                    style: theme.textTheme.titleMedium,
                  ),
                  if (estudiantes.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'Aún no hay estudiantes. Comparte el código del curso.',
                      ),
                    ),
                  for (final m in estudiantes) fila(m),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Pide un texto corto (nombre de un curso o colegio, o un @usuario).
Future<String?> pedirTextoCorto(
  BuildContext context, {
  required String titulo,
  String inicial = '',
  String etiqueta = 'Nombre del curso',
  String ayuda = 'Por ejemplo: 7°A 2027',
  int largoMaximo = 40,
}) {
  final controlador = TextEditingController(text: inicial);
  return showDialog<String>(
    context: context,
    builder: (context) {
      void listo() {
        final texto = controlador.text.trim();
        if (texto.isNotEmpty) Navigator.pop(context, texto);
      }

      return AlertDialog(
        title: Text(titulo),
        content: TextField(
          controller: controlador,
          autofocus: true,
          maxLength: largoMaximo,
          decoration: InputDecoration(labelText: etiqueta, helperText: ayuda),
          onSubmitted: (_) => listo(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(onPressed: listo, child: const Text('Guardar')),
        ],
      );
    },
  ).whenComplete(controlador.dispose);
}

/// Se muestra al entrar si la cuenta aún no pertenece a ninguna
/// institución: hay que escribir el código del grupo (o cerrar sesión).
class PaginaUnirseGrupo extends StatefulWidget {
  const PaginaUnirseGrupo({super.key});

  @override
  State<PaginaUnirseGrupo> createState() => _PaginaUnirseGrupoState();
}

class _PaginaUnirseGrupoState extends State<PaginaUnirseGrupo> {
  final _codigo = TextEditingController();
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _unirme() async {
    if (ServicioInstitucion.normalizarCodigo(_codigo.text).length != 8) {
      setState(() => _error = 'El código tiene 8 letras y números.');
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      final grupo = await ServicioInstitucion.unirme(_codigo.text);
      if (!mounted) return;
      _aviso(context, '¡Listo! Ya estás en $grupo.');
      Navigator.of(context).pop(true);
    } on StateError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Revisa tu conexión.');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _cerrarSesion() async {
    final navigator = Navigator.of(context);
    await DBService.logout();
    navigator.pushNamedAndRemoveUntil('/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Únete a tu grupo'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Icon(Icons.groups_rounded, size: 72, color: context.koru.hoja),
            const SizedBox(height: 16),
            Text(
              'Escribe el código de tu grupo',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Te lo da tu profe. Así entras a tu colegio y a tu curso.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _codigo,
              enabled: !_enviando,
              textCapitalization: TextCapitalization.characters,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: 3),
              decoration: InputDecoration(
                hintText: 'ABCD-EF23',
                errorText: _error,
              ),
              onSubmitted: (_) => _unirme(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _enviando ? null : _unirme,
              child: _enviando
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Unirme'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _enviando ? null : _cerrarSesion,
              child: const Text('Cerrar sesión'),
            ),
          ],
        ),
      ),
    );
  }
}
