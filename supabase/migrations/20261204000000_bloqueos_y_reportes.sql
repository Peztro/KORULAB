-- Seguridad en chats y Korublog: bloquear, reportar y moderar.
--
-- * Bloquear: quien bloquea deja de recibir mensajes y solicitudes de esa
--   persona (y ella de él), se borra la amistad y la app oculta lo que
--   publique. No se puede bloquear a profes ni admins.
-- * Reportar: un mensaje, una publicación, una respuesta o un usuario. Se
--   guarda una copia del contenido al reportarlo.
-- * Moderar: profes y admins ven los reportes, eliminan el contenido o los
--   descartan.

-- Bloqueos -------------------------------------------------------------------

create table if not exists public.bloqueos (
  bloqueador_id uuid not null references public.profiles(id) on delete cascade,
  bloqueado_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (bloqueador_id, bloqueado_id),
  check (bloqueador_id <> bloqueado_id)
);
create index if not exists bloqueos_bloqueado_idx on public.bloqueos (bloqueado_id);

alter table public.bloqueos enable row level security;
drop policy if exists bloqueos_select on public.bloqueos;
create policy bloqueos_select on public.bloqueos for select to authenticated
  using (bloqueador_id = auth.uid());

-- ¿Alguno de los dos bloqueó al otro?
create or replace function public.hay_bloqueo(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.bloqueos
    where (bloqueador_id = a and bloqueado_id = b)
       or (bloqueador_id = b and bloqueado_id = a)
  )
$$;

-- Devuelve 'blocked', 'self', 'not_found' o 'staff' (no se puede bloquear).
create or replace function public.bloquear_usuario(p_username text)
returns text
language plpgsql security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
  otro uuid;
  su_rol text;
begin
  if yo is null then raise exception 'Debes iniciar sesión.'; end if;
  select id, role into otro, su_rol from public.profiles
  where username = lower(trim(both '@' from trim(p_username)));
  if otro is null then return 'not_found'; end if;
  if otro = yo then return 'self'; end if;
  if su_rol in ('teacher', 'admin') then return 'staff'; end if;

  insert into public.bloqueos (bloqueador_id, bloqueado_id)
  values (yo, otro) on conflict do nothing;
  -- Sin amistad ni solicitudes entre ellos.
  delete from public.friendships f
  where least(f.requester_id, f.addressee_id) = least(yo, otro)
    and greatest(f.requester_id, f.addressee_id) = greatest(yo, otro);
  return 'blocked';
end $$;

create or replace function public.desbloquear_usuario(p_username text)
returns void
language sql security definer set search_path = public as $$
  delete from public.bloqueos
  where bloqueador_id = auth.uid()
    and bloqueado_id = (
      select id from public.profiles
      where username = lower(trim(both '@' from trim(p_username)))
    );
$$;

-- Personas que bloqueé (para Ajustes y para ocultar sus publicaciones).
create or replace function public.mis_bloqueados()
returns table (id uuid, username text, display_name text, profile_photo text)
language sql stable security definer set search_path = public as $$
  select p.id, p.username, p.display_name, p.profile_photo
  from public.bloqueos b
  join public.profiles p on p.id = b.bloqueado_id
  where b.bloqueador_id = auth.uid()
  order by b.created_at desc
$$;

