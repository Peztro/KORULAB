-- Pruebas de fecha de nacimiento, género y Korublog del equipo KORULAB
-- (20261217000000).
--
-- Se ejecutan contra la base LOCAL (Docker): supabase start && supabase test db
-- Todo se deshace al final (rollback).

begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(16);

insert into public.instituciones (id, nombre) values (2, 'Colegio Dos');
insert into public.grupos (id, institucion_id, nombre, codigo) overriding system value values
  (911, 1, '6A', 'DDDD5555');

-- Alta con fecha y género.
insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-1111-1111-111111111111', 'e1@p.test',
   '{"username": "est_uno", "codigo_grupo": "DDDD5555",
     "fecha_nacimiento": "2012-03-15", "gender": "female"}'),
  ('22222222-2222-2222-2222-222222222222', 'e2@p.test',
   '{"username": "est_dos", "fecha_nacimiento": "no-es-fecha", "gender": "x"}'),
  ('88888888-8888-8888-8888-888888888888', 'co@p.test', '{"username": "coord"}'),
  ('99999999-9999-9999-9999-999999999999', 'su@p.test', '{"username": "super_prueba"}');
update public.profiles set role = 'admin', institucion_id = 1 where username = 'coord';
update public.profiles set institucion_id = 1 where username = 'est_dos';
update public.profiles set superadmin = true where username = 'super_prueba';

select is(
  (select fecha_nacimiento from public.profiles where username = 'est_uno'),
  date '2012-03-15', 'la fecha del registro queda en el perfil'
);
select is(
  (select age from public.profiles where username = 'est_uno'),
  public.edad_en(date '2012-03-15'), 'la edad se calcula sola'
);
select is(
  (select gender from public.profiles where username = 'est_uno'),
  'female', 'y el género también'
);
select is(
  (select fecha_nacimiento::text || gender from public.profiles where username = 'est_dos'),
  null, 'datos no válidos en el registro se ignoran'
);

create temp table nuevo (id bigint) on commit drop;
grant all on nuevo to authenticated;

set local role authenticated;

-- El estudiante no cambia su fecha ni su edad; sí su género.
select set_config('request.jwt.claims',
  '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);
update public.profiles set fecha_nacimiento = '2000-01-01', age = 99, gender = 'male'
  where username = 'est_uno';
select is(
  (select fecha_nacimiento from public.profiles where username = 'est_uno'),
  date '2012-03-15', 'el estudiante no cambia su fecha de nacimiento'
);
select is(
  (select age from public.profiles where username = 'est_uno'),
  public.edad_en(date '2012-03-15'), 'ni escribe su edad'
);
select is(
  (select gender from public.profiles where username = 'est_uno'),
  'male', 'el género sí se puede cambiar'
);

-- Quien no tenía fecha la pone una vez.
select set_config('request.jwt.claims',
  '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);
update public.profiles set fecha_nacimiento = '2011-06-01' where username = 'est_dos';
update public.profiles set fecha_nacimiento = '1990-06-01' where username = 'est_dos';
select is(
  (select fecha_nacimiento from public.profiles where username = 'est_dos'),
  date '2011-06-01', 'una cuenta de antes pone su fecha una sola vez'
);

-- El coordinador la corrige.
select set_config('request.jwt.claims',
  '{"sub": "88888888-8888-8888-8888-888888888888", "role": "authenticated"}', true);
update public.profiles set fecha_nacimiento = '2011-07-01' where username = 'est_dos';
select is(
  (select fecha_nacimiento from public.profiles where username = 'est_dos'),
  date '2011-07-01', 'el coordinador puede corregirla'
);

-- Publicación del colegio 2 (como si la hubiera hecho alguien de allá).
reset role;
-- Sin sesión, para que el disparador respete el colegio indicado.
select set_config('request.jwt.claims', '', true);
insert into public.discussion_spaces (id, title, description, author, author_handle, institucion_id)
  overriding system value values (951, 'Del Dos', 'd', 'Alguien', 'alguien', 2);
set local role authenticated;

-- Equipo KORULAB
select set_config('request.jwt.claims',
  '{"sub": "99999999-9999-9999-9999-999999999999", "role": "authenticated"}', true);
select ok(
  exists (select 1 from public.discussion_spaces where id = 951),
  'el equipo KORULAB ve el Korublog de cualquier colegio'
);
select lives_ok(
  $$ insert into public.discussion_replies (discussion_id, author, author_handle, message)
     values (951, 'KORULAB', 'super_prueba', 'Hola desde KORULAB') $$,
  'responde en el Korublog de un colegio'
);
select is(
  (select institucion_id from public.discussion_replies where author_handle = 'super_prueba'),
  2::bigint, 'y la respuesta queda en ese colegio'
);
select is(
  public.set_discussion_pinned(951, true), true,
  'el equipo KORULAB fija publicaciones'
);
select lives_ok(
  $$ delete from public.discussion_spaces where id = 951 $$,
  'y modera (borra) publicaciones'
);

-- La bienvenida fijada de koruadm llega a cada colegio nuevo.
reset role;
select set_config('request.jwt.claims', '', true);
insert into public.discussion_spaces (title, description, author, author_handle, is_pinned, institucion_id)
  values ('¡Bienvenidos!', 'Normas del Korublog', 'KoruAdm', 'koruadm', true, 1);
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "99999999-9999-9999-9999-999999999999", "role": "authenticated"}', true);
insert into nuevo select (public.crear_institucion('Colegio Tres') ->> 'id')::bigint;
select is(
  (select count(*)::int from public.discussion_spaces
   where institucion_id = (select id from nuevo)
     and title = '¡Bienvenidos!' and is_pinned),
  1, 'un colegio nuevo nace con la bienvenida fijada'
);
select is(
  (select count(*)::int from public.discussion_spaces where title = '¡Bienvenidos!'),
  2, 'cada colegio tiene su propia copia (conversación aparte)'
);

select * from finish();
rollback;
