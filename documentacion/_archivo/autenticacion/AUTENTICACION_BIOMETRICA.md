# Autenticación Biométrica en Korulab

## Descripción General

Korulab ahora soporta autenticación biométrica (huella dactilar y reconocimiento facial) para proporcionar una experiencia de login más rápida, segura y conveniente a los usuarios. Esta guía explica cómo funciona la autenticación biométrica en la aplicación.

## Características

- ✓ Soporte para huella dactilar
- ✓ Soporte para reconocimiento facial
- ✓ Fallback seguro a contraseña tradicional
- ✓ Detección automática de capacidades del dispositivo
- ✓ Almacenamiento seguro de preferencias
- ✓ Interfaz intuitiva y fluida
- ✓ Vibración háptica en intentos fallidos

## Cómo Funciona

### Flujo de Primer Inicio de Sesión

1. Usuario ingresa credenciales (usuario y contraseña)
2. Sistema valida las credenciales
3. **Si la validación es exitosa:**
   - Sistema detecta si el dispositivo soporta biometría
   - Muestra un diálogo preguntando si desea habilitar login biométrico
   - Si el usuario acepta, solicita verificación biométrica
   - Guarda las preferencias y datos de biometría
   - Navega a la pantalla principal

### Flujo de Próximos Inicios de Sesión

1. App detecta que biometría está habilitada
2. Muestra pantalla dedicada de login biométrico
3. **Usuario puede:**
   - Usar biometría (huella/facial) para acceso inmediato
   - Cambiar a login tradicional por contraseña si prefiere
4. Tras autenticación exitosa, accede a la app

## Componentes Técnicos

### 1. Servicio Biométrico (`lib/servicios/servicio_biometrico.dart`)

Gestiona toda la lógica de autenticación biométrica:

```dart
// Verificar disponibilidad
final available = await BiometricAuthService.isBiometricAvailable();

// Obtener tipos disponibles (huella, facial, iris)
final biometrics = await BiometricAuthService.getAvailableBiometrics();

// Autenticar con biometría
final authenticated = await BiometricAuthService.authenticate(
  reason: 'Autentica con tu huella para acceder a Korulab',
);

// Gestionar preferencias
await BiometricAuthService.saveBiometricPreference(true);
await BiometricAuthService.saveBiometricUser(username);
```

### 2. Widget de Login Biométrico (`lib/widgets/biometric_login_widget.dart`)

Proporciona interfaz visual para autenticación biométrica:

- **BiometricLoginWidget**: Widget principal de autenticación
- **BiometricAuthOptions**: Selector de método (biométrica vs contraseña)
- **BiometricSettingsPanel**: Panel de configuración en ajustes

### 3. Integración en Página de Login (`lib/paginas/pagina_login.dart`)

La página de login ahora incluye:

- Detección automática de biometría disponible
- Opción de cambiar entre métodos
- Interfaz adaptativa según estado
- Manejo de errores y fallbacks

## Almacenamiento de Datos

Korulab usa `SharedPreferences` para almacenar preferencias de manera segura:

```dart
// Claves almacenadas:
'biometric_enabled'      // bool: ¿Biometría habilitada?
'biometric_user_saved'   // bool: ¿Existe usuario con biometría?
'biometric_username'     // String: Usuario asociado
```

**Nota de Seguridad**: Las credenciales nunca se almacenan. Solo se guarda la preferencia de usar biometría y el usuario asociado. La verificación ocurre contra la base de datos en cada login.

## Casos de Uso

### Caso 1: Primer Login en Dispositivo

```
1. Usuario abre Korulab
2. Ve pantalla de login tradicional
3. Ingresa credenciales
4. Valida contra base de datos
5. Sistema pregunta: "¿Usar huella para próximos logins?"
6. Usuario acepta y verifica con huella
7. Se guarda la preferencia
8. Accede a la app
```

### Caso 2: Login Subsecuente

```
1. Usuario abre Korulab
2. Detecta biometría habilitada
3. Muestra pantalla de huella/facial
4. Usuario toca el área de biometría
5. Sistema verifica con sensores del dispositivo
6. Accede inmediatamente si es válido
```

