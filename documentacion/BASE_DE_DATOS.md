# Base de datos (Supabase)

Proyecto: `rnsxdjmywwweqkrxasjg.supabase.co`. La app usa la llave pública
(*publishable*), que puede ir en el código. La seguridad depende de las
reglas por fila (RLS) y de las funciones `security definer`.

- `supabase/schema.sql`: **esquema completo**, con todas las
  migraciones aplicadas en orden. Sirve para montar un proyecto nuevo desde
  cero.
- `supabase/migrations/`: cada cambio por separado, para aplicarlo
  sobre un proyecto que ya existe.

## Migraciones

Se aplican con la **CLI de Supabase** (el proyecto ya está enlazado con
`supabase link`). Cada archivo se llama `AAAAMMDDhhmmss_nombre.sql` y
indica de cuál depende.

```powershell
supabase migration new nombre_corto   # crea la migración vacía con la versión
supabase migration list --remote      # qué está aplicado en el servidor
supabase db push --remote             # aplica las nuevas, en orden
```

- No edites una migración ya aplicada: crea una nueva.
- Al final de cada migración nueva, cópiala también al final de
  `schema.sql` (el esquema completo para instalar desde cero).
- La primera migración, `20261001000000_esquema_base.sql`, es la **línea
  base**: el esquema que existía antes de usar migraciones. En el proyecto
  real ya estaba y solo se marcó como aplicada. Sirve para que la base
  local se pueda crear desde cero.

### Base local y pruebas del SQL

Necesitan Docker Desktop abierto.

```powershell
supabase start -x imgproxy,mailpit,studio,edge-runtime,logflare,vector,supavisor,postgres-meta
supabase test db          # corre supabase/tests/*.test.sql (pgTAP)
supabase db reset         # vuelve a crear la base local con todas las migraciones
supabase stop             # apaga la base local
```

- La base local usa los puertos **553xx** (no los 543xx por defecto),
  porque Windows tiene reservado el rango 54274–54373.
- Sin `--remote`, los comandos van a la base local; con `--remote`, al
  proyecto real.
- `supabase/tests/economia_misiones_retos.test.sql` prueba con 37
  comprobaciones las reglas que dan o quitan ekostrellas: actividades,
  repeticiones, compras, ayudas, doble de ekostrellas, tope de juegos,
  partidas en ráfaga, misiones, retos entre amigos y permisos (sin sesión,
  anon, solo profes). Todo corre en una transacción que se deshace.
- Al cambiar una regla de economía, misiones o retos, actualiza o agrega
  pruebas ahí y corre `supabase test db` antes de `db push --remote`.
- Hasta el 10 de diciembre de 2026 las migraciones se aplicaban a mano en el
  SQL Editor. Ese día se renombraron a 14 dígitos y se marcaron como
  aplicadas con `supabase migration repair`.

| Archivo | Qué agrega |
|---|---|
| `20261001000000_esquema_base` | Línea base: perfiles, Korublog, PQRS, lecciones y cursos de profes, diario, progreso. |
| `20261009` – `20261017` | Avisos y PQRS, borrar cuentas, fijar publicaciones, tiempo real, perfil público, género, portada, ocultar correos. |
| `20261124`, `20261125` | Fotos de perfil en Storage. |
| `20261126` – `20261128` | Amigos y chats, imágenes en chats, amistades automáticas por rol. |
| `20261129`, `20261130` | Ranking de DiverKoru. |
| `20261201`, `20261202` | Notificaciones push (mensajes, avisos, amistades, Korublog). |
| `20261203` | El progreso de aprendizaje es privado en el perfil público. |
| `20261204` | Bloqueos y reportes. |
| `20261205000000_economia_en_servidor` | Ekostrellas, racha, tienda y partidas controladas por el servidor. |
| `20261206000000_misiones_retos_tareas` | Misiones, retos entre amigos, tareas, respuestas por pregunta y funciones del panel del profe. |
| `20261210000000_push_con_secreto` | El disparador de push envía la clave de Vault `push_secreto`; `enviar-push` rechaza llamadas sin ella. |


## Tablas

