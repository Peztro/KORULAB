% QUICK REFERENCE - Animaciones KORULAB
% ═════════════════════════════════════════════════════════════════════════════

# 🎬 CHEATSHEET DE ANIMACIONES

## 1️⃣ IMPORT (Siempre primero!)
```dart
import 'widgets/animated_widgets.dart';
```

---

## 2️⃣ BOTÓN ANIMADO
**Efecto:** Escala al presionar

```dart
AnimatedElevatedButton(
  label: 'Click Me',
  onPressed: () {},
  icon: Icons.arrow_forward,
)
```

**Atributos:**
- `label`: String
- `onPressed`: VoidCallback
- `backgroundColor`: Color?
- `foregroundColor`: Color?
- `borderRadius`: double (default: 12)
- `icon`: IconData?

---

## 3️⃣ TARJETA ANIMADA (⭐ MÁS USADA)
**Efecto:** Fade + Slide entrada, hover elevation

```dart
AnimatedCard(
  delayDuration: Duration(milliseconds: 200),
  onTap: () {},
  child: Text('Contenido'),
)
```

**Atributos:**
- `child`: Widget ✅ required
- `onTap`: VoidCallback?
- `delayDuration`: Duration (default: 0ms)
- `padding`: EdgeInsets (default: 16)
- `backgroundColor`: Color?
- `borderRadius`: double (default: 12)
- `elevation`: double (default: 2)

**Caso de uso:**
```dart
// Lista de tarjetas
Column(children: [
  AnimatedCard(
    delayDuration: Duration(milliseconds: 0),
    child: Text('Tarjeta 1'),
  ),
  AnimatedCard(
    delayDuration: Duration(milliseconds: 100),
    child: Text('Tarjeta 2'),
  ),
])
```

---

## 4️⃣ LISTA ANIMADA
**Efecto:** Entrada escalonada de items

```dart
AnimatedListView(
  items: [
    Text('Item 1'),
    Text('Item 2'),
    Text('Item 3'),
  ],
  itemDelay: Duration(milliseconds: 150),
  shrinkWrap: true,
)
```

**Atributos:**
- `items`: List<Widget> ✅ required
- `itemDelay`: Duration (default: 100ms)
- `padding`: EdgeInsets
- `physics`: ScrollPhysics?
- `scrollDirection`: Axis (default: vertical)
- `shrinkWrap`: bool (default: false)

---

## 5️⃣ ICONO ANIMADO
**Efecto:** Escala + rotación elástica

```dart
AnimatedIcon(
  icon: Icons.star,
  size: 32,
  color: Colors.yellow,
)
```

**Atributos:**
- `icon`: IconData ✅ required
- `size`: double (default: 24)
- `color`: Color?
- `duration`: Duration (default: 600ms)
- `animate`: bool (default: true)

---

## 6️⃣ TRANSICIÓN FADE (Desvanecimiento)
**Efecto:** Desvanecimiento suave entre pantallas

```dart
Navigator.push(context, FadePageRoute(
  builder: (context) => MiPagina(),
));
```

---

## 7️⃣ TRANSICIÓN SLIDE (Deslizamiento)
**Efecto:** Desliza desde un lado

```dart
Navigator.push(context, SlidePageRoute(
  builder: (context) => MiPagina(),
  beginOffset: Offset(1.0, 0.0), // Desde la derecha
));
```

**Offsets comunes:**
- `Offset(1.0, 0.0)` → Desde la derecha
- `Offset(-1.0, 0.0)` → Desde la izquierda
- `Offset(0.0, 1.0)` → Desde abajo
- `Offset(0.0, -1.0)` → Desde arriba

---

## 8️⃣ SHIMMER LOADING (Brillo)
**Efecto:** Efecto de brillo mientras carga

```dart
ShimmerLoading(
  child: Container(
    height: 200,
    color: Colors.grey[300],
  ),
)
```

---

## 🎯 PATRONES COMUNES

### Pattern 1: Lista de tarjetas escalonadas
```dart
AnimatedListView(
  items: misDatos.map((item) =>
    AnimatedCard(
      child: ListTile(title: Text(item)),
    ),
  ).toList(),
)
```

