-- Protección de datos (Ley 1581 de 2012):
--
-- * consentimientos: qué versión de la Política de tratamiento de datos
--   aceptó cada persona y cuándo (prueba de la autorización).
-- * autorizaciones_acudiente: el colegio registra que recibió la
--   autorización del padre, madre o acudiente de un estudiante.
-- * configuracion: si 'exigir_autorizacion_acudiente' es true, los
--   estudiantes sin autorización no pueden escribir en chats ni subir fotos
--   (perfil, portada, chat). Empieza en false para no cortar nada de golpe.
-- * eliminar_mi_cuenta(): un estudiante borra su cuenta y sus datos
--   (derecho de supresión / revocación).
--
-- Depende de: 20261126000000_amigos_y_chats.sql (can_message),
-- 20261204000000_bloqueos_y_reportes.sql (hay_bloqueo),
-- 20261124000000_profile_images_storage.sql y
-- 20261127000000_chat_imagenes.sql (políticas de Storage).

-- Configuración general -------------------------------------------------------

create table if not exists public.configuracion (
  clave text primary key,
  valor jsonb not null,
  actualizado timestamptz not null default now()
);
alter table public.configuracion enable row level security;
-- Sin políticas: solo la leen las funciones de abajo y la cambia un
-- administrador desde el SQL Editor.

insert into public.configuracion (clave, valor)
values ('exigir_autorizacion_acudiente', 'false')
on conflict (clave) do nothing;

create or replace function public._exige_autorizacion_acudiente()
returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select (valor #>> '{}')::boolean from public.configuracion
     where clave = 'exigir_autorizacion_acudiente'),
    false)
$$;

-- Aceptación de la política --------------------------------------------------

create table if not exists public.consentimientos (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  version text not null check (length(version) between 1 and 40),
  aceptado_en timestamptz not null default now(),
  unique (user_id, version)
);
alter table public.consentimientos enable row level security;

drop policy if exists consentimientos_select on public.consentimientos;
create policy consentimientos_select on public.consentimientos
  for select to authenticated
  using (user_id = auth.uid() or public.is_staff());

create or replace function public.aceptar_politica(p_version text)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Debes iniciar sesión.'; end if;
  if p_version is null or length(trim(p_version)) not between 1 and 40 then
    raise exception 'Versión de la política no válida.';
  end if;
  insert into public.consentimientos (user_id, version)
  values (auth.uid(), trim(p_version))
  on conflict (user_id, version) do nothing;
end $$;

-- Autorización del acudiente ---------------------------------------------------

create table if not exists public.autorizaciones_acudiente (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  registrada_por uuid references public.profiles(id) on delete set null,
  registrada_en timestamptz not null default now(),
  nota text check (nota is null or length(nota) <= 200)
);
alter table public.autorizaciones_acudiente enable row level security;

drop policy if exists autorizaciones_acudiente_select on public.autorizaciones_acudiente;
create policy autorizaciones_acudiente_select on public.autorizaciones_acudiente
  for select to authenticated
  using (user_id = auth.uid() or public.is_staff());

-- ¿Puede esta persona usar las funciones sociales (chats, fotos)?
-- Profes y administradores siempre; estudiantes, si no se exige la
-- autorización o si ya está registrada.
create or replace function public.puede_socializar(p_user uuid)
returns boolean
language sql stable security definer set search_path = public as $$
  select p_user is not null and (
    not public._exige_autorizacion_acudiente()
    or exists (
      select 1 from public.profiles
      where id = p_user and role in ('teacher', 'admin')
    )
    or exists (
      select 1 from public.autorizaciones_acudiente where user_id = p_user
    )
  )
$$;

-- Lo que la app necesita saber de la sesión actual.
create or replace function public.mi_privacidad()
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
begin
  if yo is null then raise exception 'Debes iniciar sesión.'; end if;
  return jsonb_build_object(
    'version_aceptada', (
      select version from public.consentimientos
      where user_id = yo order by aceptado_en desc, id desc limit 1),
    'autorizacion_acudiente', exists (
      select 1 from public.autorizaciones_acudiente where user_id = yo),
    'exige_autorizacion', public._exige_autorizacion_acudiente(),
    'puede_socializar', public.puede_socializar(yo)
  );
end $$;

-- Un profe o administrador registra (o quita) la autorización.
create or replace function public.marcar_autorizacion_acudiente(
  p_username text,
  p_recibida boolean,
  p_nota text default null
)
returns void
language plpgsql security definer set search_path = public as $$
declare
  estudiante uuid;
begin
  if not public.is_staff() then
    raise exception 'Solo los profes pueden registrar autorizaciones.';
  end if;
  select id into estudiante from public.profiles
  where username = lower(trim(both '@' from trim(p_username)))
    and role = 'student';
  if estudiante is null then
    raise exception 'No encontramos a ese estudiante.';
  end if;

  if p_recibida then
    insert into public.autorizaciones_acudiente
      (user_id, registrada_por, registrada_en, nota)
    values (estudiante, auth.uid(), now(), nullif(trim(p_nota), ''))
    on conflict (user_id) do update
      set registrada_por = excluded.registrada_por,
          registrada_en = excluded.registrada_en,
          nota = excluded.nota;
  else
    delete from public.autorizaciones_acudiente where user_id = estudiante;
  end if;
