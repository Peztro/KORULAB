# 🎥 Vista Previa Visual - Animaciones en Acción

## 📱 Pantalla de Splash (Bienvenida)

```
┌─────────────────────────────────────┐
│                                     │
│          [KORULAB LOGO]             │  ← Aparece con escala elástica
│        (scale 0.8 → 1.0)            │    (elasticOut)
│                                     │
│                                     │
│          ● ● ●                      │  ← Puntos animados
│        (escalonados)                │    (cada 150ms)
│                                     │
│         Cargando...                 │
│                                     │
└─────────────────────────────────────┘
```

**Duración total:** 2000ms  
**Efecto:** Profesional y suave

---

## 🔐 Pantalla de Login

```
┌─────────────────────────────────────┐
│        (Fade + Slide arriba)        │
│                                     │
│          [KORULAB LOGO]             │  ← De 0.8 → 1.0
│                                     │  (elasticOut)
│                                     │
│   Bienvenido a Korulab              │  ← Fade in 200ms
│   Inicia sesión para continuar      │  ← Fade in 150ms
│                                     │
│  ┌──────────────────────────────┐  │  ← SlideIn 200ms
│  │  👤 @usuario                 │  │
│  └──────────────────────────────┘  │
│                                     │
│  ┌──────────────────────────────┐  │  ← SlideIn 300ms
│  │  🔒 Contraseña         👁️   │  │
│  └──────────────────────────────┘  │
│                                     │
│  ╔══════════════════════════════╗  │  ← FadeIn 400ms
│  ║   Iniciar Sesión    →        ║  │   (con hover)
│  ╚══════════════════════════════╝  │
│                                     │
│   ¿No tienes cuenta? Regístrate     │  ← FadeIn 500ms
│                                     │
└─────────────────────────────────────┘
```

**Efecto Botón al presionar:**
```
Usuario presiona botón
        ↓
[Escala 1.0 → 0.92] (200ms)
[Elevación 4 → 12]
[Muestra spinner de carga]
        ↓
Botón se anima hacia arriba suavemente
```

---

## 🏠 Página de Inicio (Home)

```
┌──────────────────────────────────────┐
│  ← AppBar                            │
│                                      │
│  Hola, Estudiante                    │  ← FadeInScale
│                                      │
│  ┌────────────────────────────────┐  │
│  │ 📖      Lecciones         ┐    │  │  ← FluidCard (hover lift)
│  │         ▓▓▓▓▓░░░░░░░      │ 67% │  │     + AnimatedBookIcon
│  │         2 de 3 completadas      │  │     + FluidProgressBar
│  │ ↪ Actividades                   │  │
│  └────────────────────────────────┘  │
│           ↑                           │
│    (Elevation 2→16, +8px up)         │
│                                      │
│  ┌────────────────────────────────┐  │
│  │ 🧩      Juegos                  │  │  ← FluidCard
│  │         ▓░░░░░░░░░░░░           │  │     + AnimatedPuzzleIcon
│  │         1 de 3 completados      │  │
│  │ ↪ Desafíos                      │  │
│  └────────────────────────────────┘  │
│                                      │
│  Logros Recientes                    │  ← FadeInScale
│                                      │
│  ┌────────────────────────────────┐  │
│  │  ✨ ⭐ ⭐                       │  │  ← PulseAnimation
│  │   ¡Logro Desbloqueado!         │  │     + AnimatedStarIcon
│  │   100 puntos                    │  │     + AnimatedCounter
│  │  ↳ Pulsación infinita + Brillo  │  │
│  └────────────────────────────────┘  │
│                                      │
└──────────────────────────────────────┘
```

**Entrada de lista:**
```
Item 1 ← FadeInScale (delay 0ms)
Item 2 ← FadeInScale (delay 100ms)   - Aparece suavemente
Item 3 ← FadeInScale (delay 200ms)   - Cascada visual
Item 4 ← FadeInScale (delay 300ms)   - Profesional
```

---

## 🎮 Tarjeta de Curso (Antes vs Después)

### ❌ ANTES
```
┌──────────────────────────┐
│ 📖 Lecciones             │  ← Tarjeta plana
│    Completadas: 2/3      │  ← Sin animación
└──────────────────────────┘
```

### ✅ DESPUÉS
```
Posición inicial:
┌──────────────────────────┐
│ 📖 Lecciones             │
│    ▓▓▓▓▓░░░░░░░ 67%      │
│    2 de 3 completadas    │
└──────────────────────────┘

Al hacer hover:
╭──────────────────────────╮  ← Sombra más oscura
│ 📖 Lecciones             │  ← Elevación aumentada
│    ▓▓▓▓▓░░░░░░░ 67%      │  ← Se mueve 8px hacia arriba
│    2 de 3 completadas    │  ← Animación suave 400ms
╰──────────────────────────╯
```

---

## 🔘 Botón (Interacción)

