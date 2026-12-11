-- Fecha de nacimiento y género al registrarse; Korublog del equipo KORULAB.
--
-- Fecha de nacimiento
--   * Se pide al crear la cuenta (profes, coordinadores y estudiantes).
--   * La edad (age) y el año (birth_year) se calculan solos y nadie los
--     escribe a mano.
--   * El usuario no la puede cambiar. Quien no la tiene (cuentas de antes)
--     la pone una sola vez; un administrador del colegio o el equipo
--     KORULAB la pueden corregir.
--   * mi_edad_al_dia() pone la edad al día (la app la llama al entrar).
--
-- Género: se pide al crear la cuenta y se puede cambiar cuando se quiera.
--
-- Korublog del equipo KORULAB: ve, modera y publica en el Korublog del
-- colegio que elija (antes no tenía ninguno).
--
-- Bienvenida en cada colegio: las publicaciones fijadas de koruadm (la de
-- bienvenida) se copian en el Korublog de cada colegio, incluidos los
-- nuevos. Cada copia es una conversación aparte (sin las respuestas).
--
-- Depende de 20261212 (instituciones) y 20261215 (superadmin sin colegio).

-- Fecha de nacimiento -------------------------------------------------------

alter table public.profiles
  add column if not exists fecha_nacimiento date;
alter table public.profiles drop constraint if exists profiles_fecha_nacimiento_check;
alter table public.profiles add constraint profiles_fecha_nacimiento_check
  check (fecha_nacimiento is null
         or fecha_nacimiento between date '1900-01-01' and current_date);

-- Edad cumplida a hoy (hora de Colombia).
create or replace function public.edad_en(p_fecha date)
returns int
language sql stable set search_path = public as $$
  select extract(year from age(
    (now() at time zone 'America/Bogota')::date, p_fecha))::int
$$;

-- Edad y año salen siempre de la fecha. La fecha no la cambia el usuario
-- (solo la pone si no la tenía); sí un administrador o el equipo KORULAB.
create or replace function public._edad_desde_fecha() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' and auth.uid() is not null
     and old.fecha_nacimiento is not null
     and new.fecha_nacimiento is distinct from old.fecha_nacimiento
     and not (public.is_superadmin()
              or (public.is_admin() and old.id <> auth.uid()
                  and old.institucion_id = public.mi_institucion())) then
    new.fecha_nacimiento := old.fecha_nacimiento;
  end if;
  if new.fecha_nacimiento is not null then
    new.age := public.edad_en(new.fecha_nacimiento);
    new.birth_year := extract(year from new.fecha_nacimiento)::int;
  elsif tg_op = 'UPDATE' and auth.uid() is not null then
    -- Sin fecha, la edad tampoco se escribe a mano.
    new.age := old.age;
    new.birth_year := old.birth_year;
  end if;
  return new;
end $$;

-- "zz_" para que corra después de guard_profile_update.
drop trigger if exists zz_edad_desde_fecha on public.profiles;
create trigger zz_edad_desde_fecha before insert or update on public.profiles
  for each row execute function public._edad_desde_fecha();

-- Pone al día la edad de la sesión (cambia en cada cumpleaños).
create or replace function public.mi_edad_al_dia()
returns int
language sql security definer set search_path = public as $$
  update public.profiles
  set age = public.edad_en(fecha_nacimiento)
  where id = auth.uid() and fecha_nacimiento is not null
  returning age
$$;

-- Alta: además del código del curso, la fecha de nacimiento y el género.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  uname text := lower(coalesce(new.raw_user_meta_data->>'username', ''));
  g public.grupos;
  v_fecha date;
  v_genero text := new.raw_user_meta_data->>'gender';
begin
  if uname in ('koruadm', 'korucol') then
    raise exception 'Nombre de usuario reservado';
  end if;
  select * into g from public.grupos
  where codigo = public._normalizar_codigo(new.raw_user_meta_data->>'codigo_grupo')
    and activo;
  begin
    v_fecha := (new.raw_user_meta_data->>'fecha_nacimiento')::date;
  exception when others then
    v_fecha := null;
  end;
  if v_fecha is not null
     and (v_fecha < date '1900-01-01' or v_fecha > current_date) then
    v_fecha := null;
  end if;
  if v_genero is null
     or v_genero not in ('female', 'male', 'non_binary', 'unspecified') then
    v_genero := null;
  end if;

  insert into public.profiles (id, username, institucion_id, fecha_nacimiento, gender)
  values (new.id, uname, g.institucion_id, v_fecha, v_genero);
  insert into public.profile_private (id, email) values (new.id, new.email);
  if g.id is not null then
    insert into public.grupo_miembros (grupo_id, user_id) values (g.id, new.id);
  end if;
  return new;
end $$;

-- Korublog del equipo KORULAB --------------------------------------------------