### Caso 3: Cambio de Método

```
1. Usuario en pantalla de biometría
2. Toca "Usar contraseña"
3. Ingresa usuario y contraseña
4. Accede a la app
5. Biometría permanece habilitada para próximos logins
```

### Caso 4: Dispositivo sin Biometría

```
1. Sistema detecta ausencia de sensores
2. Oculta opción de biometría
3. Usa login tradicional
4. No muestra opción de habilitar biometría
```

## Requisitos del Dispositivo

### Mínimos Requeridos

- **Android 6.0+** (API 23) con sensores biométricos
- **Biometría habilitada en ajustes del dispositivo**
- Al menos un dedo o facial registrado en el dispositivo

### Verificación de Compatibilidad

La app verifica automáticamente:

```dart
// ¿El dispositivo puede usar biometría?
if (await BiometricAuthService.isBiometricAvailable()) {
  // Mostrar opciones de biometría
}

// ¿Qué tipos de biometría están disponibles?
final types = await BiometricAuthService.getAvailableBiometrics();
// Retorna: [BiometricType.fingerprint, BiometricType.face, ...]
```

## Manejo de Errores

### Autenticación Fallida

- Usuario rechaza o no completa biometría
- App muestra mensaje: "Autenticación fallida"
- Usuario puede reintentar o cambiar a contraseña

### Sin Biometría Registrada

- Usuario no tiene dedos/facial registrado en dispositivo
- Sistema detecta y desactiva opción
- Muestra: "Este dispositivo no tiene biometría habilitada"

### Timeout

- Usuario no responde en tiempo límite (15 segundos)
- Sistema cierra prompt automáticamente
- Usuario puede reintentar

### Dispositivo Bloqueado

- Si el dispositivo está bloqueado, la biometría se desactiva
- Sistema desbloquea con biometría del dispositivo primero
- Después verifica biometría de la app

## Configuración (Developers)

### Habilitar/Desahabilitar Biometría

```dart
// Habilitar
await BiometricAuthService.saveBiometricPreference(true);

// Desahabilitar (y limpiar datos)
await BiometricAuthService.clearBiometricData();
```

### Personalizar Mensajes

```dart
final authenticated = await BiometricAuthService.authenticate(
  reason: 'Tu mensaje personalizado aquí',
);
```

### Obtener Información

```dart
// ¿Está habilitada?
final enabled = await BiometricAuthService.isBiometricEnabled();

// ¿Hay usuario guardado?
final hasSaved = await BiometricAuthService.hasBiometricUser();

// ¿Cuál es el usuario?
final username = await BiometricAuthService.getBiometricUsername();
```

## Privacidad y Seguridad

### Principios Implementados

1. **No se almacenan datos biométricos**: Solo la preferencia se guarda
2. **Verificación en servidor**: Credenciales se validan contra BD
3. **Datos encriptados**: SharedPreferences usa encriptación del SO
4. **Fallback seguro**: Siempre disponible método tradicional
5. **Control del usuario**: Puede desahabilitar en cualquier momento

### Flujo de Seguridad

```
Usuario abre app
    ↓
¿Biometría habilitada?
    ├─ Sí → Solicita biometría al SO
    │   ├─ Válida → Obtiene username → Accede
    │   └─ Inválida → Muestra error → Puede reintentar
    │
    └─ No → Muestra login tradicional
        ├─ Ingresa credenciales
        ├─ Valida contra BD
        └─ Ofrece habilitar biometría
```

## Troubleshooting

### "Este dispositivo no soporta autenticación biométrica"

**Causa**: Dispositivo sin sensores o biometría deshabilitada

**Solución**:
1. Verificar que el dispositivo tenga sensores (huella/facial)
2. Ir a Ajustes → Biometría y datos biométricos
3. Registrar al menos un dedo o facial
4. Reiniciar la app

### "Autenticación biométrica cancelada"

**Causa**: Usuario cerró el diálogo o tocó "Atrás"

