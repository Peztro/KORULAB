-- Misiones, retos entre amigos, tareas de los profes y respuestas por
-- pregunta (para el panel del profe).
--
-- Requiere 20261205000000_economia_en_servidor.sql (tablas economia, ganancias y
-- partidas) y 20261126000000_amigos_y_chats.sql (friendships).
--
-- * mis_misiones()                    misiones del día y de la semana con su
--                                     progreso (lo calcula el servidor).
-- * reclamar_mision(id)               cobra la recompensa de una misión cumplida.
-- * crear_reto(amigo, juego)          reta a un amigo a superar tu última partida.
-- * responder_reto(id, aceptar)       el retado acepta o rechaza.
-- * resolver_mis_retos()              decide los retos con las partidas jugadas.
-- * mis_retos()                       retos enviados y recibidos.
-- * avance_curso(referencias)         (profes) avance de cada estudiante.
-- * resumen_respuestas(referencias)   (profes) preguntas que más se fallan.
--
-- El día y la semana se cuentan en la hora de Colombia (lunes a domingo).

-- Las ganancias ahora también pueden venir de misiones y retos.
alter table public.ganancias drop constraint if exists ganancias_origen_check;
alter table public.ganancias add constraint ganancias_origen_check
  check (origen in ('actividad', 'juego', 'mision', 'reto'));

-- Lunes de la semana actual en Colombia.
create or replace function public.semana_colombia() returns date
language sql stable as $$
  select date_trunc('week', public.hoy_colombia())::date
$$;

-- ─────────────────────────────────────────────
--  Misiones
-- ─────────────────────────────────────────────

-- Definición de las misiones vigentes. Cada día hay tres misiones diarias
-- (la tercera rota según el día) y cada semana cuatro semanales.
create or replace function public._misiones_vigentes()
returns table (
  id text,
  periodo text,
  titulo text,
  descripcion text,
  meta int,
  recompensa int,
  medida text
)
language sql stable as $$
  with dia as (select extract(doy from public.hoy_colombia())::int % 3 as n)
  select * from (values
    ('diaria_actividades', 'diaria', 'Aprende algo nuevo',
     'Completa 2 actividades de Ruta Eko hoy.', 2, 15, 'actividades_hoy'),
    ('diaria_juego', 'diaria', 'Un rato en DiverKoru',
     'Juega 1 partida de DiverKoru hoy.', 1, 10, 'partidas_hoy')
  ) as v(id, periodo, titulo, descripcion, meta, recompensa, medida)
  union all
  select r.id, r.periodo, r.titulo, r.descripcion, r.meta, r.recompensa,
         r.medida
  from (values
    (0, 'diaria_extra_actividades', 'diaria', 'Maratón ecológica',
     'Completa 4 actividades hoy.', 4, 25, 'actividades_hoy'),
    (1, 'diaria_extra_juegos', 'diaria', 'Jugador del día',
     'Juega 3 partidas de DiverKoru hoy.', 3, 20, 'partidas_hoy'),
    (2, 'diaria_diario', 'diaria', 'Acción en el mundo real',
     'Registra 1 reto ecológico en tu diario hoy.', 1, 20, 'diario_hoy')
  ) as r(n, id, periodo, titulo, descripcion, meta, recompensa, medida)
  join dia on r.n = dia.n
  union all
  select * from (values
    ('semanal_actividades', 'semanal', 'Semana de estudio',
     'Completa 10 actividades esta semana.', 10, 60, 'actividades_semana'),
    ('semanal_dias', 'semanal', 'Constancia',
     'Estudia 5 días distintos esta semana.', 5, 80, 'dias_semana'),
    ('semanal_juegos', 'semanal', 'Fan de DiverKoru',
     'Juega 5 partidas esta semana.', 5, 40, 'partidas_semana'),
    ('semanal_diario', 'semanal', 'Guardián del planeta',
     'Registra 2 retos ecológicos en tu diario esta semana.', 2, 50,
     'diario_semana')
  ) as s(id, periodo, titulo, descripcion, meta, recompensa, medida)
$$;

-- Cuánto lleva el usuario en una medida.
create or replace function public._medida_mision(p_user uuid, p_medida text)
returns int
language plpgsql stable security definer set search_path = public as $$
declare
  hoy date := public.hoy_colombia();
  lunes date := public.semana_colombia();
  usuario text;
  r int;