-- Institución del contenido nuevo. Igual que en 20261215, y además: la
-- respuesta del superadmin toma el colegio de la publicación.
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
  elsif new.institucion_id is null and tg_table_name = 'discussion_replies' then
    select d.institucion_id into new.institucion_id
    from public.discussion_spaces d
    where d.id = (to_jsonb(new)->>'discussion_id')::bigint;
  end if;
  if new.institucion_id is null then
    if public.is_superadmin() then
      raise exception 'Elige el colegio al que va dirigido.';
    end if;
    raise exception 'Tu cuenta aún no pertenece a ningún colegio.';
  end if;
  return new;
end $$;

drop policy if exists spaces_select on public.discussion_spaces;
create policy spaces_select on public.discussion_spaces for select to authenticated
  using (institucion_id = public.mi_institucion() or public.is_superadmin());
drop policy if exists spaces_update on public.discussion_spaces;
create policy spaces_update on public.discussion_spaces for update to authenticated
  using ((institucion_id = public.mi_institucion()
          and (author_handle = public.my_username() or public.is_staff()))
         or public.is_superadmin())
  with check ((institucion_id = public.mi_institucion()
               and (author_handle = public.my_username() or public.is_staff()))
              or public.is_superadmin());
drop policy if exists spaces_delete on public.discussion_spaces;
create policy spaces_delete on public.discussion_spaces for delete to authenticated
  using ((institucion_id = public.mi_institucion()
          and (author_handle = public.my_username() or public.is_staff()))
         or public.is_superadmin());

drop policy if exists replies_select on public.discussion_replies;
create policy replies_select on public.discussion_replies for select to authenticated
  using (institucion_id = public.mi_institucion() or public.is_superadmin());
drop policy if exists replies_insert on public.discussion_replies;
create policy replies_insert on public.discussion_replies for insert to authenticated
  with check (
    author_handle = public.my_username()
    and exists (select 1 from public.discussion_spaces d
                where d.id = discussion_id
                  and (d.institucion_id = public.mi_institucion()
                       or public.is_superadmin()))
  );
drop policy if exists replies_update on public.discussion_replies;
create policy replies_update on public.discussion_replies for update to authenticated
  using ((institucion_id = public.mi_institucion()
          and (author_handle = public.my_username() or public.is_staff()))
         or public.is_superadmin())
  with check ((institucion_id = public.mi_institucion()
               and (author_handle = public.my_username() or public.is_staff()))
              or public.is_superadmin());
drop policy if exists replies_delete on public.discussion_replies;
create policy replies_delete on public.discussion_replies for delete to authenticated
  using ((institucion_id = public.mi_institucion()
          and (author_handle = public.my_username() or public.is_staff()))
         or public.is_superadmin());

-- Bienvenida en cada colegio ------------------------------------------------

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

-- Copia en el colegio las publicaciones fijadas de koruadm que aún no
-- tenga. El modelo es la del primer colegio que las tiene.
create or replace function public._sembrar_korublog(p_inst bigint)
returns void
language plpgsql security definer set search_path = public as $$
declare
  origen bigint;
begin
  select min(institucion_id) into origen
  from public.discussion_spaces
  where author_handle = 'koruadm' and is_pinned;
  if origen is null or origen = p_inst then
    return;
  end if;
  insert into public.discussion_spaces
    (title, description, author, author_handle, is_pinned, institucion_id)
  select d.title, d.description, d.author, d.author_handle, true, p_inst
  from public.discussion_spaces d
  where d.institucion_id = origen
    and d.author_handle = 'koruadm' and d.is_pinned
    and not exists (
      select 1 from public.discussion_spaces x
      where x.institucion_id = p_inst and x.author_handle = 'koruadm'
        and x.title = d.title)
  order by d.created_at;
end $$;

select pg_temp.parchar(
  'public.crear_institucion(text)',
  '  return jsonb_build_object(''id'', nueva',
  '  perform public._sembrar_korublog(nueva);
  return jsonb_build_object(''id'', nueva');

-- El equipo KORULAB también fija publicaciones.
select pg_temp.parchar(
  'public.set_discussion_pinned(bigint, boolean)',
  'if not public.is_admin() then',
  'if not (public.is_admin() or public.is_superadmin()) then');
select pg_temp.parchar(
  'public.guard_discussion_pin_update()',
  'and not public.is_admin() then',
  'and not (public.is_admin() or public.is_superadmin()) then');

-- Las cuentas del equipo KORULAB no son sociales: sin "Sobre mí".
update public.profiles set bio = '', learning_goal = '' where superadmin;

-- Los colegios que ya existen.
select public._sembrar_korublog(id) from public.instituciones;

revoke all on function public._sembrar_korublog(bigint) from public, anon, authenticated;

-- Permisos ----------------------------------------------------------------

revoke all on function public.edad_en(date) from public, anon;
revoke all on function public._edad_desde_fecha() from public, anon, authenticated;
revoke all on function public.mi_edad_al_dia() from public, anon;
grant execute on function public.edad_en(date) to authenticated;
grant execute on function public.mi_edad_al_dia() to authenticated;
