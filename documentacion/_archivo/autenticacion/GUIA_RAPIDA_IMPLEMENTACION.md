# Guía Rápida: Implementación de Biometría

## Inicio Rápido (5 minutos)

### 1. Verificar Disponibilidad

```dart
import 'package:local_auth/local_auth.dart';
import 'lib/servicios/servicio_biometrico.dart';

// Verificar si el dispositivo soporta biometría
final canUseBiometric = await BiometricAuthService.isBiometricAvailable();
print('Biometría disponible: $canUseBiometric');
```

### 2. Obtener Tipos de Biometría

```dart
final biometrics = await BiometricAuthService.getAvailableBiometrics();

for (var biometric in biometrics) {
  final name = BiometricAuthService.getBiometricName(biometric);
  print('Disponible: $name');
  // Salida: "Disponible: Huella Dactilar" o "Disponible: Reconocimiento Facial"
}
```

### 3. Autenticar Usuario

```dart
try {
  final authenticated = await BiometricAuthService.authenticate(
    reason: 'Verifica tu identidad para continuar',
  );
  
  if (authenticated) {
    print('✓ Autenticado exitosamente');
  } else {
    print('✗ Autenticación cancelada');
  }
} catch (e) {
  print('Error: $e');
}
```

### 4. Guardar Preferencia

```dart
// Después de login exitoso, preguntar al usuario:
bool enableBiometric = await showDialog(
  context: context,
  builder: (context) => AlertDialog(
    title: Text('¿Usar biometría?'),
    content: Text('¿Deseas usar biometría para próximos logins?'),
    actions: [
      TextButton(child: Text('No'), onPressed: () => Navigator.pop(context, false)),
      TextButton(child: Text('Sí'), onPressed: () => Navigator.pop(context, true)),
    ],
  ),
);

if (enableBiometric) {
  await BiometricAuthService.saveBiometricPreference(true);
  await BiometricAuthService.saveBiometricUser(username);
  print('Biometría habilitada para $username');
}
```

## Implementación Completa (10 minutos)

### Página de Login Biométrico

```dart
import 'package:flutter/material.dart';
import 'servicios/servicio_biometrico.dart';

class LoginPageWithBiometric extends StatefulWidget {
  @override
  _LoginPageWithBiometricState createState() => _LoginPageWithBiometricState();
}

class _LoginPageWithBiometricState extends State<LoginPageWithBiometric> {
  bool _biometricAvailable = false;
  bool _biometricEnabled = false;
  String _biometricType = '';
  
  @override
  void initState() {
    super.initState();
    _initBiometric();
  }
  
  Future<void> _initBiometric() async {
    // Verificar disponibilidad
    final available = await BiometricAuthService.isBiometricAvailable();
    final enabled = await BiometricAuthService.isBiometricEnabled();
    
    // Obtener tipo
    final biometrics = await BiometricAuthService.getAvailableBiometrics();
    final type = biometrics.isNotEmpty 
        ? BiometricAuthService.getBiometricName(biometrics.first)
        : 'Biometría';
    
    setState(() {
      _biometricAvailable = available;
      _biometricEnabled = enabled;
      _biometricType = type;
    });
  }
  
  Future<void> _loginWithBiometric() async {
    try {
      final authenticated = await BiometricAuthService.authenticate(
        reason: 'Accede a Korulab con tu $_biometricType',
      );
      
      if (authenticated) {
        final username = await BiometricAuthService.getBiometricUsername();
        // Navegar a home
        Navigator.of(context).pushReplacementNamed('/home', arguments: username);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Iniciar sesión')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (_biometricAvailable && _biometricEnabled) ...[
              Icon(Icons.fingerprint, size: 64, color: Colors.blue),
              SizedBox(height: 16),
              Text('Usa tu $_biometricType'),
              SizedBox(height: 24),
              ElevatedButton.icon(
                icon: Icon(Icons.fingerprint),
                label: Text('Autenticar con $_biometricType'),
                onPressed: _loginWithBiometric,
              ),
            ] else ...[
              Text('Login tradicional'),
              // Mostrar campos de usuario y contraseña
            ],
          ],
        ),
      ),
    );
  }
}
```

## Patrones Comunes

### Patrón 1: Fallback a Contraseña

```dart
Future<void> _loginFlow() async {
  // Intentar biometría primero
  if (_biometricEnabled) {
    try {
      final authenticated = await BiometricAuthService.authenticate(
        reason: 'Autentica con tu biometría',
      );
      if (authenticated) {
        return _navigateToHome();
      }
    } catch (e) {
      // Si falla, continuar con contraseña
    }
  }
  
  // Fallback: login por contraseña
  _showPasswordLogin();
}
```

