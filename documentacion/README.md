# Documentación de Korulab

Korulab es una app educativa de ecología para colegios, hecha en Flutter con
Supabase como servidor. Los profes publican el contenido de sus cursos y los
estudiantes aprenden con actividades, juegos, misiones y retos.

> Actualizada el 2 de diciembre de 2026. Si algo de aquí no coincide con el
> código, manda el código. Corrige el documento en el mismo cambio.

## Qué leer

| Documento | Para qué sirve |
|---|---|
| [FUNCIONES.md](FUNCIONES.md) | Qué puede hacer cada rol (estudiante, profe y admin) y cómo funciona cada sección. |
| [GUIA_PROFES.md](GUIA_PROFES.md) | Paso a paso para profes: crear unidades con explicaciones, asignar tareas y usar el panel. |
| [ARQUITECTURA.md](ARQUITECTURA.md) | Cómo está organizado el código, los servicios y el flujo de datos. |
| [BASE_DE_DATOS.md](BASE_DE_DATOS.md) | Tablas, reglas de seguridad, funciones del servidor, migraciones y notificaciones push. |
| [DESARROLLO.md](DESARROLLO.md) | Preparar el entorno, comandos, pruebas, convenciones y cómo agregar contenido nuevo. |
| [legal/](legal/README.md) | Borradores de la política de datos, la autorización de acudientes y el aviso de privacidad. |
| [CAMBIOS.md](CAMBIOS.md) | Historial de cambios importantes. |

La carpeta [`_archivo/`](_archivo/) guarda la documentación anterior. Está
desactualizada (describe archivos y servicios que ya no existen). Se conserva
solo como referencia histórica.

## Arranque rápido

```powershell
cd korulab
flutter pub get
flutter analyze
flutter test
flutter run
```

Antes de usar las funciones nuevas en un proyecto de Supabase, aplica las
migraciones pendientes con `supabase db push --remote`. El orden y el procedimiento están en
[BASE_DE_DATOS.md](BASE_DE_DATOS.md#migraciones).

## Estructura del repositorio

```
korulab/                  ← repositorio (proyecto Flutter)
├── documentacion/        ← esta documentación
│   └── _archivo/         ← documentación vieja (no usar)
├── lib/                  ← código de la app
├── test/                 ← pruebas (unitarias, de widgets y visuales)
├── assets/
│   ├── images/           ← mascota Koru, iconos
│   └── sonidos/          ← efectos de sonido (.wav, generados)
└── supabase/
    ├── schema.sql        ← esquema completo
    ├── migrations/       ← cambios, en orden (CLI de Supabase)
    └── functions/        ← Edge Functions (push, restablecer contraseña)
```
