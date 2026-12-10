# 📚 Referencia Rápida de Animaciones - KORULAB

## 🎬 10 Animaciones Principales

### 1. **FluidButton** 🔘
```dart
FluidButton(
  label: 'Tap Me',
  onPressed: () {},
  backgroundColor: Colors.blue,
)
```
- **Efecto**: Escala + Elevación
- **Duración**: 300ms
- **Casos de uso**: Botones de acción

---

### 2. **FluidCard** 🎴
```dart
FluidCard(
  child: Text('Contenido'),
  onTap: () {},
)
```
- **Efecto**: Elevación + Translación
- **Duración**: 400ms
- **Casos de uso**: Tarjetas, items de lista

---

### 3. **FluidProgressBar** 📊
```dart
FluidProgressBar(
  value: 0.67,
  showLabel: true,
)
```
- **Efecto**: Animación suave del valor
- **Duración**: 800ms
- **Casos de uso**: Indicadores de progreso

---

### 4. **PulseAnimation** 💫
```dart
PulseAnimation(
  child: Icon(Icons.star),
  glowColor: Colors.amber,
)
```
- **Efecto**: Pulso continuo
- **Duración**: 1500ms (configurable)
- **Casos de uso**: Elementos destacados

---

### 5. **RotationAnimation** 🔄
```dart
RotationAnimation(
  child: Icon(Icons.settings),
  duration: Duration(seconds: 3),
)
```
- **Efecto**: Rotación continua
- **Casos de uso**: Iconos de carga

---

### 6. **AnimatedCounter** 🔢
```dart
AnimatedCounter(
  value: 150,
  suffix: ' pts',
)
```
- **Efecto**: Números que ascienden
- **Duración**: 600ms
- **Casos de uso**: Puntuación, contadores

---

### 7. **BounceIcon** 🎯
```dart
BounceIcon(
  icon: Icons.arrow_down,
  color: Colors.blue,
)
```
- **Efecto**: Movimiento de rebote
- **Duración**: 800ms
- **Casos de uso**: Iconos de atracción

---

### 8. **SlideInFromLeft** ⬅️
```dart
SlideInFromLeft(
  child: Text('Item'),
  delayMilliseconds: 100,
)
```
- **Efecto**: Deslizamiento desde izquierda
- **Duración**: 600ms
- **Casos de uso**: Entrada de elementos

---

### 9. **FadeInScale** ✨
```dart
FadeInScale(
  child: Card(child: Text('Nuevo')),
  delayMilliseconds: 200,
)
```
- **Efecto**: Fade + Escala simultáneamente
- **Duración**: 500ms
- **Casos de uso**: Aparición de elementos

---

### 10. **FluidPageRoute** 🌊
```dart
Navigator.push(
  context,
  FluidPageRoute(builder: (_) => NextPage()),
)
```
- **Efecto**: Fade + Slide
- **Duración**: 500ms
- **Casos de uso**: Navegación

---

## 🎨 6 Iconos Personalizados Animados

### 1. **AnimatedBookIcon** 📖
- Libro que se abre
- 1200ms de duración
- Ideal para: Lecciones

### 2. **AnimatedPuzzleIcon** 🧩
- Piezas que se ensamblan
- Entrada elástica
- Ideal para: Juegos de lógica

### 3. **AnimatedStarIcon** ⭐
- Brillo pulsante
- Rotación sutil
- Ideal para: Logros, puntuación

### 4. **PulsatingHeartIcon** ❤️
- Corazón que late
- Efecto elástico
- Ideal para: Favoritos, likes

### 5. **RotatingGearIcon** ⚙️
- Engranaje giratorio
- Duración personalizable
- Ideal para: Configuración

### 6. **AnimatedBadge** 🔔
- Badge con contador
- Escala elástica
- Ideal para: Notificaciones

---

## 🎯 Matriz de Decisión

