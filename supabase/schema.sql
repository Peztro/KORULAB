-- Korulab: esquema para Supabase. Ejecutar completo en SQL Editor.
-- Antes: Authentication > Providers > Email > desactivar "Confirm email".

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text not null unique check (username ~ '^[a-z0-9._]{3,20}$'),
  display_name text,
  age int,
  birth_year int,
  location text,
  occupation text,
  bio text,
  learning_goal text,
  gender text check (gender in ('female', 'male', 'non_binary', 'unspecified')),
  profile_photo text,
  banner text,
  handle_changed_at timestamptz,
  role text not null default 'student' check (role in ('admin','teacher','student')),
  created_at timestamptz not null default now()
);

create table public.profile_private (
  id uuid primary key references public.profiles(id) on delete cascade,
  email text not null
);

create table public.discussion_spaces (
  id bigint generated always as identity primary key,
  title text not null,
  description text not null,
  author text not null,
  author_handle text not null default '',
  is_pinned boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.discussion_replies (
  id bigint generated always as identity primary key,
  discussion_id bigint not null references public.discussion_spaces(id) on delete cascade,
  author text not null,
  author_handle text not null default '',
  message text not null,
  created_at timestamptz not null default now()
);

create table public.support_requests (
  id bigint generated always as identity primary key,
  username text not null,
  display_name text not null,
  author_handle text not null,
  email text not null,
  category text not null,
  subject text not null,
  message text not null,
  status text not null default 'Pendiente',
  resolved_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.messages (
  id bigint generated always as identity primary key,
  sender_username text not null,
  recipient_username text not null,
  title text not null,
  message text not null,
  kind text not null default 'general'
    check (kind in ('general', 'support_review', 'support_resolved')),
  support_request_id bigint references public.support_requests(id) on delete set null,
  created_at timestamptz not null default now()
);
create index messages_recipient_created_idx
  on public.messages (recipient_username, created_at desc);
grant select, insert on public.messages to authenticated;
grant usage, select on sequence public.messages_id_seq to authenticated;

create table public.teacher_lessons (
  id bigint generated always as identity primary key,
  teacher_username text not null,
  title text not null,
  summary text not null,
  content text not null,
  destination text not null default 'koruclases',
  created_at timestamptz not null default now()
);

create table public.teacher_courses (
  id bigint generated always as identity primary key,
  teacher_username text not null,
  title text not null,
  subtitle text not null default '',
  activities text not null default '[]',
  created_at timestamptz not null default now()
);

create table public.eco_journal_entries (
  id bigint generated always as identity primary key,
  username text not null,
  challenge_id text not null,
  note text not null,
  created_at timestamptz not null
);
create index on public.eco_journal_entries (username, challenge_id, created_at);

create table public.eco_journal_photos (
  id bigint generated always as identity primary key,
  entry_id bigint not null references public.eco_journal_entries(id) on delete cascade,
  photo text not null
);
create index on public.eco_journal_photos (entry_id);

create table public.user_progress (
  username text primary key,
  data jsonb not null default '{}',
  updated_at timestamptz not null default now()
);

-- Funciones auxiliares ------------------------------------------------------
create function public.my_username() returns text
language sql stable security definer set search_path = public as
$$ select username from public.profiles where id = auth.uid() $$;

create function public.my_role() returns text
language sql stable security definer set search_path = public as
$$ select role from public.profiles where id = auth.uid() $$;

create function public.is_admin() returns boolean
language sql stable security definer set search_path = public as
$$ select coalesce(public.my_role() = 'admin', false) $$;

create function public.is_staff() returns boolean
language sql stable security definer set search_path = public as
$$ select coalesce(public.my_role() in ('admin','teacher'), false) $$;

-- Vista con los datos públicos de los perfiles
create view public.public_profiles as
  select id, username, display_name, profile_photo, role from public.profiles;
grant select on public.public_profiles to authenticated;

-- Alta automática del perfil al registrarse
create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare uname text := lower(coalesce(new.raw_user_meta_data->>'username', ''));
begin
  if uname in ('koruadm', 'korucol') then
    raise exception 'Nombre de usuario reservado';
  end if;
  insert into public.profiles (id, username) values (new.id, uname);
  insert into public.profile_private (id, email) values (new.id, new.email);
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Protege rol y usuario contra cambios no autorizados
create function public.guard_profile_update() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null then
    new.id := old.id;
    if not public.is_admin() then new.role := old.role; end if;
    if coalesce(current_setting('app.allow_username_change', true), '') <> '1' then
      new.username := old.username;
      new.handle_changed_at := old.handle_changed_at;
    end if;
  end if;
  return new;
end $$;
create trigger guard_profile_update before update on public.profiles
  for each row execute function public.guard_profile_update();

-- RPC públicas ----------------------------------------------------------------
create function public.login_email(p_username text) returns text
language sql stable security definer set search_path = public as $$
  select pp.email from public.profile_private pp
  join public.profiles p on p.id = pp.id
  where p.username = lower(p_username)
$$;

create function public.username_available(p_username text) returns boolean
language sql stable security definer set search_path = public as $$
  select not exists (select 1 from public.profiles where username = lower(p_username))
$$;

create function public.set_discussion_pinned(
  p_discussion_id bigint,
  p_is_pinned boolean
) returns boolean
language plpgsql security invoker set search_path = public as $$
begin
  if not public.is_admin() then
    raise exception 'Solo los administradores pueden fijar discusiones.';
  end if;
  update public.discussion_spaces
    set is_pinned = p_is_pinned
    where id = p_discussion_id;
  return found;
end $$;

create function public.guard_discussion_pin_update() returns trigger
language plpgsql set search_path = public as $$
begin
  if old.is_pinned is distinct from new.is_pinned
     and not public.is_admin() then
    raise exception 'Solo los administradores pueden fijar discusiones.';
  end if;
  return new;
end $$;
create trigger guard_discussion_pin_update
  before update of is_pinned on public.discussion_spaces
  for each row execute function public.guard_discussion_pin_update();

create function public.change_username(new_name text) returns text
language plpgsql security definer set search_path = public as $$
declare
  me public.profiles;
  n text := lower(trim(both '@' from trim(new_name)));
  disp text;
begin
  select * into me from public.profiles where id = auth.uid();
  if me.id is null then return 'not_found'; end if;
  if n !~ '^[a-z0-9._]{3,20}$' then return 'invalid'; end if;
  if n = me.username then return null; end if;
  if me.role = 'admin' then return 'admin_handle_locked'; end if;
  if n in ('koruadm', 'korucol')
     or exists (select 1 from public.profiles where username = n) then
    return 'taken';
  end if;
  if coalesce(me.handle_changed_at, me.created_at) + interval '60 days' > now() then
    return 'cooldown';
  end if;
  disp := coalesce(nullif(trim(me.display_name), ''), n);
  perform set_config('app.allow_username_change', '1', true);
  update public.profiles set username = n, handle_changed_at = now() where id = me.id;
  update public.discussion_spaces
    set author = case when author = me.username then disp else author end,
        author_handle = n
    where author_handle = me.username;
  update public.discussion_replies
    set author = case when author = me.username then disp else author end,
        author_handle = n
    where author_handle = me.username;
  update public.eco_journal_entries set username = n where username = me.username;
  update public.user_progress set username = n where username = me.username;
  return null;
end $$;

revoke all on function public.login_email(text), public.username_available(text) from public;
grant execute on function public.login_email(text), public.username_available(text) to anon, authenticated;
revoke all on function public.change_username(text) from public;
grant execute on function public.change_username(text) to authenticated;
revoke all on function public.set_discussion_pinned(bigint, boolean) from public;
grant execute on function public.set_discussion_pinned(bigint, boolean) to authenticated;

create function public.admin_delete_user(p_username text)
returns uuid
language plpgsql
security definer
set search_path = public, auth
as $$
declare
  target_username text := lower(trim(both '@' from trim(p_username)));
  target_id uuid;
  target_role text;
begin
  if not public.is_admin() then
    raise exception 'Solo los administradores pueden eliminar cuentas.';
  end if;
  if target_username is null or target_username = ''
     or target_username = public.my_username()
     or target_username in ('koruadm', 'korucol') then
    raise exception 'No se puede eliminar esta cuenta.';
  end if;

  select p.id, p.role
    into target_id, target_role
    from public.profiles p
    where p.username = target_username
    for update;

  if target_id is null then
    raise exception 'No se encontró la cuenta.';
  end if;
  if target_role not in ('student', 'teacher') then
    raise exception 'Solo se pueden eliminar cuentas de estudiantes o profesores.';
  end if;

  delete from public.teacher_courses where teacher_username = target_username;
  delete from public.teacher_lessons where teacher_username = target_username;
  delete from public.discussion_replies where author_handle = target_username;
  delete from public.discussion_spaces where author_handle = target_username;
  delete from public.eco_journal_entries where username = target_username;
  delete from public.messages
    where sender_username = target_username
       or recipient_username = target_username;
  delete from public.support_requests where username = target_username;
  delete from public.user_progress where username = target_username;

  delete from auth.users where id = target_id;
  return target_id;
end
$$;

revoke all on function public.admin_delete_user(text) from public;
grant execute on function public.admin_delete_user(text) to authenticated;

create function public.get_public_profile(p_username text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  handle text := lower(trim(both '@' from trim(p_username)));
  result jsonb;
begin
  if auth.uid() is null then
    raise exception 'Debes iniciar sesión.';
  end if;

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
    'completed_lessons', coalesce(
      jsonb_array_length(up.data -> 'korulab_course_progress_'), 0),
    'daily_streak', coalesce((up.data ->> 'korulab_daily_streak_')::int, 0),
    'posts_count', (
      select count(*) from public.discussion_spaces d
      where d.author_handle = p.username),
    'replies_count', (
      select count(*) from public.discussion_replies r
      where r.author_handle = p.username)
  )
  into result
  from public.profiles p
  left join public.user_progress up on up.username = p.username
  where p.username = handle;

  return result;
end
$$;

revoke all on function public.get_public_profile(text) from public;
grant execute on function public.get_public_profile(text) to authenticated;

-- Seguridad por filas -----------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.profile_private enable row level security;
alter table public.discussion_spaces enable row level security;
alter table public.discussion_replies enable row level security;
alter table public.support_requests enable row level security;
alter table public.messages enable row level security;
alter table public.teacher_lessons enable row level security;
alter table public.teacher_courses enable row level security;
alter table public.eco_journal_entries enable row level security;
alter table public.eco_journal_photos enable row level security;
alter table public.user_progress enable row level security;

create policy profiles_select on public.profiles for select to authenticated
  using (id = auth.uid() or public.is_staff());
create policy profiles_update on public.profiles for update to authenticated
  using (id = auth.uid() or public.is_admin())
  with check (id = auth.uid() or public.is_admin());

create policy private_select on public.profile_private for select to authenticated
  using (id = auth.uid());

create policy spaces_select on public.discussion_spaces for select to authenticated using (true);
create policy spaces_insert on public.discussion_spaces for insert to authenticated
  with check (author_handle = public.my_username());
create policy spaces_update on public.discussion_spaces for update to authenticated
  using (author_handle = public.my_username() or public.is_staff())
  with check (author_handle = public.my_username() or public.is_staff());
create policy spaces_delete on public.discussion_spaces for delete to authenticated
  using (author_handle = public.my_username() or public.is_staff());

create policy replies_select on public.discussion_replies for select to authenticated using (true);
create policy replies_insert on public.discussion_replies for insert to authenticated
  with check (author_handle = public.my_username());
create policy replies_update on public.discussion_replies for update to authenticated
  using (author_handle = public.my_username() or public.is_staff())
  with check (author_handle = public.my_username() or public.is_staff());
create policy replies_delete on public.discussion_replies for delete to authenticated
  using (author_handle = public.my_username() or public.is_staff());

create policy support_insert on public.support_requests for insert to authenticated
  with check (username = public.my_username());
create policy support_select on public.support_requests for select to authenticated
  using (public.is_admin());
create policy support_update on public.support_requests for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

create policy messages_select on public.messages for select to authenticated
  using (
    recipient_username = public.my_username()
    or recipient_username = '*'
  );
create policy messages_insert_broadcast on public.messages for insert to authenticated
  with check (
    sender_username = public.my_username()
    and public.my_role() in ('admin', 'teacher')
    and recipient_username = '*'
    and kind = 'general'
    and support_request_id is null
  );

create function public.update_support_request_status(
  p_request_id bigint,
  p_status text,
  p_resolution_message text default null
) returns void
language plpgsql security definer set search_path = public as $$
declare
  request_row public.support_requests;
  sender text := public.my_username();
begin
  if not public.is_admin() then
    raise exception 'Solo la cuenta administradora puede actualizar las PQRS.';
  end if;
  if p_status not in ('Pendiente', 'En revisión', 'Resuelta') then
    raise exception 'Estado de PQRS no válido.';
  end if;
  if p_status = 'Resuelta'
     and length(trim(coalesce(p_resolution_message, ''))) < 10 then
    raise exception 'Describe la resolución con al menos 10 caracteres.';
  end if;

  select * into request_row
  from public.support_requests
  where id = p_request_id
  for update;
  if not found then
    raise exception 'No se encontró la PQRS.';
  end if;
  if request_row.status = 'Resuelta' then
    raise exception 'Esta PQRS ya está resuelta y no puede cambiar de estado.';
  end if;
  if request_row.status = p_status then
    return;
  end if;

  update public.support_requests
  set status = p_status,
      resolved_at = case when p_status = 'Resuelta' then now() else null end
  where id = p_request_id;

  if p_status = 'En revisión' then
    insert into public.messages (
      sender_username, recipient_username, title, message, kind, support_request_id
    ) values (
      sender, request_row.username, 'Tu PQRS está en revisión',
      'Revisamos tu solicitud y ya está en ejecución. Te avisaremos cuando se resuelva.',
      'support_review', request_row.id
    );
  elsif p_status = 'Resuelta' then
    insert into public.messages (
      sender_username, recipient_username, title, message, kind, support_request_id
    ) values (
      sender, request_row.username, 'Tu PQRS fue resuelta',
      trim(p_resolution_message), 'support_resolved', request_row.id
    );
  end if;
end;
$$;
revoke all on function public.update_support_request_status(bigint, text, text)
  from public, anon;
grant execute on function public.update_support_request_status(bigint, text, text)
  to authenticated;

create policy lessons_select on public.teacher_lessons for select to authenticated using (true);
create policy lessons_insert on public.teacher_lessons for insert to authenticated
  with check (public.my_role() = 'teacher' and teacher_username = public.my_username());
create policy lessons_update on public.teacher_lessons for update to authenticated
  using (public.is_admin() or (public.my_role() = 'teacher' and teacher_username = public.my_username()))
  with check (public.is_admin() or (public.my_role() = 'teacher' and teacher_username = public.my_username()));
create policy lessons_delete on public.teacher_lessons for delete to authenticated
  using (public.is_admin() or (public.my_role() = 'teacher' and teacher_username = public.my_username()));

create policy courses_select on public.teacher_courses for select to authenticated using (true);
create policy courses_insert on public.teacher_courses for insert to authenticated
  with check (public.my_role() = 'teacher' and teacher_username = public.my_username());
create policy courses_update on public.teacher_courses for update to authenticated
  using (public.is_admin() or (public.my_role() = 'teacher' and teacher_username = public.my_username()))
  with check (public.is_admin() or (public.my_role() = 'teacher' and teacher_username = public.my_username()));
create policy courses_delete on public.teacher_courses for delete to authenticated
  using (public.is_admin() or (public.my_role() = 'teacher' and teacher_username = public.my_username()));

create policy eco_entries_all on public.eco_journal_entries for all to authenticated
  using (username = public.my_username()) with check (username = public.my_username());
create policy eco_photos_all on public.eco_journal_photos for all to authenticated
  using (exists (select 1 from public.eco_journal_entries e
                 where e.id = entry_id and e.username = public.my_username()))
  with check (exists (select 1 from public.eco_journal_entries e
                      where e.id = entry_id and e.username = public.my_username()));

create policy progress_select on public.user_progress for select to authenticated
  using (username = public.my_username() or public.is_staff());
create policy progress_insert on public.user_progress for insert to authenticated
  with check (username = public.my_username());
create policy progress_update on public.user_progress for update to authenticated
  using (username = public.my_username()) with check (username = public.my_username());

-- Fotos de perfil y banners en Storage ---------------------------------------
-- Cada usuario solo escribe en profile-images/<user id>/.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'profile-images',
  'profile-images',
  true,
  5 * 1024 * 1024,
  array['image/png', 'image/jpeg', 'image/webp', 'image/gif']
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- El bucket es público para leer; solo el dueño escribe en su carpeta.
-- Leer la fila propia es necesario para subir con upsert.
drop policy if exists profile_images_select on storage.objects;
create policy profile_images_select on storage.objects for select to authenticated
  using (
    bucket_id = 'profile-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists profile_images_insert on storage.objects;
create policy profile_images_insert on storage.objects for insert to authenticated
  with check (
    bucket_id = 'profile-images'
    and (storage.foldername(name))[1] = auth.uid()::text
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
  );

drop policy if exists profile_images_delete on storage.objects;
create policy profile_images_delete on storage.objects for delete to authenticated
  using (
    bucket_id = 'profile-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- Las URLs solo pueden apuntar a este bucket, para que nadie ponga en su
-- perfil una imagen externa (por ejemplo, un píxel de rastreo).
-- Los valores base64 antiguos no empiezan por http y siguen siendo válidos.
alter table public.profiles drop constraint if exists profiles_image_urls_check;
alter table public.profiles add constraint profiles_image_urls_check check (
  (profile_photo is null or profile_photo !~ '^https?://'
    or profile_photo like 'https://rnsxdjmywwweqkrxasjg.supabase.co/storage/v1/object/public/profile-images/%')
  and
  (banner is null or banner !~ '^https?://'
    or banner like 'https://rnsxdjmywwweqkrxasjg.supabase.co/storage/v1/object/public/profile-images/%')
);

-- Espacios iniciales de la comunidad ---------------------------------------------
insert into public.discussion_spaces (title, description, author, author_handle) values
  ('Ideas para cuidar el planeta', 'Comparte acciones sencillas que podemos aplicar cada día.', 'KoruCol', 'korucol'),
  ('Preguntas sobre las lecciones', 'Ayuda a otros usuarios y resuelve tus dudas.', 'KoruCol', 'korucol');
insert into public.discussion_replies (discussion_id, author, author_handle, message)
  select id, 'KoruCol', 'korucol', '¡Todas las ideas son bienvenidas!'
  from public.discussion_spaces where title = 'Ideas para cuidar el planeta';

-- Para crear el primer administrador: registra tu cuenta en la app y luego ejecuta
--   update public.profiles set role = 'admin' where username = 'TU_USUARIO';

-- Amigos y mensajes privados ----------------------------------------------
-- Tablas ---------------------------------------------------------------------

create table if not exists public.friendships (
  id bigint generated always as identity primary key,
  requester_id uuid not null references public.profiles(id) on delete cascade,
  addressee_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  responded_at timestamptz,
  check (requester_id <> addressee_id)
);

-- Una sola fila por pareja, sin importar quién envió la solicitud.
create unique index if not exists friendships_pair_idx on public.friendships (
  least(requester_id, addressee_id),
  greatest(requester_id, addressee_id)
);
create index if not exists friendships_addressee_idx
  on public.friendships (addressee_id, status);

create table if not exists public.direct_messages (
  id bigint generated always as identity primary key,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (length(trim(body)) between 1 and 2000),
  created_at timestamptz not null default now(),
  read_at timestamptz,
  check (sender_id <> recipient_id)
);

create index if not exists direct_messages_pair_idx on public.direct_messages (
  least(sender_id, recipient_id),
  greatest(sender_id, recipient_id),
  created_at desc
);
create index if not exists direct_messages_unread_idx
  on public.direct_messages (recipient_id) where read_at is null;

-- Permisos -------------------------------------------------------------------
-- Las altas y cambios de amistad pasan por funciones (más abajo); desde la app
-- solo se puede leer y borrar (cancelar, rechazar o eliminar un amigo).

grant select, delete on public.friendships to authenticated;
grant select, insert on public.direct_messages to authenticated;
grant usage, select on sequence public.direct_messages_id_seq to authenticated;

alter table public.friendships enable row level security;
alter table public.direct_messages enable row level security;

create or replace function public.are_friends(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.friendships f
    where f.status = 'accepted'
      and least(f.requester_id, f.addressee_id) = least(a, b)
      and greatest(f.requester_id, f.addressee_id) = greatest(a, b)
  )
$$;

-- ¿Puede el usuario actual escribirle a p_other?
create or replace function public.can_message(p_other uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null
    and p_other <> auth.uid()
    and (
      public.is_staff()
      or exists (
        select 1 from public.profiles p
        where p.id = p_other and p.role in ('teacher', 'admin')
      )
      or public.are_friends(auth.uid(), p_other)
    )
$$;

drop policy if exists friendships_select on public.friendships;
create policy friendships_select on public.friendships for select to authenticated
  using (requester_id = auth.uid() or addressee_id = auth.uid());

drop policy if exists friendships_delete on public.friendships;
create policy friendships_delete on public.friendships for delete to authenticated
  using (requester_id = auth.uid() or addressee_id = auth.uid());

drop policy if exists direct_messages_select on public.direct_messages;
create policy direct_messages_select on public.direct_messages for select to authenticated
  using (sender_id = auth.uid() or recipient_id = auth.uid());

drop policy if exists direct_messages_insert on public.direct_messages;
create policy direct_messages_insert on public.direct_messages for insert to authenticated
  with check (
    sender_id = auth.uid()
    and read_at is null
    and public.can_message(recipient_id)
  );

-- Funciones ------------------------------------------------------------------

-- Envía una solicitud por @usuario. Devuelve:
-- 'sent', 'accepted' (había una solicitud suya pendiente), 'pending' (ya la
-- enviaste), 'friends', 'self' o 'not_found'.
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

-- Acepta o rechaza una solicitud recibida.
create or replace function public.respond_friend_request(
  p_id bigint,
  p_accept boolean
) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_accept then
    update public.friendships
    set status = 'accepted', responded_at = now()
    where id = p_id and addressee_id = auth.uid() and status = 'pending';
  else
    delete from public.friendships
    where id = p_id and addressee_id = auth.uid() and status = 'pending';
  end if;
  if not found then
    raise exception 'La solicitud ya no está disponible.';
  end if;
end $$;

-- Amistades y solicitudes del usuario actual, con los datos de la otra persona.
create or replace function public.my_friendships()
returns table (
  id bigint,
  other_id uuid,
  username text,
  display_name text,
  profile_photo text,
  role text,
  status text,
  incoming boolean,
  created_at timestamptz
)
language sql stable security definer set search_path = public as $$
  select
    f.id,
    p.id,
    p.username,
    p.display_name,
    p.profile_photo,
    p.role,
    f.status,
    f.addressee_id = auth.uid(),
    f.created_at
  from public.friendships f
  join public.profiles p
    on p.id = case when f.requester_id = auth.uid()
                   then f.addressee_id else f.requester_id end
  where f.requester_id = auth.uid() or f.addressee_id = auth.uid()
  order by f.status, f.created_at desc
$$;

-- Lista de conversaciones: último mensaje y no leídos por cada persona.
create or replace function public.my_conversations()
returns table (
  partner_id uuid,
  username text,
  display_name text,
  profile_photo text,
  role text,
  last_body text,
  last_at timestamptz,
  last_from_me boolean,
  unread integer
)
language sql stable security definer set search_path = public as $$
  with mine as (
    select
      m.*,
      case when m.sender_id = auth.uid() then m.recipient_id else m.sender_id end
        as partner
    from public.direct_messages m
    where m.sender_id = auth.uid() or m.recipient_id = auth.uid()
  ),
  last_message as (
    select distinct on (partner) partner, body, created_at, sender_id
    from mine
    order by partner, created_at desc, id desc
  ),
  unread as (
    select partner, count(*)::int as total
    from mine
    where recipient_id = auth.uid() and read_at is null
    group by partner
  )
  select
    p.id,
    p.username,
    p.display_name,
    p.profile_photo,
    p.role,
    l.body,
    l.created_at,
    l.sender_id = auth.uid(),
    coalesce(u.total, 0)
  from last_message l
  join public.profiles p on p.id = l.partner
  left join unread u on u.partner = l.partner
  order by l.created_at desc
$$;

-- Marca como leídos los mensajes recibidos de p_partner.
create or replace function public.mark_conversation_read(p_partner uuid)
returns void
language sql security definer set search_path = public as $$
  update public.direct_messages
  set read_at = now()
  where recipient_id = auth.uid()
    and sender_id = p_partner
    and read_at is null
$$;

-- Solicitudes recibidas pendientes + mensajes sin leer (para el contador).
create or replace function public.my_pending_counts()
returns table (requests integer, unread integer)
language sql stable security definer set search_path = public as $$
  select
    (select count(*)::int from public.friendships
     where addressee_id = auth.uid() and status = 'pending'),
    (select count(*)::int from public.direct_messages
     where recipient_id = auth.uid() and read_at is null)
$$;

revoke all on function public.are_friends(uuid, uuid) from public;
revoke all on function public.can_message(uuid) from public;
revoke all on function public.send_friend_request(text) from public;
revoke all on function public.respond_friend_request(bigint, boolean) from public;
revoke all on function public.my_friendships() from public;
revoke all on function public.my_conversations() from public;
revoke all on function public.mark_conversation_read(uuid) from public;
revoke all on function public.my_pending_counts() from public;
grant execute on function public.can_message(uuid) to authenticated;
grant execute on function public.send_friend_request(text) to authenticated;
grant execute on function public.respond_friend_request(bigint, boolean) to authenticated;
grant execute on function public.my_friendships() to authenticated;
grant execute on function public.my_conversations() to authenticated;
grant execute on function public.mark_conversation_read(uuid) to authenticated;
grant execute on function public.my_pending_counts() to authenticated;

-- Tiempo real: mensajes nuevos y cambios de amistad llegan al instante.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'direct_messages'
  ) then
    alter publication supabase_realtime add table public.direct_messages;
  end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'friendships'
  ) then
    alter publication supabase_realtime add table public.friendships;
  end if;
end $$;

-- Imágenes en los chats privados ----------------------------------------
-- Columna para la imagen; el texto pasa a ser opcional si hay imagen.
alter table public.direct_messages
  add column if not exists image_path text;

alter table public.direct_messages
  drop constraint if exists direct_messages_body_check;
alter table public.direct_messages
  alter column body set default '';
alter table public.direct_messages
  drop constraint if exists direct_messages_contenido_check;
alter table public.direct_messages
  add constraint direct_messages_contenido_check check (
    length(body) <= 2000
    and (length(trim(body)) > 0 or image_path is not null)
  );

-- La imagen debe estar en la carpeta de quien envía.
drop policy if exists direct_messages_insert on public.direct_messages;
create policy direct_messages_insert on public.direct_messages for insert to authenticated
  with check (
    sender_id = auth.uid()
    and read_at is null
    and public.can_message(recipient_id)
    and (image_path is null or image_path like auth.uid()::text || '/%')
  );

-- Bucket privado -------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'chat-images',
  'chat-images',
  false,
  5 * 1024 * 1024,
  array['image/png', 'image/jpeg', 'image/webp', 'image/gif']
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- Subir: solo en tu carpeta.
drop policy if exists chat_images_insert on storage.objects;
create policy chat_images_insert on storage.objects for insert to authenticated
  with check (
    bucket_id = 'chat-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- Ver: tus propias subidas o las imágenes de mensajes que te enviaron.
drop policy if exists chat_images_select on storage.objects;
create policy chat_images_select on storage.objects for select to authenticated
  using (
    bucket_id = 'chat-images'
    and (
      (storage.foldername(name))[1] = auth.uid()::text
      or exists (
        select 1 from public.direct_messages m
        where m.image_path = storage.objects.name
          and (m.sender_id = auth.uid() or m.recipient_id = auth.uid())
      )
    )
  );

-- Borrar: solo tus propias subidas.
drop policy if exists chat_images_delete on storage.objects;
create policy chat_images_delete on storage.objects for delete to authenticated
  using (
    bucket_id = 'chat-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- La lista de chats muestra "📷 Foto" cuando el último mensaje es una imagen.
create or replace function public.my_conversations()
returns table (
  partner_id uuid,
  username text,
  display_name text,
  profile_photo text,
  role text,
  last_body text,
  last_at timestamptz,
  last_from_me boolean,
  unread integer
)
language sql stable security definer set search_path = public as $$
  with mine as (
    select
      m.*,
      case when m.sender_id = auth.uid() then m.recipient_id else m.sender_id end
        as partner
    from public.direct_messages m
    where m.sender_id = auth.uid() or m.recipient_id = auth.uid()
  ),
  last_message as (
    select distinct on (partner) partner, body, image_path, created_at, sender_id
    from mine
    order by partner, created_at desc, id desc
  ),
  unread as (
    select partner, count(*)::int as total
    from mine
    where recipient_id = auth.uid() and read_at is null
    group by partner
  )
  select
    p.id,
    p.username,
    p.display_name,
    p.profile_photo,
    p.role,
    case
      when l.image_path is not null and length(trim(l.body)) = 0 then '📷 Foto'
      when l.image_path is not null then '📷 ' || l.body
      else l.body
    end,
    l.created_at,
    l.sender_id = auth.uid(),
    coalesce(u.total, 0)
  from last_message l
  join public.profiles p on p.id = l.partner
  left join unread u on u.partner = l.partner
  order by l.created_at desc
$$;

-- Amistades automáticas por rol -----------------------------------------
-- ¿Deben ser amigos dos cuentas con estos roles?
create or replace function public.amistad_automatica(rol_a text, rol_b text)
returns boolean
language sql immutable as $$
  select rol_a = 'admin'
      or rol_b = 'admin'
      or (rol_a = 'teacher' and rol_b = 'student')
      or (rol_a = 'student' and rol_b = 'teacher')
$$;

-- Crea (o acepta) todas las amistades automáticas de p_user.
create or replace function public.ensure_auto_friendships(p_user uuid)
returns void
language plpgsql security definer set search_path = public as $$
declare
  mi_rol text;
begin
  select role into mi_rol from public.profiles where id = p_user;
  if mi_rol is null then return; end if;

  -- Acepta solicitudes pendientes que ya existieran entre ellos.
  update public.friendships f
  set status = 'accepted', responded_at = now()
  from public.profiles otro
  where f.status = 'pending'
    and (f.requester_id = p_user or f.addressee_id = p_user)
    and otro.id = case when f.requester_id = p_user
                       then f.addressee_id else f.requester_id end
    and public.amistad_automatica(mi_rol, otro.role);

  -- Crea las que falten. Envía la "solicitud" quien tiene el rol mayor.
  insert into public.friendships (requester_id, addressee_id, status, responded_at)
  select
    case when mi_rol = 'admin' or (mi_rol = 'teacher' and otro.role = 'student')
         then p_user else otro.id end,
    case when mi_rol = 'admin' or (mi_rol = 'teacher' and otro.role = 'student')
         then otro.id else p_user end,
    'accepted',
    now()
  from public.profiles otro
  where otro.id <> p_user
    and public.amistad_automatica(mi_rol, otro.role)
  on conflict do nothing;
end $$;

revoke all on function public.ensure_auto_friendships(uuid) from public;

create or replace function public.trg_auto_friendships() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform public.ensure_auto_friendships(new.id);
  return new;
end $$;

drop trigger if exists auto_friendships_on_insert on public.profiles;
create trigger auto_friendships_on_insert
  after insert on public.profiles
  for each row execute function public.trg_auto_friendships();

drop trigger if exists auto_friendships_on_role on public.profiles;
create trigger auto_friendships_on_role
  after update of role on public.profiles
  for each row
  when (new.role is distinct from old.role)
  execute function public.trg_auto_friendships();

-- Las amistades automáticas no se pueden eliminar.
drop policy if exists friendships_delete on public.friendships;
create policy friendships_delete on public.friendships for delete to authenticated
  using (
    (requester_id = auth.uid() or addressee_id = auth.uid())
    and not exists (
      select 1
      from public.profiles a, public.profiles b
      where a.id = requester_id
        and b.id = addressee_id
        and public.amistad_automatica(a.role, b.role)
    )
  );

-- Para que la app sepa qué amistades no se pueden quitar. Cambia las columnas
-- que devuelve, así que hay que borrarla y crearla de nuevo.
drop function if exists public.my_friendships();
create function public.my_friendships()
returns table (
  id bigint,
  other_id uuid,
  username text,
  display_name text,
  profile_photo text,
  role text,
  status text,
  incoming boolean,
  created_at timestamptz,
  automatic boolean
)
language sql stable security definer set search_path = public as $$
  select
    f.id,
    p.id,
    p.username,
    p.display_name,
    p.profile_photo,
    p.role,
    f.status,
    f.addressee_id = auth.uid(),
    f.created_at,
    public.amistad_automatica(yo.role, p.role)
  from public.friendships f
  join public.profiles yo on yo.id = auth.uid()
  join public.profiles p
    on p.id = case when f.requester_id = auth.uid()
                   then f.addressee_id else f.requester_id end
  where f.requester_id = auth.uid() or f.addressee_id = auth.uid()
  order by f.status, f.created_at desc
$$;

revoke all on function public.my_friendships() from public;
grant execute on function public.my_friendships() to authenticated;

-- Aplica la regla a las cuentas que ya existen (admins y profesores cubren
-- todas las parejas automáticas).
do $$
declare
  staff_id uuid;
begin
  for staff_id in
    select id from public.profiles where role in ('admin', 'teacher')
  loop
    perform public.ensure_auto_friendships(staff_id);
  end loop;
end $$;
-- Ranking global de DiverKoru.
--
-- Guarda el mejor puntaje de cada cuenta en cada juego. Nadie escribe ni lee
-- la tabla directamente: se usa con dos funciones.
--   * registrar_record_diverkoru: guarda el puntaje si supera el anterior.
--   * ranking_diverkoru: los mejores estudiantes de un juego, más tu puesto.
-- En el ranking solo aparecen estudiantes; cualquier cuenta puede verlo.

create table if not exists public.diverkoru_records (
  user_id uuid not null references public.profiles(id) on delete cascade,
  juego text not null check (juego in ('clasifica', 'trivia', 'sopa', 'gotas')),
  puntos int not null check (puntos between 0 and 100000),
  logrado_en timestamptz not null default now(),
  primary key (user_id, juego)
);

create index if not exists diverkoru_records_juego_puntos
  on public.diverkoru_records (juego, puntos desc, logrado_en);

-- Sin políticas: la tabla solo se usa a través de las funciones de abajo.
alter table public.diverkoru_records enable row level security;

-- Guarda p_puntos si superan tu récord. Devuelve tu mejor puntaje.
create or replace function public.registrar_record_diverkoru(
  p_juego text,
  p_puntos int
)
returns int
language plpgsql security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
  mejor int;
begin
  if yo is null then
    raise exception 'No autenticado';
  end if;
  if p_puntos is null or p_puntos < 0 or p_puntos > 100000 then
    raise exception 'Puntaje no válido';
  end if;

  insert into public.diverkoru_records (user_id, juego, puntos)
  values (yo, p_juego, p_puntos)
  on conflict (user_id, juego) do update
    set puntos = excluded.puntos, logrado_en = now()
    where public.diverkoru_records.puntos < excluded.puntos;

  select puntos into mejor
  from public.diverkoru_records
  where user_id = yo and juego = p_juego;
  return mejor;
end $$;

-- Los p_limite mejores estudiantes de p_juego, y tu fila aunque no estés
-- entre ellos (soy_yo = true). Empates: gana quien lo logró primero.
create or replace function public.ranking_diverkoru(
  p_juego text,
  p_limite int default 10
)
returns table (
  posicion bigint,
  username text,
  display_name text,
  profile_photo text,
  puntos int,
  soy_yo boolean
)
language sql stable security definer set search_path = public as $$
  with tabla as (
    select
      row_number() over (order by r.puntos desc, r.logrado_en asc) as posicion,
      p.username,
      p.display_name,
      p.profile_photo,
      r.puntos,
      r.user_id = auth.uid() as soy_yo
    from public.diverkoru_records r
    join public.profiles p on p.id = r.user_id
    where r.juego = p_juego
      and p.role = 'student'
  )
  select * from tabla
  where posicion <= least(greatest(coalesce(p_limite, 10), 1), 50)
     or soy_yo
  order by posicion
$$;

revoke all on function public.registrar_record_diverkoru(text, int) from public, anon;
revoke all on function public.ranking_diverkoru(text, int) from public, anon;
grant execute on function public.registrar_record_diverkoru(text, int) to authenticated;
grant execute on function public.ranking_diverkoru(text, int) to authenticated;
-- Ranking global de DiverKoru para todos los juegos.
--
-- Reemplaza a 20261129000000_diverkoru_ranking.sql (no hace falta haberlo
-- ejecutado: este archivo crea lo que falte).
--
-- Juegos y qué se guarda en "puntos":
--   * clasifica     objetos bien separados   (gana el mayor)
--   * trivia        respuestas correctas      (gana el mayor)
--   * gotas         gotas salvadas            (gana el mayor)
--   * sopa_facil, sopa_medio, sopa_dificil
--                   segundos en completarla   (gana el MENOR)
-- En el ranking solo aparecen estudiantes; cualquier cuenta puede verlo.

create table if not exists public.diverkoru_records (
  user_id uuid not null references public.profiles(id) on delete cascade,
  juego text not null,
  puntos int not null check (puntos between 0 and 100000),
  logrado_en timestamptz not null default now(),
  primary key (user_id, juego)
);

-- Clasifica y Trivia cambiaron de reglas y la sopa ahora va por modos:
-- sus marcas viejas ya no sirven. Salva las gotas se conserva.
delete from public.diverkoru_records where juego <> 'gotas';

alter table public.diverkoru_records
  drop constraint if exists diverkoru_records_juego_check;
alter table public.diverkoru_records
  add constraint diverkoru_records_juego_check check (juego in (
    'clasifica', 'trivia', 'gotas', 'sopa_facil', 'sopa_medio', 'sopa_dificil'
  ));

create index if not exists diverkoru_records_juego_puntos
  on public.diverkoru_records (juego, puntos desc, logrado_en);

-- Sin políticas: la tabla solo se usa a través de las funciones de abajo.
alter table public.diverkoru_records enable row level security;

-- ¿En este juego gana el menor valor (tiempo)?
create or replace function public.diverkoru_menor_es_mejor(p_juego text)
returns boolean
language sql immutable as $$
  select p_juego like 'sopa\_%'
$$;

-- Guarda p_puntos si mejoran tu récord. Devuelve tu mejor marca.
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
    raise exception 'No autenticado';
  end if;
  if p_puntos is null or p_puntos <= 0 or p_puntos > 100000 then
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

-- Los p_limite mejores estudiantes de p_juego, y tu fila aunque no estés
-- entre ellos (soy_yo = true). Empates: gana quien lo logró primero.
create or replace function public.ranking_diverkoru(
  p_juego text,
  p_limite int default 10
)
returns table (
  posicion bigint,
  username text,
  display_name text,
  profile_photo text,
  puntos int,
  soy_yo boolean
)
language sql stable security definer set search_path = public as $$
  with tabla as (
    select
      row_number() over (
        order by
          case when public.diverkoru_menor_es_mejor(p_juego) then r.puntos end asc,
          case when not public.diverkoru_menor_es_mejor(p_juego) then r.puntos end desc,
          r.logrado_en asc
      ) as posicion,
      p.username,
      p.display_name,
      p.profile_photo,
      r.puntos,
      r.user_id = auth.uid() as soy_yo
    from public.diverkoru_records r
    join public.profiles p on p.id = r.user_id
    where r.juego = p_juego
      and p.role = 'student'
  )
  select * from tabla
  where posicion <= least(greatest(coalesce(p_limite, 10), 1), 50)
     or soy_yo
  order by posicion
$$;

revoke all on function public.registrar_record_diverkoru(text, int) from public, anon;
revoke all on function public.ranking_diverkoru(text, int) from public, anon;
grant execute on function public.registrar_record_diverkoru(text, int) to authenticated;
grant execute on function public.ranking_diverkoru(text, int) to authenticated;
-- Notificaciones push (Firebase Cloud Messaging).
--
-- * push_tokens: la "dirección" de notificaciones de cada teléfono y de qué
--   cuenta es. La app la guarda al iniciar sesión y la borra al cerrarla.
-- * Al guardarse un mensaje privado (direct_messages) o un aviso (messages),
--   un disparador le pide a la Edge Function "enviar-push" que notifique.
--   Solo le pasa la tabla y el id: la función vuelve a leer la fila con
--   permisos de servidor y anota lo enviado en push_enviados, así que nadie
--   puede inventar notificaciones ni repetirlas.
--
-- Requiere: la Edge Function "enviar-push" desplegada (sin verificación de
-- JWT) y el secreto FIREBASE_SERVICE_ACCOUNT configurado en Supabase.

create extension if not exists pg_net;

create table if not exists public.push_tokens (
  token text primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  plataforma text not null default 'android',
  actualizado timestamptz not null default now()
);
create index if not exists push_tokens_user_idx on public.push_tokens (user_id);

-- Qué filas ya se notificaron (evita repetir).
create table if not exists public.push_enviados (
  tabla text not null,
  fila_id bigint not null,
  enviado_en timestamptz not null default now(),
  primary key (tabla, fila_id)
);

-- Sin políticas: solo las funciones de abajo y la Edge Function (con
-- permisos de servidor) usan estas tablas.
alter table public.push_tokens enable row level security;
alter table public.push_enviados enable row level security;

-- Guarda el token de este teléfono para la cuenta con sesión iniciada. Si el
-- teléfono era de otra cuenta, pasa a la nueva.
create or replace function public.registrar_token_push(
  p_token text,
  p_plataforma text default 'android'
)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception 'No autenticado';
  end if;
  if p_token is null or length(p_token) < 20 or length(p_token) > 4096 then
    raise exception 'Token no válido';
  end if;
  insert into public.push_tokens (token, user_id, plataforma, actualizado)
  values (p_token, auth.uid(), coalesce(p_plataforma, 'android'), now())
  on conflict (token) do update
    set user_id = excluded.user_id,
        plataforma = excluded.plataforma,
        actualizado = now();
end $$;

-- Al cerrar sesión: este teléfono deja de recibir lo de la cuenta.
create or replace function public.borrar_token_push(p_token text)
returns void
language sql security definer set search_path = public as $$
  delete from public.push_tokens
  where token = p_token and user_id = auth.uid();
$$;

revoke all on function public.registrar_token_push(text, text) from public, anon;
revoke all on function public.borrar_token_push(text) from public, anon;
grant execute on function public.registrar_token_push(text, text) to authenticated;
grant execute on function public.borrar_token_push(text) to authenticated;

-- Pide el push sin frenar el guardado del mensaje (pg_net lo envía aparte).
-- Si algo falla, el mensaje se guarda igual.
create or replace function public.trg_pedir_push()
returns trigger
language plpgsql security definer set search_path = public, extensions as $$
begin
  perform net.http_post(
    url := 'https://rnsxdjmywwweqkrxasjg.supabase.co/functions/v1/enviar-push',
    body := jsonb_build_object('tabla', tg_table_name, 'id', new.id),
    headers := '{"Content-Type": "application/json"}'::jsonb,
    timeout_milliseconds := 8000
  );
  return new;
exception when others then
  raise warning 'No se pudo pedir la notificación push: %', sqlerrm;
  return new;
end $$;

drop trigger if exists pedir_push on public.direct_messages;
create trigger pedir_push
  after insert on public.direct_messages
  for each row execute function public.trg_pedir_push();

drop trigger if exists pedir_push on public.messages;
create trigger pedir_push
  after insert on public.messages
  for each row execute function public.trg_pedir_push();
-- Más notificaciones push: amistades y Korublog.
--
-- * Solicitud de amistad nueva       → a quien la recibe.
-- * Solicitud de amistad aceptada    → a quien la envió.
-- * Respuesta en Korublog            → al autor de la publicación.
--
-- Usa la misma Edge Function "enviar-push" (actualízala con la versión
-- nueva) y la función trg_pedir_push de 20261201000000_notificaciones_push.sql,
-- que ahora acepta un nombre de evento como argumento.

-- El disparador manda { tabla, id }. "tabla" es el nombre del evento si se
-- pasa como argumento (p. ej. friendships_aceptada), o el de la tabla.
create or replace function public.trg_pedir_push()
returns trigger
language plpgsql security definer set search_path = public, extensions as $$
begin
  perform net.http_post(
    url := 'https://rnsxdjmywwweqkrxasjg.supabase.co/functions/v1/enviar-push',
    body := jsonb_build_object(
      'tabla', coalesce(tg_argv[0], tg_table_name),
      'id', new.id
    ),
    headers := '{"Content-Type": "application/json"}'::jsonb,
    timeout_milliseconds := 8000
  );
  return new;
exception when others then
  raise warning 'No se pudo pedir la notificación push: %', sqlerrm;
  return new;
end $$;

-- Solicitud nueva (las amistades automáticas nacen aceptadas: no avisan).
drop trigger if exists pedir_push on public.friendships;
create trigger pedir_push
  after insert on public.friendships
  for each row
  when (new.status = 'pending')
  execute function public.trg_pedir_push('friendships');

-- Solicitud aceptada.
drop trigger if exists pedir_push_aceptada on public.friendships;
create trigger pedir_push_aceptada
  after update of status on public.friendships
  for each row
  when (old.status = 'pending' and new.status = 'accepted')
  execute function public.trg_pedir_push('friendships_aceptada');

-- Respuesta en Korublog.
drop trigger if exists pedir_push on public.discussion_replies;
create trigger pedir_push
  after insert on public.discussion_replies
  for each row execute function public.trg_pedir_push('discussion_replies');
-- El progreso de aprendizaje es privado en el perfil público.
--
-- Las lecciones completadas, la racha y la cantidad de respuestas en
-- Korublog solo se entregan si quien mira es la misma persona, un profesor o
-- un administrador. A los demás les llegan vacías (null) y "ver_progreso"
-- vale false, así la app sabe que debe ocultarlas.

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
    'daily_streak', case when ve then
      coalesce((up.data ->> 'korulab_daily_streak_')::int, 0) end,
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
  where p.username = handle;

  return result;
end
$$;

revoke all on function public.get_public_profile(text) from public;
grant execute on function public.get_public_profile(text) to authenticated;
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

-- ===== 20261210000000_push_con_secreto.sql =====
-- La Edge Function "enviar-push" solo atiende llamadas de la base de datos.
--
-- Hasta ahora cualquiera que conociera su dirección podía llamarla (está
-- desplegada sin verificación de JWT). Desde esta migración, el disparador
-- envía una clave compartida en la cabecera "x-push-secreto" y la función
-- rechaza las llamadas que no la traen.
--
-- La clave NO está en este archivo. Se guarda en dos sitios con el mismo
-- valor:
--   * Vault de la base de datos, con el nombre 'push_secreto':
--       select vault.create_secret('<clave>', 'push_secreto');
--   * Secreto de la Edge Function: supabase secrets set PUSH_SECRETO=<clave>
--
-- Orden para desplegar sin cortar las notificaciones:
--   1. Crear la clave en los dos sitios.
--   2. Aplicar esta migración (la función actual ignora la cabecera).
--   3. Desplegar la versión nueva de enviar-push, que ya la exige.
--
-- Reemplaza trg_pedir_push de 20261202000000_push_amistades_korublog.sql.

create or replace function public.trg_pedir_push()
returns trigger
language plpgsql security definer set search_path = public, extensions as $$
declare
  v_secreto text;
begin
  select decrypted_secret into v_secreto
  from vault.decrypted_secrets
  where name = 'push_secreto'
  limit 1;

  if v_secreto is null then
    raise warning 'Falta el secreto push_secreto en Vault: no se pide la notificación push.';
    return new;
  end if;

  perform net.http_post(
    url := 'https://rnsxdjmywwweqkrxasjg.supabase.co/functions/v1/enviar-push',
    body := jsonb_build_object(
      'tabla', coalesce(tg_argv[0], tg_table_name),
      'id', new.id
    ),
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-push-secreto', v_secreto
    ),
    timeout_milliseconds := 8000
  );
  return new;
exception when others then
  raise warning 'No se pudo pedir la notificación push: %', sqlerrm;
  return new;
end $$;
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
-- Instituciones y grupos (fase 1): cada colegio es un espacio aislado.
--
-- * instituciones: cada colegio. profiles.institucion_id dice a cuál
--   pertenece cada cuenta (null = aún no ha entrado con un código).
-- * profiles.superadmin: la cuenta de KORULAB que administra todas.
-- * grupos y grupo_miembros: los cursos (7°A, 8°B…) con su código para
--   unirse. Un estudiante entra escribiendo el código al registrarse o
--   después, con unirme_a_grupo().
-- * Aislamiento: perfiles, amigos, chats, Korublog, avisos, PQRS, unidades,
--   lecciones, tareas, ranking, reportes y el panel del profe solo muestran
--   personas y datos de la misma institución.
--
-- Todo lo que ya existe pasa a la institución 1. Nadie pierde nada.
--
-- Depende de todas las migraciones anteriores (reemplaza varias funciones y
-- políticas: ver cada sección).

-- Cambia un trozo del cuerpo de una función existente y falla si no lo
-- encuentra (para no dejar una función sin el filtro sin darnos cuenta).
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

-- Instituciones -----------------------------------------------------------

create table if not exists public.instituciones (
  id bigint generated by default as identity primary key,
  nombre text not null check (length(trim(nombre)) between 2 and 80),
  exigir_autorizacion_acudiente boolean not null default false,
  creada timestamptz not null default now()
);
alter table public.instituciones enable row level security;

insert into public.instituciones (id, nombre, exigir_autorizacion_acudiente)
values (
  1,
  'Institución principal',
  coalesce((select (valor #>> '{}')::boolean from public.configuracion
            where clave = 'exigir_autorizacion_acudiente'), false)
)
on conflict (id) do nothing;
select setval(
  pg_get_serial_sequence('public.instituciones', 'id'),
  greatest((select max(id) from public.instituciones), 1)
);

-- La exigencia de autorización ahora es de cada institución.
drop table if exists public.configuracion;

alter table public.profiles
  add column if not exists institucion_id bigint
    references public.instituciones(id) on delete restrict,
  add column if not exists superadmin boolean not null default false;
create index if not exists profiles_institucion_idx
  on public.profiles (institucion_id);

update public.profiles set institucion_id = 1 where institucion_id is null;
update public.profiles set superadmin = true where username = 'koruadm';

-- Ayudantes -----------------------------------------------------------------

create or replace function public.mi_institucion()
returns bigint
language sql stable security definer set search_path = public as $$
  select institucion_id from public.profiles where id = auth.uid()
$$;

create or replace function public.is_superadmin()
returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select superadmin from public.profiles where id = auth.uid()), false)
$$;

-- ¿La otra persona es de mi misma institución?
create or replace function public.misma_institucion(p_otro uuid)
returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1
    from public.profiles yo
    join public.profiles otro on otro.institucion_id = yo.institucion_id
    where yo.id = auth.uid() and otro.id = p_otro
  )
$$;

-- ¿Un estudiante (por usuario) es de mi institución?
create or replace function public.usuario_de_mi_institucion(p_username text)
returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.profiles
    where username = p_username
      and institucion_id = public.mi_institucion()
  )
$$;

-- Lo que la app muestra de mi institución.
drop policy if exists instituciones_select on public.instituciones;
create policy instituciones_select on public.instituciones
  for select to authenticated
  using (id = public.mi_institucion() or public.is_superadmin());

-- Protege rol, usuario, institución y superadmin.
-- (Reemplaza guard_profile_update de 20261001000000_esquema_base.sql.)
create or replace function public.guard_profile_update() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null then
    new.id := old.id;
    new.superadmin := old.superadmin;
    if not (public.is_admin() or public.is_superadmin()) then
      new.role := old.role;
    end if;
    if coalesce(current_setting('app.allow_username_change', true), '') <> '1' then
      new.username := old.username;
      new.handle_changed_at := old.handle_changed_at;
    end if;
    if coalesce(current_setting('app.cambiar_institucion', true), '') <> '1'
       and not public.is_superadmin() then
      new.institucion_id := old.institucion_id;
    end if;
  end if;
  return new;
end $$;

-- Grupos --------------------------------------------------------------------

create table if not exists public.grupos (
  id bigint generated always as identity primary key,
  institucion_id bigint not null references public.instituciones(id) on delete cascade,
  nombre text not null check (length(trim(nombre)) between 1 and 40),
  codigo text not null unique check (codigo ~ '^[A-Z2-9]{8}$'),
  activo boolean not null default true,
  creado timestamptz not null default now()
);
create index if not exists grupos_institucion_idx on public.grupos (institucion_id);
alter table public.grupos enable row level security;

create table if not exists public.grupo_miembros (
  grupo_id bigint not null references public.grupos(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  unido_en timestamptz not null default now(),
  primary key (grupo_id, user_id)
);
create index if not exists grupo_miembros_usuario_idx on public.grupo_miembros (user_id);
alter table public.grupo_miembros enable row level security;

drop policy if exists grupos_select on public.grupos;
create policy grupos_select on public.grupos for select to authenticated
  using (institucion_id = public.mi_institucion() or public.is_superadmin());

drop policy if exists grupo_miembros_select on public.grupo_miembros;
create policy grupo_miembros_select on public.grupo_miembros for select to authenticated
  using (
    user_id = auth.uid()
    or (public.is_staff() and exists (
      select 1 from public.grupos g
      where g.id = grupo_id and g.institucion_id = public.mi_institucion()))
    or public.is_superadmin()
  );

-- Código de 8 letras y números, sin los que se confunden (0/O, 1/I/L).
create or replace function public._nuevo_codigo_grupo()
returns text
language plpgsql volatile set search_path = public, extensions as $$
declare
  letras constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  bytes bytea;
  v_codigo text;
begin
  loop
    bytes := extensions.gen_random_bytes(8);
    v_codigo := '';
    for i in 0..7 loop
      v_codigo := v_codigo || substr(letras, (get_byte(bytes, i) % length(letras)) + 1, 1);
    end loop;
    exit when not exists (select 1 from public.grupos g where g.codigo = v_codigo);
  end loop;
  return v_codigo;
end $$;

create or replace function public._normalizar_codigo(p_codigo text)
returns text
language sql immutable as $$
  select upper(regexp_replace(coalesce(p_codigo, ''), '[^A-Za-z0-9]', '', 'g'))
$$;

-- Antes de registrarse: ¿a qué grupo e institución lleva este código?
-- (La app lo muestra para que el estudiante confirme.)
create or replace function public.validar_codigo_grupo(p_codigo text)
returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('grupo', g.nombre, 'institucion', i.nombre)
  from public.grupos g
  join public.instituciones i on i.id = g.institucion_id
  where g.codigo = public._normalizar_codigo(p_codigo) and g.activo
$$;

-- Crea un grupo en mi institución (el superadmin puede elegir otra).
-- Si lo crea un profe, queda como miembro.
create or replace function public.crear_grupo(
  p_nombre text,
  p_institucion bigint default null
)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  inst bigint := public.mi_institucion();
  nuevo public.grupos;
begin
  if not (public.is_staff() or public.is_superadmin()) then
    raise exception 'Solo profes y administradores pueden crear grupos.';
  end if;
  if p_institucion is not null and p_institucion is distinct from inst then
    if not public.is_superadmin() then
      raise exception 'No puedes crear grupos en otra institución.';
    end if;
    inst := p_institucion;
  end if;
  if inst is null then raise exception 'No perteneces a ninguna institución.'; end if;
  if length(trim(coalesce(p_nombre, ''))) not between 1 and 40 then
    raise exception 'El nombre del grupo debe tener entre 1 y 40 caracteres.';
  end if;

  insert into public.grupos (institucion_id, nombre, codigo)
  values (inst, trim(p_nombre), public._nuevo_codigo_grupo())
  returning * into nuevo;

  if public.my_role() = 'teacher' and inst = public.mi_institucion() then
    insert into public.grupo_miembros (grupo_id, user_id) values (nuevo.id, auth.uid());
  end if;
  return jsonb_build_object('id', nuevo.id, 'nombre', nuevo.nombre, 'codigo', nuevo.codigo);
end $$;

-- Cambiar nombre, archivar o pedir un código nuevo (si el viejo se filtró).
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
  if g.id is null
     or not ((public.is_staff() and g.institucion_id = public.mi_institucion())
             or public.is_superadmin()) then
    raise exception 'No encontramos ese grupo.';
  end if;
  if p_nombre is not null and length(trim(p_nombre)) not between 1 and 40 then
    raise exception 'El nombre del grupo debe tener entre 1 y 40 caracteres.';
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

-- Une a la sesión actual a un grupo. Si aún no tiene institución, queda en
-- la del grupo; si ya tiene otra, no se puede.
create or replace function public.unirme_a_grupo(p_codigo text)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  yo uuid := auth.uid();
  mi_inst bigint;
  g public.grupos;
begin
  if yo is null then raise exception 'Debes iniciar sesión.'; end if;
  select * into g from public.grupos
  where codigo = public._normalizar_codigo(p_codigo) and activo;
  if g.id is null then raise exception 'Ese código no existe o ya no está activo.'; end if;

  select institucion_id into mi_inst from public.profiles where id = yo;
  if mi_inst is null then
    perform set_config('app.cambiar_institucion', '1', true);
    update public.profiles set institucion_id = g.institucion_id where id = yo;
    perform set_config('app.cambiar_institucion', '', true);
    -- Ahora sí: amistad automática con los profes de su institución.
    perform public.ensure_auto_friendships(yo);
  elsif mi_inst <> g.institucion_id then
    raise exception 'Ese código es de otra institución.';
  end if;

  insert into public.grupo_miembros (grupo_id, user_id)
  values (g.id, yo)
  on conflict do nothing;
  return jsonb_build_object('id', g.id, 'nombre', g.nombre);
end $$;

-- Un profe o administrador agrega o quita a alguien de un grupo de su
-- institución (por ejemplo, para asignar a otro profe).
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
  if g.id is null
     or not ((public.is_staff() and g.institucion_id = public.mi_institucion())
             or public.is_superadmin()) then
    raise exception 'No encontramos ese grupo.';
  end if;
  select id into persona from public.profiles
  where username = lower(trim(both '@' from trim(p_username)))
    and institucion_id = g.institucion_id;
  if persona is null then
    raise exception 'No encontramos a esa persona en la institución.';
  end if;
  if p_agregar then
    insert into public.grupo_miembros (grupo_id, user_id)
    values (g.id, persona) on conflict do nothing;
  else
    delete from public.grupo_miembros where grupo_id = g.id and user_id = persona;
  end if;
end $$;

-- Mis grupos. Estudiantes: aquellos a los que pertenecen. Profes y
-- administradores: todos los de su institución, marcando los suyos.
create or replace function public.mis_grupos()
returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(fila order by fila ->> 'nombre'), '[]'::jsonb)
  from (
    select jsonb_build_object(
      'id', g.id,
      'nombre', g.nombre,
      'codigo', case when public.is_staff() then g.codigo end,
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
    where g.institucion_id = public.mi_institucion()
      and (public.is_staff() or exists (
        select 1 from public.grupo_miembros m
        where m.grupo_id = g.id and m.user_id = auth.uid()))
  ) t
$$;

-- Personas de un grupo (para profes y administradores).
create or replace function public.miembros_grupo(p_grupo bigint)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not exists (
    select 1 from public.grupos g
    where g.id = p_grupo
      and ((public.is_staff() and g.institucion_id = public.mi_institucion())
           or public.is_superadmin())
  ) then
    raise exception 'No encontramos ese grupo.';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'username', p.username,
      'display_name', p.display_name,
      'profile_photo', p.profile_photo,
      'role', p.role
    ) order by p.role desc, coalesce(nullif(p.display_name, ''), p.username))
    from public.grupo_miembros m
    join public.profiles p on p.id = m.user_id
    where m.grupo_id = p_grupo
  ), '[]'::jsonb);
