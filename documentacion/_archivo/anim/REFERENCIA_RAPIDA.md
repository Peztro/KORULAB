# 🚀 Referencia Rápida - KORULAB

**Ubicación del Proyecto:** `C:\KORULAB\korulab\`  
**Ubicación de Documentación:** `C:\KORULAB\documentacion\`

---

## 📍 Empezar Rápidamente

### Nuevo en el Proyecto
```bash
cd C:\KORULAB\korulab
flutter pub get
flutter run
```

### Leer Documentación
```
C:\KORULAB\documentacion\README.md      ← Comienza aquí
C:\KORULAB\documentacion\INDICE.md      ← Índice completo
```

---

## 🗂️ Estructura Rápida

```
C:\KORULAB\
├── korulab/              ← Código Flutter
└── documentacion/        ← Todas las guías
    ├── guias/           ← Para aprender
    ├── arquitectura/    ← Diseño
    ├── api/             ← Endpoints
    ├── desarrollo/      ← Dev guide
    ├── animaciones/     ← Animaciones
    └── correcciones/    ← Historial
```

---

## 💻 Comandos Comunes

```bash
# Ir al proyecto
cd C:\KORULAB\korulab

# Obtener dependencias
flutter pub get

# Ejecutar
flutter run

# Analizar código
flutter analyze

# Tests
flutter test

# Formatear código
dart format lib/

# Build
flutter build apk --release
```

---

## 📚 Documentación por Necesidad

| Necesito... | Documento |
|------------|-----------|
| Empezar | `documentacion/README.md` |
| Entender estructura | `documentacion/arquitectura/ARQUITECTURA.md` |
| Ver widgets | `documentacion/arquitectura/COMPONENTES.md` |
| Setup entorno | `documentacion/desarrollo/SETUP_Y_GUIA.md` |
| Usar API | `documentacion/api/API.md` |
| Animaciones | `documentacion/animaciones/ANIMACIONES_QUICKREF.md` |
| Índice | `documentacion/INDICE.md` |

---

## 🎯 Rutas de Aprendizaje

### Nuevo Desarrollador (80 min)
1. `documentacion/README.md` (5 min)
2. `documentacion/guias/COMIENZA_AQUI.md` (10 min)
3. `documentacion/desarrollo/SETUP_Y_GUIA.md` - Setup (30 min)
4. `documentacion/arquitectura/ARQUITECTURA.md` (20 min)
5. `documentacion/arquitectura/COMPONENTES.md` (15 min)

### Agregar Feature
1. `documentacion/guias/INDEX.md` → Por Casos de Uso
2. Seguir documentación correspondiente
3. Implementar usando patrones

### Resolver Problema
1. `documentacion/guias/INDEX.md` → Búsqueda Rápida
2. Encontrar respuesta
3. Consultar documentación relacionada

---

## 🔑 Archivos Importantes del Proyecto

```
C:\KORULAB\korulab\
├── lib/main.dart                    ← Punto de entrada
├── lib/widgets/animated_widgets.dart ← Widgets animados
├── lib/servicio_bd.dart             ← Base de datos
├── pubspec.yaml                     ← Dependencias
└── test/widget_test.dart            ← Tests
```

---

## 🎨 Animaciones Disponibles

```dart
// En lib/widgets/animated_widgets.dart
- AnimatedCard
- AnimatedElevatedButton
- AnimatedListView
- AnimatedIcon
- ShimmerLoading
- FadePageRoute
- SlidePageRoute
- AnimatedItemEntry
```

Referencia rápida: `documentacion/animaciones/ANIMACIONES_QUICKREF.md`

---

## 🔌 Servicios Principales

```dart
// DBService - Base de datos
DBService.validateLogin()
DBService.getUserData()
DBService.getLessons()
DBService.updateProgress()

// NotificationService - Notificaciones
NotificationService.showNotification()

// CommentService - Comentarios
CommentService.addComment()
```

Documentación: `documentacion/api/API.md`

---

## 🧪 Testing

```bash
# Todos los tests
flutter test

# Test específico
flutter test test/widget_test.dart

# Con coverage
flutter test --coverage
```

Guía: `documentacion/desarrollo/SETUP_Y_GUIA.md` → Testing

---

## 🐛 Problemas Comunes

| Problema | Solución |
|----------|----------|
| "No pubspec.yaml" | `cd C:\KORULAB\korulab` |
| Dependencias no encontradas | `flutter pub get` |
| Código no se formatea | `dart format lib/` |
| Build falla | `flutter clean` luego `flutter pub get` |
| Test falla | Revisar en `test/widget_test.dart` |

Más: `documentacion/desarrollo/SETUP_Y_GUIA.md` → Troubleshooting

---

## 📊 Estadísticas

- **Documentos:** 15+
- **Ejemplos:** 150+
- **Líneas:** 5,000+
- **Carpetas:** 6 temas

---

## 🔗 Enlaces Rápidos

- 📍 Proyecto: `C:\KORULAB\korulab\`
- 📚 Documentación: `C:\KORULAB\documentacion\`
- 📄 Entrada: `C:\KORULAB\documentacion\README.md`
- 🗂️ Índice: `C:\KORULAB\documentacion\INDICE.md`

---

**Última actualización:** 2026-11-11  
**Versión:** 1.0.0
