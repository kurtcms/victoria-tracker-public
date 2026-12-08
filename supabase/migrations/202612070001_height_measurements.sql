begin;

create table public.height_measurements (
  id uuid primary key,
  child_id uuid not null references public.children(id) on delete cascade,
  measured_on date not null,
  centimetres numeric not null check (
    centimetres > 0 and centimetres <= 300 and centimetres = round(centimetres, 2)
  ),
  position text not null check (position in ('lying', 'standing')),
  revision integer not null default 1,
  voided boolean not null default false
);

create index height_measurements_child_date
  on public.height_measurements(child_id, measured_on, id) where not voided;

alter table public.height_measurements enable row level security;
revoke all on public.height_measurements from public, anon, authenticated;
grant select on public.height_measurements to authenticated;
create policy height_measurements_read on public.height_measurements for select to authenticated
  using (not voided and exists (
    select 1 from public.children c
    where c.id = child_id and private.is_family_member(c.family_id)
  ));

create function public.save_height_measurement(
  p_child_id uuid, p_id uuid, p_measured_on date, p_centimetres numeric,
  p_position text, p_expected_revision integer, p_void boolean
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  existing public.height_measurements;
begin
  if not exists (
    select 1 from public.children c
    where c.id = p_child_id and c.archived_at is null
      and private.is_family_member(c.family_id)
    for share
  ) then
    raise exception 'Baby is unavailable' using errcode = '42501';
  end if;

  if p_expected_revision is null then
    if p_void is distinct from false then
      raise exception 'A new measurement must be active' using errcode = '22023';
    end if;
    insert into public.height_measurements (id, child_id, measured_on, centimetres, position)
      values (p_id, p_child_id, p_measured_on, p_centimetres, p_position)
      on conflict (id) do nothing;
    if found then return; end if;
  else
    update public.height_measurements
    set measured_on = p_measured_on, centimetres = p_centimetres, position = p_position,
        revision = revision + 1, voided = p_void
    where id = p_id and child_id = p_child_id and not voided and revision = p_expected_revision;
    if found then return; end if;
  end if;

  -- An identical retry may arrive after the transaction already committed.
  select * into existing from public.height_measurements
    where id = p_id and child_id = p_child_id;
  if found and existing.revision = coalesce(p_expected_revision, 0) + 1
    and existing.measured_on = p_measured_on and existing.centimetres = p_centimetres
    and existing.position = p_position and existing.voided = p_void then
    return;
  end if;
  raise exception 'Measurement changed. Reload it before trying again.' using errcode = '22023';
end;
$$;

revoke all on function public.save_height_measurement(uuid,uuid,date,numeric,text,integer,boolean)
  from public, anon, authenticated;
grant execute on function public.save_height_measurement(uuid,uuid,date,numeric,text,integer,boolean)
  to authenticated;

commit;