| Tabla | Contenido | Quién la lee o escribe |
|---|---|---|
| `profiles` | Usuario, nombre, rol, fotos, biografía... | Cada uno la suya; el staff, todas. Datos públicos en la vista `public_profiles`. |
| `profile_private` | Correo. | Solo el dueño o el admin. |
| `teacher_courses` | Unidades: título y `activities` (JSON). | Todos leen; el profe autor o el admin editan. |
| `teacher_lessons` | Lecciones sueltas (Ruta Eko o Ekonsejos). | Igual que la anterior. |
| `user_progress` | Copia del progreso (JSON) para sincronizar teléfonos. | El dueño; el staff lee. |
| `economia` | Ekostrellas, racha, último día, inventario. | **Solo funciones.** |
| `ganancias` | Cada vez que se ganan estrellas: `origen` (`actividad`, `juego`, `mision`, `reto`), `referencia` y `dia`. Evita cobrar dos veces. | **Solo funciones.** |
| `partidas` | Partidas de DiverKoru (juego, valor, fecha). | **Solo funciones.** |
| `diverkoru_records` | Mejor marca por juego (ranking). | Funciones; ranking por RPC. |
| `retos_amigos` | Retos: retador, retado, juego, marca, estado y vencimiento. | Cada parte ve los suyos; se cambian solo con funciones. |
| `tareas` | Tarea: profe, unidad (`curso_id`), título, instrucciones, fecha límite. | Todos leen; el staff crea las suyas; el autor o el admin editan. |
| `respuestas_actividad` | Cada respuesta de quiz o completar: referencia, pregunta, correcta. | Cada uno inserta las suyas; el staff lee. |
| `discussion_spaces`, `discussion_replies` | Korublog. | Autenticados; el staff modera. |
| `eco_journal_entries`, `eco_journal_photos` | Diario de retos ecológicos. | El dueño. |
| `friendships`, `direct_messages` | Amigos y chats. | Las partes. |
| `bloqueos`, `reportes` | Moderación. | Funciones y staff. |
| `messages`, `support_requests` | Avisos generales y PQRS. | Según el rol. |
| `push_tokens`, `push_enviados` | Teléfonos y avisos ya enviados. | Solo funciones y la Edge Function. |

## Economía

Todo lo que da o gasta ekostrellas pasa por estas funciones. El día se cuenta
en hora de Colombia (`hoy_colombia()`) y la semana va de lunes a domingo
(`semana_colombia()`).

| Función | Qué hace | Topes |
|---|---|---|
| `mi_economia()` | Saldo, racha e inventario. Aplica protectores si faltaste días. | — |
| `registrar_actividad(ref, correctas, total)` | Racha y estrellas por actividad. | 50 ⭐ la primera vez; al repetir, 10 ⭐ una vez al día. Se dobla con el multiplicador. |
| `registrar_partida(juego, valor)` | Récord y estrellas por partida. | 60 ⭐ al día en juegos; rechaza marcas imposibles y envíos seguidos (10 s). |
| `comprar(producto)`, `usar_ayuda(producto)` | Tienda con precios del servidor. | — |
| `mis_misiones()` | Misiones vigentes con su progreso, calculado desde `ganancias`, `partidas` y `eco_journal_entries`. | — |
| `reclamar_mision(id)` | Cobra una misión cumplida. | Una vez por día (diarias) o por semana (semanales). |
| `resolver_mis_retos()` | Decide los retos aceptados con la primera partida jugada después de aceptar y paga al ganador. | 10 ⭐ por reto, máximo 30 ⭐ al día. |

Las misiones están definidas en `_misiones_vigentes()`. Para cambiar metas o
premios, edita esa función.

## Retos entre amigos

- `crear_reto(amigo, juego)`: solo entre amigos aceptados y sin bloqueos. La
  marca es la **última partida real** del retador en ese juego (de los
  últimos 30 minutos). Permite 10 retos al día y uno abierto por amigo y
  juego.
- `responder_reto(id, aceptar)` y `mis_retos()`.
- Estados: `pendiente` → `aceptado` → `ganado` o `perdido` (desde el punto de
  vista del retado), o bien `rechazado` o `vencido` (3 días).

## Panel del profe

- `avance_curso(referencias[])`: por estudiante, cuántas de esas actividades
  completó, cuándo terminó todas (`completo_el`) y su última actividad. Lo
  calcula con `ganancias`.
- `resumen_respuestas(referencias[])`: preguntas con intentos, fallos y
  número de estudiantes.
- Ambas exigen `is_staff()`.

## Instituciones y grupos

Migración `20261212000000_instituciones_y_grupos.sql`. Cada colegio es un
espacio aislado. Todo lo que existía quedó en la institución 1.

