-- Pruebas de las reglas del servidor que dan o quitan ekostrellas.
--
-- Se ejecutan contra la base LOCAL (Docker), nunca contra la real:
--   supabase start
--   supabase test db
--
-- Todo corre dentro de una transacción que se deshace al final, así que no
-- deja datos. Cada bloque "como <usuario>" simula la sesión de esa persona
-- (auth.uid() lee request.jwt.claims) con el rol authenticated, igual que
-- la app.

begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(37);

-- ---------------------------------------------------------------------------
-- Datos de prueba: dos estudiantes (ana y beto) y una profe.
-- El disparador handle_new_user crea sus perfiles.
-- ---------------------------------------------------------------------------
insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-1111-1111-111111111111', 'ana@prueba.test',   '{"username": "ana_prueba"}'),
  ('22222222-2222-2222-2222-222222222222', 'beto@prueba.test',  '{"username": "beto_prueba"}'),
  ('33333333-3333-3333-3333-333333333333', 'profe@prueba.test', '{"username": "profe_prueba"}');
update public.profiles set role = 'teacher'
where id = '33333333-3333-3333-3333-333333333333';
-- Todos en la institución 1 (la que crea la migración de instituciones).
update public.profiles set institucion_id = 1
where username in ('ana_prueba', 'beto_prueba', 'profe_prueba');

-- ===========================================================================
-- Sin sesión y sin permisos
-- ===========================================================================
set local role anon;
select throws_ok(
  $$ select public.registrar_actividad('u:0', 5, 5) $$,
  '42501', null,
  'anon no puede registrar actividades'
);
reset role;

set local role authenticated;
select set_config('request.jwt.claims', '{}', true);
select throws_ok(
  $$ select public.registrar_actividad('u:0', 5, 5) $$,
  'P0001', 'Debes iniciar sesión.',
  'sin sesión no se registran actividades'
);

-- ===========================================================================
-- Economía (como ana)
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

select throws_ok(
  $$ select public.registrar_actividad('u:0', 6, 5) $$,
  'P0001', 'Resultado no válido.',
  'no acepta más correctas que preguntas'
);

select is(
  public.registrar_actividad('u:0', 5, 5) ->> 'ganadas', '50',
  'actividad perfecta la primera vez: 50 estrellas'
);
select is(
  (public.mi_economia() ->> 'racha')::int, 1,
  'la primera actividad del día empieza la racha'
);
select is(
  public.registrar_actividad('u:0', 5, 5) ->> 'ganadas', '0',
  'repetir la misma actividad el mismo día no paga'
);
select is(
  public.registrar_actividad('u:1', 3, 5) ->> 'ganadas', '30',
  '3 de 5 correctas: 30 estrellas'
);
select is(
  (public.mi_economia() ->> 'ekostrellas')::int, 80,
  'saldo después de dos actividades'
);
select is(
  (public.mi_economia() ->> 'racha')::int, 1,
  'la racha cuenta el día una sola vez'
);

select is(
  (public.comprar('pista') ->> 'pistas')::int, 1,
  'comprar una pista'
);
select is(
  (public.mi_economia() ->> 'ekostrellas')::int, 55,
  'la pista cuesta 25'
);
select throws_ok(
  $$ select public.comprar('protector') $$,
  'P0001', 'No tienes suficientes ekostrellas.',
  'no se puede comprar sin saldo'
);
select throws_ok(
  $$ select public.comprar('diamante') $$,
  'P0001', 'Producto no válido.',
  'no se pueden comprar productos inventados'
);
select ok(public.usar_ayuda('pista'), 'usar la pista comprada');
select ok(not public.usar_ayuda('pista'), 'sin pistas, usar_ayuda devuelve false');

select is(
  (select count(*)::int from public.economia), 0,
  'la tabla economia no se puede leer directamente'
);

-- Doble de ekostrellas: se da uno (como servidor) y se gasta solo.
reset role;
update public.economia set multiplicadores = 1
where user_id = '11111111-1111-1111-1111-111111111111';
set local role authenticated;
select is(
  public.registrar_actividad('u:2', 5, 5) ->> 'ganadas', '100',
  'con el doble de ekostrellas, 50 pasan a 100'
);
select is(
  (public.mi_economia() ->> 'multiplicadores')::int, 0,
  'el doble de ekostrellas se gasta'
);

