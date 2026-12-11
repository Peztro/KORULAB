-- Pruebas de la guía de Koru por cuenta (20261218000000).
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(3);

insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-1111-1111-111111111111', 'g1@p.test', '{"username": "guia_uno"}');

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}', true);

select is(public.marcar_guia_koru(), true, 'una cuenta nueva ve la guía');
select is(public.marcar_guia_koru(), false, 'la segunda vez ya no');

reset role;
select set_config('request.jwt.claims', '', true);
select is(public.marcar_guia_koru(), false, 'sin sesión no marca nada');

select * from finish();
rollback;
