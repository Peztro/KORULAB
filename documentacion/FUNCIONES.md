# Funciones de Korulab

Korulab es una app **institucional**: el contenido de los cursos lo ponen los
profes de cada colegio. Las 9 unidades que trae de fábrica son un punto de
partida. Las publica la cuenta `p.yuli` y los profes pueden editarlas.

## Roles

| Rol | Pestañas | Qué hace |
|---|---|---|
| Estudiante | Inicio · Ekonsejos · DiverKoru · Korublog | Aprende, juega, cumple misiones y tareas, chatea con amigos. |
| Profe (`teacher`) | Panel · Ekonsejos · DiverKoru · Korublog | Todo lo anterior y además crea unidades, lecciones y tareas, ve el avance y modera. |
| Admin (`admin`) | Consola · Korublog | Gestiona roles y cuentas, revisa soporte (PQRS) y reportes, y envía avisos generales. |

Las amistades se crean solas entre profes y estudiantes, y entre el admin y
todos. Esas amistades no se pueden eliminar.

---

## Para estudiantes

### Ruta Eko (unidades y actividades)

El sendero de unidades. Cada unidad tiene actividades de 5 tipos:

| Tipo | Qué hace el estudiante |
|---|---|
| Quiz | Elige la respuesta correcta entre varias opciones. |
| Relacionar | Une cada término con su definición. |
| Memoria | Encuentra las parejas de cartas. |
| Completar | Elige la palabra que falta en una frase. |
| Ordenar | Pone los pasos de un proceso en orden. |

- **Explicaciones ("¿Por qué?")**: en quiz y completar, al responder aparece
  la explicación de la respuesta correcta, tanto si acertaste como si no. En
  las demás actividades, al terminar se muestra la tarjeta **"Lo que
  aprendiste"**. Todas las unidades de fábrica ya traen sus explicaciones, y
  los profes pueden escribir las suyas.
- **Ayudas** (se compran en la tienda): una *pista* descarta una opción
  incorrecta y un *segundo intento* deja volver a responder.
- **Resultado**: de 0 a 3 estrellas según la precisión. La mascota Koru
  reacciona y suena un efecto.
- Las actividades se desbloquean en orden.

### Ekostrellas, racha y tienda

