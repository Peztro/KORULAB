import 'package:material_ui/material_ui.dart';

import '../servicios/servicio_institucion.dart';
import '../tema/tema_korulab.dart';
import '../widgets/ui_koru.dart';
import 'pagina_grupos.dart' show pedirTextoCorto;

/// Lo primero que ve un estudiante con varios cursos: en cuál trabaja hoy.
/// También sirve para unirse a otro curso con su código.
///
/// Devuelve el curso elegido. Con [obligatorio] no se puede cerrar sin
/// elegir (al entrar a la app).
class PaginaElegirCurso extends StatefulWidget {
  const PaginaElegirCurso({
    super.key,
    required this.username,
    this.obligatorio = false,
  });

  final String username;
  final bool obligatorio;

  @override
  State<PaginaElegirCurso> createState() => _PaginaElegirCursoState();
}

class _PaginaElegirCursoState extends State<PaginaElegirCurso> {
  List<Grupo>? _cursos;
  String? _error;
  bool _uniendo = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final cursos = await ServicioInstitucion.misCursos();
      if (!mounted) return;
      setState(() {
        _cursos = cursos;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'No se pudieron cargar tus cursos.');
    }
  }

  Future<void> _elegir(Grupo curso) async {
    await ServicioInstitucion.elegirCurso(widget.username, curso);
    if (mounted) Navigator.pop(context, curso);
  }

  Future<void> _unirme() async {
    final codigo = await pedirTextoCorto(
      context,
      titulo: 'Unirme a otro curso',
      etiqueta: 'Código del curso',
      ayuda: 'Te lo da tu profe. Por ejemplo: ABCD-EF23',
      largoMaximo: 9,
    );
    if (codigo == null || codigo.trim().isEmpty || !mounted) return;
    setState(() => _uniendo = true);
    try {
      final nombre = await ServicioInstitucion.unirme(codigo);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Te uniste a $nombre.')));
      await _cargar();
    } on StateError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _uniendo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final koru = context.koru;
    final actual = ServicioInstitucion.cursoActual.value;
    final cursos = _cursos;
    return PopScope(
      canPop: !widget.obligatorio,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.obligatorio,
          title: const Text('Mis cursos'),
        ),
        body: _error != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _cargar,
                      child: const Text('Reintentar'),
                    ),
                  ],
                ),
              )
            : cursos == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  PageHeader(
                    title: '¿En qué curso entras hoy?',
                    subtitle: cursos.isEmpty
                        ? 'Aún no estás en ningún curso. Únete con el código '
                              'que te dio tu profe.'
                        : 'Verás las tareas y el ranking de ese curso, y tus '
                              'PQRS llegarán a sus profes.',
                  ),
                  for (final curso in cursos)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: FeatureCard(
                        title: curso.nombre,
                        subtitle: curso.id == actual?.id
                            ? 'Donde estabas la última vez'
                            : curso.estudiantes == 1
                            ? '1 estudiante'
                            : '${curso.estudiantes} estudiantes',
                        icon: Icons.groups_rounded,
                        color: curso.id == actual?.id ? koru.hoja : koru.agua,
                        onTap: () => _elegir(curso),
                      ),
                    ),
                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    onPressed: _uniendo ? null : _unirme,
                    icon: _uniendo
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.group_add_rounded),
                    label: const Text('Unirme a otro curso'),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Puedes cambiar de curso cuando quieras desde la '
                    'pantalla de inicio.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
