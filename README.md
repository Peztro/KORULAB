# Korulab

App educativa de ecología para colegios. Los profes publican sus unidades,
y los estudiantes aprenden con actividades y explicaciones, juegan en
DiverKoru, cumplen misiones y tareas, ganan logros y retan a sus amigos.

Flutter + Supabase. Android, iOS y web.

## Empezar

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

## Documentación

Toda la documentación está en [`documentacion/`](documentacion/README.md):

- [Funciones por rol](documentacion/FUNCIONES.md)
- [Guía para profes](documentacion/GUIA_PROFES.md)
- [Arquitectura](documentacion/ARQUITECTURA.md)
- [Base de datos y migraciones](documentacion/BASE_DE_DATOS.md)
- [Desarrollo](documentacion/DESARROLLO.md)
- [Historial de cambios](documentacion/CAMBIOS.md)

## Base de datos

Las migraciones están en `supabase/migrations/` y se aplican con la CLI de
Supabase (`supabase db push --remote`). Detalles en
[Base de datos](documentacion/BASE_DE_DATOS.md#migraciones).
