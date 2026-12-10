-- Ekostrellas, racha, inventario y récords controlados por el servidor.
--
-- Antes el teléfono calculaba y guardaba todo esto (y se podía alterar).
-- Ahora vive en la tabla "economia" y solo cambia con estas funciones:
--   * mi_economia()                  saldo, racha e inventario (aplica los
--                                    protectores de racha si faltaste días).
--   * registrar_actividad(ref, c, t) lección terminada: racha y estrellas.
--   * registrar_partida(juego, v)    partida de DiverKoru: récord y estrellas.
--   * comprar(producto)              compra en la tienda con precios del servidor.
--   * usar_ayuda(producto)           gasta una pista o un segundo intento.
--
-- Topes contra trampas:
--   * Una actividad paga hasta 50 ⭐ la primera vez; al repetirla, como mucho
--     10 ⭐ y una vez al día.
--   * Los juegos dan como mucho 60 ⭐ al día en total.
--   * Se rechazan marcas imposibles y partidas enviadas seguidas.
-- El día se cuenta en la hora de Colombia.

create table if not exists public.economia (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  ekostrellas int not null default 0 check (ekostrellas >= 0),
  racha int not null default 0 check (racha >= 0),
  ultimo_dia date,
  pistas int not null default 0 check (pistas >= 0),
  protectores int not null default 0 check (protectores >= 0),
  multiplicadores int not null default 0 check (multiplicadores >= 0),
  segundos_intentos int not null default 0 check (segundos_intentos >= 0),
  actualizado timestamptz not null default now()
);

-- Cada vez que se ganan estrellas. Evita cobrar dos veces lo mismo.
create table if not exists public.ganancias (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  origen text not null check (origen in ('actividad', 'juego')),
  referencia text not null,
  dia date not null,
  estrellas int not null,
  created_at timestamptz not null default now()
);
create unique index if not exists ganancias_unica
  on public.ganancias (user_id, origen, referencia, dia);
create index if not exists ganancias_usuario_dia
  on public.ganancias (user_id, origen, dia);

-- Partidas de DiverKoru (para no aceptar envíos en ráfaga).
create table if not exists public.partidas (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  juego text not null,
  valor int not null,
  created_at timestamptz not null default now()
);
create index if not exists partidas_usuario_fecha
  on public.partidas (user_id, created_at desc);

-- Sin políticas: solo se usan con las funciones de abajo.
alter table public.economia enable row level security;
alter table public.ganancias enable row level security;
alter table public.partidas enable row level security;

-- Día de hoy en Colombia.
create or replace function public.hoy_colombia() returns date
language sql stable as $$
  select (now() at time zone 'America/Bogota')::date
$$;

-- Fila de economía del usuario; la crea la primera vez a partir de lo que
-- el teléfono tenía guardado (con un tope, por si venía inflado).
create or replace function public._mi_economia_fila(p_user uuid)
returns public.economia
language plpgsql security definer set search_path = public as $$
declare
  e public.economia;
  d jsonb;
  ultimo date;
begin
  select * into e from public.economia where user_id = p_user for update;
  if found then return e; end if;

  select up.data into d
  from public.user_progress up
  join public.profiles p on p.username = up.username
  where p.id = p_user;
  d := coalesce(d, '{}'::jsonb);

  begin
    ultimo := left(d ->> 'korulab_last_lesson_', 10)::date;
  exception when others then
    ultimo := null;
  end;

  insert into public.economia
    (user_id, ekostrellas, racha, ultimo_dia, pistas, protectores,
     multiplicadores, segundos_intentos)
  values (
    p_user,
    least(greatest(coalesce((d ->> 'korulab_eko_stars_')::int, 0), 0), 5000),
    least(greatest(coalesce((d ->> 'korulab_daily_streak_')::int, 0), 0), 365),
    ultimo,
    least(greatest(coalesce((d ->> 'korulab_hint_credits_')::int, 0), 0), 50),
    least(greatest(coalesce((d ->> 'korulab_streak_protectors_')::int, 0), 0), 20),
    least(greatest(coalesce((d ->> 'korulab_star_multipliers_')::int, 0), 0), 20),
    least(greatest(coalesce((d ->> 'korulab_second_chances_')::int, 0), 0), 50)
  )
  on conflict (user_id) do nothing;

  select * into e from public.economia where user_id = p_user for update;
  return e;
