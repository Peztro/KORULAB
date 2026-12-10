# 🎬 Guía de Animaciones para KORULAB

## 📋 Descripción General

Se han añadido **widgets animados reutilizables** para mejorar la experiencia visual del proyecto. Estos widgets ofrecen:

- ✨ Animaciones de entrada suave
- 🎯 Transiciones elegantes entre pantallas
- 🔘 Efectos interactivos en botones
- 📊 Listas con animación escalonada
- ⚡ Efecto shimmer para estados de carga

---

## 📦 Widgets Disponibles

### 1. **AnimatedElevatedButton**
Botón con efecto de escala al presionar.

```dart
import '../widgets/animated_widgets.dart';

AnimatedElevatedButton(
  label: 'Mi Botón',
  onPressed: () => print('Presionado'),
  backgroundColor: theme.colorScheme.primary,
  foregroundColor: theme.colorScheme.onPrimary,
  borderRadius: 12,
  icon: Icons.arrow_forward, // opcional
)
```

**Propiedades:**
- `label` (String): Texto del botón
- `onPressed` (VoidCallback): Acción al presionar
- `backgroundColor` (Color?): Color de fondo
- `foregroundColor` (Color?): Color del texto
- `borderRadius` (double): Radio de las esquinas (default: 12)
- `icon` (IconData?): Icono opcional

---

### 2. **AnimatedCard**
Tarjeta con animación de entrada y efecto hover.

```dart
AnimatedCard(
  onTap: () => Navigator.push(context, SlidePageRoute(
    builder: (context) => MiPagina(),
  )),
  delayDuration: const Duration(milliseconds: 200),
  child: Column(
    children: [
      Text('Contenido de la tarjeta'),
      Icon(Icons.star),
    ],
  ),
)
```

**Propiedades:**
- `child` (Widget): Contenido de la tarjeta
- `onTap` (VoidCallback?): Acción al tocar
- `delayDuration` (Duration): Retraso antes de animar (default: 0ms)
- `padding` (EdgeInsets): Espaciado interno (default: 16)
- `backgroundColor` (Color?): Color de fondo
- `borderRadius` (double): Radio de esquinas (default: 12)
- `elevation` (double): Sombra base (default: 2)

**Efecto:** Entra con fade + slide, sube más al pasar el mouse

---

### 3. **AnimatedListView**
Lista con animación escalonada para items.

```dart
AnimatedListView(
  items: [
    Container(child: Text('Item 1')),
    Container(child: Text('Item 2')),
    Container(child: Text('Item 3')),
  ],
  itemDelay: const Duration(milliseconds: 100),
  shrinkWrap: true,
)
```

**Propiedades:**
- `items` (List<Widget>): Items a mostrar
- `physics` (ScrollPhysics?): Tipo de scroll
- `padding` (EdgeInsets): Espaciado externo
- `itemDelay` (Duration): Retraso entre items (default: 100ms)
- `scrollDirection` (Axis): Dirección del scroll (default: vertical)
- `shrinkWrap` (bool): Encogerse al contenido (default: false)

---

### 4. **AnimatedIcon**
Icono con animación de escala y rotación.

```dart
AnimatedIcon(
  icon: Icons.star,
  color: theme.colorScheme.primary,
  size: 32,
  duration: const Duration(milliseconds: 600),
  animate: true,
)
```

**Propiedades:**
- `icon` (IconData): Icono a mostrar
- `color` (Color?): Color del icono
- `size` (double): Tamaño (default: 24)
- `duration` (Duration): Duración de animación (default: 600ms)
- `animate` (bool): Activar animación (default: true)

---

### 5. **ShimmerLoading**
Efecto de brillo para estados de carga.

```dart
ShimmerLoading(
  duration: const Duration(milliseconds: 1500),
  child: Container(
    height: 200,
    color: Colors.grey[300],
  ),
)
```

**Propiedades:**
- `child` (Widget): Widget a animar
- `duration` (Duration): Duración del ciclo (default: 1500ms)

