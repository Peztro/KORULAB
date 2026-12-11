-- Pruebas de protección de datos: aceptación de la política, autorización
-- del acudiente (chats y fotos) y "Eliminar mi cuenta".
--
-- Se ejecutan contra la base LOCAL (Docker): supabase start && supabase test db
-- Todo se deshace al final (rollback).

begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(26);

-- Datos: dos estudiantes amigos (ana y beto) y una profe.
insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-1111-1111-111111111111', 'ana@prueba.test',   '{"username": "ana_prueba"}'),
  ('22222222-2222-2222-2222-222222222222', 'beto@prueba.test',  '{"username": "beto_prueba"}'),
  ('33333333-3333-3333-3333-333333333333', 'profe@prueba.test', '{"username": "profe_prueba"}');
update public.profiles set role = 'teacher'
where id = '33333333-3333-3333-3333-333333333333';
-- Todos en la institución 1 (la que crea la migración de instituciones).
update public.profiles set institucion_id = 1
where username in ('ana_prueba', 'beto_prueba', 'profe_prueba');
insert into public.friendships (requester_id, addressee_id, status) values
  ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'accepted');
insert into public.user_progress (username) values ('beto_prueba');

-- ===========================================================================
-- Sin sesión
-- ===========================================================================
set local role anon;
select throws_ok(
  $$ select public.aceptar_politica('2026-12-10') $$,
  '42501', null, 'anon no puede aceptar la política'
);
select throws_ok(
  $$ select public.eliminar_mi_cuenta() $$,
  '42501', null, 'anon no puede eliminar cuentas'
);
reset role;

set local role authenticated;

-- ===========================================================================
-- Política (como ana)
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

select is(
  public.mi_privacidad() ->> 'version_aceptada', null,
  'al principio no ha aceptado ninguna versión'
);
select lives_ok(
  $$ select public.aceptar_politica('2026-12-10') $$,
  'acepta la política'
);
select lives_ok(
  $$ select public.aceptar_politica('2026-12-10') $$,
  'aceptar dos veces la misma versión no falla'
);
select is(
  public.mi_privacidad() ->> 'version_aceptada', '2026-12-10',
  'queda guardada la versión aceptada'
);
select is(
  (select count(*)::int from public.consentimientos), 1,
  'una sola fila por versión'
);
select throws_ok(
  $$ select public.aceptar_politica('   ') $$,
  'P0001', 'Versión de la política no válida.',
  'no acepta una versión vacía'
);
select throws_ok(
  $$ insert into public.consentimientos (user_id, version)
     values ('11111111-1111-1111-1111-111111111111', 'falsa') $$,
  '42501', null,
  'no se puede escribir directo en consentimientos'
);

-- ===========================================================================
-- Sin exigir autorización: todo funciona como antes
-- ===========================================================================
select is(
  (public.mi_privacidad() ->> 'puede_socializar')::boolean, true,
  'sin exigir autorización, ana puede socializar'
);
select ok(
  public.can_message('22222222-2222-2222-2222-222222222222'),
  'sin exigir autorización, ana puede escribir a beto'
);

-- Un estudiante no puede registrar autorizaciones.
select throws_ok(
  $$ select public.marcar_autorizacion_acudiente('ana_prueba', true) $$,
  'P0001', 'Solo los profes pueden registrar autorizaciones.',
  'un estudiante no registra autorizaciones'
);
select throws_ok(
  $$ select public.estado_autorizacion_acudiente('ana_prueba') $$,
  'P0001', 'Solo los profes pueden ver las autorizaciones.',
  'un estudiante no ve el estado de otros'
);

-- ===========================================================================
-- Exigiendo autorización
-- ===========================================================================
reset role;
update public.instituciones set exigir_autorizacion_acudiente = true where id = 1;
set local role authenticated;

select is(
  (public.mi_privacidad() ->> 'puede_socializar')::boolean, false,
  'sin autorización, ana no puede socializar'
);
select ok(
  not public.can_message('22222222-2222-2222-2222-222222222222'),
  'sin autorización, ana no puede escribir a beto'
);
select ok(
  not public.can_message('33333333-3333-3333-3333-333333333333'),
  'sin autorización, ana tampoco escribe a la profe'
);
select throws_ok(
  $$ insert into public.direct_messages (sender_id, recipient_id, body)
     values ('11111111-1111-1111-1111-111111111111',
             '22222222-2222-2222-2222-222222222222', 'hola') $$,
  '42501', null,
  'la base de datos rechaza el mensaje'
);
select throws_ok(
  $$ insert into storage.objects (bucket_id, name)
     values ('profile-images', '11111111-1111-1111-1111-111111111111/avatar') $$,
  '42501', null,
  'la base de datos rechaza la foto de perfil'
);

-- La profe siempre puede.
select set_config('request.jwt.claims',
  '{"sub": "33333333-3333-3333-3333-333333333333", "role": "authenticated"}', true);
select ok(
  public.can_message('11111111-1111-1111-1111-111111111111'),
  'la profe puede escribir aunque se exija autorización'
);
select throws_ok(
  $$ select public.marcar_autorizacion_acudiente('profe_prueba', true) $$,
  'P0001', 'No encontramos a ese estudiante.',
  'solo se registran autorizaciones de estudiantes'
);
select lives_ok(
  $$ select public.marcar_autorizacion_acudiente('@Ana_Prueba', true, 'Matrícula 2027') $$,
  'la profe registra la autorización de ana'
);
select is(
  public.estado_autorizacion_acudiente('ana_prueba') ->> 'registrada_por',
  'profe_prueba',
  'el estado dice quién la registró'
);

-- Ahora ana sí puede.
select set_config('request.jwt.claims',
  '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);
select ok(
  public.can_message('22222222-2222-2222-2222-222222222222'),
  'con autorización, ana vuelve a escribir a beto'
);

-- ===========================================================================
-- Eliminar mi cuenta
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "33333333-3333-3333-3333-333333333333", "role": "authenticated"}', true);
select throws_ok(
  $$ select public.eliminar_mi_cuenta() $$,
  'P0001', 'Las cuentas de profes y administradores las elimina un administrador.',
  'una profe no puede eliminarse a sí misma'
);

select set_config('request.jwt.claims',
  '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);
select lives_ok(
  $$ select public.eliminar_mi_cuenta() $$,
  'beto elimina su cuenta'
);

reset role;
select is(
  (select count(*)::int from auth.users
   where id = '22222222-2222-2222-2222-222222222222')
  + (select count(*)::int from public.user_progress where username = 'beto_prueba')
  + (select count(*)::int from public.friendships
     where addressee_id = '22222222-2222-2222-2222-222222222222'),
  0,
  'se borran la cuenta, el progreso y las amistades de beto'
);

select * from finish();
rollback;