end $$;

-- Lo que la app necesita de mi institución.
create or replace function public.mi_institucion_info()
returns jsonb
language sql stable security definer set search_path = public as $$
  select case when i.id is null then null else jsonb_build_object(
    'id', i.id,
    'nombre', i.nombre,
    'superadmin', public.is_superadmin()
  ) end
  from public.profiles p
  left join public.instituciones i on i.id = p.institucion_id
  where p.id = auth.uid()
$$;

-- Solo el superadmin crea instituciones.
create or replace function public.crear_institucion(p_nombre text)
returns bigint
language plpgsql security definer set search_path = public as $$
declare
  nueva bigint;
begin
  if not public.is_superadmin() then
    raise exception 'Solo el administrador de KORULAB crea instituciones.';
  end if;
  insert into public.instituciones (nombre) values (trim(p_nombre))
  returning id into nueva;
  return nueva;
end $$;

-- Registro: si trae un código de grupo válido, la cuenta nace en esa
-- institución y ese grupo. (Reemplaza handle_new_user de la línea base.)
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  uname text := lower(coalesce(new.raw_user_meta_data->>'username', ''));
  g public.grupos;
begin
  if uname in ('koruadm', 'korucol') then
    raise exception 'Nombre de usuario reservado';
  end if;
  select * into g from public.grupos
  where codigo = public._normalizar_codigo(new.raw_user_meta_data->>'codigo_grupo')
    and activo;

  insert into public.profiles (id, username, institucion_id)
  values (new.id, uname, g.institucion_id);
  insert into public.profile_private (id, email) values (new.id, new.email);
  if g.id is not null then
    insert into public.grupo_miembros (grupo_id, user_id) values (g.id, new.id);
  end if;
  return new;