### Pattern 2: Página con entrada escalonada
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
      duration: Duration(milliseconds: 800),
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
      child: Center(child: Text('¡Hola!')),
    );
  }
}
```

### Pattern 3: Campos de entrada con delay
```dart
FadeTransition(
  opacity: Tween<double>(begin: 0, end: 1).animate(
    CurvedAnimation(
      parent: _controller,
      curve: Interval(0.0, 0.5), // Animación del 0% al 50%
    ),
  ),
  child: TextField(),
)
```

### Pattern 4: Resultado con animación
```dart
ScaleTransition(
  scale: Tween<double>(begin: 0.5, end: 1).animate(
    CurvedAnimation(
      parent: _controller,
      curve: Curves.elasticOut,
    ),
  ),
  child: Text('¡85%!'),
)
```

---

## ⚡ CURVES (Curvas de animación)

| Curva | Efecto | Uso |
|-------|--------|-----|
| `Curves.linear` | Lineal | Constante |
| `Curves.easeIn` | Lento → Rápido | Entrada |
| `Curves.easeOut` | Rápido → Lento | Salida |
| `Curves.easeInOut` | Lento → Rápido → Lento | Completo |
| `Curves.elasticOut` | Rebote | Efectos divertidos |
| `Curves.bounceOut` | Rebote suave | Lúdico |
| `Curves.fastOutSlowIn` | Rápido inicio | Natural |

---

## 💡 TIPS IMPORTANTES

1. **Siempre dispón AnimationControllers**
   ```dart
   @override
   void dispose() {
     _controller.dispose();
     super.dispose();
   }
   ```

2. **Para listas largas (>20 items)**
   - NO uses AnimatedListView
   - Usa ListView normal + AnimatedCard individual

3. **Velocidades recomendadas**
   - Entrada de pantalla: 400-800ms
   - Items de lista: 100-200ms entre items
   - Botones: 150-300ms

4. **Delays escalonados**
   ```dart
   Duration(milliseconds: index * 100) // 0ms, 100ms, 200ms...
   ```

5. **Combina transiciones**
   ```dart
   FadeTransition(
     opacity: ...,
     child: ScaleTransition(
       scale: ...,
       child: SlideTransition(
         position: ...,
         child: MiWidget(),
       ),
     ),
   )
   ```

---

## 🚫 ERRORES COMUNES

❌ Olvidar importar
```dart
// ❌ MALO
AnimatedCard(...) // No importaste

// ✅ BIEN
import 'widgets/animated_widgets.dart';
AnimatedCard(...)
```

❌ No disponer AnimationController
```dart
// ❌ MALO
late AnimationController _controller;
// ... nunca disponer

// ✅ BIEN
@override void dispose() {
  _controller.dispose();
  super.dispose();
}
```

❌ AnimatedListView con muchos items
```dart
// ❌ LENTO (>20 items)
AnimatedListView(items: List.generate(100, ...))

// ✅ RÁPIDO
ListView.builder(
  itemBuilder: (context, index) =>
    AnimatedCard(child: ...)
)
```

---

## 📊 COMPATIBILIDAD

✅ Flutter 3.0+
✅ iOS
✅ Android
✅ Web
✅ Desktop

---

## 📍 RUTAS DE ARCHIVOS

- **Widgets animados**: `lib/widgets/animated_widgets.dart`
- **Documentación**: `ANIMACIONES_GUIA.md`
- **Ejemplos**: `EJEMPLOS_ANIMACIONES.dart`
- **Este archivo**: `ANIMACIONES_QUICKREF.md`

---

## 🔗 REFERENCIAS

- **Flutter Animations**: https://flutter.dev/docs/development/ui/animations
- **Curves**: https://api.flutter.dev/flutter/animation/Curves-class.html
- **AnimationController**: https://api.flutter.dev/flutter/animation/AnimationController-class.html

---

**Last Updated**: 2026-11-11
**Version**: 1.0
**Status**: ✅ Ready to use
