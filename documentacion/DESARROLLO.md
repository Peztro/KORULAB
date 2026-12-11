# Desarrollo

## Requisitos

- Flutter estable (probado con 3.50.1) y Dart 3.11 o superior.
- Android Studio o VS Code con el plugin de Flutter.
- Para Android: `minSdk` el de Flutter. El id de la app es `com.korulab.app`.
- Opcional: Python 3 con `numpy`, solo para regenerar los sonidos.

## Comandos

Todos se ejecutan en la raíz del repositorio (`korulab/`).

```powershell
flutter pub get                 # dependencias
flutter analyze                 # análisis estático (debe quedar sin errores ni warnings)
flutter test                    # todas las pruebas
dart format lib test            # formato
flutter run                     # ejecutar en el teléfono o emulador
flutter build apk --release     # APK de Android
dart run flutter_launcher_icons # regenerar iconos
```

`flutter analyze` debe decir **No issues found!**. La app usa
`package:material_ui/material_ui.dart` (no `package:flutter/material.dart`,
que Flutter 3.47+ marcó como deprecado). En archivos nuevos importa
`material_ui`.

## Dependencias principales

| Paquete | Para qué |
|---|---|
| `supabase_flutter` | Autenticación, base de datos, Realtime y Storage |
| `shared_preferences` | Copia local del progreso, ajustes y logros |
| `connectivity_plus` | Saber si hay red (franja "sin conexión") |
| `just_audio`, `audio_session` | Efectos de sonido (sin pedir el foco de audio) |
| `firebase_core`, `firebase_messaging` | Notificaciones push |
| `flutter_local_notifications`, `timezone` | Recordatorios locales |
| `local_auth` | Huella y rostro |
| `image_picker`, `crop_your_image` | Fotos de perfil y portada |
| `vibration` | Vibración al fallar |
| `material_ui` | Componentes de Material 3 (antes `flutter/material.dart`) |
| `google_fonts` | Fuente Nunito (9.x, ya compatible con `material_ui`) |

## Distribuir a los teléfonos

Las versiones de prueba llegan a los teléfonos con **Firebase App
Distribution**: cada persona instala la app *Firebase App Tester*, y cuando
hay versión nueva le llega un aviso para actualizar. No hace falta conectar
el teléfono al computador.

### Una sola vez

1. **Clave de firma de producción.** Todas las versiones deben ir firmadas
   con la misma clave o los teléfonos rechazan la actualización. Créala
   **fuera del repositorio** (Android Studio trae `keytool`):

   ```powershell
   New-Item -ItemType Directory -Force D:\PROYECTOS\KORULAB\claves
   & "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v -keystore D:\PROYECTOS\KORULAB\claves\korulab-produccion.jks -keyalg RSA -keysize 2048 -validity 10000 -alias korulab
   ```

   Pide dos contraseñas y unos datos (nombre, organización, país). Copia
   `android/key.properties.ejemplo` como `android/key.properties` y pon ahí
   la ruta y las contraseñas.

   > ⚠️ **Guarda una copia del `.jks` y de las contraseñas** en un lugar
   > seguro (un gestor de contraseñas o una memoria USB guardada). Si se
   > pierden, no se pueden publicar más actualizaciones de la app: habría
   > que desinstalarla en todos los teléfonos. Nunca los subas a git.

2. **Firebase CLI:** `npm install -g firebase-tools` y luego `firebase login`.
3. **En la consola de Firebase:** *App Distribution → Comenzar*, crea el
   grupo de probadores (el del proyecto tiene el alias `testers`) y agrega
   los correos o comparte su enlace de invitación.

### Cada versión nueva

```powershell
.\distribuir.ps1 -Notas "Qué cambió en esta versión"
```

El script sube el número de compilación en `pubspec.yaml`, compila
firmado y lo envía al grupo `testers`. Después sube el cambio de
`pubspec.yaml` a GitHub. Con `-SinSubir` solo compila.

Las cuentas que ya tienen una versión de depuración (instalada con
`flutter run`) deben **desinstalarla una vez** antes de instalar la de
App Distribution, porque están firmadas con claves distintas.