end $$;

-- Aislamiento: perfiles ---------------------------------------------------

-- La vista no tenía filtro: cualquiera veía a todos.
create or replace view public.public_profiles as
  select id, username, display_name, profile_photo, role
  from public.profiles
  where id = auth.uid()
     or institucion_id = public.mi_institucion()
     or public.is_superadmin();

drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles for select to authenticated
  using (
    id = auth.uid()
    or (public.is_staff() and institucion_id = public.mi_institucion())
    or public.is_superadmin()
  );

drop policy if exists profiles_update on public.profiles;
create policy profiles_update on public.profiles for update to authenticated
  using (
    id = auth.uid()
    or (public.is_admin() and institucion_id = public.mi_institucion())
    or public.is_superadmin()
  )
  with check (
    id = auth.uid()
    or (public.is_admin() and institucion_id = public.mi_institucion())
    or public.is_superadmin()
  );

-- (Reemplaza get_public_profile de 20261205000000_economia_en_servidor.sql.)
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
  where p.username = handle
    and (p.id = auth.uid()
         or p.institucion_id = public.mi_institucion()
         or public.is_superadmin());

  return result;
end
$$;

drop policy if exists progress_select on public.user_progress;
create policy progress_select on public.user_progress for select to authenticated
  using (
    username = public.my_username()
    or (public.is_staff() and public.usuario_de_mi_institucion(username))
    or public.is_superadmin()
  );

