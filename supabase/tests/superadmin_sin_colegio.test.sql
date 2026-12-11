-- Pruebas del equipo KORULAB sin colegio (20261215000000).
--
-- Se ejecutan contra la base LOCAL (Docker): supabase start && supabase test db
-- Todo se deshace al final (rollback).

begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(16);

-- Datos:
--   super_prueba: superadmin sin colegio y con rol de estudiante (como korucol).
--   adm_uno: administrador del colegio 1. est_uno: estudiante del colegio 1.
--   est_dos: estudiante del Colegio Dos. profe_suelto: profe sin colegio.
insert into public.instituciones (id, nombre) values (2, 'Colegio Dos');
insert into public.grupos (id, institucion_id, nombre, codigo) overriding system value values
  (905, 2, '7A', 'CCCC4444');

insert into auth.users (id, email, raw_user_meta_data) values
  ('99999999-9999-9999-9999-999999999999', 'super@prueba.test', '{"username": "super_prueba"}'),
  ('88888888-8888-8888-8888-888888888888', 'adm@prueba.test',   '{"username": "adm_uno"}'),
  ('11111111-1111-1111-1111-111111111111', 'e1@prueba.test',    '{"username": "est_uno"}'),
  ('22222222-2222-2222-2222-222222222222', 'e2@prueba.test',    '{"username": "est_dos"}'),
  ('44444444-4444-4444-4444-444444444444', 'ps@prueba.test',    '{"username": "profe_suelto"}');
update public.profiles set institucion_id = 1
  where username in ('adm_uno', 'est_uno');
update public.profiles set institucion_id = 2 where username = 'est_dos';
update public.profiles set superadmin = true where username = 'super_prueba';
update public.profiles set role = 'admin' where username = 'adm_uno';
update public.profiles set role = 'teacher' where username = 'profe_suelto';

-- Un reporte de cada colegio.
insert into public.reportes (reportante_id, reportado_id, tipo, motivo) values
  ('11111111-1111-1111-1111-111111111111', '22222222-2222-2222-2222-222222222222', 'usuario', 'spam'),
  ('22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'usuario', 'acoso');

set local role authenticated;

-- ===========================================================================
-- Superadmin
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "99999999-9999-9999-9999-999999999999", "role": "authenticated"}', true);

select is(
  public.mi_institucion_info(),
  '{"id": null, "nombre": null, "superadmin": true}'::jsonb,
  'el superadmin entra sin colegio y sin pedir código'
);
select throws_ok(
  $$ select public.unirme_a_grupo('CCCC4444') $$,
  'P0001', 'El equipo KORULAB no se une a cursos.',
  'no se une a cursos'
);
select is(public.reportes_pendientes(), 2,
  've los reportes pendientes de todos los colegios');
select is(
  (select array_agg(colegio order by colegio) from public.reportes_moderacion()),
  array['Colegio Dos', 'Cuentas testers'],
  'cada reporte dice de qué colegio es'
);
select lives_ok(
  $$ select public.moderar_reporte(
       (select id from public.reportes_moderacion() where motivo = 'acoso'), 'descartar') $$,
  'resuelve reportes de otro colegio aunque su rol sea estudiante'
);
select throws_ok(
  $$ insert into public.messages (sender_username, recipient_username, title, message)
     values ('super_prueba', '*', 'Hola', 'Sin colegio') $$,
  'P0001', 'Elige el colegio al que va dirigido.',
  'un aviso general necesita colegio'
);
select lives_ok(
  $$ insert into public.messages
       (sender_username, recipient_username, title, message, institucion_id)
     values ('super_prueba', '*', 'Hola Dos', 'Para el Colegio Dos', 2) $$,
  'publica un aviso para el colegio que elige'
);
select is(
  (select institucion_id from public.messages where title = 'Hola Dos'),
  2::bigint,
  'el aviso queda en ese colegio'
);
select is(
  (select count(*)::int from public.messages where title = 'Hola Dos'), 1,
  'el superadmin ve los avisos que publicó'
);

-- ===========================================================================
-- Destinatarios del aviso
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);
select is(
  (select count(*)::int from public.messages where title = 'Hola Dos'), 1,
  'lo ve un estudiante del Colegio Dos'
);
select set_config('request.jwt.claims',
  '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);
select is(
  (select count(*)::int from public.messages where title = 'Hola Dos'), 0,
  'no lo ve uno del colegio 1'
);

-- ===========================================================================
-- Administrador de colegio
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "88888888-8888-8888-8888-888888888888", "role": "authenticated"}', true);
select is(public.reportes_pendientes(), 1,
  'el admin solo cuenta los reportes de su colegio');
select is(
  (select count(*)::int from public.reportes_moderacion('descartado')), 0,
  'y no ve los del otro colegio'
);
insert into public.messages (sender_username, recipient_username, title, message, institucion_id)
  values ('adm_uno', '*', 'Intento', 'Quiere mandarlo al Colegio Dos', 2);
select is(
  (select institucion_id from public.messages where title = 'Intento'),
  1::bigint,
  'un admin no elige colegio: el aviso queda en el suyo'
);

-- ===========================================================================
-- Sin colegio
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "44444444-4444-4444-4444-444444444444", "role": "authenticated"}', true);
select throws_ok(
  $$ insert into public.messages (sender_username, recipient_username, title, message)
     values ('profe_suelto', '*', 'Hola', 'Nadie lo vería') $$,
  'P0001', 'Tu cuenta aún no pertenece a ningún colegio.',
  'quien no tiene colegio no crea contenido invisible'
);
select is(public.mi_institucion_info(), null::jsonb,
  'y debe unirse con un código');

select * from finish();
rollback;
