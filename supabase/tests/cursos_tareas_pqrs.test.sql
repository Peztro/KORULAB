-- Pruebas de tareas por curso y PQRS por escalas (20261216000000).
--
-- Se ejecutan contra la base LOCAL (Docker): supabase start && supabase test db
-- Todo se deshace al final (rollback).

begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(22);

-- Datos (colegio 1):
--   Curso 6A (901): profe_a y est_a (est_a también está en 6B).
--   Curso 6B (902): profe_b y est_b.   Curso 7C (903): sin profes, est_c.
--   coord: administrador. super_prueba: superadmin sin colegio.
insert into public.grupos (id, institucion_id, nombre, codigo) overriding system value values
  (901, 1, '6A', 'AAAA2222'), (902, 1, '6B', 'BBBB3333'), (903, 1, '7C', 'CCCC4444');

insert into auth.users (id, email, raw_user_meta_data) values
  ('a0000000-0000-0000-0000-00000000000a', 'pa@p.test', '{"username": "profe_a"}'),
  ('b0000000-0000-0000-0000-00000000000b', 'pb@p.test', '{"username": "profe_b"}'),
  ('a1000000-0000-0000-0000-00000000000a', 'ea@p.test', '{"username": "est_a"}'),
  ('b1000000-0000-0000-0000-00000000000b', 'eb@p.test', '{"username": "est_b"}'),
  ('c1000000-0000-0000-0000-00000000000c', 'ec@p.test', '{"username": "est_c"}'),
  ('d0000000-0000-0000-0000-00000000000d', 'co@p.test', '{"username": "coord"}'),
  ('99999999-9999-9999-9999-999999999999', 'su@p.test', '{"username": "super_prueba"}');
update public.profiles set institucion_id = 1 where username <> 'super_prueba';
update public.profiles set superadmin = true where username = 'super_prueba';
update public.profiles set role = 'teacher' where username in ('profe_a', 'profe_b');
update public.profiles set role = 'admin' where username = 'coord';
insert into public.grupo_miembros (grupo_id, user_id) values
  (901, 'a0000000-0000-0000-0000-00000000000a'),
  (901, 'a1000000-0000-0000-0000-00000000000a'),
  (902, 'a1000000-0000-0000-0000-00000000000a'),
  (902, 'b0000000-0000-0000-0000-00000000000b'),
  (902, 'b1000000-0000-0000-0000-00000000000b'),
  (903, 'c1000000-0000-0000-0000-00000000000c');

insert into public.teacher_courses (id, teacher_username, title, institucion_id)
  overriding system value values (801, 'profe_a', 'Unidad del agua', 1);
insert into public.teacher_lessons (id, teacher_username, title, summary, content, institucion_id)
  overriding system value values (701, 'profe_a', 'Lección suelta', 'r', 'c', 1);

create temp table ids (nombre text, id bigint) on commit drop;
grant all on ids to authenticated;

set local role authenticated;

-- ===========================================================================
-- Tareas
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "a0000000-0000-0000-0000-00000000000a", "role": "authenticated"}', true);

select lives_ok(
  $$ insert into public.tareas (profesor_username, curso_id, grupo_id, titulo, fecha_limite)
     values ('profe_a', 801, 901, 'Unidad para 6A', current_date + 7) $$,
  'el profe asigna una unidad a su curso'
);
select lives_ok(
  $$ insert into public.tareas (profesor_username, leccion_id, grupo_id, titulo, fecha_limite)
     values ('profe_a', 701, 901, 'Lección para 6A', current_date + 7) $$,
  'y una lección'
);
select throws_ok(
  $$ insert into public.tareas (profesor_username, curso_id, grupo_id, titulo, fecha_limite)
     values ('profe_a', 801, 902, 'Para 6B', current_date + 7) $$,
  '42501', null,
  'no asigna a un curso donde no está'
);
select throws_ok(
  $$ insert into public.tareas (profesor_username, curso_id, titulo, fecha_limite)
     values ('profe_a', 801, 'Sin curso', current_date + 7) $$,
  '42501', null,
  'una tarea nueva necesita curso'
);
select throws_ok(
  $$ insert into public.tareas (profesor_username, curso_id, leccion_id, grupo_id, titulo, fecha_limite)
     values ('profe_a', 801, 701, 901, 'Las dos', current_date + 7) $$,
  '23514', null,
  'pide una unidad o una lección, no las dos'
);
select is(jsonb_array_length(public.avance_curso(array['x'], 901)), 1,
  'el avance de su curso solo trae a sus estudiantes');
select throws_ok(
  $$ select public.avance_curso(array['x'], 902) $$,
  'P0001', 'Ese curso no es tuyo.',
  'no ve el avance de un curso ajeno'
);

select set_config('request.jwt.claims',
  '{"sub": "d0000000-0000-0000-0000-00000000000d", "role": "authenticated"}', true);