drop policy if exists respuestas_select on public.respuestas_actividad;
create policy respuestas_select on public.respuestas_actividad for select to authenticated
  using (user_id = auth.uid() or (public.is_staff() and public.misma_institucion(user_id)));

drop policy if exists consentimientos_select on public.consentimientos;
create policy consentimientos_select on public.consentimientos for select to authenticated
  using (user_id = auth.uid() or (public.is_staff() and public.misma_institucion(user_id)));

drop policy if exists autorizaciones_acudiente_select on public.autorizaciones_acudiente;
create policy autorizaciones_acudiente_select on public.autorizaciones_acudiente
  for select to authenticated
  using (user_id = auth.uid() or (public.is_staff() and public.misma_institucion(user_id)));

-- Aislamiento: amigos y chats ---------------------------------------------

-- Amistad automática solo dentro de la misma institución.
-- (Reemplaza ensure_auto_friendships de 20261128000000.)
create or replace function public.ensure_auto_friendships(p_user uuid)
returns void
language plpgsql security definer set search_path = public as $$
declare
  mi_rol text;
  mi_inst bigint;
begin
  select role, institucion_id into mi_rol, mi_inst
  from public.profiles where id = p_user;
  if mi_rol is null or mi_inst is null then return; end if;

  update public.friendships f
  set status = 'accepted', responded_at = now()
  from public.profiles otro
  where f.status = 'pending'
    and (f.requester_id = p_user or f.addressee_id = p_user)
    and otro.id = case when f.requester_id = p_user
                       then f.addressee_id else f.requester_id end
    and otro.institucion_id = mi_inst
    and public.amistad_automatica(mi_rol, otro.role);

  insert into public.friendships (requester_id, addressee_id, status, responded_at)
  select
    case when mi_rol = 'admin' or (mi_rol = 'teacher' and otro.role = 'student')
         then p_user else otro.id end,
    case when mi_rol = 'admin' or (mi_rol = 'teacher' and otro.role = 'student')
         then otro.id else p_user end,
    'accepted',
    now()
  from public.profiles otro
  where otro.id <> p_user
    and otro.institucion_id = mi_inst
    and public.amistad_automatica(mi_rol, otro.role)
  on conflict do nothing;