begin
  case p_medida
    when 'actividades_hoy' then
      select count(*) into r from public.ganancias
      where user_id = p_user and origen = 'actividad' and dia = hoy;
    when 'actividades_semana' then
      select count(*) into r from public.ganancias
      where user_id = p_user and origen = 'actividad' and dia >= lunes;
    when 'dias_semana' then
      select count(distinct dia) into r from public.ganancias
      where user_id = p_user and origen = 'actividad' and dia >= lunes;
    when 'partidas_hoy' then
      select count(*) into r from public.partidas
      where user_id = p_user
        and (created_at at time zone 'America/Bogota')::date = hoy;
    when 'partidas_semana' then
      select count(*) into r from public.partidas
      where user_id = p_user
        and (created_at at time zone 'America/Bogota')::date >= lunes;
    when 'diario_hoy', 'diario_semana' then
      select username into usuario from public.profiles where id = p_user;
      select count(*) into r from public.eco_journal_entries
      where username = usuario
        and (created_at at time zone 'America/Bogota')::date
            >= case when p_medida = 'diario_hoy' then hoy else lunes end;
    else
      r := 0;
  end case;
  return coalesce(r, 0);
end $$;

-- Referencia con la que se cobra una misión (una vez por día o por semana).
create or replace function public._referencia_mision(p_id text, p_periodo text)
returns text
language sql stable as $$
  select p_id || ':' || case when p_periodo = 'diaria'
    then public.hoy_colombia() else public.semana_colombia() end
$$;

create or replace function public.mis_misiones()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
begin
  if yo is null then raise exception 'Debes iniciar sesión.'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', m.id,
      'periodo', m.periodo,
      'titulo', m.titulo,
      'descripcion', m.descripcion,
      'meta', m.meta,
      'recompensa', m.recompensa,
      'progreso', least(public._medida_mision(yo, m.medida), m.meta),
      'reclamada', exists (
        select 1 from public.ganancias g
        where g.user_id = yo and g.origen = 'mision'
          and g.referencia = public._referencia_mision(m.id, m.periodo)
      ),
      'vence', case when m.periodo = 'diaria'
        then public.hoy_colombia() + 1
        else public.semana_colombia() + 7 end
    ) order by m.periodo, m.recompensa)
    from public._misiones_vigentes() m
  ), '[]'::jsonb);
end $$;

create or replace function public.reclamar_mision(p_id text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
  m record;
  ref text;
  filas int;
begin
  if yo is null then raise exception 'Debes iniciar sesión.'; end if;
  select * into m from public._misiones_vigentes() v where v.id = p_id;
  if not found then raise exception 'Esa misión no está disponible.'; end if;
  if public._medida_mision(yo, m.medida) < m.meta then
    raise exception 'Todavía no cumples esta misión.';
  end if;

  ref := public._referencia_mision(m.id, m.periodo);
  if exists (
    select 1 from public.ganancias
    where user_id = yo and origen = 'mision' and referencia = ref
  ) then
    raise exception 'Ya reclamaste esta misión.';
  end if;

  perform public._mi_economia_fila(yo);
  insert into public.ganancias (user_id, origen, referencia, dia, estrellas)
  values (yo, 'mision', ref, public.hoy_colombia(), m.recompensa)
  on conflict (user_id, origen, referencia, dia) do nothing;
  get diagnostics filas = row_count;
  if filas = 0 then raise exception 'Ya reclamaste esta misión.'; end if;

  update public.economia
  set ekostrellas = ekostrellas + m.recompensa, actualizado = now()
  where user_id = yo;

  return public._economia_json(yo, jsonb_build_object('ganadas', m.recompensa));
end $$;

-- Cuántas misiones ha cobrado el usuario (para los logros).
create or replace function public.misiones_cumplidas()
returns int
language sql stable security definer set search_path = public as $$
  select count(*)::int from public.ganancias
  where user_id = auth.uid() and origen = 'mision'
$$;

-- ─────────────────────────────────────────────
--  Retos entre amigos
-- ─────────────────────────────────────────────

create table if not exists public.retos_amigos (
  id bigint generated always as identity primary key,
  retador_id uuid not null references public.profiles(id) on delete cascade,
  retado_id uuid not null references public.profiles(id) on delete cascade,
  juego text not null,
  marca int not null,
  estado text not null default 'pendiente' check (estado in
    ('pendiente', 'aceptado', 'ganado', 'perdido', 'rechazado', 'vencido')),
  -- Marca del retado al jugar (ganado = el retado superó la marca).
  respuesta int,
  creado timestamptz not null default now(),
  aceptado_en timestamptz,
  vence timestamptz not null default now() + interval '3 days',
  resuelto_en timestamptz,
  check (retador_id <> retado_id)
);
create index if not exists retos_amigos_retado_idx
  on public.retos_amigos (retado_id, estado);
create index if not exists retos_amigos_retador_idx
  on public.retos_amigos (retador_id, estado);

alter table public.retos_amigos enable row level security;

drop policy if exists retos_select on public.retos_amigos;
create policy retos_select on public.retos_amigos for select to authenticated
  using (retador_id = auth.uid() or retado_id = auth.uid());
-- Se crean y cambian solo con las funciones de abajo.

create or replace function public._son_amigos(a uuid, b uuid)
returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.friendships
    where status = 'accepted'
      and least(requester_id, addressee_id) = least(a, b)
      and greatest(requester_id, addressee_id) = greatest(a, b)
  ) and not exists (
    select 1 from public.bloqueos
    where (bloqueador_id = a and bloqueado_id = b)
       or (bloqueador_id = b and bloqueado_id = a)
  )
