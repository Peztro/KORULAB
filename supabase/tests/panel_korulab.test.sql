-- Pruebas del Panel KORULAB: quién crea colegios y cursos y quién nombra
-- administradores.
--
-- Se ejecutan contra la base LOCAL (Docker): supabase start && supabase test db
-- Todo se deshace al final (rollback).

begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(22);

-- Datos:
--   super_prueba: superadmin (con rol de estudiante, como korucol).
--   adm_uno: administrador del colegio 1. profe_uno: profe del colegio 1.
--   Colegio 2 con su curso 6A.
insert into public.instituciones (id, nombre) values (2, 'Colegio Dos');
insert into public.grupos (id, institucion_id, nombre, codigo) overriding system value values
  (903, 2, '6A', 'BBBB3333');

insert into auth.users (id, email, raw_user_meta_data) values
  ('99999999-9999-9999-9999-999999999999', 'super@prueba.test', '{"username": "super_prueba"}'),
  ('88888888-8888-8888-8888-888888888888', 'adm@prueba.test',   '{"username": "adm_uno"}'),
  ('33333333-3333-3333-3333-333333333333', 'uno@prueba.test',   '{"username": "profe_uno"}');
update public.profiles set institucion_id = 1;
update public.profiles set superadmin = true where username = 'super_prueba';
update public.profiles set role = 'admin' where username = 'adm_uno';
update public.profiles set role = 'teacher' where username = 'profe_uno';

-- Aquí se guarda lo que devuelve crear_institucion.
create temp table nuevo (datos jsonb) on commit drop;
grant all on nuevo to authenticated;

set local role authenticated;

-- ===========================================================================
-- Administrador del colegio 1
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "88888888-8888-8888-8888-888888888888", "role": "authenticated"}', true);

select throws_ok(
  $$ select public.crear_institucion('Colegio Tres') $$,
  'P0001', 'Solo el equipo de KORULAB crea colegios.',
  'un administrador de colegio no crea colegios'
);
select throws_ok(
  $$ select public.instituciones_resumen() $$,
  'P0001', 'Solo el equipo de KORULAB ve todos los colegios.',
  'ni ve la lista de todos los colegios'
);
select matches(
  public.crear_grupo('8C') ->> 'codigo', '^[A-Z2-9]{8}$',
  'el administrador crea un curso en su colegio'
);
select throws_ok(
  $$ select public.crear_grupo(' 8c ') $$,
  'P0001', 'Ya existe un curso con ese nombre en el colegio.',
  'no repite nombres de curso'
);
select throws_ok(
  $$ select public.crear_grupo('X', 2) $$,
  'P0001', 'Solo los administradores pueden crear cursos.',
  'no crea cursos en otro colegio'
);
select throws_ok(
  $$ select public.editar_grupo(903, 'Otro') $$,
  'P0001', 'Solo los administradores pueden editar cursos.',
  'no edita cursos de otro colegio'
);
select throws_ok(
  $$ select public.mis_grupos(2) $$,
  'P0001', 'No puedes ver los cursos de otro colegio.',
  'no ve los cursos de otro colegio'
);
select lives_ok(
  $$ select public.cambiar_miembro_grupo(
       (select id from public.grupos where nombre = '8C'), 'profe_uno', true) $$,
  'pone a un profe en un curso de su colegio'
);
select throws_ok(
  $$ select public.nombrar_admin_institucion(1, 'profe_uno', true) $$,
  'P0001', 'Solo el equipo de KORULAB nombra administradores.',
  'no nombra administradores'
);

-- ===========================================================================
-- Superadmin
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "99999999-9999-9999-9999-999999999999", "role": "authenticated"}', true);

insert into nuevo select public.crear_institucion('  Colegio Tres ');
select matches(
  (select datos ->> 'codigo' from nuevo), '^[A-Z2-9]{8}$',
  'el superadmin crea un colegio y recibe el código de Coordinación'
);
select throws_ok(
  $$ select public.crear_institucion('colegio tres') $$,
  'P0001', 'Ya existe un colegio con ese nombre.',
  'no repite nombres de colegio'
);
select ok(
  (select bool_or(i ->> 'nombre' = 'Colegio Tres')
   from jsonb_array_elements(public.instituciones_resumen()) i),
  'el colegio aparece en el resumen'
);
select lives_ok(
  format($$ select public.crear_grupo('9A', %s) $$,
         (select datos ->> 'id' from nuevo)),
  'el superadmin crea cursos en cualquier colegio'
);
select is(
  (select jsonb_agg(g ->> 'nombre' order by g ->> 'nombre')
   from jsonb_array_elements(public.mis_grupos((select (datos ->> 'id')::bigint from nuevo))) g),
  '["9A", "Coordinación"]'::jsonb,
  'y ve los cursos de ese colegio'
);
select throws_ok(
  format($$ select public.nombrar_admin_institucion(%s, 'profe_uno', true) $$,
         (select datos ->> 'id' from nuevo)),
  'P0001',
  'Esa persona no tiene cuenta en este colegio. Pídele que se registre con el código de Coordinación.',
  'solo nombra administradores que ya están en ese colegio'
);

-- El coordinador se registra con el código de Coordinación.
reset role;
insert into auth.users (id, email, raw_user_meta_data)
select 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'coord@prueba.test',
       jsonb_build_object('username', 'coord_tres', 'codigo_grupo', datos ->> 'codigo')
from nuevo;
set local role authenticated;

select lives_ok(
  format($$ select public.nombrar_admin_institucion(%s, '@coord_tres', true) $$,
         (select datos ->> 'id' from nuevo)),
  'el superadmin nombra al coordinador administrador'
);
select is(
  public.administradores_institucion((select (datos ->> 'id')::bigint from nuevo)) -> 0 ->> 'username',
  'coord_tres',
  'aparece como administrador del colegio'
);
select throws_ok(
  $$ select public.nombrar_admin_institucion(1, 'super_prueba', true) $$,
  'P0001', 'No se puede cambiar el rol de una cuenta de KORULAB.',
  'no cambia el rol de un superadmin'
);
select lives_ok(
  format($$ select public.renombrar_institucion(%s, 'Colegio Tres Ríos') $$,
         (select datos ->> 'id' from nuevo)),
  'el superadmin cambia el nombre de un colegio'
);

-- ===========================================================================
-- El nuevo administrador
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "cccccccc-cccc-cccc-cccc-cccccccccccc", "role": "authenticated"}', true);
select lives_ok(
  $$ select public.crear_grupo('10A') $$,
  'el nuevo administrador crea cursos en su colegio'
);
select throws_ok(
  format($$ select public.renombrar_institucion(%s, 'Otro nombre') $$,
         (select datos ->> 'id' from nuevo)),
  'P0001', 'Solo el equipo de KORULAB cambia el nombre de un colegio.',
  'un administrador no cambia el nombre del colegio'
);

-- Quitarle el cargo lo deja como profe.
select set_config('request.jwt.claims',
  '{"sub": "99999999-9999-9999-9999-999999999999", "role": "authenticated"}', true);
select public.nombrar_admin_institucion(
  (select (datos ->> 'id')::bigint from nuevo), 'coord_tres', false);
reset role;
select is(
  (select role from public.profiles where username = 'coord_tres'), 'teacher',
  'al quitarle el cargo queda como profe'
);

select * from finish();
rollback;