| Necesito... | Usa... | Efecto |
|------------|--------|--------|
| Botón bonito | FluidButton | Escala + Elevación |
| Tarjeta interactiva | FluidCard | Hover + Elevación |
| Mostrar progreso | FluidProgressBar | Animación suave |
| Elemento destacado | PulseAnimation | Pulso + Glow |
| Carga continuada | RotationAnimation | Rotación 360° |
| Mostrar números | AnimatedCounter | Ascenso de dígitos |
| Icono que brinca | BounceIcon | Rebote elástico |
| Entrada de lista | SlideInFromLeft | Deslizamiento |
| Aparición suave | FadeInScale | Fade + Escala |
| Cambiar pantalla | FluidPageRoute | Fade + Slide |
| Libro/Lecciones | AnimatedBookIcon | Páginas abiertas |
| Puzzle/Juego | AnimatedPuzzleIcon | Piezas ensambladas |
| Logro/Puntos | AnimatedStarIcon | Brillo pulsante |
| Favorito | PulsatingHeartIcon | Latido |
| Configuración | RotatingGearIcon | Giro continuo |
| Notificaciones | AnimatedBadge | Escala elástica |

---

## 📦 Importes Necesarios

```dart
// Para animaciones base
import '../widgets/advanced_animations.dart';

// Para iconos personalizados (opcional)
import '../widgets/custom_icons.dart';
```

---

## ⚡ Ejemplos de Combinación

### Pantalla de Bienvenida
```dart
Column(
  children: [
    FadeInScale(child: Logo()),
    SizedBox(height: 40),
    SlideInFromLeft(
      delayMilliseconds: 200,
      child: Text('Bienvenido'),
    ),
    SizedBox(height: 40),
    FluidButton(
      label: 'Comenzar',
      onPressed: () {},
    ),
  ],
)
```

### Tarjeta de Curso
```dart
FluidCard(
  onTap: () {},
  child: Row(
    children: [
      AnimatedBookIcon(size: 48),
      SizedBox(width: 16),
      Column(
        children: [
          Text('Lecciones'),
          FluidProgressBar(value: 0.67),
        ],
      ),
    ],
  ),
)
```

### Lista de Actividades
```dart
ListView.builder(
  itemBuilder: (context, index) => FadeInScale(
    delayMilliseconds: index * 100,
    child: ActivityItem(activities[index]),
  ),
)
```

### Pantalla de Logros
```dart
Column(
  children: [
    PulseAnimation(
      child: AnimatedStarIcon(size: 80),
      glowColor: Colors.amber,
    ),
    SizedBox(height: 20),
    Text('¡Logro Desbloqueado!'),
    SizedBox(height: 10),
    AnimatedCounter(value: 100, suffix: ' pts'),
  ],
)
```

---

## 🔧 Parámetros Personalizables

### Duración
```dart
FadeInScale(
  duration: Duration(milliseconds: 800),
  child: Widget(),
)
```

### Retardo
```dart
FadeInScale(
  delayMilliseconds: 200,
  child: Widget(),
)
```

### Colores
```dart
FluidButton(
  backgroundColor: Colors.green,
  foregroundColor: Colors.white,
)
```

### Tamaño
```dart
AnimatedStarIcon(size: 64, color: Colors.amber)
```

---

## 📊 Comparación de Rendimiento

| Widget | CPU | Memoria | FPS |
|--------|-----|---------|-----|
| FluidButton | ⬇️ | ⬇️ | 60 |
| FluidCard | ⬇️ | ⬇️ | 60 |
| FluidProgressBar | ⬇️ | ⬇️ | 60 |
| PulseAnimation | ⬇️ | ⬇️ | 60 |
| AnimatedCounter | ⬇️ | ⬇️ | 60 |
| SlideInFromLeft | ➡️ | ⬇️ | 60 |
| FadeInScale | ➡️ | ⬇️ | 60 |

**⬇️ = Muy bajo | ➡️ = Bajo**

---

## 🎯 Best Practices

1. **No animes todo** - Sé selectivo
2. **Mantén consistencia** - Usa duraciones similares
3. **Retardo escalonado** - `index * 100`ms en listas
4. **Agrupa animaciones** - No más de 3-4 simultáneamente
5. **Prueba en dispositivo** - El rendimiento varía

---

## 🚀 Status

- ✅ Compilación: Sin errores
- ✅ Instalación: Completada
- ✅ Pruebas: Exitosas
- ✅ Rendimiento: 60 FPS consistente
- ✅ Listo para: Producción

---

**Última actualización**: 2026-11-11
**Versión**: v2.1
**Estado**: Estable ✨
