-- El equipo KORULAB (superadmins) no pertenece a ningún colegio.
--
-- Antes koruadm y korucol vivían en "Cuentas testers". Ahora:
--   * Su institucion_id es null y entran sin código de curso.
--   * Ven y resuelven los reportes de moderación de todos los colegios
--     (con el nombre del colegio) y las PQRS de todos (eso ya era así).
--   * Cada aviso general que publican va al colegio que eligen.
--   * No tienen chats ni Korublog propios: no son de ningún colegio.
--
-- Además, nadie sin colegio puede crear contenido (antes quedaba con
-- institucion_id null, invisible para todos).
--
-- Depende de 20261212 (instituciones), 20261204 (reportes) y 20261214.

create or replace function pg_temp.parchar(p_funcion text, p_busca text, p_pone text)
returns void language plpgsql as $f$
declare
  cuerpo text := pg_get_functiondef(p_funcion::regprocedure);
begin
  if position(p_busca in cuerpo) = 0 then
    raise exception 'No se encontró "%" en %', p_busca, p_funcion;
  end if;
  execute replace(cuerpo, p_busca, p_pone);
end $f$;

-- Lo que la app necesita al entrar. Un superadmin sin colegio no debe ver
-- la pantalla "Únete a tu curso".
create or replace function public.mi_institucion_info()
returns jsonb
language sql stable security definer set search_path = public as $$
  select case
    when p.superadmin then jsonb_build_object(
      'id', i.id, 'nombre', i.nombre, 'superadmin', true)
    when i.id is null then null
    else jsonb_build_object('id', i.id, 'nombre', i.nombre, 'superadmin', false)
  end
  from public.profiles p
  left join public.instituciones i on i.id = p.institucion_id
  where p.id = auth.uid()
$$;

-- Institución del contenido nuevo.
--   * Usuario normal: siempre la suya (no la puede elegir).
--   * Superadmin: la que mande (el aviso de un colegio). Si no manda
--     ninguna y es un aviso a una persona, la de esa persona.
--   * Si al final no hay colegio, no se guarda.
create or replace function public._poner_institucion() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_para text;
begin
  if tg_op = 'UPDATE' then
    new.institucion_id := old.institucion_id;
    return new;
  end if;
  if auth.uid() is null then
    return new;
  end if;
  if not public.is_superadmin() then
    new.institucion_id := public.mi_institucion();
  elsif new.institucion_id is null and tg_table_name = 'messages' then
    v_para := to_jsonb(new)->>'recipient_username';
    if v_para is not null and v_para <> '*' then
      select institucion_id into new.institucion_id
      from public.profiles where username = v_para;
    end if;
  end if;
  if new.institucion_id is null then
    if public.is_superadmin() then
      raise exception 'Elige el colegio al que va dirigido.';
    end if;
    raise exception 'Tu cuenta aún no pertenece a ningún colegio.';
  end if;
  return new;
end $$;

-- El superadmin ve los avisos generales que ha publicado en cualquier
-- colegio (para revisar lo enviado).
drop policy if exists messages_select on public.messages;
create policy messages_select on public.messages for select to authenticated
  using (
    recipient_username = public.my_username()
    or (recipient_username = '*'
        and (institucion_id = public.mi_institucion() or public.is_superadmin()))
  );

-- Moderación --------------------------------------------------------------

create or replace function public._reporte_de_mi_institucion(p_reporte bigint)
returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_superadmin() or exists (
    select 1 from public.reportes r
    join public.profiles p on p.id = r.reportante_id
    where r.id = p_reporte and p.institucion_id = public.mi_institucion())
$$;

-- Cambia lo que devuelve (agrega "colegio"), así que hay que borrarla.
drop function if exists public.reportes_moderacion(text);
create function public.reportes_moderacion(p_estado text default 'pendiente')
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
  veces_reportado bigint,
  colegio text
)
language plpgsql stable security definer set search_path = public as $$
begin
  if not (public.is_staff() or public.is_superadmin()) then
    raise exception 'Solo profes y administradores.';
  end if;
  return query
  select r.id, r.tipo, r.objeto_id, r.contenido, r.motivo, r.detalle, r.estado,
         r.accion, r.created_at,
         a.username, a.display_name,
         b.username, b.display_name, b.profile_photo,
         (select count(*) from public.reportes x where x.reportado_id = r.reportado_id),
         i.nombre
  from public.reportes r
  left join public.profiles a on a.id = r.reportante_id
  left join public.profiles b on b.id = r.reportado_id
  left join public.instituciones i on i.id = a.institucion_id
  where r.estado = p_estado
    and (public.is_superadmin() or a.institucion_id = public.mi_institucion())
  order by r.created_at desc
  limit 200;
end $$;

select pg_temp.parchar(
  'public.moderar_reporte(bigint, text)',
  'if not public.is_staff() then',
  'if not (public.is_staff() or public.is_superadmin()) then');

create or replace function public.reportes_pendientes()
returns int
language sql stable security definer set search_path = public as $$
  select case
    when public.is_superadmin()
      then (select count(*)::int from public.reportes where estado = 'pendiente')
    when public.is_staff()
      then (select count(*)::int from public.reportes r
            join public.profiles p on p.id = r.reportante_id
            where r.estado = 'pendiente'
              and p.institucion_id = public.mi_institucion())
    else 0 end
$$;

-- Unirse a un curso cambiaría el colegio del superadmin: no aplica.
select pg_temp.parchar(
  'public.unirme_a_grupo(text)',
  'if yo is null then raise exception ''Debes iniciar sesión.''; end if;',
  'if yo is null then raise exception ''Debes iniciar sesión.''; end if;
  if public.is_superadmin() then
    raise exception ''El equipo KORULAB no se une a cursos.'';
  end if;');

-- Datos: el equipo KORULAB sale de "Cuentas testers" ------------------------

select set_config('app.cambiar_institucion', '1', true);
delete from public.grupo_miembros m
using public.profiles p
where p.id = m.user_id and p.superadmin;
update public.profiles set institucion_id = null where superadmin;

-- Permisos ----------------------------------------------------------------

revoke all on function public.reportes_moderacion(text) from public, anon;
grant execute on function public.reportes_moderacion(text) to authenticated;

-- El equipo KORULAB actúa como administrador aunque su rol sea otro
-- (korucol es "estudiante"): publica avisos y borra cuentas.
drop policy if exists messages_insert_superadmin on public.messages;
create policy messages_insert_superadmin on public.messages for insert to authenticated
  with check (
    public.is_superadmin()
    and sender_username = public.my_username()
    and recipient_username = '*'
    and kind = 'general'
    and support_request_id is null
  );

select pg_temp.parchar(
  'public.admin_delete_user(text)',
  'if not public.is_admin() then',
  'if not (public.is_admin() or public.is_superadmin()) then');
