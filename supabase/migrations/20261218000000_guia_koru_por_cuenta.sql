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
