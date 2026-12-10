# 💻 Ejemplos Completos y Listos para Copiar

## 🎬 1. Pantalla de Inicio Mejorada

```dart
import 'package:flutter/material.dart';
import '../widgets/advanced_animations.dart';
import '../widgets/custom_icons.dart';

class ImprovedHomePage extends StatelessWidget {
  const ImprovedHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Korulab'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Encabezado con saludo
            FadeInScale(
              child: Text(
                'Hola, Estudiante',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            const SizedBox(height: 24),

            // Tarjetas de cursos
            FadeInScale(
              delayMilliseconds: 100,
              child: Text(
                'Mis Cursos',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 12),

            // Tarjeta 1: Lecciones
            FluidCard(
              onTap: () {},
              gradient: LinearGradient(
                colors: [Colors.blue[400]!, Colors.blue[600]!],
              ),
              child: Row(
                children: [
                  AnimatedBookIcon(size: 56, color: Colors.white),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Lecciones',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        FluidProgressBar(
                          value: 0.67,
                          progressColor: Colors.white,
                          backgroundColor: Colors.white30,
                          showLabel: false,
                          height: 6,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '2 de 3 completadas',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Tarjeta 2: Juegos
            FluidCard(
              onTap: () {},
              gradient: LinearGradient(
                colors: [Colors.purple[400]!, Colors.purple[600]!],
              ),
              child: Row(
                children: [
                  AnimatedPuzzleIcon(size: 56, color: Colors.white),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Juegos',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        FluidProgressBar(
                          value: 0.33,
                          progressColor: Colors.white,
                          backgroundColor: Colors.white30,
                          showLabel: false,
                          height: 6,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '1 de 3 completados',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Sección de logros
            FadeInScale(
              delayMilliseconds: 200,
              child: Text(
                'Logros Recientes',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 12),

            // Logro destacado
            PulseAnimation(
              glowColor: Colors.amber,
              child: FluidCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    AnimatedStarIcon(size: 64, color: Colors.amber),
                    const SizedBox(height: 16),
                    const Text(
                      '¡Lección Completada!',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    AnimatedCounter(
                      value: 100,
                      suffix: ' puntos',
                      textStyle: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

---

## 🔐 2. Pantalla de Login Mejorada

```dart
import 'package:flutter/material.dart';
import '../widgets/advanced_animations.dart';

class ImprovedLoginPage extends StatefulWidget {
  const ImprovedLoginPage({super.key});

  @override
  State<ImprovedLoginPage> createState() => _ImprovedLoginPageState();
}

