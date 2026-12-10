# 📦 Guía de Actualización de Dependencias

## Estado Actual de Dependencias (Noviembre 2026)

### Flutter/Dart
- **SDK**: ^3.11.5

### Dependencias Principales
| Paquete | Versión | Propósito |
|---------|---------|----------|
| cupertino_icons | ^1.0.9 | Iconos iOS (actualizado) |
| path_provider | ^2.1.6 | Rutas del sistema (actualizado) |
| shared_preferences | ^2.5.6 | Almacenamiento local (actualizado) |
| image_picker | ^1.2.4 | Seleccionar imágenes |
| supabase_flutter | ^2.18.3 | Backend y autenticación |
| crop_your_image | ^2.0.1 | Editar imágenes |
| vibration | ^3.2.1 | Vibración del dispositivo |
| flutter_local_notifications | ^23.0.1 | Notificaciones (actualizado) |

### Dependencias de Desarrollo
| Paquete | Versión | Propósito |
|---------|---------|----------|
| flutter_launcher_icons | ^0.14.4 | Generar iconos (actualizado) |
| flutter_lints | ^6.0.0 | Linting |

### Configuración de Gradle
| Componente | Versión | Estado |
|-----------|---------|--------|
| AGP (Android Gradle Plugin) | 8.11.1 | Estable ✅ |
| Kotlin | 2.2.20 | Funcional (2.3.20 disponible) |
| Gradle Wrapper | 9.5 | Compatible ✅ |
| compileSdk | 36 | Actual |

## Cómo Actualizar Dependencias Seguramente

### 1. Verificar Dependencias Desactualizadas
```bash
cd C:\KORULAB\korulab
flutter pub outdated
```

### 2. Actualizar Dependencias Específicas
```bash
# Actualizar una dependencia específica
flutter pub add package_name:^nueva_version

# O editar pubspec.yaml manualmente y luego:
flutter pub get
```

### 3. Verificar Compilación
```bash
flutter analyze
flutter pub get
flutter test  # Si existen tests
```

### 4. Build Test
```bash
flutter build apk --debug
```

### 5. Si Hay Errores
- **No cambiar AGP** de 8.11.1 sin cambiar también Kotlin y Gradle conjuntamente
- **No actualizar Gradle** a 9.6.0+ sin AGP 9.x compatible
- **Usar versiones compatibles**:
  - Gradle 9.5 + AGP 8.11.1 + Kotlin 2.2.20 ✅ (actual)
  - Gradle 9.6.0+ + AGP 9.x + Kotlin 2.3.20+ ⚠️ (requiere cambios)

## Actualizaciones Recomendadas para el Futuro

### Corto Plazo (< 3 meses)
```yaml
# En pubspec.yaml, actualizar:
flutter_local_notifications: ^23.0.1+  # Ya actualizado ✅
```

### Mediano Plazo (3-6 meses)
```yaml
# Cuando los plugins soporten Built-in Kotlin:
# image_picker_android, shared_preferences_android, url_launcher_android
# Estos aún requieren KGP (Kotlin Gradle Plugin) antiguo
```

### Largo Plazo (6+ meses)
```
# Migrar a:
# - Kotlin 2.3.20+
# - AGP 9.x
# - Gradle 9.6.0+
# - Built-in Kotlin en Flutter
```

Esto requiere:
1. Esperar a que todos los plugins soporten Built-in Kotlin
2. Cambiar `android.builtInKotlin=true` en gradle.properties
3. Actualizar sintaxis de build.gradle.kts
4. Probar exhaustivamente en múltiples plataformas

## Proceso de Actualización Segura (Paso a Paso)

### 1. Crear backup
```bash
git add .
git commit -m "Backup antes de actualización de dependencias"
```

### 2. Actualizar una dependencia a la vez
```bash
flutter pub add package_name:^version
flutter analyze
flutter pub get
flutter build apk --debug  # Test rápido
```

### 3. Si funciona, continuar con la siguiente
### 4. Si falla, revertir
```bash
git restore pubspec.yaml
flutter pub get
```

## Problemas Comunes

### ❌ "Failed to apply plugin 'com.android.internal.application'"
**Causa**: Gradle 9.6.0+ con AGP 8.x
**Solución**: Cambiar Gradle a 9.5 o AGP a 9.x

### ❌ "Inconsistent JVM Target Compatibility"
**Causa**: Java y Kotlin compilando para diferentes versiones
**Solución**: Mantener consistencia en compileOptions y kotlinOptions

### ❌ "Plugin 'flutter_local_notifications' requires Android SDK 37"
**Causa**: compileSdk es 36, plugin requiere 37
**Solución**: Cambiar `compileSdk = 37` en build.gradle.kts

## Monitoreo de Nuevas Versiones

Para saber cuándo hay actualizaciones importantes:
1. Visitar https://pub.dev/ regularmente
2. Revisar notas de versión de paquetes críticos
3. Ejecutar `flutter pub outdated` mensualmente
4. Suscribirse a canales de Flutter/Dart para breaking changes

## Comandos Útiles

```bash
# Ver todas las versiones disponibles de un paquete
flutter pub outdated

# Actualizar todos los paquetes automáticamente (cuidado)
flutter pub upgrade

# Ver qué cambió en pubspec.lock
git diff pubspec.lock

# Ver errores de análisis
flutter analyze --fatal-infos

# Clean build completo
flutter clean
rm -r android/.gradle android/app/build
flutter pub get
```