select lives_ok(
  $$ insert into public.tareas (profesor_username, curso_id, grupo_id, titulo, fecha_limite)
     values ('coord', 801, 903, 'Del coordinador', current_date + 7) $$,
  'el administrador asigna a cualquier curso del colegio'
);

select set_config('request.jwt.claims',
  '{"sub": "b1000000-0000-0000-0000-00000000000b", "role": "authenticated"}', true);
select is((select count(*)::int from public.tareas), 0,
  'un estudiante no ve las tareas de cursos ajenos');
select set_config('request.jwt.claims',
  '{"sub": "a1000000-0000-0000-0000-00000000000a", "role": "authenticated"}', true);
select is((select count(*)::int from public.tareas), 2,
  've las de sus cursos');

-- ===========================================================================
-- PQRS
-- ===========================================================================
-- est_a envía desde 6A (tiene profe): llega a profe_a.
insert into public.support_requests
  (username, display_name, author_handle, email, category, subject, message, grupo_id)
values ('est_a', 'Est A', 'est_a', 'ea@p.test', 'Queja', 'Del 6A', 'Mensaje', 901);
select is((select nivel from public.support_requests where subject = 'Del 6A'), 'profe',
  'la PQRS de un estudiante llega primero a su profe');
select throws_ok(
  $$ insert into public.support_requests
       (username, display_name, author_handle, email, category, subject, message, grupo_id)
     values ('est_a', 'Est A', 'est_a', 'ea@p.test', 'Queja', 'Ajeno', 'M', 903) $$,
  'P0001', 'Ese curso no es tuyo.',
  'no la envía desde un curso ajeno'
);

select set_config('request.jwt.claims',
  '{"sub": "c1000000-0000-0000-0000-00000000000c", "role": "authenticated"}', true);
insert into public.support_requests
  (username, display_name, author_handle, email, category, subject, message, grupo_id)
values ('est_c', 'Est C', 'est_c', 'ec@p.test', 'Petición', 'Del 7C', 'Mensaje', 903);
select is((select nivel from public.support_requests where subject = 'Del 7C'), 'korulab',
  'si su curso no tiene profe, va directo a KORULAB');

select set_config('request.jwt.claims',
  '{"sub": "b0000000-0000-0000-0000-00000000000b", "role": "authenticated"}', true);
select is(jsonb_array_length(public.pqrs_bandeja()), 0,
  'otro profe no la ve');

select set_config('request.jwt.claims',
  '{"sub": "d0000000-0000-0000-0000-00000000000d", "role": "authenticated"}', true);
select is(jsonb_array_length(public.pqrs_bandeja()), 0,
  'el coordinador ya no recibe PQRS');

select set_config('request.jwt.claims',
  '{"sub": "a0000000-0000-0000-0000-00000000000a", "role": "authenticated"}', true);
insert into ids select 'pqrs', (public.pqrs_bandeja() -> 0 ->> 'id')::bigint;
select is(public.pqrs_bandeja() -> 0 ->> 'curso', '6A',
  'su profe la ve, con el curso');
select throws_ok(
  $$ select public.escalar_pqrs((select id from ids where nombre = 'pqrs'), 'corta') $$,
  'P0001', 'Cuéntale al equipo KORULAB por qué la escalas (10 a 500 caracteres).',
  'para escalarla hay que explicar por qué'
);
select lives_ok(
  $$ select public.escalar_pqrs((select id from ids where nombre = 'pqrs'),
                                'Es un problema de la app, no de clase.') $$,
  'el profe la escala al equipo KORULAB'
);
select throws_ok(
  $$ select public.update_support_request_status(
       (select id from ids where nombre = 'pqrs'), 'En revisión') $$,
  'P0001', 'Esta PQRS no te corresponde.',
  'después de escalarla ya no la atiende'
);

select set_config('request.jwt.claims',
  '{"sub": "99999999-9999-9999-9999-999999999999", "role": "authenticated"}', true);
select is(
  (select jsonb_build_object(
     'colegio', f ->> 'colegio', 'curso', f ->> 'curso',
     'autor', f ->> 'username', 'rol', f ->> 'rol_autor',
     'profe', f ->> 'escalada_por_nombre')
   from jsonb_array_elements(public.pqrs_bandeja()) f
   where f ->> 'subject' = 'Del 6A'),
  jsonb_build_object('colegio', 'Cuentas testers', 'curso', '6A',
    'autor', 'est_a', 'rol', 'student', 'profe', 'profe_a'),
  'KORULAB la recibe con estudiante, profe, colegio y curso'
);
select is(jsonb_array_length(public.pqrs_bandeja()), 2,
  'y también la que llegó directo');
select lives_ok(
  $$ select public.update_support_request_status(
       (select id from ids where nombre = 'pqrs'), 'Resuelta',
       'Arreglado en la versión nueva.') $$,
  'KORULAB la resuelve'
);

select * from finish();
rollback;
