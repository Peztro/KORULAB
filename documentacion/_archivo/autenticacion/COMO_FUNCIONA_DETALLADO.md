# 🔐 ¿Cómo Funciona la Autenticación Biométrica en Korulab?

## Diagrama General del Flujo

```
┌──────────────────────────────────────────────────────────────┐
│ Usuario Abre Korulab                                         │
└────────────────────┬─────────────────────────────────────────┘
                     │
                     ▼
┌──────────────────────────────────────────────────────────────┐
│ Sistema Verifica: ¿Biometría habilitada?                    │
│                                                              │
│ _initBiometrics() en pagina_login.dart                      │
└────────────┬────────────────────────────────┬────────────────┘
             │                                │
         SÍ (Usuario ya registró)          NO (Primera vez)
             │                                │
             ▼                                ▼
    ┌─────────────────────┐        ┌─────────────────────┐
    │ Mostrar Biometría   │        │ Mostrar Login       │
    │                     │        │ Usuario/Password    │
    │ • Huella dactilar   │        │                     │
    │ • Facial            │        │ • Campo usuario     │
    │ • Pulse Animation   │        │ • Campo password    │
    └────────┬────────────┘        └──────────┬──────────┘
             │                               │
             ▼                               ▼
    ┌─────────────────────┐        ┌─────────────────────┐
    │ Usuario coloca      │        │ Usuario ingresa     │
    │ dedo/mira cámara    │        │ credenciales        │
    │                     │        │                     │
    │ BiometricAuthService│        │ _login() method     │
    │ .authenticate()     │        │                     │
    └────────┬────────────┘        └──────────┬──────────┘
             │                               │
             ▼                               ▼
    ┌─────────────────────┐        ┌─────────────────────┐
    │ Sistema Verifica    │        │ Valida contra BD    │
    │ con OS del          │        │ DBService.validate  │
    │ dispositivo         │        │ Login()             │
    └────────┬────────────┘        └──────────┬──────────┘
             │                               │
        ✓ Válido ✗ Inválido            ✓ Válido ✗ Inválido
             │        │                  │        │
             ▼        ▼                  ▼        ▼
        Acceso    Reintentar        Acceso    Error
        OK        o Cambiar a       OK        msg
                  contraseña                   
```

## Paso a Paso Detallado

### 1️⃣ INICIALIZACIÓN (Cuando abres la app)

**Archivo**: `lib/paginas/pagina_login.dart` línea 46-64

```dart
@override
void initState() {
  super.initState();
  _animationController = AnimationController(...);
  _animationController.forward();
  _initBiometrics();  // ← AQUÍ COMIENZA TODO
}

Future<void> _initBiometrics() async {
  // 1. Preguntar al dispositivo: ¿Tienes biometría?
  final available = await BiometricAuthService.isBiometricAvailable();
  
  // 2. Pregunta a SharedPreferences: ¿Este usuario guardó biometría?
  final hasBiometricUser = await BiometricAuthService.hasBiometricUser();
  
  // 3. Obtener tipos (huella, facial, iris)
  final biometrics = await BiometricAuthService.getAvailableBiometrics();
  
  // 4. Obtener qué usuario está guardado
  final username = await BiometricAuthService.getBiometricUsername();
  
  // 5. Actualizar la pantalla
  setState(() {
    _biometricAvailable = available;
    _hasBiometricUser = hasBiometricUser && available;
    _showBiometric = _hasBiometricUser;  // ← Decide qué mostrar
  });
}
```

**¿Qué pasó?**
- Sistema consultó al dispositivo si tiene sensores
- Sistema consultó a SharedPreferences si biometría está guardada
- Sistema decidió qué mostrar (biometría vs contraseña)

---

### 2️⃣ PRIMER LOGIN (Usuario nuevo o sin biometría)

**Archivo**: `lib/paginas/pagina_login.dart` línea 105-140

```dart
Future<void> _login() async {
  // 1. Obtener lo que escribió el usuario
  final username = DBService.normalizeUsername(_usernameController.text);
  final password = _passwordController.text;
  
  // 2. Validar que no esté vacío
  if (username.isEmpty || password.isEmpty) {
    _showSnackBar('Por favor completa todos los campos');
    return;
  }
  
  setState(() => _isLoading = true);
  
  try {
    // 3. VERIFICAR CONTRA LA BASE DE DATOS
    final isValid = await DBService.validateLogin(
      username: username, 
      password: password
    );
    
    if (isValid) {
      // ✓ Login exitoso
      await DBService.saveSession(username);
      
      // 4. ¿Dispositivo soporta biometría Y biometría no está habilitada?
      if (mounted && _biometricAvailable && !_hasBiometricUser) {
        // Mostrar diálogo: ¿Usar biometría?
        _showBiometricSetupDialog(username);
      }
      
      // 5. Ir a pantalla principal
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => HomePage(username: username))
      );
    }
  } catch (e) {
    _showSnackBar('Error al iniciar sesión: $e');
  }
}
```

