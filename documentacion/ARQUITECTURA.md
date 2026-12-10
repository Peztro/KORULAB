# Arquitectura

## Resumen

- **Flutter** (Dart 3.11, Material 3, fuente Nunito) para Android, iOS y web.
- **Supabase**: autenticación, Postgres con reglas por fila (RLS), Realtime,
  Storage (fotos) y Edge Functions (push y restablecer contraseña).
- **Firebase Cloud Messaging** solo para las notificaciones push.
- Sin gestor de estado externo: servicios *singleton* que extienden
  `ChangeNotifier` o `ValueNotifier`, y pantallas que los escuchan con
  `ListenableBuilder` o `ValueListenableBuilder`.
- **La lógica que da ekostrellas vive en el servidor** (funciones SQL). La app
  muestra una copia y nunca decide saldos.

## Carpetas de `lib/`

```
lib/
├── main.dart                 arranque: Supabase, tema, Koru, sonidos, push,
│                             vigilancia de conexión, franja "sin conexión"
├── servicio_bd.dart          DBService: acceso general a Supabase (perfiles,
│                             cursos, lecciones, Korublog, soporte, avisos...)
├── cursos_docentes.dart      JSON de las unidades ↔ modelos, editor de
│                             unidades y actividades, explicaciones de fábrica
├── paginas_soporte.dart      ajustes, soporte (PQRS), avisos, roles,
│                             perfiles de estudiantes (el código está en
│                             soporte/, como archivos `part`)
├── pagina_*.dart             bienvenida, registro, perfil, perfil público
├── datos/catalogo_cursos.dart   las 9 unidades de fábrica (con explicaciones)
├── modelos/                  Course, actividades, Question; chat; perfil...
├── juegos/                   datos y lógica pura de DiverKoru (sin UI)
├── paginas/                  pantallas
│   ├── pagina_inicio.dart    HomePage: estado, cargas y estructura; en
│   │   inicio/               tableros por rol, Korucol/Korublog, menú
│   ├── pagina_mensajes.dart  chats y amigos; en mensajes/ la conversación,
│   │                         añadir amigo, imágenes y acciones sociales
│   ├── pagina_ruta_eko.dart  sendero de unidades
│   ├── pagina_curso.dart     unidad + ResultScreen (resultado de actividad)
│   ├── pagina_quiz|relacionar|memoria|completar|ordenar.dart
│   ├── pagina_misiones.dart  misiones + TarjetaMisiones
│   ├── pagina_logros.dart    logros + TarjetaLogros
│   ├── pagina_tareas.dart    tareas (estudiante y gestión del profe)
│   ├── pagina_panel_curso.dart  panel del profe (avance y preguntas)
│   ├── pagina_diverkoru.dart y diverkoru/  juegos, ranking, retos de amigos
│   └── ...                   mensajes, discusión, tienda, moderación, etc.
├── servicios/                lógica y estado (ver abajo)
├── tema/                     colores (KoruTokens), tema claro y oscuro
└── widgets/                  piezas de UI reutilizables
```

## Servicios principales

| Servicio | Archivo | Responsabilidad |
|---|---|---|
| `progressStats` (`ProgressStats`) | `servicios/estadisticas_progreso.dart` | Progreso del usuario: actividades completadas, precisión, copia de ekostrellas, racha e inventario. Envía cada actividad al servidor (`registrar_actividad`) y, si no hay conexión, la deja en espera. |
| `ServicioConexion` | `servicios/servicio_conexion.dart` | ¿Hay internet? Combina `connectivity_plus` con una consulta DNS a Supabase. Al volver la conexión ejecuta lo registrado con `alRecuperar` (reenviar lo pendiente). |
| `ServicioSonidos` | `servicios/servicio_sonidos.dart` | Efectos de sonido (`just_audio` + `audio_session`) y el ajuste para apagarlos. Atajo: `sonar(SonidoKoru.correcto)`. |
| `ServicioMisiones` | `servicios/servicio_misiones.dart` | Lee y cobra misiones (`mis_misiones`, `reclamar_mision`). |
| `ServicioLogros` | `servicios/servicio_logros.dart` | Catálogo de logros y cálculo con datos ya validados por el servidor. Guarda los desbloqueados por usuario en el teléfono. `revisarLogros()` celebra los nuevos. |
| `ServicioRetos` | `servicios/servicio_retos.dart` | Retos entre amigos (`crear_reto`, `responder_reto`, `resolver_mis_retos`, `mis_retos`). |
| `ServicioTareas` | `servicios/servicio_tareas.dart` | Tareas, avance por unidad, preguntas difíciles y registro de respuestas por pregunta. |
| `ServicioChat` | `servicios/servicio_chat.dart` | Amigos, mensajes privados e imágenes. |
| `ServicioRanking` | `servicios/servicio_ranking.dart` | Partidas y ranking de DiverKoru (`registrar_partida`). |
| `KoruControlador` | `servicios/koru_controlador.dart` | Qué dice la mascota y cuándo. |
| `Recordatorios` | `servicios/recordatorios.dart` | Notificaciones locales de racha y sugerencias. |
| `ServicioPush` | `servicios/servicio_push.dart` | Registro del teléfono en Firebase (`register()` / `onRegistered`, guarda el FID) y notificaciones push. |
| `SesionActual` | `servicios/sesion_actual.dart` | Perfil de la sesión abierta. |