-- ===========================================================================
-- Misiones
-- ===========================================================================
select is(
  jsonb_array_length(public.mis_misiones()), 7,
  'hay 3 misiones diarias y 4 semanales'
);
select is(
  public.reclamar_mision('diaria_actividades') ->> 'ganadas', '15',
  'cobrar "Aprende algo nuevo" (2 actividades hoy) paga 15'
);
select throws_ok(
  $$ select public.reclamar_mision('diaria_actividades') $$,
  'P0001', 'Ya reclamaste esta misión.',
  'una misión no se cobra dos veces'
);
select throws_ok(
  $$ select public.reclamar_mision('mision_inventada') $$,
  'P0001', 'Esa misión no está disponible.',
  'no se cobran misiones inventadas'
);
select is(
  (select m ->> 'reclamada' from jsonb_array_elements(public.mis_misiones()) m
   where m ->> 'id' = 'diaria_actividades'),
  'true',
  'mis_misiones marca la misión como reclamada'
);

-- beto todavía no ha hecho actividades.
select set_config('request.jwt.claims',
  '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);
select throws_ok(
  $$ select public.reclamar_mision('diaria_actividades') $$,
  'P0001', 'Todavía no cumples esta misión.',
  'no se cobra una misión sin cumplirla'
);

-- ===========================================================================
-- Partidas de DiverKoru (como ana)
-- ===========================================================================
select set_config('request.jwt.claims',
  '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

select throws_ok(
  $$ select public.registrar_partida('trivia', 9999) $$,
  'P0001', 'Marca no válida',
  'no acepta marcas imposibles'
);
select is(
  public.registrar_partida('trivia', 30) ->> 'ganadas', '30',
  'trivia con 30 puntos paga 30 estrellas'
);
select throws_ok(
  $$ select public.registrar_partida('trivia', 30) $$,
  'P0001', 'Espera un momento antes de enviar otra partida.',
  'no acepta partidas en ráfaga'
);

-- Tope diario de 60 por juegos: ya lleva 30; se suman 25 más (como
-- servidor) y la partida anterior se mueve un minuto atrás.
reset role;
insert into public.ganancias (user_id, origen, referencia, dia, estrellas)
values ('11111111-1111-1111-1111-111111111111', 'juego', 'prueba', public.hoy_colombia(), 25);
update public.partidas set created_at = now() - interval '1 minute'
where user_id = '11111111-1111-1111-1111-111111111111';
set local role authenticated;

select is(
  public.registrar_partida('trivia', 40) ->> 'ganadas', '5',
  'con 55 ganadas hoy en juegos, solo paga 5 más'
);

-- ===========================================================================
-- Retos entre amigos
-- ===========================================================================
select throws_ok(
  $$ select public.crear_reto('beto_prueba', 'trivia') $$,
  'P0001', 'Solo puedes retar a tus amigos.',
  'no se puede retar a quien no es amigo'
);

reset role;
insert into public.friendships (requester_id, addressee_id, status, responded_at)
values ('11111111-1111-1111-1111-111111111111',
        '22222222-2222-2222-2222-222222222222', 'accepted', now());
set local role authenticated;

select throws_ok(
  $$ select public.crear_reto('beto_prueba', 'gotas') $$,
  'P0001', 'Juega una partida primero para retar con tu marca.',
  'para retar hay que tener una partida reciente en ese juego'
);
select isnt(
  public.crear_reto('@beto_prueba', 'trivia'), null::bigint,
  'ana reta a beto en trivia con su última marca'
);
select throws_ok(
  $$ select public.crear_reto('beto_prueba', 'trivia') $$,
  'P0001', 'Ya tienes un reto abierto con esa persona en este juego.',
  'no se repite un reto abierto'
);

-- beto acepta y juega mejor que la marca de ana (40).
select set_config('request.jwt.claims',
  '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}', true);
select lives_ok(
  $$ select public.responder_reto(
       (select id from public.retos_amigos
        where retado_id = '22222222-2222-2222-2222-222222222222'), true) $$,
  'beto acepta el reto'
);

reset role;
insert into public.partidas (user_id, juego, valor)
values ('22222222-2222-2222-2222-222222222222', 'trivia', 50);
set local role authenticated;

select is(
  public.resolver_mis_retos() -> 0 ->> 'premio', '10',
  'beto supera la marca y gana 10 estrellas'
);
select is(
  (public.mi_economia() ->> 'ekostrellas')::int, 10,
  'el premio del reto llega al saldo de beto'
);

-- ===========================================================================
-- Funciones solo para profes
-- ===========================================================================
select throws_ok(
  $$ select public.avance_curso(array['u:0']) $$,
  'P0001', 'Solo los profes pueden ver el avance.',
  'un estudiante no ve el avance del curso'
);

select set_config('request.jwt.claims',
  '{"sub": "33333333-3333-3333-3333-333333333333", "role": "authenticated"}', true);
select lives_ok(
  $$ select public.avance_curso(array['u:0']) $$,
  'una profe sí ve el avance del curso'
);

reset role;
select * from finish();
rollback;