exception when invalid_text_representation then
  -- Datos viejos con formato raro: empieza de cero.
  insert into public.economia (user_id) values (p_user) on conflict do nothing;
  select * into e from public.economia where user_id = p_user for update;
  return e;
end $$;

-- Si faltaste días, usa protectores; si no alcanzan, la racha vuelve a 0.
-- Devuelve cuántos protectores se usaron.
create or replace function public._aplicar_dias_perdidos(p_user uuid)
returns int
language plpgsql security definer set search_path = public as $$
declare
  e public.economia;
  perdidos int;
  usados int;
begin
  e := public._mi_economia_fila(p_user);
  if e.ultimo_dia is null then return 0; end if;
  perdidos := public.hoy_colombia() - e.ultimo_dia - 1;
  if perdidos <= 0 then return 0; end if;
  usados := least(e.protectores, perdidos);
  update public.economia
  set protectores = protectores - usados,
      racha = case when usados = perdidos then racha + perdidos else 0 end,
      ultimo_dia = public.hoy_colombia() - 1,
      actualizado = now()
  where user_id = p_user;
  return usados;
end $$;

create or replace function public._economia_json(p_user uuid, p_extra jsonb default '{}')
returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'ekostrellas', e.ekostrellas,
    'racha', e.racha,
    'ultimo_dia', e.ultimo_dia,
    'estudio_hoy', e.ultimo_dia = public.hoy_colombia(),
    'pistas', e.pistas,
    'protectores', e.protectores,
    'multiplicadores', e.multiplicadores,
    'segundos_intentos', e.segundos_intentos
  ) || coalesce(p_extra, '{}'::jsonb)
  from public.economia e where e.user_id = p_user
$$;

create or replace function public.mi_economia()
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
  usados int;
begin
  if yo is null then raise exception 'Debes iniciar sesión.'; end if;
  usados := public._aplicar_dias_perdidos(yo);
  return public._economia_json(yo, jsonb_build_object('protectores_usados', usados));
end $$;

-- Lección o actividad terminada: suma a la racha y paga estrellas.
create or replace function public.registrar_actividad(
  p_referencia text,
  p_correctas int,
  p_total int
)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
  e public.economia;
  hoy date := public.hoy_colombia();
  repetida boolean;
  ganadas int;
  filas int;
begin
  if yo is null then raise exception 'Debes iniciar sesión.'; end if;
  if p_referencia is null or length(p_referencia) > 120
     or p_total is null or p_total < 1 or p_total > 100
     or p_correctas is null or p_correctas < 0 or p_correctas > p_total then
    raise exception 'Resultado no válido.';
  end if;

  perform public._aplicar_dias_perdidos(yo);
  e := public._mi_economia_fila(yo);

  -- Racha: cuenta el día una sola vez.
  if e.ultimo_dia is distinct from hoy then
    update public.economia
    set racha = case when e.ultimo_dia = hoy - 1 and e.racha > 0
                     then e.racha + 1 else 1 end,
        ultimo_dia = hoy,
        actualizado = now()
    where user_id = yo;
  end if;

  -- Estrellas: completo la primera vez; repetir paga poco y una vez al día.
  repetida := exists (
    select 1 from public.ganancias
    where user_id = yo and origen = 'actividad' and referencia = p_referencia
  );
  ganadas := (p_correctas * 50) / p_total;
  if repetida then ganadas := least(ganadas, 10); end if;

  insert into public.ganancias (user_id, origen, referencia, dia, estrellas)
  values (yo, 'actividad', p_referencia, hoy, ganadas)
  on conflict (user_id, origen, referencia, dia) do nothing;
  get diagnostics filas = row_count;
  if filas = 0 then ganadas := 0; end if;

  -- Doble de ekostrellas.
  select * into e from public.economia where user_id = yo for update;
  if ganadas > 0 and e.multiplicadores > 0 then
    ganadas := ganadas * 2;
    update public.economia set multiplicadores = multiplicadores - 1
    where user_id = yo;
  end if;

  update public.economia
  set ekostrellas = ekostrellas + ganadas, actualizado = now()
  where user_id = yo;

  return public._economia_json(yo, jsonb_build_object('ganadas', ganadas));