- `instituciones`: nombre y `exigir_autorizacion_acudiente` (antes estaba en
  la tabla `configuracion`, que se eliminó).
- `profiles.institucion_id`: a qué colegio pertenece la cuenta. `null` = aún
  no ha entrado con un código; la app le pide el código del grupo.
- `profiles.superadmin`: el equipo KORULAB (`koruadm`, `korucol`). **No
  pertenece a ningún colegio** (`institucion_id` null) y no se une a cursos.
  Sea cual sea su rol (korucol es "estudiante"), actúa como administrador en
  todos: perfiles, cuentas, PQRS y moderación de todos los colegios, y
  publica avisos eligiendo el colegio
  (`20261215000000_superadmin_sin_colegio.sql`). En el Korublog ve, publica,
  fija y modera en el de cualquier colegio; su respuesta queda en el colegio
  de la publicación (`20261217000000_nacimiento_y_korublog_korulab.sql`).
- `profiles.fecha_nacimiento`: se pide al registrarse (metadato
  `fecha_nacimiento`, igual que `gender`). El disparador `zz_edad_desde_fecha`
  calcula `age` y `birth_year` (nadie los escribe a mano) y no deja que el
  usuario cambie su fecha; solo la pone si no la tenía. Un administrador de
  su colegio o el superadmin sí pueden cambiarla. `mi_edad_al_dia()` pone la
  edad al día al entrar.
- Bienvenida del Korublog: `_sembrar_korublog(colegio)` copia las
  publicaciones fijadas de koruadm a un colegio. Lo llama
  `crear_institucion`.
- `grupos` (curso, con `codigo` de 8 caracteres) y `grupo_miembros`.
- Ayudantes: `mi_institucion()`, `misma_institucion(uuid)`,
  `usuario_de_mi_institucion(text)`, `is_superadmin()`.
- Funciones: `validar_codigo_grupo` (también sin sesión), `unirme_a_grupo`,
  `crear_grupo`, `editar_grupo` (nombre, archivar, código nuevo),
  `cambiar_miembro_grupo`, `mis_grupos`, `miembros_grupo`,
  `mi_institucion_info`, `crear_institucion`.
- Registro: si el metadato `codigo_grupo` es válido, `handle_new_user` crea
  el perfil en esa institución y lo mete al grupo.
- Nadie puede cambiar su `institucion_id` (lo protege
  `guard_profile_update`), salvo `unirme_a_grupo` cuando aún no tiene.

**Qué queda aislado por institución:** `public_profiles`, `profiles`,
`get_public_profile`, solicitudes de amistad, amistad automática con profes,
`can_message`, Korublog, avisos generales (`'*'`), PQRS, unidades y
lecciones de los profes, tareas, `ranking_diverkoru` (con `p_grupo` opcional
para el ranking de un grupo), `avance_curso`, `resumen_respuestas`,
moderación, autorizaciones y `admin_delete_user`. `enviar-push` manda los
avisos generales y las tareas solo a los de esa institución.

Las tablas con contenido (`discussion_spaces`, `discussion_replies`,
`messages`, `support_requests`, `teacher_courses`, `teacher_lessons`,
`tareas`) tienen `institucion_id`; el disparador `_poner_institucion` lo
llena con la de quien crea la fila y no deja cambiarlo. El superadmin es el
único que manda la suya (el colegio del aviso). Sin colegio no se puede crear
contenido: la fila se rechaza.

**Quién hace qué** (`20261214000000_panel_korulab.sql`):

| | Crea colegios | Crea y edita cursos | Nombra administradores |
|---|---|---|---|
| Superadmin (KORULAB) | Sí | De cualquier colegio | Sí |
| Administrador del colegio | No | De su colegio | No |
| Profe | No | No (ve los cursos y sus códigos) | No |

**Cursos en el día a día** (`20261216000000_cursos_tareas_pqrs.sql`):

- `tareas.grupo_id` (curso) y `tareas.leccion_id`: una tarea pide una unidad
  (`curso_id`) o una lección (`leccion_id`), nunca las dos. El estudiante ve
  las de sus cursos (y las antiguas sin curso). El profe asigna solo a sus
  cursos; el administrador, a cualquiera del colegio
  (`puedo_supervisar_grupo`).
- `avance_curso(referencias, grupo)` y `resumen_respuestas(referencias,
  grupo)` filtran por curso.