### Estado Normal
```
┌────────────────────────────────┐
│     Completar Actividad    ✓   │
└────────────────────────────────┘
```

### Al Presionar (Tap Down)
```
┌──────────────────────────────┐  ← Más pequeño (0.92 escala)
│   Completar Actividad    ✓   │  ← Elevación aumentada
└──────────────────────────────┘  ← Sombra más visible
     (200ms de animación)
```

### Cargando
```
┌────────────────────────────────┐
│       ⟳ Completando...        │  ← Spinner rotando
└────────────────────────────────┘
```

### Completado
```
┌────────────────────────────────┐
│     ✓ Completado             │  ← Vuelta a normal
└────────────────────────────────┘
```

---

## 📊 Barra de Progreso

### Sin Animación
```
Progreso: 2 de 3 = 67%
▓▓▓▓▓░░░░░░░
```

### Con Animación
```
Paso 1: Comienza animación
▓░░░░░░░░░░░ (0%)

Paso 2: A mitad
▓▓▓░░░░░░░░░ (50%)
   ↑ Valor se anima suavemente
   ↑ Color cambia de tono

Paso 3: Final
▓▓▓▓▓░░░░░░░ (67%)
   ↑ Animación completada
   ↑ Duracion: 800ms
```

---

## ✨ Icono Pulsante (Logro)

```
Ciclo 1:
(0ms)  ⭐ ← Escala 1.0
(300ms) ⭐ ← Escala 1.08
(600ms) ⭐ ← Escala 1.15 (+ brillo)
(900ms) ⭐ ← Escala 1.08
(1200ms) ⭐ ← Escala 1.0
(1500ms) [Repite...]

       ✨ Glow circle alrededor
```

---

## 🎯 Efecto Bounce (Icono)

```
Posición en el tiempo:

ms:  0    200   400   600   800
     ↓     ↑    ↓↑   ↓↑   ↓
Altura: [·───────·───────·──]
        
Movimiento: Arriba y abajo
Curva: elasticOut (rebote)
```

---

## 🌊 Transición de Página

```
Pantalla 1 (Inicio)          Pantalla 2 (Lección)

[Login ████░░░░]  ← Fade out
                   ← Slide in desde derecha
                [Lección ▓░░░░░░]
                
Duración: 500ms
Efecto: Fade + Slide simultáneamente
```

---

## 💫 Lista con Entrada Escalonada

```
ms:    0   100   200   300   400
Item1: [●───────────────────────] ← Entra
Item2:      [●───────────────────] ← Entra después
Item3:          [●───────────────] ← Entra después
Item4:              [●───────────] ← Entra después

Efecto: Cascada visual profesional
Duración por item: 500ms
Retardo entre items: 100ms
```

---

## 🔔 Badge Animado

```
Inicial:
  🔔
  (sin badge)

Notificación llega:
  🔔
  ⓲  ← Aparece con escala 0.5→1.0
      ← 500ms, elasticOut

Después:
  🔔
  ③ ← Badge visible
     ← Pulsación sutil
```

---

## 📖 Icono de Libro Animado

```
Cerrado:     Abriendo:      Abierto:
  ┌─┐        ┌─  ┐        ┌─    ─┐
  │ │   →    │    │   →   │      │
  └─┘        └─  ┘        └─    ─┘
  
Duración: 1200ms, repite infinito
Efecto: Páginas que se separan suavemente
```

---

## 🧩 Icono de Puzzle Animado

```
Disperso:          Ensamblándose:     Completo:
░  ░               ░░  ░░             ░░░░░
  
░  ░       →       ░░░░       →       ░░░░░
                   (elasticOut)       (grupo)

Duración: 1600ms, escalonado
Efecto: Piezas que se montan con rebote
```

---

## 📊 Contador Animado

```
Transición de 100 → 150:

ms:    0   100   200   300   400   500   600
Val:   100 ─────100  110  130  145  150 ← Sube suavemente
Opa:   0   ─────0.3  0.6  0.8  0.95 1.0 ← Aparece
Pos:   10  ─────10   5    3    1    0   ← Flota hacia arriba

Efecto: Números ascienden mientras aparecen
Duración: 600ms
```

---

## 🎬 Resumen de Velocidades

| Animación | Duración | Efecto |
|-----------|----------|--------|
| Botón | 300ms | Escala + Elevación |
| Tarjeta | 400ms | Elevación + Traslación |
| Progreso | 800ms | Suave y fluida |
| Entrada de Lista | 500ms | Fade + Escala |
| Icono Pulsante | 1500ms | Infinito |
| Transición Página | 500ms | Fade + Slide |

---

## ✅ Experiencia de Usuario

**Antes:**
- Interface plana y estática
- Pocas retroalimentación visual
- Transiciones abruptas

**Después:**
- Interface dinámica con movimiento fluido
- Feedback claro en cada interacción
- Transiciones suaves y profesionales
- **Se siente Premium** ✨

---

**¡Todo está animado y fluido! 🚀**
