-- Panel KORULAB: quién crea colegios y cursos.
--
-- * Superadmin (KORULAB): crea colegios, crea y edita cursos de cualquier
--   colegio y nombra a los administradores de cada colegio.
-- * Administrador del colegio: crea y edita los cursos de su colegio y
--   decide quién está en cada uno.
-- * Profe: ve los cursos de su colegio y sus códigos, sin editarlos.
--
-- Depende de: 20261212000000_instituciones_y_grupos.sql (reemplaza
-- crear_grupo, editar_grupo, cambiar_miembro_grupo, mis_grupos y
-- crear_institucion).

-- ¿Puedo administrar los cursos de esta institución?
create or replace function public.administra_institucion(p_inst bigint)
returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_superadmin()
      or (public.is_admin() and p_inst = public.mi_institucion())
$$;

create or replace function public.crear_grupo(
  p_nombre text,
  p_institucion bigint default null
)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  inst bigint := coalesce(p_institucion, public.mi_institucion());
  nuevo public.grupos;
begin
  if inst is null or not public.administra_institucion(inst) then
    raise exception 'Solo los administradores pueden crear cursos.';
  end if;
  if not exists (select 1 from public.instituciones where id = inst) then
    raise exception 'No encontramos ese colegio.';
  end if;
  if length(trim(coalesce(p_nombre, ''))) not between 1 and 40 then
    raise exception 'El nombre del curso debe tener entre 1 y 40 caracteres.';
  end if;
  if exists (select 1 from public.grupos
             where institucion_id = inst and lower(nombre) = lower(trim(p_nombre))) then
    raise exception 'Ya existe un curso con ese nombre en el colegio.';
  end if;

  insert into public.grupos (institucion_id, nombre, codigo)
  values (inst, trim(p_nombre), public._nuevo_codigo_grupo())
  returning * into nuevo;
  return jsonb_build_object('id', nuevo.id, 'nombre', nuevo.nombre, 'codigo', nuevo.codigo);
end $$;

create or replace function public.editar_grupo(
  p_grupo bigint,
  p_nombre text default null,
  p_activo boolean default null,
  p_codigo_nuevo boolean default false
)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  g public.grupos;
begin
  select * into g from public.grupos where id = p_grupo for update;
  if g.id is null or not public.administra_institucion(g.institucion_id) then
    raise exception 'Solo los administradores pueden editar cursos.';
  end if;
  if p_nombre is not null and length(trim(p_nombre)) not between 1 and 40 then
    raise exception 'El nombre del curso debe tener entre 1 y 40 caracteres.';
  end if;
  update public.grupos set
    nombre = coalesce(nullif(trim(p_nombre), ''), nombre),
    activo = coalesce(p_activo, activo),
    codigo = case when p_codigo_nuevo then public._nuevo_codigo_grupo() else codigo end
  where id = p_grupo
  returning * into g;
  return jsonb_build_object('id', g.id, 'nombre', g.nombre, 'codigo', g.codigo,
                            'activo', g.activo);
end $$;

create or replace function public.cambiar_miembro_grupo(
  p_grupo bigint,
  p_username text,
  p_agregar boolean
)
returns void
language plpgsql security definer set search_path = public as $$
declare
  g public.grupos;
  persona uuid;
begin
  select * into g from public.grupos where id = p_grupo;
  if g.id is null or not public.administra_institucion(g.institucion_id) then
    raise exception 'Solo los administradores pueden cambiar quién está en un curso.';
  end if;
  select id into persona from public.profiles
  where username = lower(trim(both '@' from trim(p_username)))
    and institucion_id = g.institucion_id;
  if persona is null then
    raise exception 'No encontramos a esa persona en el colegio.';
  end if;
  if p_agregar then
    insert into public.grupo_miembros (grupo_id, user_id)
    values (g.id, persona) on conflict do nothing;
  else
    delete from public.grupo_miembros where grupo_id = g.id and user_id = persona;
  end if;
end $$;

