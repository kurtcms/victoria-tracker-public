begin;
insert into auth.users(id,email) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa','parent@example.invalid'),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb','outside@example.invalid');
create temp table height_context (child_id uuid, measurement_id uuid);
grant all on height_context to authenticated;

set local role authenticated;
select set_config('request.jwt.claim.sub','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',true);
insert into height_context values ((public.create_family_v2('Baby','UTC')).id, gen_random_uuid());
select public.save_height_measurement(child_id, measurement_id, date '2026-01-02', 62.25, 'lying', null, false)
  from height_context;
select public.save_height_measurement(child_id, measurement_id, date '2026-01-02', 62.25, 'lying', null, false)
  from height_context;

do $$
begin
  if (select count(*) from public.height_measurements where centimetres = 62.25 and revision = 1) <> 1 then
    raise exception 'Height create retry changed the measurement';
  end if;
end;
$$;

select public.save_height_measurement(child_id, measurement_id, date '2026-01-03', 63, 'lying', 1, false)
  from height_context;
do $$
begin
  perform public.save_height_measurement(child_id, measurement_id, date '2026-01-02', 62, 'standing', 1, false)
    from height_context;
  raise exception 'Stale revision was accepted';
exception when invalid_parameter_value then null;
end;
$$;

select set_config('request.jwt.claim.sub','bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',true);
do $$
begin
  if exists (select 1 from public.height_measurements) then
    raise exception 'Height measurement visible outside family';
  end if;
  perform public.save_height_measurement(child_id, measurement_id, date '2026-01-03', 63, 'lying', 2, true)
    from height_context;
  raise exception 'Outsider could remove a measurement';
exception when insufficient_privilege then null;
end;
$$;

select set_config('request.jwt.claim.sub','aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',true);
select public.save_height_measurement(child_id, measurement_id, date '2026-01-03', 63, 'lying', 2, true)
  from height_context;
select public.save_height_measurement(child_id, measurement_id, date '2026-01-03', 63, 'lying', 2, true)
  from height_context;
do $$
begin
  if exists (select 1 from public.height_measurements) then
    raise exception 'Removed measurement is still visible';
  end if;
end;
$$;
rollback;