$$;

create or replace function public.crear_reto(p_amigo text, p_juego text)
returns bigint
language plpgsql security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
  amigo uuid;
  marca int;
  nuevo bigint;
begin
  if yo is null then raise exception 'Debes iniciar sesión.'; end if;
  select id into amigo from public.profiles
  where username = lower(trim(both '@' from p_amigo));
  if amigo is null then raise exception 'No encontramos a esa persona.'; end if;
  if not public._son_amigos(yo, amigo) then
    raise exception 'Solo puedes retar a tus amigos.';
  end if;

  -- La marca es tu última partida en ese juego (de la última media hora).
  select valor into marca from public.partidas
  where user_id = yo and juego = p_juego
    and created_at > now() - interval '30 minutes'
  order by created_at desc limit 1;
  if marca is null then
    raise exception 'Juega una partida primero para retar con tu marca.';
  end if;

  if (select count(*) from public.retos_amigos
      where retador_id = yo and creado > now() - interval '1 day') >= 10 then
    raise exception 'Ya enviaste muchos retos hoy. Vuelve mañana.';
  end if;
  if exists (
    select 1 from public.retos_amigos
    where retador_id = yo and retado_id = amigo and juego = p_juego
      and estado in ('pendiente', 'aceptado') and vence > now()
  ) then
    raise exception 'Ya tienes un reto abierto con esa persona en este juego.';
  end if;

  insert into public.retos_amigos (retador_id, retado_id, juego, marca)
  values (yo, amigo, p_juego, marca)
  returning id into nuevo;
  return nuevo;
end $$;

create or replace function public.responder_reto(p_id bigint, p_aceptar boolean)
returns void
language plpgsql security definer set search_path = public as $$
begin
  update public.retos_amigos
  set estado = case when p_aceptar then 'aceptado' else 'rechazado' end,
      aceptado_en = case when p_aceptar then now() end,
      resuelto_en = case when p_aceptar then null else now() end
  where id = p_id and retado_id = auth.uid() and estado = 'pendiente'
    and vence > now();
  if not found then raise exception 'Ese reto ya no está disponible.'; end if;
end $$;

-- Decide los retos aceptados con la primera partida jugada después de
-- aceptarlos. Quien gana se lleva 10 ⭐ (hasta 30 ⭐ al día por retos).
-- Devuelve los retos que se acaban de decidir.
create or replace function public.resolver_mis_retos()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
  hoy date := public.hoy_colombia();
  r record;
  valor int;
  supera boolean;
  ganador uuid;
  premio int;
  decididos jsonb := '[]'::jsonb;