-- Cursos de mi colegio o, para el superadmin, de cualquier colegio.
drop function if exists public.mis_grupos();
create or replace function public.mis_grupos(p_institucion bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  inst bigint := coalesce(p_institucion, public.mi_institucion());
  ve_todos boolean;
begin
  if p_institucion is not null and p_institucion is distinct from public.mi_institucion()
     and not public.is_superadmin() then
    raise exception 'No puedes ver los cursos de otro colegio.';
  end if;
  ve_todos := public.is_staff() or public.is_superadmin();
  return coalesce((
    select jsonb_agg(fila order by fila ->> 'nombre')
    from (
      select jsonb_build_object(
        'id', g.id,
        'nombre', g.nombre,
        'codigo', case when ve_todos then g.codigo end,
        'activo', g.activo,
        'soy_miembro', exists (
          select 1 from public.grupo_miembros m
          where m.grupo_id = g.id and m.user_id = auth.uid()),
        'estudiantes', (
          select count(*) from public.grupo_miembros m
          join public.profiles p on p.id = m.user_id
          where m.grupo_id = g.id and p.role = 'student')
      ) as fila
      from public.grupos g
      where g.institucion_id = inst
        and (ve_todos or exists (
          select 1 from public.grupo_miembros m
          where m.grupo_id = g.id and m.user_id = auth.uid()))
    ) t
  ), '[]'::jsonb);
end $$;

-- Colegios -------------------------------------------------------------------

-- Crea el colegio con un curso "Coordinación": su código es para que el
-- coordinador cree su cuenta y luego se le nombre administrador.
drop function if exists public.crear_institucion(text);
create or replace function public.crear_institucion(p_nombre text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  nueva bigint;
  v_codigo text;
begin
  if not public.is_superadmin() then
    raise exception 'Solo el equipo de KORULAB crea colegios.';
  end if;
  if length(trim(coalesce(p_nombre, ''))) not between 2 and 80 then
    raise exception 'El nombre del colegio debe tener entre 2 y 80 caracteres.';
  end if;
  if exists (select 1 from public.instituciones
             where lower(nombre) = lower(trim(p_nombre))) then
    raise exception 'Ya existe un colegio con ese nombre.';
  end if;
  insert into public.instituciones (nombre) values (trim(p_nombre))
  returning id into nueva;
  insert into public.grupos (institucion_id, nombre, codigo)
  values (nueva, 'Coordinación', public._nuevo_codigo_grupo())
  returning grupos.codigo into v_codigo;
  return jsonb_build_object('id', nueva, 'nombre', trim(p_nombre), 'codigo', v_codigo);
end $$;

create or replace function public.renombrar_institucion(p_institucion bigint, p_nombre text)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_superadmin() then
    raise exception 'Solo el equipo de KORULAB cambia el nombre de un colegio.';
  end if;
  if length(trim(coalesce(p_nombre, ''))) not between 2 and 80 then
    raise exception 'El nombre del colegio debe tener entre 2 y 80 caracteres.';
  end if;
  update public.instituciones set nombre = trim(p_nombre) where id = p_institucion;
  if not found then raise exception 'No encontramos ese colegio.'; end if;
end $$;

-- Todos los colegios con sus números (solo superadmin).
create or replace function public.instituciones_resumen()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_superadmin() then
    raise exception 'Solo el equipo de KORULAB ve todos los colegios.';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', i.id,
      'nombre', i.nombre,
      'creada', i.creada,
      'cursos', (select count(*) from public.grupos g
                 where g.institucion_id = i.id and g.activo),
      'administradores', (select count(*) from public.profiles p
                          where p.institucion_id = i.id and p.role = 'admin'),
      'profes', (select count(*) from public.profiles p
                 where p.institucion_id = i.id and p.role = 'teacher'),
      'estudiantes', (select count(*) from public.profiles p
                      where p.institucion_id = i.id and p.role = 'student')
    ) order by i.nombre)
    from public.instituciones i
  ), '[]'::jsonb);
end $$;

-- Administradores de un colegio (solo superadmin).
create or replace function public.administradores_institucion(p_institucion bigint)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_superadmin() then
    raise exception 'Solo el equipo de KORULAB ve los administradores.';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'username', p.username,
      'display_name', p.display_name,
      'profile_photo', p.profile_photo,
      'role', p.role
    ) order by p.username)
    from public.profiles p
    where p.institucion_id = p_institucion and p.role = 'admin'
  ), '[]'::jsonb);
end $$;

-- Nombra (o quita) al administrador de un colegio. Al quitarlo queda como
-- profe. La persona ya debe tener cuenta en ese colegio.
create or replace function public.nombrar_admin_institucion(
  p_institucion bigint,
  p_username text,
  p_admin boolean
)
returns void
language plpgsql security definer set search_path = public as $$
declare
  persona public.profiles;
begin
  if not public.is_superadmin() then
    raise exception 'Solo el equipo de KORULAB nombra administradores.';
  end if;
  select * into persona from public.profiles
  where username = lower(trim(both '@' from trim(p_username)))
    and institucion_id = p_institucion;
  if persona.id is null then
    raise exception 'Esa persona no tiene cuenta en este colegio. Pídele que se registre con el código de Coordinación.';
  end if;
  if persona.superadmin then
    raise exception 'No se puede cambiar el rol de una cuenta de KORULAB.';
  end if;
  update public.profiles
  set role = case when p_admin then 'admin' else 'teacher' end
  where id = persona.id;
  -- Un administrador nuevo queda amigo de todos en su colegio.
  perform public.ensure_auto_friendships(persona.id);
end $$;

-- Permisos ----------------------------------------------------------------

revoke all on function public.administra_institucion(bigint) from public, anon;
revoke all on function public.mis_grupos(bigint) from public, anon;
revoke all on function public.crear_institucion(text) from public, anon;
revoke all on function public.renombrar_institucion(bigint, text) from public, anon;
revoke all on function public.instituciones_resumen() from public, anon;
revoke all on function public.administradores_institucion(bigint) from public, anon;
revoke all on function public.nombrar_admin_institucion(bigint, text, boolean) from public, anon;

grant execute on function public.administra_institucion(bigint) to authenticated;
grant execute on function public.mis_grupos(bigint) to authenticated;
grant execute on function public.crear_institucion(text) to authenticated;
grant execute on function public.renombrar_institucion(bigint, text) to authenticated;
grant execute on function public.instituciones_resumen() to authenticated;
grant execute on function public.administradores_institucion(bigint) to authenticated;
grant execute on function public.nombrar_admin_institucion(bigint, text, boolean) to authenticated;