end $$;

-- ¿Es posible esta marca en este juego? (sopa: segundos; resto: puntos)
create or replace function public.diverkoru_marca_valida(p_juego text, p_valor int)
returns boolean
language sql immutable as $$
  select p_valor is not null and p_valor > 0 and case p_juego
    when 'clasifica' then p_valor <= 120       -- 60 s, medio segundo por objeto
    when 'trivia' then p_valor <= 250
    when 'gotas' then p_valor <= 1500
    when 'sopa_facil' then p_valor between 20 and 100000
    when 'sopa_medio' then p_valor between 60 and 100000
    when 'sopa_dificil' then p_valor between 90 and 100000
    else false
  end
$$;

-- El récord del ranking también rechaza marcas imposibles.
create or replace function public.registrar_record_diverkoru(
  p_juego text,
  p_puntos int
)
returns int
language plpgsql security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
  menor boolean := public.diverkoru_menor_es_mejor(p_juego);
  mejor int;
begin
  if yo is null then
    raise exception 'Debes iniciar sesión.';
  end if;
  if not public.diverkoru_marca_valida(p_juego, p_puntos) then
    raise exception 'Marca no válida';
  end if;

  insert into public.diverkoru_records (user_id, juego, puntos)
  values (yo, p_juego, p_puntos)
  on conflict (user_id, juego) do update
    set puntos = excluded.puntos, logrado_en = now()
    where (menor and excluded.puntos < public.diverkoru_records.puntos)
       or (not menor and excluded.puntos > public.diverkoru_records.puntos);

  select puntos into mejor
  from public.diverkoru_records
  where user_id = yo and juego = p_juego;
  return mejor;
end $$;

-- Partida terminada: récord y estrellas (con tope diario).
create or replace function public.registrar_partida(p_juego text, p_valor int)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
  hoy date := public.hoy_colombia();
  ultima timestamptz;
  partida bigint;
  mejor int;
  ganadas int;
  ganado_hoy int;
begin
  if yo is null then raise exception 'Debes iniciar sesión.'; end if;
  if not public.diverkoru_marca_valida(p_juego, p_valor) then
    raise exception 'Marca no válida';
  end if;

  select max(created_at) into ultima from public.partidas where user_id = yo;
  if ultima is not null and ultima > now() - interval '10 seconds' then
    raise exception 'Espera un momento antes de enviar otra partida.';
  end if;
  insert into public.partidas (user_id, juego, valor)
  values (yo, p_juego, p_valor) returning id into partida;

  mejor := public.registrar_record_diverkoru(p_juego, p_valor);

  ganadas := case p_juego
    when 'clasifica' then least(p_valor / 2, 30)
    when 'trivia' then least(p_valor, 30)
    when 'gotas' then least(p_valor / 3, 30)
    when 'sopa_facil' then 10
    when 'sopa_medio' then 25
    when 'sopa_dificil' then 40
    else 0
  end;
  select coalesce(sum(estrellas), 0) into ganado_hoy
  from public.ganancias where user_id = yo and origen = 'juego' and dia = hoy;
  ganadas := greatest(0, least(ganadas, 60 - ganado_hoy));

  perform public._mi_economia_fila(yo);
  if ganadas > 0 then
    insert into public.ganancias (user_id, origen, referencia, dia, estrellas)
    values (yo, 'juego', p_juego || ':' || partida, hoy, ganadas);
    update public.economia
    set ekostrellas = ekostrellas + ganadas, actualizado = now()
    where user_id = yo;
  end if;

  return public._economia_json(yo, jsonb_build_object(
    'ganadas', ganadas,
    'record', mejor,
    'tope_alcanzado', ganado_hoy + ganadas >= 60
  ));
end $$;