El servidor controla las ekostrellas, la racha y el inventario. El teléfono
solo muestra una copia (ver [BASE_DE_DATOS.md](BASE_DE_DATOS.md#economía)).

- Una actividad paga hasta 50 ⭐ la primera vez. Si la repites, paga como
  mucho 10 ⭐, una vez al día.
- Los juegos pagan como mucho 60 ⭐ al día en total.
- Tienda: pista (25 ⭐), segundo intento (40 ⭐), doble de ekostrellas (75 ⭐)
  y protector de racha (100 ⭐).
- La racha sube con cada día en que completas una actividad. Si faltas un
  día, se gasta un protector automáticamente; sin protectores, la racha
  vuelve a 0.

### Misiones (nuevo)

En Inicio, en "¿Qué hacemos hoy?", entre Ruta Eko y los mosaicos de Retos y Tienda, aparece el mosaico **Misiones del día**. El servidor calcula el
progreso solo; el estudiante entra y toca **+⭐** para cobrar.

| Misión | Periodo | Meta | Premio |
|---|---|---|---|
| Aprende algo nuevo | Diaria | 2 actividades | 15 ⭐ |
| Un rato en DiverKoru | Diaria | 1 partida | 10 ⭐ |
| Rotativa (cambia cada día): Maratón ecológica / Jugador del día / Acción en el mundo real | Diaria | 4 actividades / 3 partidas / 1 entrada en el diario | 25 / 20 / 20 ⭐ |
| Semana de estudio | Semanal | 10 actividades | 60 ⭐ |
| Constancia | Semanal | Estudiar 5 días distintos | 80 ⭐ |
| Fan de DiverKoru | Semanal | 5 partidas | 40 ⭐ |
| Guardián del planeta | Semanal | 2 entradas en el diario | 50 ⭐ |

Las misiones diarias se renuevan a medianoche y las semanales cada lunes, en
hora de Colombia.

### Logros (nuevo)

Hay 17 insignias de nivel bronce, plata u oro, por ejemplo: primeros pasos,
10/25/50 actividades, racha de 3/7/30 días, puntería, 500 ⭐ ahorradas,
récords en DiverKoru, 5/25 misiones, retos ganados y entradas en el diario.

- Se ven en **DiverKoru → Mis logros**.
- Al desbloquear una insignia suena un efecto y aparece un aviso.
- Son solo reconocimientos: no dan ekostrellas.

### Tareas (nuevo)

Si un profe asigna una tarea, en Inicio aparece **"Tienes N tareas"** con la
más próxima a vencer. En **Mis tareas** se ve el avance de cada una
(actividades hechas de la unidad), la fecha límite y el botón **Ir a la
unidad**. La tarea se marca como hecha cuando el estudiante termina todas las
actividades de esa unidad. Al publicarse una tarea llega una notificación.

### DiverKoru (juegos)

| Juego | Récord | Ekostrellas |
|---|---|---|
| Clasifica la basura (canecas blanca, verde y negra, Res. 2184/2019) | Objetos bien separados | 1 por cada 2 (máx. 30) |
| Trivia relámpago | Respuestas correctas | 1 por acierto (máx. 30) |
| Sopa de letras (fácil, media, difícil) | Menor tiempo | 10 / 25 / 40 |
| Salva las gotas | Gotas salvadas | 1 por cada 3 (máx. 30) |

Cada juego tiene ranking. El servidor rechaza marcas imposibles y partidas
enviadas seguidas.

### Retos entre amigos (nuevo)

1. Al terminar una partida, toca **Retar a un amigo** y elige a quién.
2. El amigo recibe una notificación. En **DiverKoru → Retos de amigos** puede
   aceptar o rechazar.
3. Si acepta, juega. La primera partida después de aceptar decide el reto.
4. Quien gane se lleva 10 ⭐ (hasta 30 ⭐ al día por retos). Quien envió el
   reto recibe una notificación con el resultado.

Un reto vence a los 3 días. Se reta con la última partida de la última media
hora, para que nadie invente su marca. Solo se puede retar a amigos
aceptados y no bloqueados.

### Retos ecológicos y diario

Hay 6 retos del mundo real, como llevar botella reutilizable, reciclar o
apagar luces. Cada vez que cumples uno puedes dejar una nota con fotos en tu
diario ecológico.

### Comunidad

- **Korublog**: publicaciones y respuestas. Los profes y admins pueden fijar
  y moderar.
- **Ekonsejos**: notas y lecciones cortas que publican los profes.
- **Chats**: amigos y mensajes privados con fotos. Se puede bloquear y
  reportar.
- **Perfil público**: foto, portada, logros sociales y actividad. El progreso
  de aprendizaje es privado.

---

## Para profes

Paso a paso en [GUIA_PROFES.md](GUIA_PROFES.md).

- **Crear contenido → Unidad de Ruta Eko**: crea una unidad con actividades de los 5
  tipos. Cada pregunta tiene un campo **Explicación (opcional)** y cada
  actividad una **Explicación general (opcional)**.
- **Crear contenido → Lección de Ruta Eko** y **→ Ekonsejo**.
- **Tareas** (nuevo): asigna una unidad con fecha límite a todos los
  estudiantes y mira quién la entregó a tiempo, tarde o no la entregó.
- **Avance por unidad**: avance de cada estudiante en una unidad y
  lista de **preguntas que más falla el grupo**. Se puede copiar el informe
  como CSV para pegarlo en Excel o Google Sheets.
- **Perfiles de estudiantes**: progreso de cada estudiante y restablecimiento
  de su contraseña.

## Para admins

- **Gestión de roles**: cambiar el rol de una cuenta o eliminar cuentas
  administradas.
- **Soporte (PQRS)**: revisar y resolver solicitudes.
- **Moderación**: revisar reportes de mensajes y publicaciones.
- **Avisos generales**: mensajes para todos o para una persona, con
  notificación push.

---

## En toda la app

- **Sin conexión (nuevo)**: si no hay internet, aparece una franja arriba
  avisándolo. Las lecciones terminadas sin conexión quedan en espera y se
  envían solas al volver, y entonces la franja muestra "Conexión
  restablecida".
- **Sonidos (nuevo)**: efectos al acertar, fallar, encontrar parejas,
  terminar, batir un récord, cobrar misiones, comprar y desbloquear logros.
  Se apagan en **Ajustes → Sonido**. No pausan la música de otras apps, y en
  iPhone respetan el modo silencio.
- **Accesibilidad (mejorada)**: el lector de pantalla (TalkBack o VoiceOver)
  anuncia las opciones de respuesta con su letra y su estado, las cartas de
  memoria, las tarjetas de relacionar, las canecas, los avatares, las fotos,
  las misiones y los logros.
- **Koru**: la mascota da consejos, reacciona a los resultados y tiene una
  guía de presentación. Se puede ocultar en Ajustes.
- **Recordatorios locales**: de la racha a las 7 p. m. y sugerencias a las
  9 a. m. y 5 p. m. Se configuran en Ajustes.
- **Notificaciones push**: mensajes, avisos, amistades, respuestas en
  Korublog, retos y tareas.
- **Seguridad**: inicio con huella o rostro, varias cuentas en el mismo
  teléfono y cambio obligatorio de contraseña tras un restablecimiento.
- **Tema** claro, oscuro o el del sistema.