end $$;
revoke all on function public.ensure_auto_friendships(uuid) from public;

-- (Reemplaza send_friend_request de 20261204000000.)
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
  where username = lower(trim(both '@' from trim(p_username)))
    and institucion_id = public.mi_institucion();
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

-- (Reemplaza can_message de 20261211000000.)
create or replace function public.can_message(p_other uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null
    and p_other <> auth.uid()
    and public.misma_institucion(p_other)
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

-- Autorización del acudiente: la exige cada institución.
-- (Reemplazan las de 20261211000000, que leían la tabla configuracion.)
create or replace function public._exige_autorizacion_acudiente()
returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select exigir_autorizacion_acudiente from public.instituciones
     where id = public.mi_institucion()),
    false)
$$;

create or replace function public.puede_socializar(p_user uuid)
returns boolean
language sql stable security definer set search_path = public as $$
  select p_user is not null and exists (
    select 1
    from public.profiles p
    left join public.instituciones i on i.id = p.institucion_id
    where p.id = p_user
      and (
        not coalesce(i.exigir_autorizacion_acudiente, false)
        or p.role in ('teacher', 'admin')
        or exists (
          select 1 from public.autorizaciones_acudiente a where a.user_id = p_user)
      )
  )
$$;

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
    and role = 'student'
    and institucion_id = public.mi_institucion();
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
  where p.username = lower(trim(both '@' from trim(p_username)))
    and p.institucion_id = public.mi_institucion();

  return jsonb_build_object(
    'recibida', fila.registrada_en is not null,
    'registrada_en', fila.registrada_en,
    'registrada_por', fila.quien,
    'nota', fila.nota,
    'exige_autorizacion', public._exige_autorizacion_acudiente()
  );