-- Compras con precios del servidor.
create or replace function public.comprar(p_producto text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
  precio int;
  e public.economia;
begin
  if yo is null then raise exception 'Debes iniciar sesión.'; end if;
  precio := case p_producto
    when 'pista' then 25
    when 'segundo_intento' then 40
    when 'multiplicador' then 75
    when 'protector' then 100
  end;
  if precio is null then raise exception 'Producto no válido.'; end if;

  e := public._mi_economia_fila(yo);
  if e.ekostrellas < precio then
    raise exception 'No tienes suficientes ekostrellas.';
  end if;
  update public.economia
  set ekostrellas = ekostrellas - precio,
      pistas = pistas + (p_producto = 'pista')::int,
      segundos_intentos = segundos_intentos + (p_producto = 'segundo_intento')::int,
      multiplicadores = multiplicadores + (p_producto = 'multiplicador')::int,
      protectores = protectores + (p_producto = 'protector')::int,
      actualizado = now()
  where user_id = yo;
  return public._economia_json(yo);
end $$;

-- Gasta una pista o un segundo intento. Devuelve false si no tenía.
create or replace function public.usar_ayuda(p_producto text)
returns boolean
language plpgsql security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
  filas int;
begin
  if yo is null then raise exception 'Debes iniciar sesión.'; end if;
  perform public._mi_economia_fila(yo);
  if p_producto = 'pista' then
    update public.economia set pistas = pistas - 1, actualizado = now()
    where user_id = yo and pistas > 0;
  elsif p_producto = 'segundo_intento' then
    update public.economia
    set segundos_intentos = segundos_intentos - 1, actualizado = now()
    where user_id = yo and segundos_intentos > 0;
  else
    raise exception 'Ayuda no válida.';
  end if;
  get diagnostics filas = row_count;
  return filas > 0;
end $$;

-- El perfil público toma la racha del servidor.
create or replace function public.get_public_profile(p_username text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  handle text := lower(trim(both '@' from trim(p_username)));
  mi_rol text;
  mi_usuario text;
  ve boolean;
  result jsonb;
begin
  if auth.uid() is null then
    raise exception 'Debes iniciar sesión.';
  end if;

  select role, username into mi_rol, mi_usuario
  from public.profiles where id = auth.uid();
  ve := coalesce(mi_rol in ('teacher', 'admin'), false)
        or coalesce(mi_usuario = handle, false);

  select jsonb_build_object(
    'username', p.username,
    'display_name', p.display_name,
    'bio', p.bio,
    'location', p.location,
    'occupation', p.occupation,
    'learning_goal', p.learning_goal,
    'profile_photo', p.profile_photo,
    'banner', p.banner,
    'role', p.role,
    'created_at', p.created_at,
    'ver_progreso', ve,
    'completed_lessons', case when ve then coalesce(
      jsonb_array_length(up.data -> 'korulab_course_progress_'), 0) end,
    'daily_streak', case when ve then coalesce(e.racha,
      (up.data ->> 'korulab_daily_streak_')::int, 0) end,
    'posts_count', (
      select count(*) from public.discussion_spaces d
      where d.author_handle = p.username),
    'replies_count', case when ve then (
      select count(*) from public.discussion_replies r
      where r.author_handle = p.username) end
  )
  into result
  from public.profiles p
  left join public.user_progress up on up.username = p.username
  left join public.economia e on e.user_id = p.id
  where p.username = handle;

  return result;
end
$$;

revoke all on function public._mi_economia_fila(uuid) from public, anon, authenticated;
revoke all on function public._aplicar_dias_perdidos(uuid) from public, anon, authenticated;
revoke all on function public._economia_json(uuid, jsonb) from public, anon, authenticated;
revoke all on function public.mi_economia() from public, anon;
revoke all on function public.registrar_actividad(text, int, int) from public, anon;
revoke all on function public.registrar_partida(text, int) from public, anon;
revoke all on function public.comprar(text) from public, anon;
revoke all on function public.usar_ayuda(text) from public, anon;
grant execute on function public.mi_economia() to authenticated;
grant execute on function public.registrar_actividad(text, int, int) to authenticated;
grant execute on function public.registrar_partida(text, int) to authenticated;
grant execute on function public.comprar(text) to authenticated;
grant execute on function public.usar_ayuda(text) to authenticated;
grant execute on function public.get_public_profile(text) to authenticated;