end $$;

-- Estado de la autorización de un estudiante (para su ficha).
create or replace function public.estado_autorizacion_acudiente(p_username text)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  fila record;
begin
  if not public.is_staff() then
    raise exception 'Solo los profes pueden ver las autorizaciones.';
  end if;
  select a.registrada_en, a.nota,
         coalesce(nullif(quien.display_name, ''), quien.username) as quien
    into fila
  from public.profiles p
  join public.autorizaciones_acudiente a on a.user_id = p.id
  left join public.profiles quien on quien.id = a.registrada_por
  where p.username = lower(trim(both '@' from trim(p_username)));

  return jsonb_build_object(
    'recibida', fila.registrada_en is not null,
    'registrada_en', fila.registrada_en,
    'registrada_por', fila.quien,
    'nota', fila.nota,
    'exige_autorizacion', public._exige_autorizacion_acudiente()
  );
end $$;

-- Chats: además de lo de antes, quien escribe debe poder socializar.
-- (Reemplaza can_message de 20261204000000_bloqueos_y_reportes.sql.)
create or replace function public.can_message(p_other uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null
    and p_other <> auth.uid()
    and public.puede_socializar(auth.uid())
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

-- Fotos: subir al perfil o al chat también requiere poder socializar.
drop policy if exists profile_images_insert on storage.objects;
create policy profile_images_insert on storage.objects for insert to authenticated
  with check (
    bucket_id = 'profile-images'
    and (storage.foldername(name))[1] = auth.uid()::text
    and public.puede_socializar(auth.uid())
  );

drop policy if exists profile_images_update on storage.objects;
create policy profile_images_update on storage.objects for update to authenticated
  using (
    bucket_id = 'profile-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'profile-images'
    and (storage.foldername(name))[1] = auth.uid()::text
    and public.puede_socializar(auth.uid())
  );

drop policy if exists chat_images_insert on storage.objects;
create policy chat_images_insert on storage.objects for insert to authenticated
  with check (
    bucket_id = 'chat-images'
    and (storage.foldername(name))[1] = auth.uid()::text
    and public.puede_socializar(auth.uid())
  );

-- Eliminar mi cuenta ---------------------------------------------------------
-- Solo estudiantes: las cuentas de profes tienen cursos y tareas que usa
-- todo el grupo, así que las elimina un administrador. La app borra antes
-- las fotos de Storage (la base de datos no puede borrar archivos).
create or replace function public.eliminar_mi_cuenta()
returns void
language plpgsql security definer set search_path = public, auth as $$
declare
  yo uuid := auth.uid();
  usuario text;
  rol text;
begin
  if yo is null then raise exception 'Debes iniciar sesión.'; end if;
  select username, role into usuario, rol from public.profiles where id = yo;
  if usuario is null then raise exception 'No se encontró la cuenta.'; end if;
  if rol <> 'student' or usuario in ('koruadm', 'korucol') then
    raise exception 'Las cuentas de profes y administradores las elimina un administrador.';
  end if;

  -- Lo que se guarda por nombre de usuario (el resto se borra en cascada).
  delete from public.discussion_replies where author_handle = usuario;
  delete from public.discussion_spaces where author_handle = usuario;
  delete from public.eco_journal_entries where username = usuario;
  delete from public.messages
    where sender_username = usuario or recipient_username = usuario;
  delete from public.support_requests where username = usuario;
  delete from public.user_progress where username = usuario;

  delete from auth.users where id = yo;
end $$;

-- Permisos ----------------------------------------------------------------

revoke all on function public._exige_autorizacion_acudiente() from public, anon;
revoke all on function public.aceptar_politica(text) from public, anon;
revoke all on function public.puede_socializar(uuid) from public, anon;
revoke all on function public.mi_privacidad() from public, anon;
revoke all on function public.marcar_autorizacion_acudiente(text, boolean, text) from public, anon;
revoke all on function public.estado_autorizacion_acudiente(text) from public, anon;
revoke all on function public.eliminar_mi_cuenta() from public, anon;

grant execute on function public._exige_autorizacion_acudiente() to authenticated;
grant execute on function public.aceptar_politica(text) to authenticated;
grant execute on function public.puede_socializar(uuid) to authenticated;
grant execute on function public.mi_privacidad() to authenticated;
grant execute on function public.marcar_autorizacion_acudiente(text, boolean, text) to authenticated;
grant execute on function public.estado_autorizacion_acudiente(text) to authenticated;
grant execute on function public.eliminar_mi_cuenta() to authenticated;

grant select on public.consentimientos to authenticated;
grant select on public.autorizaciones_acudiente to authenticated;
