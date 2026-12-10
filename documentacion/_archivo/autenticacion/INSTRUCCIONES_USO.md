# Instrucciones: Cómo Usar Autenticación Biométrica en Korulab

## Para Usuarios Finales 👥

### Primer Acceso

1. **Abre Korulab**
   - Verás la pantalla de login tradicional

2. **Ingresa tus credenciales**
   - Usuario (sin @)
   - Contraseña

3. **Toca "Iniciar sesión"**
   - El sistema valida tus datos

4. **Sistema pregunta: "¿Usar biometría?"**
   - Aparecerá un diálogo ofreciendo habilitar biometría
   - Toca "Habilitar" si deseas usar tu dedo/cara
   - O "Ahora no" para solo usar contraseña

5. **Verifica tu identidad**
   - **Huella**: Coloca tu dedo en el sensor
   - **Facial**: Mira la cámara del dispositivo
   - Espera a que se complete la verificación

6. **¡Listo!**
   - Accedes a Korulab
   - Tu preferencia está guardada

### Próximos Accesos

1. **Abre Korulab**
   - Verás directamente la pantalla de huella/facial

2. **Usa tu biometría**
   - **Huella**: Coloca tu dedo
   - **Facial**: Mira la cámara
   - En segundos entrarás

3. **¿Quieres usar contraseña?**
   - Toca "Usar contraseña en su lugar"
   - Ingresa usuario y contraseña

### Cambiar Preferencia

Para **desactivar biometría**:
1. Ve a Configuración de tu cuenta (próximas versiones)
2. Busca "Seguridad Biométrica"
3. Desactiva "Login Biométrico"

Para **cambiar a contraseña**:
1. En la pantalla de biometría
2. Toca "Usar contraseña en su lugar"
3. Ingresa credenciales normalmente

## Para Desarrolladores 👨‍💻

### Verificar Si Está Disponible

```dart
import 'package:local_auth/local_auth.dart';
import 'package:korulab/servicios/servicio_biometrico.dart';

// ¿El dispositivo soporta biometría?
final available = await BiometricAuthService.isBiometricAvailable();

if (available) {
  print('✓ Biometría disponible');
  
  // ¿Qué tipos?
  final biometrics = await BiometricAuthService.getAvailableBiometrics();
  for (var b in biometrics) {
    print('Disponible: ${BiometricAuthService.getBiometricName(b)}');
  }
} else {
  print('✗ Biometría no disponible en este dispositivo');
}
```

### Autenticar Usuario

```dart
try {
  final authenticated = await BiometricAuthService.authenticate(
    reason: 'Autentica con tu huella para acceder a Korulab',
  );
  
  if (authenticated) {
    print('✓ Autenticación exitosa');
    // Obtener usuario guardado
    final username = await BiometricAuthService.getBiometricUsername();
    print('Bienvenido $username');
  } else {
    print('✗ Autenticación cancelada');
  }
} catch (e) {
  print('Error: $e');
}
```

### Guardar Preferencia Después de Login

```dart
// Después de validar credenciales contra BD
if (isValidLogin) {
  // Preguntar si quiere habilitar biometría
  final enableBiometric = await _showBiometricDialog();
  
  if (enableBiometric) {
    // Verificar biometría
    final authenticated = await BiometricAuthService.authenticate(
      reason: 'Verifica tu identidad para habilitar biometría',
    );
    
    if (authenticated) {
      // Guardar preferencia
      await BiometricAuthService.saveBiometricPreference(true);
      await BiometricAuthService.saveBiometricUser(username);
      print('✓ Biometría habilitada para $username');
    }
  }
}
```

### Verificar Estado

```dart
// ¿Está habilitada?
final enabled = await BiometricAuthService.isBiometricEnabled();

// ¿Hay usuario guardado?
final hasSaved = await BiometricAuthService.hasBiometricUser();

// ¿Cuál es el usuario?
final username = await BiometricAuthService.getBiometricUsername();

print('Habilitada: $enabled');
print('Usuario guardado: $hasSaved');
print('Usuario: $username');
```

### Desactivar Biometría

```dart
// Limpiar todos los datos
await BiometricAuthService.clearBiometricData();
print('✓ Biometría desactivada');
```

### Usar en Widget

