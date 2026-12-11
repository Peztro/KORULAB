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
