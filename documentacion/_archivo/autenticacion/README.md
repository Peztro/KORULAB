# Documentación de Autenticación Biométrica

Bienvenido a la documentación de autenticación biométrica en Korulab. Esta carpeta contiene toda la información necesaria para entender, implementar y usar la autenticación biométrica (huella dactilar y reconocimiento facial) en la aplicación.

## Archivos Principales

### 🎯 [COMO_FUNCIONA_DETALLADO.md](COMO_FUNCIONA_DETALLADO.md)
**Explicación paso a paso con diagramas**

- Diagrama general del flujo completo
- Los 5 pasos principales explicados
- Código comentado para cada paso
- Los 3 servicios clave
- Diagrama de datos
- Flujo de seguridad
- Estados de la pantalla
- Checklist: cómo fluye

**Ideal para**: Entender exactamente qué hace cada línea de código

### 📖 [AUTENTICACION_BIOMETRICA.md](AUTENTICACION_BIOMETRICA.md)
**Documentación completa y detallada**

- Descripción general del sistema
- Características principales
- Flujos de autenticación
- Componentes técnicos
- Almacenamiento de datos
- Casos de uso completos
- Troubleshooting
- API Reference completa
- Ejemplos de implementación

**Ideal para**: Referencia técnica completa y troubleshooting

### 🚀 [GUIA_RAPIDA_IMPLEMENTACION.md](GUIA_RAPIDA_IMPLEMENTACION.md)
**Guía de inicio rápido y ejemplos prácticos**

- Inicio rápido (5 minutos)
- Implementación completa (10 minutos)
- Patrones comunes
- Casos de error comunes
- Testing
- Performance
- Checklist de implementación

**Ideal para**: Empezar rápido o buscar ejemplos de código

### 📚 [INSTRUCCIONES_USO.md](INSTRUCCIONES_USO.md)
**Guía para usuarios finales y desarrolladores**

- Instrucciones paso a paso para usuarios
- Códigos de ejemplo para desarrolladores
- Requisitos técnicos
- Troubleshooting común
- FAQ
- Consejos de seguridad

**Ideal para**: Usuarios finales y desarrolladores nuevos

## Inicio Rápido

### Para Usuarios Finales

1. **Primera vez**: Ingresa tu usuario y contraseña
2. **Sistema pregunta**: ¿Usar biometría para próximos logins?
3. **Verifica**: Usa tu huella o facial
4. **Próximas veces**: Solo abre la app y usa tu dedo o cara

### Para Desarrolladores

```dart
// Verificar si está disponible
final available = await BiometricAuthService.isBiometricAvailable();

// Autenticar
final authenticated = await BiometricAuthService.authenticate(
  reason: 'Verifica tu identidad',
);

// Guardar preferencia
await BiometricAuthService.saveBiometricUser(username);
```

## Características Principales

✓ **Seguridad**: Biometría del dispositivo + validación en servidor
✓ **Conveniencia**: Login instantáneo sin escribir contraseña
✓ **Privacidad**: No se almacenan datos biométricos
✓ **Compatibilidad**: Funciona con huella y facial
✓ **Fallback**: Siempre disponible opción de contraseña
✓ **Control**: Usuario puede desahabilitar cuando quiera

## Flujos Principales

### Primer Login
```
Usuario → Ingresa credenciales → Valida BD → 
¿Habilitar biometría? → Verifica → Guarda preferencia → Accede
```

### Próximos Logins
```
Usuario → ¿Biometría habilitada? → Sí → Verifica biometría → Accede
                                    ↓
                               No → Contraseña tradicional
```

### Cambiar Método
```
Pantalla de biometría → "Usar contraseña" → Login tradicional
                    ↓
           Biometría permanece habilitada
```

## Componentes del Sistema

### 1. Servicio Biométrico
**Archivo**: `lib/servicios/servicio_biometrico.dart`

Gestiona toda la lógica de autenticación:
- Verificación de disponibilidad
- Tipos de biometría
- Autenticación
- Almacenamiento de preferencias

### 2. Widget de Login
**Archivo**: `lib/widgets/biometric_login_widget.dart`

