# Historial de cambios

## 13 de diciembre de 2026

### Menús de profes y administradores
- Todo lo del colegio está ahora en la primera pestaña, en bloques:
  - Profe (**Panel**): *Mis estudiantes* (Cursos y códigos, Tareas, Avance
    por unidad, Perfiles), *Contenido* (un solo botón *Crear contenido*) y
    *Convivencia* (Moderación con contador).
  - Admin (**Consola del colegio**): *Mi colegio* (Cursos y códigos, Cuentas
    y roles, Perfiles) y *Comunicación* (Publicar aviso, Moderación, PQRS).
  - Superadmin: bloque *Equipo KORULAB* con el Panel KORULAB.
- El menú lateral queda solo para lo personal: Mensajes, Ayuda y PQRS,
  Ajustes y Cerrar sesión.
- "Panel de cursos" pasó a llamarse **Avance por unidad**, para no
  confundirlo con los cursos (grupos) del colegio.

## 12 de diciembre de 2026

### Instituciones y grupos (fase 1)
- Cada colegio es un espacio aislado: perfiles, amigos, chats, Korublog,
  avisos, PQRS, unidades, tareas, ranking, moderación y panel del profe
  solo muestran a los de la misma institución. Todo lo existente quedó en la
  institución 1.
- Grupos (cursos) con un código de 8 caracteres. Al registrarse se escribe
  el código del grupo y la app confirma a qué grupo y colegio entra. Una
  cuenta sin institución ve la pantalla *Únete a tu grupo*.
- Profes y administradores: menú *Mi colegio → Grupos* para crear grupos,
  copiar el código, ver y quitar personas, archivar y generar código nuevo.
- El ranking de DiverKoru es del colegio (y ya acepta un grupo, para la
  fase 4). `enviar-push` manda avisos y tareas solo al colegio.
- La exigencia de autorización del acudiente pasó a cada institución.
- Migración `20261212000000_instituciones_y_grupos.sql` y 36 pruebas pgTAP
  (`supabase/tests/instituciones.test.sql`).
- `20261213000000_colegio_testers.sql`: `koruadm` y `korucol` son los
  superadmin; la institución 1 se llama "Cuentas testers" y sus profes y
  estudiantes quedaron en "Grupo prueba".
- La bienvenida de Koru sale después del código del grupo, la política y el
  cambio de contraseña, no encima de ellos.

### Panel KORULAB
- Los superadmin crean colegios (con su curso "Coordinación"), crean cursos
  en cualquier colegio y nombran a los administradores de cada uno, desde
  *Panel KORULAB* en el menú.
- Los administradores de cada colegio crean y editan los cursos de su
  colegio. Los profes ven los cursos y sus códigos, sin editarlos.
- Migración `20261214000000_panel_korulab.sql` y 22 pruebas pgTAP nuevas
  (`supabase/tests/panel_korulab.test.sql`).

## 10 de diciembre de 2026

### Protección de datos (Ley 1581)
- Borradores de la Política de tratamiento de datos, la autorización para
  acudientes y el aviso de privacidad en `documentacion/legal/` (pendientes
  de revisión por el colegio).
- Al registrarse hay que aceptar la política, y al entrar se pide aceptar la
  versión vigente si cambió. Cada aceptación queda guardada con su versión y
  fecha.
- Ajustes → Privacidad: ver la política y, para estudiantes, *Eliminar mi
  cuenta* (borra datos y fotos).
- En la ficha del estudiante, el profe registra la autorización del
  acudiente. Si el colegio la exige (`exigir_autorizacion_acudiente`), los
  estudiantes sin ella no pueden usar chats ni subir fotos de perfil, de
  portada o de chat.
- Migración `20261211000000_privacidad_y_autorizaciones.sql` y 26 pruebas
  pgTAP nuevas (`supabase/tests/privacidad.test.sql`).

### Técnico
- Distribución con Firebase App Distribution: firma de producción leída de
  `android/key.properties` (fuera de git) y script `distribuir.ps1`, que
  sube el número de versión, compila y envía al grupo `testers`. Se quitó
  `build.ps1`, que apuntaba a una ruta vieja.
- Pruebas del SQL con pgTAP (`supabase/tests/`, 37 comprobaciones de
  economía, misiones, retos y permisos) sobre una base local con Docker.
  Para poder crearla desde cero se agregó la migración de línea base
  `20261001000000_esquema_base.sql`, y la base local usa los puertos 553xx.
