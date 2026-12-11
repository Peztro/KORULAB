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
