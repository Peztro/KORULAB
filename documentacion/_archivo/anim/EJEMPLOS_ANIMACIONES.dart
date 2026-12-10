// ════════════════════════════════════════════════════════════════════════════
// 🎬 EJEMPLOS DE USO DE ANIMACIONES EN KORULAB
// ════════════════════════════════════════════════════════════════════════════
//
// Este archivo contiene ejemplos prácticos de cómo usar los nuevos widgets
// animados en diferentes contextos del proyecto KORULAB.
//
// ════════════════════════════════════════════════════════════════════════════

import 'package:flutter/material.dart';
import 'widgets/animated_widgets.dart';

// ════════════════════════════════════════════════════════════════════════════
// EJEMPLO 1: Página de cursos con lista animada
// ════════════════════════════════════════════════════════════════════════════

class CursosConAnimacion extends StatelessWidget {
  const CursosConAnimacion({super.key});

  @override
  Widget build(BuildContext context) {
    final cursos = ['Ecología Básica', 'Cambio Climático', 'Energías Renovables'];
    
    return Scaffold(
      appBar: AppBar(title: const Text('Mis Cursos')),
      body: AnimatedListView(
        itemDelay: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(16),
        items: List.generate(
          cursos.length,
          (index) => AnimatedCard(
            delayDuration: Duration(milliseconds: index * 100),
            onTap: () {
              // Navegar al curso con transición suave
              Navigator.push(
                context,
                SlidePageRoute(
                  builder: (context) => const CursoDetalle(),
                ),
              );
            },
            child: Row(
              children: [
                AnimatedIcon(
                  icon: Icons.book,
                  size: 32,
                  animate: true,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cursos[index],
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Progreso: ${(index + 1) * 30}%',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[400],
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// EJEMPLO 2: Pantalla con transición de página suave
// ════════════════════════════════════════════════════════════════════════════

class CursoDetalle extends StatelessWidget {
  const CursoDetalle({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detalles del Curso')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            AnimatedCard(
              delayDuration: const Duration(milliseconds: 200),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Lecciones disponibles',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: 0.65,
                      minHeight: 8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text('13 de 20 lecciones completadas'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AnimatedCard(
              delayDuration: const Duration(milliseconds: 300),
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('¡Iniciando lección!')),
                );
              },
              child: Center(
                child: Column(
                  children: [
                    const AnimatedIcon(
                      icon: Icons.play_circle,
                      size: 48,
                      animate: true,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Continuar con la lección',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            AnimatedElevatedButton(
              label: 'Volver a inicio',
              onPressed: () => Navigator.pop(context),
              icon: Icons.home,
            ),
          ],
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// EJEMPLO 3: Página de logros con shimmer loading
// ════════════════════════════════════════════════════════════════════════════

class LogrosConAnimacion extends StatefulWidget {
  const LogrosConAnimacion({super.key});

  @override
  State<LogrosConAnimacion> createState() => _LogrosConAnimacionState();
}

class _LogrosConAnimacionState extends State<LogrosConAnimacion> {
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mis Logros')),
      body: _isLoading
          ? _buildLoadingState()
          : _buildLogrosState(),
    );
  }

  Widget _buildLoadingState() {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: 6,
      itemBuilder: (context, index) {
        return ShimmerLoading(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLogrosState() {
    final logros = [
      ('🌱', 'Primer Paso', 'Completa tu primer lección'),
      ('🔥', 'Racha de 7 días', 'Mantén una racha de 7 días'),
      ('🏆', 'Maestro', 'Completa todos los cursos'),
      ('💚', 'Eco Guerrero', 'Suma 1000 puntos'),
    ];

    return AnimatedListView(
      itemDelay: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(16),
      items: List.generate(
        logros.length,
        (index) {
          final (emoji, nombre, descripcion) = logros[index];
          return AnimatedCard(
            delayDuration: Duration(milliseconds: index * 100),
            child: ListTile(
              leading: Text(emoji, style: const TextStyle(fontSize: 32)),
              title: Text(
                nombre,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(descripcion),
              trailing: const Icon(Icons.check_circle),
            ),
          );
        },
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// EJEMPLO 4: Formulario con entrada animada de campos
// ════════════════════════════════════════════════════════════════════════════

class FormularioAnimado extends StatefulWidget {
  const FormularioAnimado({super.key});

  @override
  State<FormularioAnimado> createState() => _FormularioAnimadoState();
}

class _FormularioAnimadoState extends State<FormularioAnimado>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Editar Perfil')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            // Campo de nombre con animación retrasada
            FadeTransition(
              opacity: Tween<double>(begin: 0, end: 1).animate(
                CurvedAnimation(
                  parent: _controller,
                  curve: const Interval(0.0, 0.6),
                ),
              ),
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.2),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: _controller,
                    curve: const Interval(0.0, 0.6),
                  ),
                ),
                child: TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'Nombre completo',
                    prefixIcon: const Icon(Icons.person),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            // Campo de email con animación retrasada más
            FadeTransition(
              opacity: Tween<double>(begin: 0, end: 1).animate(
                CurvedAnimation(
                  parent: _controller,
                  curve: const Interval(0.2, 0.8),
                ),
              ),
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.2),
                  end: Offset.zero,
                ).animate(
                  CurvedAnimation(
                    parent: _controller,
                    curve: const Interval(0.2, 0.8),
                  ),
                ),
                child: TextField(
                  controller: _emailController,
                  decoration: InputDecoration(
                    labelText: 'Correo electrónico',
                    prefixIcon: const Icon(Icons.email),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
            
            // Botón de guardar
            FadeTransition(
              opacity: Tween<double>(begin: 0, end: 1).animate(
                CurvedAnimation(
                  parent: _controller,
                  curve: const Interval(0.4, 1.0),
                ),
              ),
              child: AnimatedElevatedButton(
                label: 'Guardar cambios',
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('¡Cambios guardados!'),
                    ),
                  );
                },
                icon: Icons.save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// EJEMPLO 5: Pantalla de resultados con animación de números
// ════════════════════════════════════════════════════════════════════════════

class ResultadosAnimados extends StatefulWidget {
  const ResultadosAnimados({super.key});

  @override
  State<ResultadosAnimados> createState() => _ResultadosAnimadosState();
}

class _ResultadosAnimadosState extends State<ResultadosAnimados>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Resultados')),
      body: Center(
        child: FadeTransition(
          opacity: _controller,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.5, end: 1.0).animate(
              CurvedAnimation(
                parent: _controller,
                curve: Curves.elasticOut,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        Theme.of(context).colorScheme.primary,
                        Theme.of(context).colorScheme.secondary,
                      ],
                    ),
                  ),
                  child: Center(
                    child: Text(
                      '85%',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  '¡Excelente trabajo!',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                Text(
                  'Completaste el quiz correctamente',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 32),
                AnimatedElevatedButton(
                  label: 'Continuar',
                  onPressed: () => Navigator.pop(context),
                  icon: Icons.arrow_forward,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// NOTAS IMPORTANTES
// ════════════════════════════════════════════════════════════════════════════
//
// 1. IMPORTACIÓN
//    Siempre importa los widgets animados:
//    import 'widgets/animated_widgets.dart';
//
// 2. RENDIMIENTO
//    - Usa AnimatedListView solo cuando tengas pocas tarjetas (< 20)
//    - Para listas largas, considera usar SingleTickerProviderStateMixin
//    - Siempre dispón de los AnimationControllers en el dispose()
//
// 3. TRANSICIONES
//    - FadePageRoute: Desvanecimiento suave
//    - SlidePageRoute: Deslizamiento elegante
//    - Personaliza beginOffset para diferentes direcciones
//
// 4. COMBINACIÓN
//    Puedes combinar múltiples animaciones para efectos más complejos
//
// ════════════════════════════════════════════════════════════════════════════