end $$;

-- Aislamiento: contenido compartido dentro del colegio ------------------------
-- Korublog, avisos, PQRS, unidades, lecciones y tareas guardan la
-- institución de quien los crea. Nadie puede elegirla ni cambiarla.

create or replace function public._poner_institucion() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' then
    new.institucion_id := old.institucion_id;
  elsif auth.uid() is not null then
    new.institucion_id := public.mi_institucion();
  end if;
  return new;
end $$;

do $$
declare
  t text;
begin
  foreach t in array array['discussion_spaces', 'discussion_replies', 'messages',
                           'support_requests', 'teacher_courses',
                           'teacher_lessons', 'tareas'] loop
    execute format(
      'alter table public.%I add column if not exists institucion_id bigint
         references public.instituciones(id) on delete cascade', t);
    execute format('update public.%I set institucion_id = 1 where institucion_id is null', t);
    execute format('create index if not exists %I on public.%I (institucion_id)',
                   t || '_institucion_idx', t);
    execute format('drop trigger if exists poner_institucion on public.%I', t);
    execute format(
      'create trigger poner_institucion before insert or update on public.%I
         for each row execute function public._poner_institucion()', t);
  end loop;
end $$;

-- Korublog
drop policy if exists spaces_select on public.discussion_spaces;
create policy spaces_select on public.discussion_spaces for select to authenticated
  using (institucion_id = public.mi_institucion());
drop policy if exists spaces_update on public.discussion_spaces;
create policy spaces_update on public.discussion_spaces for update to authenticated
  using (institucion_id = public.mi_institucion()
         and (author_handle = public.my_username() or public.is_staff()))
  with check (institucion_id = public.mi_institucion()
              and (author_handle = public.my_username() or public.is_staff()));
drop policy if exists spaces_delete on public.discussion_spaces;
create policy spaces_delete on public.discussion_spaces for delete to authenticated
  using (institucion_id = public.mi_institucion()
         and (author_handle = public.my_username() or public.is_staff()));

drop policy if exists replies_select on public.discussion_replies;
create policy replies_select on public.discussion_replies for select to authenticated
  using (institucion_id = public.mi_institucion());
drop policy if exists replies_insert on public.discussion_replies;
create policy replies_insert on public.discussion_replies for insert to authenticated
  with check (
    author_handle = public.my_username()
    and exists (select 1 from public.discussion_spaces d
                where d.id = discussion_id
                  and d.institucion_id = public.mi_institucion())
  );
drop policy if exists replies_update on public.discussion_replies;
create policy replies_update on public.discussion_replies for update to authenticated
  using (institucion_id = public.mi_institucion()
         and (author_handle = public.my_username() or public.is_staff()))
  with check (institucion_id = public.mi_institucion()
              and (author_handle = public.my_username() or public.is_staff()));
drop policy if exists replies_delete on public.discussion_replies;
create policy replies_delete on public.discussion_replies for delete to authenticated
  using (institucion_id = public.mi_institucion()
         and (author_handle = public.my_username() or public.is_staff()));

-- Avisos generales ('*') solo para la institución de quien los envía.
drop policy if exists messages_select on public.messages;
create policy messages_select on public.messages for select to authenticated
  using (
    recipient_username = public.my_username()
    or (recipient_username = '*' and institucion_id = public.mi_institucion())
  );

-- PQRS: las ve el administrador de la institución (y el de KORULAB).
drop policy if exists support_select on public.support_requests;
create policy support_select on public.support_requests for select to authenticated
  using ((public.is_admin() and institucion_id = public.mi_institucion())
         or public.is_superadmin());
drop policy if exists support_update on public.support_requests;
create policy support_update on public.support_requests for update to authenticated
  using ((public.is_admin() and institucion_id = public.mi_institucion())
         or public.is_superadmin())
  with check ((public.is_admin() and institucion_id = public.mi_institucion())
              or public.is_superadmin());

-- (Reemplaza update_support_request_status de 20261017000000: además de
-- ser admin, la PQRS debe ser de su institución.)
create or replace function public._pqrs_de_mi_institucion(p_request_id bigint)
returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_superadmin() or exists (
    select 1 from public.support_requests
    where id = p_request_id and institucion_id = public.mi_institucion())
$$;

select pg_temp.parchar(
  'public.update_support_request_status(bigint, text, text)',
  'if not public.is_admin() then',
  'if not ((public.is_admin() or public.is_superadmin())'
    || ' and public._pqrs_de_mi_institucion(p_request_id)) then');

-- Unidades, lecciones y tareas de los profes
drop policy if exists courses_select on public.teacher_courses;
create policy courses_select on public.teacher_courses for select to authenticated
  using (institucion_id = public.mi_institucion());
drop policy if exists courses_update on public.teacher_courses;
create policy courses_update on public.teacher_courses for update to authenticated
  using (institucion_id = public.mi_institucion() and (public.is_admin()
         or (public.my_role() = 'teacher' and teacher_username = public.my_username())))
  with check (institucion_id = public.mi_institucion() and (public.is_admin()
         or (public.my_role() = 'teacher' and teacher_username = public.my_username())));
drop policy if exists courses_delete on public.teacher_courses;
create policy courses_delete on public.teacher_courses for delete to authenticated
  using (institucion_id = public.mi_institucion() and (public.is_admin()
         or (public.my_role() = 'teacher' and teacher_username = public.my_username())));

drop policy if exists lessons_select on public.teacher_lessons;
create policy lessons_select on public.teacher_lessons for select to authenticated
  using (institucion_id = public.mi_institucion());
drop policy if exists lessons_update on public.teacher_lessons;
create policy lessons_update on public.teacher_lessons for update to authenticated
  using (institucion_id = public.mi_institucion() and (public.is_admin()
         or (public.my_role() = 'teacher' and teacher_username = public.my_username())))
  with check (institucion_id = public.mi_institucion() and (public.is_admin()
         or (public.my_role() = 'teacher' and teacher_username = public.my_username())));
drop policy if exists lessons_delete on public.teacher_lessons;
create policy lessons_delete on public.teacher_lessons for delete to authenticated
  using (institucion_id = public.mi_institucion() and (public.is_admin()
         or (public.my_role() = 'teacher' and teacher_username = public.my_username())));

drop policy if exists tareas_select on public.tareas;
create policy tareas_select on public.tareas for select to authenticated
  using (institucion_id = public.mi_institucion());
drop policy if exists tareas_insert on public.tareas;
create policy tareas_insert on public.tareas for insert to authenticated
  with check (
    public.is_staff() and profesor_username = public.my_username()
    and exists (select 1 from public.teacher_courses c
                where c.id = curso_id and c.institucion_id = public.mi_institucion())
  );
drop policy if exists tareas_update on public.tareas;
create policy tareas_update on public.tareas for update to authenticated
  using (institucion_id = public.mi_institucion()
         and (profesor_username = public.my_username() or public.is_admin()))
  with check (institucion_id = public.mi_institucion()
              and (profesor_username = public.my_username() or public.is_admin()));
drop policy if exists tareas_delete on public.tareas;
create policy tareas_delete on public.tareas for delete to authenticated
  using (institucion_id = public.mi_institucion()
         and (profesor_username = public.my_username() or public.is_admin()));

-- Aislamiento: ranking, panel del profe y moderación --------------------------

-- Ranking de DiverKoru: de mi institución o, con p_grupo, de ese grupo.
-- (Reemplaza ranking_diverkoru de 20261130000000.)
drop function if exists public.ranking_diverkoru(text, int);
create or replace function public.ranking_diverkoru(
  p_juego text,
  p_limite int default 10,
  p_grupo bigint default null
)
returns table (
  posicion bigint,
  username text,
  display_name text,
  profile_photo text,
  puntos int,
  soy_yo boolean
)
language sql stable security definer set search_path = public as $$
  with tabla as (
    select
      row_number() over (
        order by
          case when public.diverkoru_menor_es_mejor(p_juego) then r.puntos end asc,
          case when not public.diverkoru_menor_es_mejor(p_juego) then r.puntos end desc,
          r.logrado_en asc
      ) as posicion,
      p.username,
      p.display_name,
      p.profile_photo,
      r.puntos,
      r.user_id = auth.uid() as soy_yo
    from public.diverkoru_records r
    join public.profiles p on p.id = r.user_id
    where r.juego = p_juego
      and p.role = 'student'
      and p.institucion_id = public.mi_institucion()
      and (p_grupo is null or exists (
        select 1 from public.grupo_miembros m
        where m.grupo_id = p_grupo and m.user_id = r.user_id))
  )
  select * from tabla
  where posicion <= least(greatest(coalesce(p_limite, 10), 1), 50)
     or soy_yo
  order by posicion
$$;

-- Panel del profe: solo estudiantes de su institución.
-- (Reemplazan avance_curso y resumen_respuestas de 20261206000000.)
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
        and p.institucion_id = public.mi_institucion()
      group by p.id, p.username, p.display_name
    ) t
  ), '[]'::jsonb);