### Patrón 2: Activar en Ajustes

```dart
Future<void> _toggleBiometric() async {
  if (_biometricEnabled) {
    // Desactivar
    await BiometricAuthService.clearBiometricData();
    setState(() => _biometricEnabled = false);
  } else {
    // Activar con verificación
    try {
      final authenticated = await BiometricAuthService.authenticate(
        reason: 'Verifica tu identidad para habilitar biometría',
      );
      
      if (authenticated) {
        await BiometricAuthService.saveBiometricPreference(true);
        await BiometricAuthService.saveBiometricUser(_username);
        setState(() => _biometricEnabled = true);
        _showSnackBar('Biometría habilitada');
      }
    } catch (e) {
      _showSnackBar('Error: $e');
    }
  }
}
```

### Patrón 3: Verificar Compatibilidad

```dart
Future<bool> _checkBiometricSupport() async {
  // Verificar si está disponible
  if (!await BiometricAuthService.isBiometricAvailable()) {
    _showError('Tu dispositivo no soporta biometría');
    return false;
  }
  
  // Verificar si hay tipos disponibles
  final biometrics = await BiometricAuthService.getAvailableBiometrics();
  if (biometrics.isEmpty) {
    _showError('No hay biometría registrada en el dispositivo');
    return false;
  }
  
  return true;
}
```

## Casos de Error Comunes

### Error: "deviceSupportsFallback no existe"

**Causa**: Versión antigua de `local_auth`

**Solución**: Actualizar en `pubspec.yaml`:
```yaml
dependencies:
  local_auth: ^2.3.0
```

### Error: "getAvailableBiometrics es null"

**Causa**: Biometría no configurada en dispositivo

**Solución**:
```dart
final biometrics = await BiometricAuthService.getAvailableBiometrics();
if (biometrics.isEmpty) {
  print('No hay biometría disponible');
  // Mostrar solo login tradicional
}
```

### Error: "Autenticación rechazada"

**Causa**: Usuario canceló o dispositivo bloqueado

**Solución**:
```dart
final authenticated = await BiometricAuthService.authenticate(
  reason: 'Mensaje claro para el usuario',
);

if (!authenticated) {
  print('Usuario canceló la autenticación');
  // Permitir reintentar o cambiar método
}
```

## Testing

### Test Unitario

```dart
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Verificar disponibilidad de biometría', () async {
    final available = await BiometricAuthService.isBiometricAvailable();
    expect(available, isA<bool>());
  });
  
  test('Obtener tipos de biometría', () async {
    final biometrics = await BiometricAuthService.getAvailableBiometrics();
    expect(biometrics, isA<List>());
  });
}
```

### Test en Dispositivo

```dart
// En el dispositivo de prueba:
// 1. Ir a Ajustes → Biometría
// 2. Registrar huella o facial
// 3. Abrir Korulab
// 4. Intentar login con biometría
// 5. Verificar que funciona
```

## Performance

### Optimizaciones

```dart
// ✓ Correcto: Cachear resultado
bool _biometricAvailable = false;

@override
void initState() {
  _initBiometric(); // Una sola vez
}

// ✗ Incorrecto: Verificar cada build
build() {
  isBiometricAvailable() // Llamada costosa en cada frame
}
```

### Tiempos Típicos

| Operación | Tiempo |
|-----------|---------|
| isBiometricAvailable() | ~50ms |
| getAvailableBiometrics() | ~100ms |
| authenticate() | Variable (depende de usuario) |
| saveBiometricUser() | ~10ms |

## Referencias Útiles

- **local_auth**: https://pub.dev/packages/local_auth
- **LocalAuthentication**: https://pub.dev/documentation/local_auth/latest/local_auth/LocalAuthentication-class.html
- **BiometricType**: https://pub.dev/documentation/local_auth/latest/local_auth/BiometricType.html

## Checklist de Implementación

- [ ] Importar `local_auth`
- [ ] Crear `BiometricAuthService`
- [ ] Verificar disponibilidad en `initState`
- [ ] Mostrar opción de biometría en login
- [ ] Guardar preferencias
- [ ] Implementar fallback a contraseña
- [ ] Probar en dispositivo real
- [ ] Documentar cambios
- [ ] Crear tests
- [ ] Deploy a App Store/Play Store