**¿Qué pasó?**
- Usuario ingresó usuario + contraseña
- Sistema validó contra base de datos
- Si es válido Y biometría está disponible → Ofrece habilitarla

---

### 3️⃣ ACTIVAR BIOMETRÍA (Tras primer login exitoso)

**Archivo**: `lib/paginas/pagina_login.dart` línea 144-165

```dart
void _showBiometricSetupDialog(String username) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Seguridad biométrica'),
      content: Text(
        '¿Te gustaría usar tu $_biometricType para inicios de sesión '
        'más rápidos y seguros?',
      ),
      actions: [
        // Opción 1: Ahora no
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Ahora no'),
        ),
        // Opción 2: Habilitar
        ElevatedButton(
          onPressed: () async {
            Navigator.pop(context);
            
            // 1. Solicitar verificación biométrica
            final authenticated = await BiometricAuthService.authenticate(
              reason: 'Verifica tu identidad para habilitar login biométrico',
            );
            
            if (authenticated) {
              // 2. Guardar preferencia en SharedPreferences
              await BiometricAuthService.saveBiometricPreference(true);
              // 3. Guardar el usuario
              await BiometricAuthService.saveBiometricUser(username);
              // 4. Actualizar estado
              _initBiometrics();
              _showSnackBar('Login biométrico habilitado');
            }
          },
          child: const Text('Habilitar'),
        ),
      ],
    ),
  );
}
```

**¿Qué pasó?**
- Sistema mostró diálogo preguntando si activar biometría
- Usuario eligió "Habilitar"
- Sistema solicitó verificación biométrica
- Sistema guardó preferencias en SharedPreferences
- Próximo login mostrará biometría

---

### 4️⃣ PRÓXIMOS LOGINS (Usuario ya registró biometría)

**Archivo**: `lib/paginas/pagina_login.dart` línea 258-268

```dart
// En el build(), decidir qué mostrar:

if (_showBiometric && _hasBiometricUser) ...[
  // ← MOSTRAR BIOMETRÍA
  BiometricLoginWidget(
    username: _biometricUsername,
    onAuthSuccess: _loginWithBiometric,  // ← Callback si autenticó
    onAuthFail: () => _showSnackBar('Autenticación fallida'),
  ),
  const SizedBox(height: 24),
  TextButton.icon(
    onPressed: _switchToPasswordLogin,  // ← Opción de cambiar
    icon: const Icon(Icons.lock),
    label: const Text('Usar contraseña en su lugar'),
  ),
] else ...[
  // ← MOSTRAR CONTRASEÑA
  // (campos de usuario y password)
]
```

**¿Qué pasó?**
- Sistema detectó biometría habilitada
- Mostró pantalla con huella/facial
- Usuario tiene opción de cambiar a contraseña

---

### 5️⃣ AUTENTICACIÓN CON BIOMETRÍA

**Archivo**: `lib/paginas/pagina_login.dart` línea 167-195

```dart
Future<void> _loginWithBiometric() async {
  setState(() => _isLoading = true);
  
  try {
    // 1. Solicitar al OS del dispositivo verificar biometría
    final authenticated = await BiometricAuthService.authenticate(
      reason: 'Autentica con tu $_biometricType para acceder a Korulab',
    );
    
    if (authenticated) {
      // 2. Si biometría fue válida, obtener el usuario guardado
      final username = await BiometricAuthService.getBiometricUsername();
      
      if (username != null && mounted) {
        // 3. Ir a pantalla principal directamente
        // (NO necesita validar contra BD porque ya está guardado)
        final route = MaterialPageRoute(
          builder: (_) => HomePage(username: username)
        );
        Navigator.of(context).pushReplacement(route);
      }
    } else {
      // Usuario canceló o biometría falló
      _showSnackBar('Autenticación biométrica cancelada');
    }
  } catch (e) {
    _showSnackBar('Error en autenticación biométrica: $e');
  }
}
```

**¿Qué pasó?**
- Sistema pidió al OS verificar biometría
- Usuario colocó dedo/miró cámara
- Sistema verificó (sin enviar datos a servidor)
- Si es válido → Acceso directo (sin validar BD)

---

## 🔍 Los Tres Servicios Clave

### A) BiometricAuthService (lib/servicios/servicio_biometrico.dart)

Gestiona todo sobre biometría:

