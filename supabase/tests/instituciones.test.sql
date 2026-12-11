-- Pruebas de instituciones y grupos: códigos, registro con código y el
-- aislamiento entre colegios (perfiles, amigos, chats, Korublog, avisos,
-- ranking, panel del profe y autorizaciones).
--
-- Se ejecutan contra la base LOCAL (Docker): supabase start && supabase test db
-- Todo se deshace al final (rollback).

begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(36);

-- ---------------------------------------------------------------------------
-- Datos: dos colegios, un grupo en cada uno.
--   Colegio 1: ana (estudiante, 7A), pablo (estudiante, 7B), profe_uno.
--   Colegio 2: zoe (estudiante), profe_dos.
--   sin_codigo: se registró sin código.
-- ---------------------------------------------------------------------------
insert into public.instituciones (id, nombre) values (2, 'Colegio Dos');
insert into public.grupos (id, institucion_id, nombre, codigo) overriding system value values
  (901, 1, '7A', 'AAAA2222'),
  (902, 1, '7B', 'CCCC4444'),
  (903, 2, '6A', 'BBBB3333');
insert into public.grupos (id, institucion_id, nombre, codigo, activo) overriding system value values
  (904, 1, 'Viejo', 'DDDD5555', false);

insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-1111-1111-111111111111', 'ana@prueba.test',   '{"username": "ana_prueba", "codigo_grupo": "aaaa-2222"}'),
  ('22222222-2222-2222-2222-222222222222', 'pablo@prueba.test', '{"username": "pablo_prueba", "codigo_grupo": "CCCC4444"}'),
  ('33333333-3333-3333-3333-333333333333', 'uno@prueba.test',   '{"username": "profe_uno", "codigo_grupo": "AAAA2222"}'),
  ('44444444-4444-4444-4444-444444444444', 'zoe@prueba.test',   '{"username": "zoe_prueba", "codigo_grupo": "BBBB3333"}'),
  ('55555555-5555-5555-5555-555555555555', 'dos@prueba.test',   '{"username": "profe_dos", "codigo_grupo": "BBBB3333"}'),
  ('66666666-6666-6666-6666-666666666666', 'sin@prueba.test',   '{"username": "sin_codigo"}'),
  ('77777777-7777-7777-7777-777777777777', 'mal@prueba.test',   '{"username": "codigo_malo", "codigo_grupo": "ZZZZ9999"}');
update public.profiles set role = 'teacher'
where username in ('profe_uno', 'profe_dos');

insert into public.diverkoru_records (user_id, juego, puntos) values
  ('11111111-1111-1111-1111-111111111111', 'gotas', 50),
  ('22222222-2222-2222-2222-222222222222', 'gotas', 70),
  ('44444444-4444-4444-4444-444444444444', 'gotas', 99);

-- ===========================================================================
-- Códigos y registro
-- ===========================================================================
set local role anon;
select is(
  public.validar_codigo_grupo(' aaaa 2222 ') ->> 'grupo', '7A',
  'validar_codigo_grupo funciona sin sesión y tolera espacios y minúsculas'
);
select is(
  public.validar_codigo_grupo('DDDD5555'), null,
  'un grupo archivado no valida'
);
reset role;

select is(
  (select institucion_id from public.profiles where username = 'ana_prueba'), 1::bigint,
  'registrarse con código pone a la persona en la institución del grupo'
);
select ok(
  exists (select 1 from public.grupo_miembros
          where grupo_id = 901 and user_id = '11111111-1111-1111-1111-111111111111'),
  'y la deja en el grupo'
);
select is(
  (select institucion_id from public.profiles where username = 'sin_codigo'), null,
  'sin código queda sin institución'
);
select is(
  (select institucion_id from public.profiles where username = 'codigo_malo'), null,
  'con un código que no existe también queda sin institución'
);

set local role authenticated;

-- ===========================================================================
-- Unirse con código (como sin_codigo)
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "66666666-6666-6666-6666-666666666666", "role": "authenticated"}', true);
select is(public.mi_institucion_info(), null, 'sin institución, mi_institucion_info es null');
select is(
  (select count(*)::int from public.public_profiles), 1,
  'sin institución solo se ve a sí mismo'
);
select throws_ok(
  $$ select public.unirme_a_grupo('XXXX0000') $$,
  'P0001', 'Ese código no existe o ya no está activo.',
  'un código inválido no sirve'
);
select is(
  public.unirme_a_grupo('bbbb-3333') ->> 'nombre', '6A',
  'se une al grupo con un código válido'
);
select is(
  public.mi_institucion_info() ->> 'nombre', 'Colegio Dos',
  'queda en la institución del grupo'
);
select ok(
  public.are_friends('66666666-6666-6666-6666-666666666666',
                     '55555555-5555-5555-5555-555555555555'),
  'al unirse queda amigo automático del profe de su institución'
);
select throws_ok(
  $$ select public.unirme_a_grupo('AAAA2222') $$,
  'P0001', 'Ese código es de otra institución.',
  'no puede unirse a un grupo de otro colegio'
);

-- ===========================================================================
-- Aislamiento (como ana, colegio 1)
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