- La documentación pasó a `korulab/documentacion/`, dentro del repositorio.
- `enviar-push` ya no acepta llamadas de cualquiera: exige la clave
  compartida `x-push-secreto` que envía el disparador (migración
  `20261210000000_push_con_secreto.sql`, secreto `PUSH_SECRETO`).
- Migraciones con la CLI de Supabase: se renombraron a versión de 14
  dígitos (había tres con `20261010`), el proyecto quedó enlazado y
  `supabase/.temp/` entró al `.gitignore`.
- Se dividieron los tres archivos más grandes, solo moviendo código, sin
  cambios de funcionamiento:
  - `pagina_inicio.dart`: de 2094 a 957 líneas, más `inicio/`.
  - `paginas_soporte.dart`: de 2366 a 61 líneas, más `soporte/`.
  - `pagina_mensajes.dart`: de 1943 a 686 líneas, más `mensajes/`.
- Migración a `material_ui`: 82 archivos dejan `flutter/material.dart`,
  `google_fonts` sube a 9.0.0 y `flutter analyze` queda sin avisos.
- Misiones del día pasó a "¿Qué hacemos hoy?" con estilo de mosaico, y Mis
  logros pasó a DiverKoru.

## 2 de diciembre de 2026

### Para estudiantes
- **Explicaciones.** En quiz y completar, al responder aparece el "¿Por
  qué?" de la respuesta correcta. Al terminar cualquier actividad aparece la
  tarjeta "Lo que aprendiste". Las 9 unidades de fábrica traen 80
  explicaciones (53 de preguntas y 27 de actividades).
- **Misiones** diarias (3, una de ellas rotativa) y semanales (4), con
  ekostrellas que paga el servidor.
- **Logros**: 17 insignias de bronce, plata y oro.
- **Retos entre amigos** en DiverKoru: retar, aceptar, jugar, ganar 10 ⭐ y
  recibir notificaciones.
- **Tareas**: tarjeta en Inicio, lista con el avance y botón para ir a la
  unidad.
- **Sonidos** propios (11 efectos), con interruptor en Ajustes.
- **Aviso de sin conexión** en toda la app. Las lecciones pendientes se
  reenvían solas al volver la conexión.
- **Accesibilidad**: etiquetas para el lector de pantalla en opciones de
  respuesta, cartas de memoria, tarjetas de relacionar, canecas, avatares,
  fotos, misiones y logros.

### Para profes
- Campo **Explicación** en cada pregunta y **Explicación general** en cada
  actividad del editor de unidades.
- **Tareas** con fecha límite y estado de entrega por estudiante.
- **Panel de cursos**: avance por estudiante, preguntas que más falla el
  grupo y copia del informe como CSV.

### Técnico
- Migración `20261206000000_misiones_retos_tareas.sql`, también añadida al final
  de `schema.sql`. **Hay que aplicarla en Supabase.**
- Notificaciones push: `ServicioPush` deja `getToken`/`onTokenRefresh`
  (deprecados) y usa `register()`/`onRegistered`, que entregan el FID.
  `enviar-push` envía con `fid` o con `token` según `plataforma`.
- `enviar-push`: avisos de reto nuevo, reto decidido y tarea nueva. **Hay
  que volver a desplegarla.**
- Paquetes nuevos: `connectivity_plus`, `just_audio` y `audio_session` (`audioplayers` no compila con Android Gradle Plugin 9).
- Servicios nuevos: `servicio_conexion`, `servicio_sonidos`,
  `servicio_misiones`, `servicio_logros`, `servicio_retos` y
  `servicio_tareas`.
- `ProgressStats.referenciaDe()` (antes privado) y `reintentarPendientes()`.
- Nuevas pruebas en `test/funciones_nuevas_test.dart`.
- Documentación reescrita. La anterior quedó en `documentacion/_archivo/`.

## Hasta noviembre de 2026

Resumen de lo que ya existía (ver las migraciones para el detalle):
economía en el servidor (20261205), bloqueos y reportes (20261204),
notificaciones push (20261201–02), ranking de DiverKoru (20261129–30),
amigos y chats (20261126–28), fotos de perfil en Storage (20261124–25),
perfil público, portada, avisos y PQRS (20261009–17).