Interfaz visual:
- `BiometricLoginWidget`: Pantalla de autenticación
- `BiometricAuthOptions`: Selector de método
- `BiometricSettingsPanel`: Panel de configuración

### 3. Página de Login
**Archivo**: `lib/paginas/pagina_login.dart`

Integración completa:
- Detección automática
- Cambio entre métodos
- Manejo de errores
- Ofrecimiento de activación

## Seguridad

### Datos Almacenados

```
✓ Preferencia de usar biometría (bool)
✓ Usuario guardado (String)
✗ Credenciales (nunca se almacenan)
✗ Datos biométricos (nunca se guardan)
```

### Flujo Seguro

1. Usuario verifica con biometría del dispositivo
2. Sistema obtiene username guardado
3. Se validan credenciales contra base de datos
4. Si son válidas, usuario accede

### Privacidad

- La biometría NO se envía a servidores
- Solo se verifica localmente en el dispositivo
- Usuario puede desahabilitar en cualquier momento
- Los datos están encriptados por el SO

## Resolución de Problemas

### "Biometría no aparece"
- Verificar que dispositivo tenga sensores
- Registrar huella o facial en Ajustes
- Reiniciar la app

### "Autenticación fallida"
- Intentar nuevamente
- Cambiar a contraseña
- Verificar que dispositivo esté desbloqueado

### "Dispositivo sin biometría"
- Es normal, usar contraseña
- App detecta automáticamente
- Sin biometría = login tradicional

## APIs Principales

```dart
// Verificación
isBiometricAvailable()           // ¿Está disponible?
getAvailableBiometrics()        // ¿Qué tipos?
isBiometricEnabled()            // ¿Está habilitada?
hasBiometricUser()              // ¿Hay usuario?

// Autenticación
authenticate(reason)            // Autenticar

// Almacenamiento
saveBiometricUser(username)    // Guardar usuario
getBiometricUsername()          // Obtener usuario
saveBiometricPreference(bool)  // Guardar preferencia
clearBiometricData()            // Limpiar todo

// Utilidades
getBiometricName(type)          // Nombre descriptivo
```

## Testing

### En Dispositivo Real

1. Abrir Korulab
2. Hacer login con usuario/contraseña
3. Sistema ofrece biometría
4. Verificar con dedo/cara
5. Cierra sesión
6. Abre nuevamente
7. Usa biometría para acceder

### Automatizado

```dart
test('Biometría disponible', () async {
  final available = await BiometricAuthService.isBiometricAvailable();
  expect(available, isA<bool>());
});
```

## Requisitos Mínimos

- **Android**: 6.0+ (API 23)
- **Dispositivo**: Sensor de huella o facial
- **Configuración**: Biometría habilitada en Ajustes
- **Registrado**: Al menos un dedo o facial

## Futuras Mejoras

- [ ] Múltiples usuarios con biometría
- [ ] PIN de respaldo configurable
- [ ] Recordar método de login
- [ ] Biometría en otras operaciones
- [ ] Análisis de patrones
- [ ] Integración con notificaciones

## Contacto y Soporte

Para preguntas o problemas:

1. Consultar [AUTENTICACION_BIOMETRICA.md](AUTENTICACION_BIOMETRICA.md) para detalles técnicos
2. Ver [GUIA_RAPIDA_IMPLEMENTACION.md](GUIA_RAPIDA_IMPLEMENTACION.md) para ejemplos
3. Revisar sección "Troubleshooting" en ambos documentos

## Cambios Recientes

### v1.0.0 (Actual)

✓ Sistema de autenticación biométrica completamente funcional
✓ Soporte para huella dactilar y reconocimiento facial
✓ Fallback automático a contraseña
✓ Interfaz fluida con animaciones
✓ Documentación completa
✓ Testing en dispositivo real (Samsung Galaxy S24 Ultra)

## Licencia y Atribuciones

Desarrollado para Korulab usando:
- `local_auth: ^2.3.0` - Autenticación biométrica
- `shared_preferences` - Almacenamiento de preferencias
- Flutter 3.24.0+

---

**Última actualización**: Noviembre 2026
**Versión**: 1.0.0
**Estado**: Producción ✓