```dart
class BiometricAuthService {
  // Verificar disponibilidad
  static Future<bool> isBiometricAvailable()
  
  // Obtener tipos
  static Future<List<BiometricType>> getAvailableBiometrics()
  
  // Autenticar
  static Future<bool> authenticate({required String reason})
  
  // Guardar/obtener preferencias
  static Future<void> saveBiometricUser(String username)
  static Future<String?> getBiometricUsername()
  static Future<void> saveBiometricPreference(bool enabled)
  
  // Limpiar
  static Future<void> clearBiometricData()
}
```

### B) DBService (lib/servicio_bd.dart)

Valida credenciales contra base de datos:

```dart
class DBService {
  static Future<bool> validateLogin({
    required String username,
    required String password,
  })
}
```

### C) BiometricLoginWidget (lib/widgets/biometric_login_widget.dart)

Interfaz visual con animaciones:

```dart
class BiometricLoginWidget extends StatefulWidget {
  final String username;
  final VoidCallback onAuthSuccess;
  final VoidCallback? onAuthFail;
}
```

---

## 📊 Diagrama de Datos

```
INICIO
  │
  ├─→ ¿Dispositivo tiene biometría?
  │   └─→ (Verifica con OS)
  │
  ├─→ ¿Usuario guardó biometría?
  │   └─→ (Lee SharedPreferences)
  │       ├─ Clave: "biometric_enabled" (bool)
  │       ├─ Clave: "biometric_user_saved" (bool)
  │       └─ Clave: "biometric_username" (String)
  │
  ├─→ ¿Qué tipos de biometría? (huella/facial/iris)
  │   └─→ (Verifica con OS)
  │
  └─→ DECISIÓN
      ├─ SI: Mostrar pantalla de biometría
      └─ NO: Mostrar usuario/password
```

---

## 🔐 Flujo de Seguridad

```
Usuario coloca dedo
       ↓
OS del dispositivo verifica
(NO se envía a Internet)
       ↓
¿Es válido?
    ├─ SÍ → Obtener username guardado → Accede
    └─ NO → Mostrar error → Reintentar
```

**Importante**: Las credenciales NO se validan contra BD con biometría
- Biometría = Desbloquear el dispositivo (confiamos)
- Username = Ya está guardado en el dispositivo

---

## 🎯 Estados de la Pantalla

```
Estado 1: CARGANDO (initState)
├─ Sistema verifica biometría disponible
├─ Sistema lee SharedPreferences
└─ Sistema detecta tipo de biometría

Estado 2: SIN BIOMETRÍA
├─ Mostrar campos usuario/password
├─ Botón "Iniciar sesión"
└─ Botón "Usar huella/facial" (si disponible)

Estado 3: CON BIOMETRÍA
├─ Mostrar icono de huella/facial (PulseAnimation)
├─ Mostrar username guardado
├─ Botón "Autenticar"
└─ Link "Usar contraseña"

Estado 4: AUTENTICANDO
├─ Mostrar "Aguardando verificación..."
├─ Deshabilitar botones
└─ Desplegar prompt de biometría del OS

Estado 5: ÉXITO
├─ Mostrar checkmark
├─ Mensaje verde "Autenticación exitosa"
└─ Ir a HomePage

Estado 6: FALLO
├─ Mostrar X rojo
├─ Mensaje "Autenticación fallida"
└─ Permitir reintentar
```

---

## 💾 Almacenamiento

### SharedPreferences (Seguro)
```
Dispositivo:
  ├─ biometric_enabled: true/false
  ├─ biometric_user_saved: true/false
  └─ biometric_username: "mi_usuario"
```

### Base de Datos Korulab (Servidor)
```
Solo validación de credenciales
NO se guarda data biométrica
```

---

## ✅ Checklist: ¿Cómo Fluye?

1. ✓ Abres app → `_initBiometrics()` verifica estado
2. ✓ Primera vez → Muestra usuario/password
3. ✓ Ingresa credenciales → `_login()` valida contra BD
4. ✓ Login exitoso → Pregunta "¿Usar biometría?"
5. ✓ Usuario acepta → `_showBiometricSetupDialog()`
6. ✓ Verifica biometría → `BiometricAuthService.authenticate()`
7. ✓ Guarda preferencia → `saveBiometricUser()`
8. ✓ Próximo login → `_showBiometric = true`
9. ✓ Muestra biometría → `BiometricLoginWidget`
10. ✓ Coloca dedo → `_loginWithBiometric()`
11. ✓ Acceso directo → `HomePage()`

---

**Resumen**: La app detecta capacidades → Ofrece biometría → Usuario configura → Próximos logins son más rápidos con solo huella/cara.
