import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../servicio_bd.dart';
import '../servicios/servicio_institucion.dart';
import '../tema/tema_korulab.dart';
import '../widgets/boton_inicio.dart';
import '../widgets/ui_koru.dart';
import 'pagina_grupos.dart';

void _aviso(BuildContext context, String texto) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));

String _legible(String codigo) => codigo.length == 8
    ? '${codigo.substring(0, 4)}-${codigo.substring(4)}'
    : codigo;

/// Panel KORULAB (solo superadmin): todos los colegios, crear colegios y
/// entrar a cada uno para ver sus cursos y nombrar a sus administradores.
class PaginaPanelKorulab extends StatefulWidget {
  const PaginaPanelKorulab({super.key});

  @override
  State<PaginaPanelKorulab> createState() => _PaginaPanelKorulabState();
}

class _PaginaPanelKorulabState extends State<PaginaPanelKorulab> {
  late Future<List<ColegioResumen>> _colegios = ServicioInstitucion.colegios();

  void _recargar() =>
      setState(() => _colegios = ServicioInstitucion.colegios());

  Future<void> _crearColegio() async {
    final nombre = await pedirTextoCorto(
      context,
      titulo: 'Nuevo colegio',
      etiqueta: 'Nombre del colegio',
      ayuda: 'Como lo verán sus profes y estudiantes.',
      largoMaximo: 80,
    );
    if (nombre == null || !mounted) return;
    try {
      final nuevo = await ServicioInstitucion.crearColegio(nombre);
      if (!mounted) return;
      _recargar();
      await showDialog<void>(
        context: context,
        builder: (context) =>
            _CodigoCoordinacionDialog(colegio: nombre, codigo: nuevo.codigo),
      );
    } on StateError catch (e) {
      if (mounted) _aviso(context, e.message);
    } catch (_) {
      if (mounted) _aviso(context, 'No se pudo crear. Revisa tu conexión.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel KORULAB'),
        actions: const [BotonInicio()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _crearColegio,
        icon: const Icon(Icons.add_business_rounded),
        label: const Text('Nuevo colegio'),
      ),
      body: FutureBuilder<List<ColegioResumen>>(
        future: _colegios,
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
          final colegios = snapshot.data!;
          return RefreshIndicator(
            onRefresh: () async => _recargar(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                Text(
                  'Crea cada colegio y sus cursos. Al crear un colegio recibes '
                  'el código de "Coordinación": con él, el coordinador crea su '
                  'cuenta y luego lo nombras administrador.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                for (final colegio in colegios)
                  Card(
                    child: ListTile(
                      leading: IconTile(
                        icon: Icons.school_rounded,
                        color: context.koru.agua,
                        size: 44,
                      ),
                      title: Text(
                        colegio.nombre,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        '${colegio.cursos} cursos · '
                        '${colegio.estudiantes} estudiantes · '
                        '${colegio.profes} profes · '
                        '${colegio.administradores} admin.',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PaginaColegio(colegio: colegio),
                          ),
                        );
                        _recargar();
                      },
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

class _CodigoCoordinacionDialog extends StatelessWidget {
  const _CodigoCoordinacionDialog({
    required this.colegio,
    required this.codigo,
  });

  final String colegio;
  final String codigo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      icon: Icon(Icons.school_rounded, color: context.koru.agua),
      title: Text('$colegio está listo'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Entrégale este código al coordinador. Con él crea su cuenta y '
            'después lo nombras administrador desde el colegio.',
          ),
          const SizedBox(height: 16),
          SelectableText(
            _legible(codigo),
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w900,
              letterSpacing: 3,
            ),
          ),
        ],
      ),
      actions: [
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: _legible(codigo)));
            if (context.mounted) _aviso(context, 'Código copiado.');
          },
          icon: const Icon(Icons.copy_rounded),
          label: const Text('Copiar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Listo'),
        ),
      ],
    );
  }
}

/// Un colegio visto por el superadmin: nombre, administradores y cursos.
class PaginaColegio extends StatefulWidget {
  const PaginaColegio({super.key, required this.colegio});

  final ColegioResumen colegio;

  @override
  State<PaginaColegio> createState() => _PaginaColegioState();
}

class _PaginaColegioState extends State<PaginaColegio> {
  late String _nombre = widget.colegio.nombre;
  late Future<List<MiembroGrupo>> _admins = _cargarAdmins();

  Future<List<MiembroGrupo>> _cargarAdmins() =>
      ServicioInstitucion.administradores(widget.colegio.id);

  Future<void> _ejecutar(Future<void> Function() accion) async {
    try {
      await accion();
      if (mounted) setState(() => _admins = _cargarAdmins());
    } on StateError catch (e) {
      if (mounted) _aviso(context, e.message);
    } catch (_) {
      if (mounted) _aviso(context, 'No se pudo guardar. Revisa tu conexión.');
    }
  }

  Future<void> _renombrar() async {
    final nombre = await pedirTextoCorto(
      context,
      titulo: 'Nombre del colegio',
      inicial: _nombre,
      etiqueta: 'Nombre del colegio',
      ayuda: '',
      largoMaximo: 80,
    );
    if (nombre == null) return;
    await _ejecutar(() async {
      await ServicioInstitucion.renombrarColegio(widget.colegio.id, nombre);
      if (mounted) setState(() => _nombre = nombre);
    });
  }

  Future<void> _nombrarAdmin() async {
    final usuario = await pedirTextoCorto(
      context,
      titulo: 'Nombrar administrador',
      etiqueta: '@usuario',
      ayuda: 'Debe tener cuenta en este colegio.',
    );
    if (usuario == null) return;
    await _ejecutar(
      () => ServicioInstitucion.nombrarAdministrador(
        widget.colegio.id,
        DBService.normalizeUsername(usuario),
        administrador: true,
      ),
    );
  }

  Future<void> _quitarAdmin(MiembroGrupo m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('¿Quitarle el cargo a ${m.nombreVisible}?'),
        content: const Text('Sigue en el colegio, como profe.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Quitar cargo'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _ejecutar(
      () => ServicioInstitucion.nombrarAdministrador(
        widget.colegio.id,
        m.username,
        administrador: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_nombre),
        actions: [
          IconButton(
            tooltip: 'Cambiar nombre',
            icon: const Icon(Icons.edit_rounded),
            onPressed: _renombrar,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: IconTile(
                icon: Icons.groups_rounded,
                color: context.koru.hoja,
                size: 44,
              ),
              title: const Text('Cursos'),
              subtitle: const Text('Crear cursos, ver códigos y personas'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PaginaGrupos(
                    institucionId: widget.colegio.id,
                    nombreColegio: _nombre,
                    puedeAdministrar: true,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Administradores',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              TextButton.icon(
                onPressed: _nombrarAdmin,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Nombrar'),
              ),
            ],
          ),
          FutureBuilder<List<MiembroGrupo>>(
            future: _admins,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('No se pudieron cargar.');
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final admins = snapshot.data!;
              if (admins.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Aún no tiene. Cuando el coordinador cree su cuenta con '
                    'el código de "Coordinación", nómbralo aquí.',
                  ),
                );
              }
              return Column(
                children: [
                  for (final m in admins)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: KoruAvatar(
                        image: m.foto == null ? null : NetworkImage(m.foto!),
                        name: m.nombreVisible,
                      ),
                      title: Text(m.nombreVisible),
                      subtitle: Text('@${m.username}'),
                      trailing: IconButton(
                        tooltip: 'Quitar cargo',
                        icon: const Icon(Icons.person_remove_rounded),
                        onPressed: () => _quitarAdmin(m),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