**Solución**:
1. Intentar nuevamente
2. Si falla, cambiar a login por contraseña
3. Verificar que dispositivo esté desbloqueado

### "Demasiados intentos fallidos"

**Causa**: Sistema del dispositivo bloqueó biometría tras múltiples fallos

**Solución**:
1. Esperar 30 segundos
2. Usar contraseña en su lugar
3. O desbloquear dispositivo con PIN

### Biometría no aparece en login

**Causa**: Biometría no está habilitada o usuario no tiene registrado

**Solución**:
1. Ir a Ajustes del dispositivo
2. Buscar "Biometría" o "Seguridad"
3. Registrar huella o facial
4. Reiniciar app

## Futuras Mejoras

Planeadas para próximas versiones:

- [ ] Soporte para múltiples usuarios con biometría
- [ ] Opción de PIN de respaldo configurable
- [ ] Recordar método de inicio de sesión
- [ ] Integración con notificaciones biométricas
- [ ] Análisis de patrones de biometría
- [ ] Soporte para biometría en otras operaciones críticas

## API Reference

### BiometricAuthService

#### Métodos Principales

```dart
// Verificar disponibilidad
static Future<bool> isBiometricAvailable()

// Obtener tipos disponibles
static Future<List<BiometricType>> getAvailableBiometrics()

// Autenticar usuario
static Future<bool> authenticate({required String reason})

// Autenticar solo con biometría (sin PIN)
static Future<bool> authenticateBiometricOnly({required String reason})

// Guardar preferencia
static Future<void> saveBiometricPreference(bool enabled)

// Verificar si está habilitada
static Future<bool> isBiometricEnabled()

// Verificar si existe usuario
static Future<bool> hasBiometricUser()

// Guardar usuario
static Future<void> saveBiometricUser(String username)

// Obtener usuario guardado
static Future<String?> getBiometricUsername()

// Limpiar datos
static Future<void> clearBiometricData()

// Obtener nombre descriptivo
static String getBiometricName(BiometricType type)
```

#### Tipos de Biometría

```dart
enum BiometricType {
  face,        // Reconocimiento facial
  fingerprint, // Huella dactilar
  iris,        // Iris (poco común)
  strong,      // Biometría fuerte
  weak         // Biometría débil
}
```

## Ejemplos de Implementación

### Ejemplo 1: Verificar Disponibilidad

```dart
final available = await BiometricAuthService.isBiometricAvailable();

if (available) {
  final biometrics = await BiometricAuthService.getAvailableBiometrics();
  final name = BiometricAuthService.getBiometricName(biometrics.first);
  print('Disponible: $name');
} else {
  print('Biometría no disponible en este dispositivo');
}
```

### Ejemplo 2: Flujo de Autenticación

```dart
try {
  final authenticated = await BiometricAuthService.authenticate(
    reason: 'Verifica tu identidad',
  );
  
  if (authenticated) {
    final username = await BiometricAuthService.getBiometricUsername();
    print('Bienvenido $username');
    // Navegar a app principal
  } else {
    print('Autenticación cancelada');
  }
} catch (e) {
  print('Error: $e');
  // Mostrar opción de login tradicional
}
```

### Ejemplo 3: Panel de Configuración

```dart
BiometricSettingsPanel(
  username: currentUser,
  onEnable: () {
    print('Biometría habilitada');
    // Actualizar UI
  },
  onDisable: () {
    print('Biometría deshabilitada');
    // Actualizar UI
  },
)
```

## Conclusión

La autenticación biométrica en Korulab proporciona una capa adicional de seguridad y conveniencia sin comprometer la privacidad del usuario. El sistema detecta automáticamente las capacidades del dispositivo y ofrece la mejor experiencia disponible.

Para más información, consulta:
- [local_auth Package](https://pub.dev/packages/local_auth)
- [Android Biometric Framework](https://developer.android.com/training/sign-in/biometric-auth)
- [Flutter Security Best Practices](https://flutter.dev/docs/testing/best-practices)