end $$;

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
        'referencia', r.referencia,
        'pregunta', r.pregunta,
        'intentos', count(*),
        'fallos', count(*) filter (where not r.correcta),
        'estudiantes', count(distinct r.user_id)
      ) as fila
      from public.respuestas_actividad r
      join public.profiles p on p.id = r.user_id
      where r.referencia = any (p_referencias)
        and p.institucion_id = public.mi_institucion()
      group by r.referencia, r.pregunta
    ) t
  ), '[]'::jsonb);
end $$;

-- Moderación: cada institución revisa los reportes de su gente.
create or replace function public._reporte_de_mi_institucion(p_reporte bigint)
returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.reportes r
    join public.profiles p on p.id = r.reportante_id
    where r.id = p_reporte and p.institucion_id = public.mi_institucion())
$$;

-- reportes_moderacion: filtra por la institución de quien reporta.
select pg_temp.parchar(
  'public.reportes_moderacion(text)',
  'where r.estado = p_estado',
  'where r.estado = p_estado and a.institucion_id = public.mi_institucion()');

-- moderar_reporte: el reporte debe ser de mi institución.
select pg_temp.parchar(
  'public.moderar_reporte(bigint, text)',
  'if r.id is null then',
  'if r.id is null or not public._reporte_de_mi_institucion(r.id) then');

create or replace function public.reportes_pendientes()
returns int
language sql stable security definer set search_path = public as $$
  select case when public.is_staff()
    then (select count(*)::int from public.reportes r
          join public.profiles p on p.id = r.reportante_id
          where r.estado = 'pendiente'
            and p.institucion_id = public.mi_institucion())
    else 0 end
$$;

-- Borrar cuentas: solo de la propia institución (el superadmin, cualquiera).
select pg_temp.parchar(
  'public.admin_delete_user(text)',
  'if target_id is null then',
  'if target_id is null or not (public.is_superadmin()'
    || ' or public.misma_institucion(target_id)) then');

-- Permisos ----------------------------------------------------------------

revoke all on function public.mi_institucion() from public, anon;
revoke all on function public.is_superadmin() from public, anon;
revoke all on function public.misma_institucion(uuid) from public, anon;
revoke all on function public.usuario_de_mi_institucion(text) from public, anon;
revoke all on function public._nuevo_codigo_grupo() from public, anon, authenticated;
revoke all on function public.crear_grupo(text, bigint) from public, anon;
revoke all on function public.editar_grupo(bigint, text, boolean, boolean) from public, anon;
revoke all on function public.unirme_a_grupo(text) from public, anon;
revoke all on function public.cambiar_miembro_grupo(bigint, text, boolean) from public, anon;
revoke all on function public.mis_grupos() from public, anon;
revoke all on function public.miembros_grupo(bigint) from public, anon;
revoke all on function public.mi_institucion_info() from public, anon;
revoke all on function public.crear_institucion(text) from public, anon;
revoke all on function public._poner_institucion() from public, anon, authenticated;
revoke all on function public._pqrs_de_mi_institucion(bigint) from public, anon;
revoke all on function public._reporte_de_mi_institucion(bigint) from public, anon;
revoke all on function public.ranking_diverkoru(text, int, bigint) from public, anon;

grant execute on function public.mi_institucion() to authenticated;
grant execute on function public.is_superadmin() to authenticated;
grant execute on function public.misma_institucion(uuid) to authenticated;
grant execute on function public.usuario_de_mi_institucion(text) to authenticated;
grant execute on function public.validar_codigo_grupo(text) to anon, authenticated;
grant execute on function public.crear_grupo(text, bigint) to authenticated;
grant execute on function public.editar_grupo(bigint, text, boolean, boolean) to authenticated;
grant execute on function public.unirme_a_grupo(text) to authenticated;
grant execute on function public.cambiar_miembro_grupo(bigint, text, boolean) to authenticated;
grant execute on function public.mis_grupos() to authenticated;
grant execute on function public.miembros_grupo(bigint) to authenticated;
grant execute on function public.mi_institucion_info() to authenticated;
grant execute on function public.crear_institucion(text) to authenticated;
grant execute on function public._pqrs_de_mi_institucion(bigint) to authenticated;
grant execute on function public._reporte_de_mi_institucion(bigint) to authenticated;
grant execute on function public.ranking_diverkoru(text, int, bigint) to authenticated;

grant select on public.instituciones to authenticated;
grant select on public.grupos to authenticated;
grant select on public.grupo_miembros to authenticated;
-- Organiza las cuentas que ya existían:
--
-- * koruadm (cuenta de ingeniero) y korucol son los superadmin de KORULAB.
-- * La institución 1 pasa a llamarse "Cuentas testers".
-- * Todos sus profes y estudiantes quedan en el grupo "Grupo prueba".
--
-- Depende de: 20261212000000_instituciones_y_grupos.sql.

update public.profiles
set superadmin = (username in ('koruadm', 'korucol'));

update public.instituciones set nombre = 'Cuentas testers' where id = 1;

insert into public.grupos (institucion_id, nombre, codigo)
select 1, 'Grupo prueba', public._nuevo_codigo_grupo()
where not exists (
  select 1 from public.grupos where institucion_id = 1 and nombre = 'Grupo prueba'
);

insert into public.grupo_miembros (grupo_id, user_id)
select g.id, p.id
from public.grupos g
join public.profiles p on p.institucion_id = g.institucion_id
where g.institucion_id = 1
  and g.nombre = 'Grupo prueba'
  and p.role in ('teacher', 'student')
on conflict do nothing;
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

-- Cursos de verdad: tareas por curso y PQRS que suben por escalas.
--
-- Tareas
--   * Cada tarea nueva va a un curso (grupo_id). Las de antes (sin curso)
--     siguen siendo de todo el colegio.
--   * Puede pedir una unidad de Ruta Eko (curso_id) o una lección de Ruta
--     Eko o Ekonsejos (leccion_id): una de las dos.
--   * El estudiante solo ve las tareas de sus cursos. El profe solo asigna
--     a cursos en los que está (el administrador, a cualquiera del colegio).
--   * avance_curso y resumen_respuestas aceptan un curso (p_grupo).
--
-- PQRS
--   * La PQRS de un estudiante lleva el curso desde donde la envió y llega
--     primero a los profes de ese curso (nivel 'profe').
--   * El profe la responde o la escala al equipo KORULAB (nivel 'korulab'),
--     con una nota. Las de profes y administradores van directo a KORULAB.
--   * El equipo KORULAB ve quién la envió, quién la escaló, el colegio y el
--     curso (pqrs_bandeja). Los coordinadores ya no reciben PQRS.
--
-- Depende de 20261212 (instituciones), 20261215 (superadmin sin colegio),
-- 20261206 (tareas) y 20261017 (PQRS).

-- Tareas --------------------------------------------------------------------

alter table public.tareas
  add column if not exists grupo_id bigint references public.grupos(id) on delete cascade,
  add column if not exists leccion_id bigint references public.teacher_lessons(id) on delete cascade;
alter table public.tareas alter column curso_id drop not null;
alter table public.tareas drop constraint if exists tareas_unidad_o_leccion;
alter table public.tareas add constraint tareas_unidad_o_leccion
  check ((curso_id is null) <> (leccion_id is null));
create index if not exists tareas_grupo_idx on public.tareas (grupo_id);

-- ¿Estoy en ese curso?
create or replace function public.soy_de_grupo(p_grupo bigint)
returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.grupo_miembros
    where grupo_id = p_grupo and user_id = auth.uid())
$$;

-- ¿Puedo asignar tareas o ver el avance de ese curso? Sus profes y el
-- administrador del colegio.
create or replace function public.puedo_supervisar_grupo(p_grupo bigint)
returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.grupos g
    where g.id = p_grupo
      and g.institucion_id = public.mi_institucion()
      and (public.is_admin()
           or (public.is_staff() and public.soy_de_grupo(g.id))))
$$;