-- No se puede escribir si hay un bloqueo de por medio.
create or replace function public.can_message(p_other uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null
    and p_other <> auth.uid()
    and not public.hay_bloqueo(auth.uid(), p_other)
    and (
      public.is_staff()
      or exists (
        select 1 from public.profiles p
        where p.id = p_other and p.role in ('teacher', 'admin')
      )
      or public.are_friends(auth.uid(), p_other)
    )
$$;

-- Solicitudes de amistad: también respetan los bloqueos ('blocked').
create or replace function public.send_friend_request(p_username text)
returns text
language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  other uuid;
  existing public.friendships;
begin
  if me is null then
    raise exception 'Debes iniciar sesión.';
  end if;
  select id into other from public.profiles
  where username = lower(trim(both '@' from trim(p_username)));
  if other is null then return 'not_found'; end if;
  if other = me then return 'self'; end if;
  if public.hay_bloqueo(me, other) then return 'blocked'; end if;

  select * into existing from public.friendships f
  where least(f.requester_id, f.addressee_id) = least(me, other)
    and greatest(f.requester_id, f.addressee_id) = greatest(me, other)
  for update;

  if existing.id is null then
    insert into public.friendships (requester_id, addressee_id)
    values (me, other);
    return 'sent';
  elsif existing.status = 'accepted' then
    return 'friends';
  elsif existing.requester_id = me then
    return 'pending';
  else
    update public.friendships
    set status = 'accepted', responded_at = now()
    where id = existing.id;
    return 'accepted';
  end if;
end $$;

-- Reportes -------------------------------------------------------------------

create table if not exists public.reportes (
  id bigint generated always as identity primary key,
  reportante_id uuid not null references public.profiles(id) on delete cascade,
  reportado_id uuid references public.profiles(id) on delete set null,
  tipo text not null check (tipo in ('mensaje', 'publicacion', 'respuesta', 'usuario')),
  objeto_id bigint,
  contenido text,
  motivo text not null check (
    motivo in ('acoso', 'inapropiado', 'spam', 'datos_personales', 'otro')
  ),
  detalle text check (detalle is null or length(detalle) <= 500),
  estado text not null default 'pendiente'
    check (estado in ('pendiente', 'resuelto', 'descartado')),
  accion text,
  revisado_por uuid references public.profiles(id) on delete set null,
  revisado_en timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists reportes_estado_idx on public.reportes (estado, created_at desc);

alter table public.reportes enable row level security;
drop policy if exists reportes_select on public.reportes;
create policy reportes_select on public.reportes for select to authenticated
  using (reportante_id = auth.uid() or public.is_staff());

-- Reporta algo. p_objeto_id: id del mensaje, publicación o respuesta;
-- p_usuario: @usuario cuando se reporta a una persona.
create or replace function public.reportar(
  p_tipo text,
  p_objeto_id bigint,
  p_usuario text,
  p_motivo text,
  p_detalle text default null
)
returns bigint
language plpgsql security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
  reportado uuid;
  copia text;
  nuevo bigint;
begin
  if yo is null then raise exception 'Debes iniciar sesión.'; end if;
  if (select count(*) from public.reportes
      where reportante_id = yo and created_at > now() - interval '1 day') >= 20 then
    raise exception 'Has enviado muchos reportes hoy. Inténtalo mañana.';
  end if;

  if p_tipo = 'mensaje' then
    select m.sender_id,
           coalesce(nullif(trim(m.body), ''), '') ||
           case when m.image_path is not null then ' [imagen]' else '' end
      into reportado, copia
    from public.direct_messages m
    where m.id = p_objeto_id and m.recipient_id = yo;
  elsif p_tipo = 'publicacion' then
    select p.id, d.title || ': ' || d.description into reportado, copia
    from public.discussion_spaces d
    join public.profiles p on p.username = d.author_handle
    where d.id = p_objeto_id;
  elsif p_tipo = 'respuesta' then
    select p.id, r.message into reportado, copia
    from public.discussion_replies r
    join public.profiles p on p.username = r.author_handle
    where r.id = p_objeto_id;
  elsif p_tipo = 'usuario' then
    select id into reportado from public.profiles
    where username = lower(trim(both '@' from trim(coalesce(p_usuario, ''))));
  else
    raise exception 'Tipo de reporte no válido.';
  end if;

  if reportado is null then raise exception 'No se encontró lo que quieres reportar.'; end if;
  if reportado = yo then raise exception 'No puedes reportarte a ti mismo.'; end if;

  -- Si ya lo reportaste y sigue pendiente, no se duplica.
  select id into nuevo from public.reportes
  where reportante_id = yo and tipo = p_tipo and estado = 'pendiente'
    and objeto_id is not distinct from (case when p_tipo = 'usuario' then null else p_objeto_id end)
    and reportado_id = reportado;
  if nuevo is not null then return nuevo; end if;

  insert into public.reportes
    (reportante_id, reportado_id, tipo, objeto_id, contenido, motivo, detalle)
  values (
    yo, reportado, p_tipo,
    case when p_tipo = 'usuario' then null else p_objeto_id end,
    left(copia, 2000), p_motivo, nullif(trim(coalesce(p_detalle, '')), '')
  )
  returning id into nuevo;
  return nuevo;
end $$;

-- Lista para moderar (solo profes y admins).
create or replace function public.reportes_moderacion(p_estado text default 'pendiente')
returns table (
  id bigint,
  tipo text,
  objeto_id bigint,
  contenido text,
  motivo text,
  detalle text,
  estado text,
  accion text,
  created_at timestamptz,
  reportante_usuario text,
  reportante_nombre text,
  reportado_usuario text,
  reportado_nombre text,
  reportado_foto text,
  veces_reportado bigint
)
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_staff() then raise exception 'Solo profes y administradores.'; end if;
  return query
  select r.id, r.tipo, r.objeto_id, r.contenido, r.motivo, r.detalle, r.estado,
         r.accion, r.created_at,
         a.username, a.display_name,
         b.username, b.display_name, b.profile_photo,
         (select count(*) from public.reportes x where x.reportado_id = r.reportado_id)
  from public.reportes r
  left join public.profiles a on a.id = r.reportante_id
  left join public.profiles b on b.id = r.reportado_id
  where r.estado = p_estado
  order by r.created_at desc
  limit 200;
end $$;

-- Reportes pendientes (globito en el menú de profes y admins).
create or replace function public.reportes_pendientes()
returns int
language sql stable security definer set search_path = public as $$
  select case when public.is_staff()
    then (select count(*)::int from public.reportes where estado = 'pendiente')
    else 0 end
$$;

-- Acciones: 'eliminar' (borra el contenido reportado) o 'descartar'.
create or replace function public.moderar_reporte(p_reporte bigint, p_accion text)
returns void
language plpgsql security definer set search_path = public as $$
declare
  r public.reportes;
begin
  if not public.is_staff() then raise exception 'Solo profes y administradores.'; end if;
  select * into r from public.reportes where id = p_reporte for update;
  if r.id is null then raise exception 'Reporte no encontrado.'; end if;

  if p_accion = 'eliminar' then
    if r.tipo = 'mensaje' then
      delete from public.direct_messages where id = r.objeto_id;
    elsif r.tipo = 'publicacion' then
      delete from public.discussion_spaces where id = r.objeto_id;
    elsif r.tipo = 'respuesta' then
      delete from public.discussion_replies where id = r.objeto_id;
    end if;
    -- Todos los reportes de ese mismo contenido quedan resueltos.
    update public.reportes
    set estado = 'resuelto', accion = 'eliminado',
        revisado_por = auth.uid(), revisado_en = now()
    where tipo = r.tipo and objeto_id is not distinct from r.objeto_id
      and estado = 'pendiente'
      and (r.tipo <> 'usuario' or id = r.id);
  elsif p_accion = 'descartar' then
    update public.reportes
    set estado = 'descartado', accion = 'descartado',
        revisado_por = auth.uid(), revisado_en = now()
    where id = r.id;
  else
    raise exception 'Acción no válida.';
  end if;
end $$;

revoke all on function public.bloquear_usuario(text) from public, anon;
revoke all on function public.desbloquear_usuario(text) from public, anon;
revoke all on function public.mis_bloqueados() from public, anon;
revoke all on function public.reportar(text, bigint, text, text, text) from public, anon;
revoke all on function public.reportes_moderacion(text) from public, anon;
revoke all on function public.reportes_pendientes() from public, anon;
revoke all on function public.moderar_reporte(bigint, text) from public, anon;
grant execute on function public.bloquear_usuario(text) to authenticated;
grant execute on function public.desbloquear_usuario(text) to authenticated;
grant execute on function public.mis_bloqueados() to authenticated;
grant execute on function public.reportar(text, bigint, text, text, text) to authenticated;
grant execute on function public.reportes_moderacion(text) to authenticated;
grant execute on function public.reportes_pendientes() to authenticated;
grant execute on function public.moderar_reporte(bigint, text) to authenticated;