## Flujos importantes

### Terminar una actividad

```
Pantalla de actividad
  ├─ por cada respuesta: ServicioTareas.registrarRespuesta(...)   (panel del profe)
  │                       sonar(correcto | incorrecto)
  └─ al terminar: progressStats.reportLessonResult(...)
        ├─ marca la actividad como completada (copia local + user_progress)
        └─ rpc registrar_actividad(ref, correctas, total)
              ├─ OK → aplica saldo y racha devueltos por el servidor
              └─ error → queda en "korulab_pendientes_<usuario>"
                         y se reenvía al iniciar sesión o al volver la conexión
ResultScreen → estrellas, sonido, "Lo que aprendiste"
```

### Referencias de actividades

Cada actividad tiene una **referencia**, `progressStats.referenciaDe(actividad)`,
que se usa como clave en el servidor:

- Unidades de fábrica (las de `p.yuli`): `"<índice unidad>:<índice actividad>"`, p. ej. `"0:2"`.
- Unidades creadas por profes: `"custom:<id del curso>:<índice>"`.
- Lecciones sueltas: `"teacher:<id>"`.

El panel del profe y las tareas usan estas mismas referencias para saber qué
completó cada estudiante.

### Explicaciones de las unidades de fábrica

Las unidades de fábrica se guardaron en la base de datos antes de que
existieran las explicaciones. `cursos_docentes.dart` arma un mapa con las
explicaciones de `catalogo_cursos.dart` (por texto de pregunta y por título
de actividad) y las usa cuando una fila no trae la suya. Así no hay que
reescribir filas. Cuando un profe guarda la unidad desde el editor, las
explicaciones quedan escritas en la fila.

### Partida de DiverKoru y retos

```
FinDeJuego
  ├─ guarda el récord local
  ├─ rpc registrar_partida → estrellas (tope diario) + récord del ranking
  ├─ rpc resolver_mis_retos → decide retos aceptados con esta partida
  └─ botón "Retar a un amigo" → rpc crear_reto (usa la última partida real)
```

## Decisiones de diseño

- **El servidor manda en la economía.** Todo lo que da ekostrellas
  (actividades, partidas, misiones, retos) pasa por funciones SQL con topes
  y validación. Los logros no dan estrellas, así que se calculan en la app
  con datos que ya son confiables.
- **Funciona sin conexión.** Las lecciones se pueden hacer sin internet y se
  sincronizan después. Las secciones que necesitan red (misiones, tareas,
  retos) se ocultan o avisan si no responden.
- **Español en todo.** Código nuevo, comentarios, textos y documentación van
  en español. Algunos nombres antiguos están en inglés (`Course`,
  `progressStats`) y se mantienen por compatibilidad.
- **Archivos `part` para pantallas grandes.** `pagina_inicio.dart`,
  `paginas_soporte.dart` y `pagina_mensajes.dart` se dividieron en
  archivos `part` (carpetas `inicio/`, `soporte/` y `mensajes/`). Siguen
  siendo una sola librería, así que lo privado (`_algo`) se comparte y los
  `import` se ponen solo en el archivo principal. En `inicio/` los métodos
  de `_HomePageState` van en extensiones; si alguno necesita `setState`,
  déjalo en el archivo principal.
- **Accesibilidad.** Los elementos táctiles hechos a mano llevan
  `Semantics` con etiqueta y estado. Los botones de icono llevan `tooltip`.