drop policy if exists tareas_select on public.tareas;
create policy tareas_select on public.tareas for select to authenticated
  using (
    institucion_id = public.mi_institucion()
    and (public.is_staff() or grupo_id is null or public.soy_de_grupo(grupo_id))
  );

drop policy if exists tareas_insert on public.tareas;
create policy tareas_insert on public.tareas for insert to authenticated
  with check (
    public.is_staff() and profesor_username = public.my_username()
    and grupo_id is not null and public.puedo_supervisar_grupo(grupo_id)
    and (curso_id is null or exists (
      select 1 from public.teacher_courses c
      where c.id = curso_id and c.institucion_id = public.mi_institucion()))
    and (leccion_id is null or exists (
      select 1 from public.teacher_lessons l
      where l.id = leccion_id and l.institucion_id = public.mi_institucion()))
  );

drop policy if exists tareas_update on public.tareas;
create policy tareas_update on public.tareas for update to authenticated
  using (institucion_id = public.mi_institucion()
         and (profesor_username = public.my_username() or public.is_admin()))
  with check (institucion_id = public.mi_institucion()
              and (profesor_username = public.my_username() or public.is_admin())
              and (grupo_id is null or public.puedo_supervisar_grupo(grupo_id)));

-- Avance y preguntas difíciles: de un curso o, sin p_grupo, del colegio.
-- Cambia la firma, así que se borran las de antes.
drop function if exists public.avance_curso(text[]);
create function public.avance_curso(p_referencias text[], p_grupo bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_staff() then
    raise exception 'Solo los profes pueden ver el avance.';
  end if;
  if p_grupo is not null and not public.puedo_supervisar_grupo(p_grupo) then
    raise exception 'Ese curso no es tuyo.';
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
        and p.institucion_id = public.mi_institucion()
        and (p_grupo is null or exists (
          select 1 from public.grupo_miembros m
          where m.grupo_id = p_grupo and m.user_id = p.id))
      group by p.id, p.username, p.display_name
    ) t
  ), '[]'::jsonb);
end $$;

drop function if exists public.resumen_respuestas(text[]);
create function public.resumen_respuestas(p_referencias text[], p_grupo bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_staff() then
    raise exception 'Solo los profes pueden ver este resumen.';
  end if;
  if p_grupo is not null and not public.puedo_supervisar_grupo(p_grupo) then
    raise exception 'Ese curso no es tuyo.';
  end if;
  return coalesce((
    select jsonb_agg(fila order by (fila ->> 'fallos')::int desc)
    from (
      select jsonb_build_object(
        'referencia', r.referencia,
        'pregunta', r.pregunta,
        'intentos', count(*),
        'fallos', count(*) filter (where not r.correcta),
        'estudiantes', count(distinct r.user_id)
      ) as fila
      from public.respuestas_actividad r
      join public.profiles p on p.id = r.user_id
      where r.referencia = any (p_referencias)
        and p.institucion_id = public.mi_institucion()
        and (p_grupo is null or exists (
          select 1 from public.grupo_miembros m
          where m.grupo_id = p_grupo and m.user_id = p.id))
      group by r.referencia, r.pregunta
    ) t
  ), '[]'::jsonb);
end $$;

-- PQRS ------------------------------------------------------------------------

alter table public.support_requests
  add column if not exists grupo_id bigint references public.grupos(id) on delete set null,
  add column if not exists nivel text not null default 'korulab',
  add column if not exists escalada_por text,
  add column if not exists escalada_en timestamptz,
  add column if not exists nota_escalado text;
alter table public.support_requests drop constraint if exists support_requests_nivel_check;
alter table public.support_requests add constraint support_requests_nivel_check
  check (nivel in ('profe', 'korulab'));
alter table public.support_requests drop constraint if exists support_requests_nota_check;
alter table public.support_requests add constraint support_requests_nota_check
  check (nota_escalado is null or length(nota_escalado) <= 500);

-- Al crearla se decide a quién llega. Nadie lo elige: solo el curso, que
-- debe ser uno suyo.
create or replace function public._pqrs_nivel() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  new.escalada_por := null;
  new.escalada_en := null;
  new.nota_escalado := null;
  if new.grupo_id is not null and not public.soy_de_grupo(new.grupo_id) then
    raise exception 'Ese curso no es tuyo.';
  end if;
  -- Estudiante con curso que tiene profes: primero a ellos.
  if public.my_role() = 'student' and new.grupo_id is not null and exists (
       select 1 from public.grupo_miembros m
       join public.profiles p on p.id = m.user_id
       where m.grupo_id = new.grupo_id and p.role = 'teacher') then
    new.nivel := 'profe';
  else
    new.nivel := 'korulab';
  end if;
  return new;
end $$;

drop trigger if exists pqrs_nivel on public.support_requests;
create trigger pqrs_nivel before insert on public.support_requests
  for each row execute function public._pqrs_nivel();

-- ¿Me toca atender esta PQRS?
create or replace function public._atiendo_pqrs(p_request_id bigint)
returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.support_requests s
    where s.id = p_request_id
      and (
        (s.nivel = 'korulab' and public.is_superadmin())
        or (s.nivel = 'profe' and public.my_role() = 'teacher'
            and s.institucion_id = public.mi_institucion()
            and public.soy_de_grupo(s.grupo_id))
      ))
$$;

drop policy if exists support_select on public.support_requests;
create policy support_select on public.support_requests for select to authenticated
  using (
    username = public.my_username()
    or public._atiendo_pqrs(id)
    -- El profe que la escaló la sigue viendo (sin poder cambiarla).
    or (escalada_por = public.my_username()
        and institucion_id = public.mi_institucion())
  );

-- Solo se cambian con las funciones de abajo.
drop policy if exists support_update on public.support_requests;

create or replace function public.update_support_request_status(
  p_request_id bigint,
  p_status text,
  p_resolution_message text default null
) returns void
language plpgsql security definer set search_path = public as $$
declare
  request_row public.support_requests;
  sender text := public.my_username();
begin
  if not public._atiendo_pqrs(p_request_id) then
    raise exception 'Esta PQRS no te corresponde.';
  end if;
  if p_status not in ('Pendiente', 'En revisión', 'Resuelta') then
    raise exception 'Estado de PQRS no válido.';
  end if;
  if p_status = 'Resuelta'
     and length(trim(coalesce(p_resolution_message, ''))) < 10 then
    raise exception 'Describe la resolución con al menos 10 caracteres.';
  end if;

  select * into request_row
  from public.support_requests
  where id = p_request_id
  for update;
  if request_row.status = 'Resuelta' then
    raise exception 'Esta PQRS ya está resuelta y no puede cambiar de estado.';
  end if;
  if request_row.status = p_status then
    return;
  end if;

  update public.support_requests
  set status = p_status,
      resolved_at = case when p_status = 'Resuelta' then now() else null end,
      resolution = case when p_status = 'Resuelta' then trim(p_resolution_message) else null end
  where id = p_request_id;

  if p_status = 'En revisión' then
    insert into public.messages (
      sender_username, recipient_username, title, message, kind, support_request_id
    ) values (
      sender, request_row.username, 'Tu PQRS está en revisión',
      'Revisamos tu solicitud y ya está en ejecución. Te avisaremos cuando se resuelva.',
      'support_review', request_row.id
    );
  elsif p_status = 'Resuelta' then
    insert into public.messages (
      sender_username, recipient_username, title, message, kind, support_request_id
    ) values (
      sender, request_row.username, 'Tu PQRS fue resuelta',
      trim(p_resolution_message), 'support_resolved', request_row.id
    );
  end if;
end;
$$;

-- El profe pasa la PQRS al equipo KORULAB.
create or replace function public.escalar_pqrs(p_request_id bigint, p_nota text)
returns void
language plpgsql security definer set search_path = public as $$
declare
  request_row public.support_requests;
begin
  select * into request_row from public.support_requests
  where id = p_request_id for update;
  if request_row.id is null or request_row.nivel <> 'profe'
     or not public._atiendo_pqrs(p_request_id) then
    raise exception 'Esta PQRS no te corresponde.';
  end if;
  if request_row.status = 'Resuelta' then
    raise exception 'Esta PQRS ya está resuelta.';
  end if;
  if length(trim(coalesce(p_nota, ''))) not between 10 and 500 then
    raise exception 'Cuéntale al equipo KORULAB por qué la escalas (10 a 500 caracteres).';
  end if;

  update public.support_requests
  set nivel = 'korulab',
      status = 'Pendiente',
      escalada_por = public.my_username(),
      escalada_en = now(),
      nota_escalado = trim(p_nota)
  where id = p_request_id;

  insert into public.messages (
    sender_username, recipient_username, title, message, kind, support_request_id
  ) values (
    public.my_username(), request_row.username, 'Tu PQRS pasó al equipo KORULAB',
    'Tu profe la envió al equipo KORULAB para que la resuelva. Te avisaremos.',
    'support_review', request_row.id
  );
end $$;

-- Bandeja de quien atiende PQRS: cada una con quién la envió (y su rol),
-- quién la escaló, el colegio y el curso.
create or replace function public.pqrs_bandeja()
returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(fila order by fila ->> 'created_at' desc), '[]'::jsonb)
  from (
    select to_jsonb(s) || jsonb_build_object(
      'rol_autor', autor.role,
      'colegio', i.nombre,
      'curso', g.nombre,
      'escalada_por_nombre',
        coalesce(nullif(trim(profe.display_name), ''), s.escalada_por),
      'puedo_atender', public._atiendo_pqrs(s.id)
    ) as fila
    from public.support_requests s
    left join public.profiles autor on autor.username = s.username
    left join public.instituciones i on i.id = s.institucion_id
    left join public.grupos g on g.id = s.grupo_id
    left join public.profiles profe on profe.username = s.escalada_por
    where public._atiendo_pqrs(s.id)
       or (s.escalada_por = public.my_username()
           and s.institucion_id = public.mi_institucion())
  ) t
$$;

-- Permisos ----------------------------------------------------------------

revoke all on function public.soy_de_grupo(bigint) from public, anon;
revoke all on function public.puedo_supervisar_grupo(bigint) from public, anon;
revoke all on function public.avance_curso(text[], bigint) from public, anon;
revoke all on function public.resumen_respuestas(text[], bigint) from public, anon;
revoke all on function public._pqrs_nivel() from public, anon, authenticated;
revoke all on function public._atiendo_pqrs(bigint) from public, anon;
revoke all on function public.escalar_pqrs(bigint, text) from public, anon;
revoke all on function public.pqrs_bandeja() from public, anon;

grant execute on function public.soy_de_grupo(bigint) to authenticated;
grant execute on function public.puedo_supervisar_grupo(bigint) to authenticated;
grant execute on function public.avance_curso(text[], bigint) to authenticated;
grant execute on function public.resumen_respuestas(text[], bigint) to authenticated;
grant execute on function public._atiendo_pqrs(bigint) to authenticated;
grant execute on function public.escalar_pqrs(bigint, text) to authenticated;
grant execute on function public.pqrs_bandeja() to authenticated;
grant execute on function public.update_support_request_status(bigint, text, text) to authenticated;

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

-- La guía de bienvenida de Koru sale una sola vez por cuenta.
--
-- Antes se recordaba solo en el teléfono (SharedPreferences): al reinstalar
-- la app volvía a salir. Ahora queda en el perfil.

alter table public.profiles
  add column if not exists guia_koru_vista_en timestamptz;

-- Las cuentas que ya existen ya la vieron.
update public.profiles set guia_koru_vista_en = now()
where guia_koru_vista_en is null;

-- Marca la guía como vista. Devuelve true solo la primera vez, así que
-- aunque se abra en dos teléfonos a la vez sale una sola vez.
create or replace function public.marcar_guia_koru()
returns boolean
language sql security definer set search_path = public as $$
  with marcada as (
    update public.profiles set guia_koru_vista_en = now()
    where id = auth.uid() and guia_koru_vista_en is null
    returning 1
  )
  select exists (select 1 from marcada)
$$;

revoke all on function public.marcar_guia_koru() from public, anon;
grant execute on function public.marcar_guia_koru() to authenticated;