- PQRS: `support_requests.grupo_id`, `nivel` (`profe` o `korulab`),
  `escalada_por`, `escalada_en`, `nota_escalado`. El disparador
  `_pqrs_nivel` decide el nivel al crearla: la de un estudiante con curso
  que tiene profes va a `profe`; todas las demás, a `korulab`.
  `escalar_pqrs(id, nota)` la sube; `pqrs_bandeja()` devuelve lo que me
  toca atender con autor, rol, colegio, curso y quién la escaló.
  `update_support_request_status` solo deja actuar a quien la atiende. Los
  coordinadores ya no reciben PQRS.

Funciones: `administra_institucion(id)`, `crear_institucion(nombre)` (crea
también el curso "Coordinación" y devuelve su código),
`renombrar_institucion`, `instituciones_resumen`,
`administradores_institucion`, `nombrar_admin_institucion(id, usuario,
admin)` (al quitar el cargo queda como profe) y `mis_grupos(institucion)`
(el superadmin puede pasar otro colegio).

**Colegio nuevo:** en la app, *Panel KORULAB → Nuevo colegio*. El código de
"Coordinación" se le da al coordinador; cuando cree su cuenta, se le nombra
administrador desde el colegio.

## Protección de datos

Migración `20261211000000_privacidad_y_autorizaciones.sql`. Los documentos
están en [legal/](legal/README.md).

- `consentimientos`: versión de la política aceptada por cada persona y
  cuándo. Se escribe solo con `aceptar_politica(version)`.
- `autorizaciones_acudiente`: el colegio recibió la autorización del
  acudiente de un estudiante. La registra un profe o administrador con
  `marcar_autorizacion_acudiente(usuario, recibida, nota)` y la consulta con
  `estado_autorizacion_acudiente(usuario)`.
- `instituciones.exigir_autorizacion_acudiente` (empieza en `false`; antes
  estaba en la tabla `configuracion`). Si es `true`, `puede_socializar()` es falso para estudiantes sin
  autorización: `can_message` lo rechaza y las políticas de Storage no dejan
  subir a `profile-images` ni a `chat-images`.
- `mi_privacidad()`: versión aceptada, autorización y si puede socializar.
- `eliminar_mi_cuenta()`: solo estudiantes. Borra lo guardado por nombre de
  usuario y luego `auth.users` (el resto cae en cascada). La app borra antes
  las fotos de Storage.

## Notificaciones push

La base de datos avisa a la Edge Function `enviar-push` con disparadores
`pedir_push` (usa `pg_net`). La función vuelve a leer la fila con permisos
de servidor, anota lo enviado en `push_enviados` y manda el aviso por
Firebase.

| Evento | A quién |
|---|---|
| `direct_messages` | Destinatario del mensaje |
| `messages` | Destinatario o todos |
| `friendships` / `friendships_aceptada` | Quien recibe la solicitud / quien la envió |
| `discussion_replies` | Autor de la publicación |
| `retos_amigos` *(nuevo)* | El retado |
| `retos_amigos_resuelto` *(nuevo)* | El retador |
| `tareas` *(nuevo)* | Todos los estudiantes |

**Dirección de cada teléfono.** La app guarda en `push_tokens` el ID de
instalación de Firebase (FID) con `plataforma = 'android_fid'`, y la
función lo envía en el campo `fid` de FCM. Los teléfonos que aún tienen la
versión anterior de la app guardaron un token con `plataforma = 'android'`
y se les envía en `token`. Si un usuario ya tiene algún FID, sus tokens
antiguos se ignoran para que no le llegue el aviso dos veces.

**Solo la base de datos puede llamarla.** El disparador lee la clave
`push_secreto` del Vault y la envía en la cabecera `x-push-secreto`; la
función la compara con su secreto `PUSH_SECRETO` y responde 401 si no
coincide. Las dos claves deben ser iguales. Si se cambia una, hay que
cambiar la otra.

Para desplegar:

```powershell
supabase functions deploy enviar-push --no-verify-jwt
```

Secretos que necesita: `FIREBASE_SERVICE_ACCOUNT` (el JSON de la cuenta de
servicio de Firebase) y `PUSH_SECRETO`.

## Otras Edge Functions

- `reset-student-password`: un profe restablece la contraseña de un
  estudiante, o un admin la de estudiantes y profes. Marca la cuenta para
  que la persona cree una contraseña nueva al entrar.