class _ImprovedLoginPageState extends State<ImprovedLoginPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin() {
    setState(() => _isLoading = true);
    Future.delayed(const Duration(milliseconds: 1500), () {
      setState(() => _isLoading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 60),

            // Logo con animación
            FadeInScale(
              child: Image.asset(
                'assets/images/koruicon.png',
                height: 120,
              ),
            ),
            const SizedBox(height: 40),

            // Título
            FadeInScale(
              delayMilliseconds: 100,
              child: Text(
                'Bienvenido a Korulab',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            const SizedBox(height: 8),

            // Subtítulo
            FadeInScale(
              delayMilliseconds: 150,
              child: Text(
                'Inicia sesión para continuar',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: 48),

            // Campo de usuario
            SlideInFromLeft(
              delayMilliseconds: 200,
              child: TextField(
                controller: _usernameController,
                enabled: !_isLoading,
                decoration: InputDecoration(
                  labelText: 'Usuario',
                  prefixIcon: const Icon(Icons.person),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest
                      .withValues(alpha: 0.3),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Campo de contraseña
            SlideInFromLeft(
              delayMilliseconds: 300,
              child: TextField(
                controller: _passwordController,
                enabled: !_isLoading,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  prefixIcon: const Icon(Icons.lock),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off
                          : Icons.visibility,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest
                      .withValues(alpha: 0.3),
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Botón de login
            FadeInScale(
              delayMilliseconds: 400,
              child: FluidButton(
                label: _isLoading ? 'Iniciando sesión...' : 'Iniciar Sesión',
                onPressed: _isLoading ? () {} : _handleLogin,
                isLoading: _isLoading,
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Colors.white,
                width: double.infinity,
                icon: Icons.login,
              ),
            ),
            const SizedBox(height: 24),

            // Enlace de registro
            FadeInScale(
              delayMilliseconds: 500,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('¿No tienes cuenta? '),
                  GestureDetector(
                    onTap: () {},
                    child: Text(
                      'Regístrate',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 60),
          ],
        ),
      ),
    );
  }
}
```

---

## 📚 3. Lista de Actividades Animada

```dart
import 'package:flutter/material.dart';
import '../widgets/advanced_animations.dart';

class AnimatedActivityList extends StatelessWidget {
  final List<Activity> activities;
  final Function(Activity) onActivityTap;

  const AnimatedActivityList({
    super.key,
    required this.activities,
    required this.onActivityTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: activities.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final activity = activities[index];
        return FadeInScale(
          delayMilliseconds: index * 100,
          child: FluidCard(
            onTap: () => onActivityTap(activity),
            child: Row(
              children: [
                // Icono de estado
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: activity.completed ? Colors.green : Colors.grey,
                  ),
                  child: Icon(
                    activity.completed ? Icons.check : Icons.play_arrow,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 16),

                // Información
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activity.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        activity.description,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),

                // Flecha
                const Icon(Icons.arrow_forward_ios, size: 16),
              ],
            ),
          ),
        );
      },
    );
  }
}

class Activity {
  final String title;
  final String description;
  final bool completed;

  Activity({
    required this.title,
    required this.description,
    required this.completed,
  });
}
```

---

## 🏆 4. Pantalla de Logros

```dart
import 'package:flutter/material.dart';
import '../widgets/advanced_animations.dart';
import '../widgets/custom_icons.dart';

class AchievementsPage extends StatelessWidget {
  const AchievementsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Logros')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Puntuación total
            FadeInScale(
              child: FluidCard(
                gradient: LinearGradient(
                  colors: [Colors.amber[300]!, Colors.amber[600]!],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Puntuación Total',
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        AnimatedCounter(
                          value: 3450,
                          textStyle: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    PulseAnimation(
                      child: AnimatedStarIcon(
                        size: 64,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Logros destacados
            FadeInScale(
              delayMilliseconds: 100,
              child: Text(
                'Logros Desbloqueados',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 12),

            // Grid de logros
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              children: [
                FadeInScale(
                  delayMilliseconds: 150,
                  child: _buildAchievementCard(
                    title: '¡Principiante!',
                    icon: AnimatedStarIcon(size: 48),
                  ),
                ),
                FadeInScale(
                  delayMilliseconds: 200,
                  child: _buildAchievementCard(
                    title: 'Primer Logro',
                    icon: PulsatingHeartIcon(size: 48, color: Colors.red),
                  ),
                ),
                FadeInScale(
                  delayMilliseconds: 250,
                  child: _buildAchievementCard(
                    title: 'Quiz Master',
                    icon: const Icon(Icons.quiz, size: 48, color: Colors.blue),
                  ),
                ),
                FadeInScale(
                  delayMilliseconds: 300,
                  child: _buildAchievementCard(
                    title: 'Eco Warrior',
                    icon: const Icon(Icons.nature, size: 48, color: Colors.green),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAchievementCard({
    required String title,
    required Widget icon,
  }) {
    return FluidCard(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          PulseAnimation(child: icon),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
```

---

## 🎯 5. Transición de Navegación Mejorada

```dart
import 'package:flutter/material.dart';
import '../widgets/advanced_animations.dart';

void navigateToPage(BuildContext context, Widget page) {
  Navigator.push(
    context,
    FluidPageRoute(
      builder: (_) => page,
      transitionDuration: const Duration(milliseconds: 500),
    ),
  );
}

// Uso:
// navigateToPage(context, const NextPage());
```

---

## 📋 Notas

- Todos estos ejemplos están listos para copiar y pegar
- Asegúrate de importar los widgets correctamente
- Reemplaza `assets/images/koruicon.png` con tu ruta real
- Personaliza colores según tu tema

**¡Disfruta de tus nuevas animaciones! 🎉**
