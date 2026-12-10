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