## Pruebas

```
test/
├── funciones_nuevas_test.dart   explicaciones, logros, misiones, retos, tareas, franja de conexión
├── juegos/                      lógica de DiverKoru
├── modelos/                     chat, perfil, imágenes
├── servicios/                   progreso, Koru, recordatorios, biometría...
├── widgets/                     botón de chats, Explora inicio
└── visual/                      pruebas de pantallas con imágenes de referencia

supabase/tests/                  pruebas del SQL con pgTAP (supabase test db)
```

Las pruebas del SQL necesitan Docker Desktop y la base local encendida;
los pasos están en [BASE_DE_DATOS.md](BASE_DE_DATOS.md#base-local-y-pruebas-del-sql).

## Convenciones

- **Español** en nombres nuevos, comentarios, textos de la app y documentación.
- Textos para estudiantes: claros, cercanos y en positivo ("¡Buen intento!",
  no "Fallaste").
- Cada botón de icono lleva `tooltip`. Cada elemento táctil hecho a mano
  (`GestureDetector` o `InkWell` sin texto) lleva `Semantics` con etiqueta.
- Lo que da ekostrellas **siempre** se valida en el servidor. Nunca sumes
  estrellas solo en el teléfono.
- Las llamadas a red de secciones opcionales (misiones, tareas, retos) deben
  fallar en silencio u ocultar la sección, nunca romper la pantalla.

## Cómo agregar…

### Una pregunta o unidad de fábrica

Edita `lib/datos/catalogo_cursos.dart`. Cada `Question` y
`FillBlankQuestion` lleva `explanation:`, y cada actividad de relacionar,
memoria u ordenar lleva su `explanation:` general. La prueba
`todas las preguntas y actividades base tienen explicación` falla si falta
alguna.

> Las unidades de fábrica ya están copiadas en la base de datos (las de
> `p.yuli`). Los cambios de **texto de explicaciones** llegan solos, por el
> mapa de respaldo de `cursos_docentes.dart`. Las preguntas nuevas, en
> cambio, hay que agregarlas desde el editor de unidades en la app.

### Un tipo de actividad nuevo

1. Modelo en `lib/modelos/modelos_curso.dart` (extiende `LessonActivity`).
2. JSON de ida y vuelta en `cursos_docentes.dart` (`_activityToJson` y
   `activityFromJson`), más su editor en `ActivityEditorPage`.
3. Pantalla en `lib/paginas/`. Al terminar, llama a
   `progressStats.reportLessonResult(...)` y muestra `ResultScreen`
   (pásale `explicacion:`).
4. Enlázala desde `pagina_curso.dart`.

### Un logro

Agrega un `Logro` a `catalogoLogros` en `lib/servicios/servicio_logros.dart`.
Si necesita un dato nuevo, añádelo a `DatosLogros` y cárgalo en `evaluar()`.

### Una misión

Edita `_misiones_vigentes()` y, si hace falta una medida nueva,
`_medida_mision()`, en una **migración nueva**. No cambies las migraciones
que ya se aplicaron.

### Un sonido

Los sonidos se generan con un script de Python, con timbre de marimba y
campanitas, en `assets/sonidos/` (mono, 22 050 Hz, 16 bits).

1. Agrega el valor al enum `SonidoKoru` en `servicio_sonidos.dart`.
2. Agrega un `.wav` con el mismo nombre en `assets/sonidos/`.
3. Úsalo con `sonar(SonidoKoru.tuSonido)`.

## Solución de problemas

| Síntoma | Causa probable |
|---|---|
| No aparecen misiones, tareas ni retos | Falta aplicar `20261206000000_misiones_retos_tareas.sql` o no hay conexión. |
| Llegan pushes de chats pero no de retos ni tareas | Hay que volver a desplegar `enviar-push`. |
| Las estrellas no suben sin conexión | Es normal: quedan en espera y se envían al volver la conexión. |
| No suena nada | Revisa **Ajustes → Sonido**, el volumen multimedia o el modo silencio (iPhone). |