begin
  if yo is null then raise exception 'Debes iniciar sesión.'; end if;

  -- Los que nadie jugó a tiempo se vencen.
  update public.retos_amigos
  set estado = 'vencido', resuelto_en = now()
  where (retado_id = yo or retador_id = yo)
    and estado in ('pendiente', 'aceptado') and vence <= now();

  for r in
    select * from public.retos_amigos
    where retado_id = yo and estado = 'aceptado'
    for update
  loop
    select p.valor into valor from public.partidas p
    where p.user_id = yo and p.juego = r.juego and p.created_at >= r.aceptado_en
    order by p.created_at asc limit 1;
    continue when valor is null;

    supera := case when public.diverkoru_menor_es_mejor(r.juego)
      then valor < r.marca else valor > r.marca end;
    ganador := case when supera then r.retado_id else r.retador_id end;

    update public.retos_amigos
    set estado = case when supera then 'ganado' else 'perdido' end,
        respuesta = valor, resuelto_en = now()
    where id = r.id;

    select greatest(0, least(10, 30 - coalesce(sum(estrellas), 0))) into premio
    from public.ganancias
    where user_id = ganador and origen = 'reto' and dia = hoy;
    if premio > 0 then
      perform public._mi_economia_fila(ganador);
      insert into public.ganancias (user_id, origen, referencia, dia, estrellas)
      values (ganador, 'reto', 'reto:' || r.id, hoy, premio)
      on conflict do nothing;
      update public.economia
      set ekostrellas = ekostrellas + premio, actualizado = now()
      where user_id = ganador;
    end if;

    decididos := decididos || jsonb_build_object(
      'id', r.id, 'juego', r.juego, 'marca', r.marca,
      'respuesta', valor, 'superado', supera,
      'premio', case when ganador = yo then premio else 0 end
    );
  end loop;
  return decididos;
end $$;

create or replace function public.mis_retos()
returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', r.id,
    'juego', r.juego,
    'marca', r.marca,
    'estado', case when r.estado in ('pendiente', 'aceptado')
                    and r.vence <= now() then 'vencido' else r.estado end,
    'respuesta', r.respuesta,
    'creado', r.creado,
    'vence', r.vence,
    'enviado', r.retador_id = auth.uid(),
    'otro_usuario', o.username,
    'otro_nombre', coalesce(nullif(trim(o.display_name), ''), o.username)
  ) order by r.creado desc), '[]'::jsonb)
  from public.retos_amigos r
  join public.profiles o
    on o.id = case when r.retador_id = auth.uid()
                   then r.retado_id else r.retador_id end
  where (r.retador_id = auth.uid() or r.retado_id = auth.uid())
    and r.creado > now() - interval '14 days'
$$;

-- Push: reto nuevo (al retado) y reto decidido (al retador).
drop trigger if exists pedir_push on public.retos_amigos;
create trigger pedir_push
  after insert on public.retos_amigos
  for each row execute function public.trg_pedir_push('retos_amigos');

drop trigger if exists pedir_push_resuelto on public.retos_amigos;
create trigger pedir_push_resuelto
  after update of estado on public.retos_amigos
  for each row
  when (old.estado = 'aceptado' and new.estado in ('ganado', 'perdido'))
  execute function public.trg_pedir_push('retos_amigos_resuelto');

-- ─────────────────────────────────────────────
--  Tareas de los profes
-- ─────────────────────────────────────────────

create table if not exists public.tareas (
  id bigint generated always as identity primary key,
  profesor_username text not null,
  curso_id bigint not null references public.teacher_courses(id) on delete cascade,
  titulo text not null check (length(trim(titulo)) between 1 and 80),
  instrucciones text not null default '' check (length(instrucciones) <= 500),
  fecha_limite date not null,
  creado timestamptz not null default now()
);
create index if not exists tareas_fecha_idx on public.tareas (fecha_limite);

alter table public.tareas enable row level security;

drop policy if exists tareas_select on public.tareas;
create policy tareas_select on public.tareas for select to authenticated
  using (true);
drop policy if exists tareas_insert on public.tareas;
create policy tareas_insert on public.tareas for insert to authenticated
  with check (public.is_staff() and profesor_username = public.my_username());
drop policy if exists tareas_update on public.tareas;
create policy tareas_update on public.tareas for update to authenticated
  using (profesor_username = public.my_username() or public.is_admin())
  with check (profesor_username = public.my_username() or public.is_admin());
drop policy if exists tareas_delete on public.tareas;
create policy tareas_delete on public.tareas for delete to authenticated
  using (profesor_username = public.my_username() or public.is_admin());