---

## 🚀 Transiciones de Página

### **FadePageRoute** (Desvanecimiento)
```dart
Navigator.push(context, FadePageRoute(
  builder: (context) => MiPagina(),
));
```

### **SlidePageRoute** (Deslizamiento)
```dart
Navigator.push(context, SlidePageRoute(
  builder: (context) => MiPagina(),
  beginOffset: const Offset(1.0, 0.0), // desde la derecha
));
```

---

## 📝 Ejemplos de Uso

### Ejemplo 1: Página con lista animada
```dart
class MiPagina extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedListView(
        items: List.generate(5, (index) =>
          AnimatedCard(
            delayDuration: Duration(milliseconds: index * 100),
            child: ListTile(
              title: Text('Item $index'),
              leading: AnimatedIcon(icon: Icons.check_circle),
            ),
          ),
        ),
        shrinkWrap: true,
      ),
    );
  }
}
```

### Ejemplo 2: Página con animación de entrada
```dart
class MiPagina extends StatefulWidget {
  @override
  State<MiPagina> createState() => _MiPaginaState();
}

class _MiPaginaState extends State<MiPagina>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 800),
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
    return FadeTransition(
      opacity: _controller,
      child: Column(
        children: [
          AnimatedCard(
            delayDuration: const Duration(milliseconds: 200),
            child: Text('Card 1'),
          ),
          AnimatedCard(
            delayDuration: const Duration(milliseconds: 400),
            child: Text('Card 2'),
          ),
        ],
      ),
    );
  }
}
```

---

## 🎨 Integración con el Diseño Actual

### Cambios Realizados:

#### 📄 `pagina_bienvenida.dart` (Splash Screen)
- Logo con escala y rotación elástica
- Desvanecimiento suave de toda la pantalla
- Puntos animados indicadores de carga

#### 📄 `paginas/pagina_login.dart`
- Campos de entrada con slide de entrada retrasado
- Logo con escala y rotación
- Botón animado con efecto de presión
- Entrada escalonada de elementos

#### 📄 `paginas/pagina_inicio.dart`
- Importado para uso en listas de tarjetas
- Listo para integración en componentes de Home

---

## ⚡ Rendimiento

- ✅ Todas las animaciones usan `SingleTickerProviderStateMixin`
- ✅ Optimizadas con `CurvedAnimation` para suavidad
- ✅ Los controladores se despojan correctamente en `dispose()`
- ✅ Ideal para dispositivos móviles y escritorio

---

## 🔧 Personalización

### Cambiar velocidad de animación
```dart
_controller = AnimationController(
  duration: const Duration(milliseconds: 400), // Más rápido
  vsync: this,
);
```

### Cambiar curva de animación
```dart
CurvedAnimation(
  parent: _controller,
  curve: Curves.easeOutBounce, // Diferentes curvas
)
```

### Curvas disponibles en Flutter
- `Curves.linear` - Lineal
- `Curves.easeIn` - Entrada suave
- `Curves.easeOut` - Salida suave
- `Curves.easeInOut` - Entrada y salida
- `Curves.elasticOut` - Efecto de rebote
- `Curves.bounceOut` - Rebote
- `Curves.fastOutSlowIn` - Rápido inicio, lento fin

---

## 📖 Referencias

- [Flutter Animations Documentation](https://flutter.dev/docs/development/ui/animations)
- [AnimationController](https://api.flutter.dev/flutter/animation/AnimationController-class.html)
- [CurvedAnimation](https://api.flutter.dev/flutter/animation/CurvedAnimation-class.html)

---

## ✨ Próximas Mejoras

- [ ] Animaciones en scroll parallax
- [ ] Animaciones de página al deslizar
- [ ] Efectos de confeti para logros
- [ ] Transiciones de tema oscuro/claro
- [ ] Animaciones de notificaciones

---

**¡Tu app ahora tiene más vida! 🎉**