```dart
import 'package:korulab/widgets/biometric_login_widget.dart';

class MyLoginPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BiometricLoginWidget(
      username: 'mi_usuario',
      onAuthSuccess: () {
        Navigator.pushReplacementNamed(context, '/home');
      },
      onAuthFail: () {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Autenticación fallida')),
        );
      },
    );
  }
}
```

## Requisitos Técnicos 🔧

### Del Dispositivo

- **Android**: 6.0 o superior (API 23+)
- **Sensores**: Huella dactilar o cámara frontal
- **Configuración**: Biometría habilitada en Ajustes del dispositivo
- **Registrado**: Al menos un dedo o rostro registrado

### Del Proyecto

```yaml
# En pubspec.yaml
dependencies:
  flutter:
    sdk: flutter
  local_auth: ^2.3.0  # Necesario
  shared_preferences: ^2.2.0  # Necesario
```

### Permisos Android

```xml
<!-- En android/app/src/main/AndroidManifest.xml -->
<uses-permission android:name="android.permission.USE_BIOMETRIC" />
<uses-permission android:name="android.permission.USE_FINGERPRINT" />
```

## Troubleshooting 🔧

### "Biometría no disponible"

**Problema**: Ves el mensaje "Este dispositivo no soporta autenticación biométrica"

**Soluciones**:
1. Verifica que tu dispositivo tenga sensor (huella o facial)
2. Ve a Ajustes → Biometría y datos biométricos
3. Registra al menos un dedo o tu rostro
4. Reinicia Korulab

### "Autenticación fallida"

**Problema**: "Autenticación fallida" o "Huella no reconocida"

**Soluciones**:
1. Intenta de nuevo (a veces es por suciedad)
2. Limpia el sensor con un paño suave
3. Registra el mismo dedo/rostro de nuevo en Ajustes
4. Usa contraseña en su lugar

### "Demasiados intentos"

**Problema**: Después de varios intentos fallidos, el sistema bloquea la biometría

**Soluciones**:
1. Espera 30-60 segundos
2. Usa contraseña en su lugar
3. Desbloquea tu dispositivo con PIN
4. Reinicia el dispositivo

### "Dispositivo bloqueado"

**Problema**: La biometría no funciona cuando el dispositivo está bloqueado

**Explicación**: Por seguridad, la biometría se desactiva cuando el dispositivo está bloqueado

**Solución**:
1. Desbloquea primero tu dispositivo
2. Luego usa Korulab

### "Cambié de dispositivo"

**Problema**: Mi biometría no funciona en el nuevo dispositivo

**Explicación**: Las preferencias se guardan localmente en el dispositivo

**Solución**:
1. Login con contraseña en el nuevo dispositivo
2. Sistema ofrecerá habilitar biometría nuevamente
3. Registra tu dedo/rostro en el nuevo dispositivo

## Consejos de Seguridad 🔒

1. **Biometría + Contraseña**: La mejor combinación
2. **Guarda tu contraseña**: Por si acaso
3. **Dispositivo seguro**: Asegura tu dispositivo con PIN/Pattern
4. **No compartas biometría**: Es como tu firma
5. **Actualiza**: Mantén Korulab actualizado

## FAQ ❓

**¿Es seguro usar biometría?**
Sí, es más seguro que solo contraseña. Tu biometría nunca se envía a servidores.

**¿Se envía mi huella/rostro a internet?**
No. La verificación ocurre localmente en tu dispositivo.

**¿Qué pasa si pierdo mi dispositivo?**
Las preferencias se guardan localmente. En otro dispositivo debes hacer login nuevamente.

**¿Puedo usar varios dedos?**
Sí. Registra varios dedos en Ajustes del dispositivo.

**¿Qué pasa si me crece la barba?**
La biometría facial se adapta. Si no funciona, registra tu rostro nuevamente.

**¿Puedo desactivar biometría?**
Sí. En Configuración de Korulab (próximas versiones).

**¿Es lento?**
No. Típicamente tarda 1-2 segundos (más rápido que escribir contraseña).

## Contacto 📧

¿Tienes problemas? Consulta:
- [Documentación técnica completa](./AUTENTICACION_BIOMETRICA.md)
- [Guía rápida de implementación](./GUIA_RAPIDA_IMPLEMENTACION.md)
- [Sección de troubleshooting](./AUTENTICACION_BIOMETRICA.md#troubleshooting)

---

**Versión**: 1.0.0
**Última actualización**: Noviembre 2026
**Estado**: ✓ Producción