drop trigger if exists pedir_push on public.tareas;
create trigger pedir_push
  after insert on public.tareas
  for each row execute function public.trg_pedir_push('tareas');

-- ─────────────────────────────────────────────
--  Respuestas por pregunta y panel del profe
-- ─────────────────────────────────────────────

create table if not exists public.respuestas_actividad (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  referencia text not null check (length(referencia) <= 120),
  pregunta text not null check (length(pregunta) <= 400),
  correcta boolean not null,
  creado timestamptz not null default now()
);
create index if not exists respuestas_referencia_idx
  on public.respuestas_actividad (referencia);

alter table public.respuestas_actividad enable row level security;

drop policy if exists respuestas_insert on public.respuestas_actividad;
create policy respuestas_insert on public.respuestas_actividad
  for insert to authenticated with check (user_id = auth.uid());
drop policy if exists respuestas_select on public.respuestas_actividad;
create policy respuestas_select on public.respuestas_actividad
  for select to authenticated using (user_id = auth.uid() or public.is_staff());

-- Avance de cada estudiante en un grupo de actividades (las de un curso).
-- "completo_el" es el día en que terminó la última que le faltaba.
create or replace function public.avance_curso(p_referencias text[])
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_staff() then
    raise exception 'Solo los profes pueden ver el avance.';
  end if;
  return coalesce((
    select jsonb_agg(fila order by fila ->> 'nombre')
    from (
      select jsonb_build_object(
        'username', p.username,
        'nombre', coalesce(nullif(trim(p.display_name), ''), p.username),
        'completadas', count(distinct g.referencia),
        'completo_el', case when count(distinct g.referencia)
                                 >= cardinality(p_referencias)
                            then max(g.primera) end,
        'ultima', max(g.ultima)
      ) as fila
      from public.profiles p
      left join (
        select user_id, referencia, min(dia) as primera, max(dia) as ultima
        from public.ganancias
        where origen = 'actividad' and referencia = any (p_referencias)
        group by user_id, referencia
      ) g on g.user_id = p.id
      where p.role = 'student'
      group by p.id, p.username, p.display_name
    ) t
  ), '[]'::jsonb);
end $$;

-- Preguntas de esas actividades ordenadas por cuántas veces se fallaron.
create or replace function public.resumen_respuestas(p_referencias text[])
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_staff() then
    raise exception 'Solo los profes pueden ver este resumen.';
  end if;
  return coalesce((
    select jsonb_agg(fila order by (fila ->> 'fallos')::int desc)
    from (
      select jsonb_build_object(
        'referencia', referencia,
        'pregunta', pregunta,
        'intentos', count(*),
        'fallos', count(*) filter (where not correcta),
        'estudiantes', count(distinct user_id)
      ) as fila
      from public.respuestas_actividad
      where referencia = any (p_referencias)
      group by referencia, pregunta
    ) t
  ), '[]'::jsonb);
end $$;

-- ─────────────────────────────────────────────
--  Permisos
-- ─────────────────────────────────────────────

revoke all on function public._misiones_vigentes() from public, anon, authenticated;
revoke all on function public._medida_mision(uuid, text) from public, anon, authenticated;
revoke all on function public._son_amigos(uuid, uuid) from public, anon, authenticated;
revoke all on function public.mis_misiones() from public, anon;
revoke all on function public.reclamar_mision(text) from public, anon;
revoke all on function public.misiones_cumplidas() from public, anon;
revoke all on function public.crear_reto(text, text) from public, anon;
revoke all on function public.responder_reto(bigint, boolean) from public, anon;
revoke all on function public.resolver_mis_retos() from public, anon;
revoke all on function public.mis_retos() from public, anon;
revoke all on function public.avance_curso(text[]) from public, anon;
revoke all on function public.resumen_respuestas(text[]) from public, anon;
grant execute on function public.mis_misiones() to authenticated;
grant execute on function public.reclamar_mision(text) to authenticated;
grant execute on function public.misiones_cumplidas() to authenticated;
grant execute on function public.crear_reto(text, text) to authenticated;
grant execute on function public.responder_reto(bigint, boolean) to authenticated;
grant execute on function public.resolver_mis_retos() to authenticated;
grant execute on function public.mis_retos() to authenticated;
grant execute on function public.avance_curso(text[]) to authenticated;
grant execute on function public.resumen_respuestas(text[]) to authenticated;