select is(
  (select count(*)::int from public.public_profiles
   where username in ('zoe_prueba', 'profe_dos', 'sin_codigo')),
  0,
  'ana no ve perfiles de otro colegio'
);
select ok(
  (select count(*)::int from public.public_profiles
   where username in ('pablo_prueba', 'profe_uno')) = 2,
  'ana sí ve a los de su colegio'
);
select is(public.get_public_profile('zoe_prueba'), null,
  'el perfil público de otro colegio no se puede abrir');
select is(public.send_friend_request('zoe_prueba'), 'not_found',
  'no puede enviar solicitudes a otro colegio');
select ok(not public.can_message('55555555-5555-5555-5555-555555555555'),
  'no puede escribirle al profe de otro colegio');
select ok(public.can_message('33333333-3333-3333-3333-333333333333'),
  'sí puede escribirle a su profe');
select ok(
  public.are_friends('11111111-1111-1111-1111-111111111111',
                     '33333333-3333-3333-3333-333333333333')
  and not public.are_friends('11111111-1111-1111-1111-111111111111',
                             '55555555-5555-5555-5555-555555555555'),
  'la amistad automática solo es con profes del mismo colegio'
);

-- Korublog: la institución la pone la base de datos.
insert into public.discussion_spaces (title, description, author, author_handle, institucion_id)
values ('Hola', 'Desde el colegio 1', 'Ana', 'ana_prueba', 2);
select is(
  (select institucion_id from public.discussion_spaces where title = 'Hola'), 1::bigint,
  'no se puede publicar en el Korublog de otro colegio'
);

-- Ranking
select is(
  (select array_agg(username order by posicion) from public.ranking_diverkoru('gotas')),
  array['pablo_prueba', 'ana_prueba'],
  'el ranking del colegio no incluye a otros colegios'
);
select is(
  (select array_agg(username order by posicion) from public.ranking_diverkoru('gotas', 10, 901)),
  array['ana_prueba'],
  'el ranking del grupo 7A solo incluye a su gente'
);

-- Grupos
select throws_ok(
  $$ select public.crear_grupo('8C') $$,
  'P0001', 'Solo profes y administradores pueden crear grupos.',
  'un estudiante no crea grupos'
);
select is(
  (select jsonb_agg(g ->> 'nombre') from jsonb_array_elements(public.mis_grupos()) g),
  '["7A"]'::jsonb,
  'un estudiante solo ve sus grupos'
);
select is(
  public.mis_grupos() -> 0 ->> 'codigo', null,
  'un estudiante no ve el código del grupo'
);
update public.profiles set institucion_id = 2
where id = '11111111-1111-1111-1111-111111111111';
select is(public.mi_institucion(), 1::bigint, 'ana no puede cambiarse de colegio');

-- ===========================================================================
-- Profe del colegio 1
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "33333333-3333-3333-3333-333333333333", "role": "authenticated"}', true);

select is(
  (select count(*)::int from public.profiles where username = 'zoe_prueba'), 0,
  'el profe no ve en la tabla de perfiles a estudiantes de otro colegio'
);
select is(
  (select jsonb_agg(e ->> 'username' order by e ->> 'username')
   from jsonb_array_elements(public.avance_curso(array['u:0'])) e),
  '["ana_prueba", "pablo_prueba"]'::jsonb,
  'el panel del profe solo muestra estudiantes de su colegio'
);
select throws_ok(
  $$ select public.marcar_autorizacion_acudiente('zoe_prueba', true) $$,
  'P0001', 'No encontramos a ese estudiante.',
  'no registra autorizaciones de otro colegio'
);
select throws_ok(
  $$ select public.cambiar_miembro_grupo(901, 'zoe_prueba', true) $$,
  'P0001', 'No encontramos a esa persona en la institución.',
  'no mete en su grupo a alguien de otro colegio'
);
select throws_ok(
  $$ select public.miembros_grupo(903) $$,
  'P0001', 'No encontramos ese grupo.',
  'no ve los miembros de un grupo de otro colegio'
);
select matches(
  public.crear_grupo('8C') ->> 'codigo', '^[A-Z2-9]{8}$',
  'el profe crea un grupo con un código de 8 caracteres'
);
select ok(
  exists (select 1 from public.grupo_miembros m join public.grupos g on g.id = m.grupo_id
          where g.nombre = '8C' and m.user_id = '33333333-3333-3333-3333-333333333333'),
  'el profe queda en el grupo que crea'
);

-- Aviso general del profe 2: solo para el colegio 2.
select set_config('request.jwt.claims',
  '{"sub": "55555555-5555-5555-5555-555555555555", "role": "authenticated"}', true);
insert into public.messages (sender_username, recipient_username, title, message)
values ('profe_dos', '*', 'Aviso colegio 2', 'Mañana no hay clase');
select set_config('request.jwt.claims',
  '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);
select is(
  (select count(*)::int from public.messages where title = 'Aviso colegio 2'), 0,
  'los avisos generales de otro colegio no llegan'
);
select set_config('request.jwt.claims',
  '{"sub": "44444444-4444-4444-4444-444444444444", "role": "authenticated"}', true);
select is(
  (select count(*)::int from public.messages where title = 'Aviso colegio 2'), 1,
  'sí llegan a los de su colegio'
);

select * from finish();
rollback;
