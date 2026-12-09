begin;

-- Finish a driver application as part of the existing profile creation transaction.
create or replace function public.finish_driver_application()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  details jsonb;
begin
  select raw_user_meta_data into details from auth.users where id = new.id;
  if new.role <> 'passenger' or (details ->> 'apply_as_driver') is distinct from 'true' then
    return new;
  end if;

  insert into public.drivers (profile_id, driver_type, vehicle_description, plate_number)
  values (new.id, details ->> 'driver_type', trim(details ->> 'vehicle_description'),
          upper(trim(details ->> 'plate_number')));
  update public.profiles set role = 'driver' where id = new.id;
  return new;
end;
$$;
revoke all on function public.finish_driver_application() from public, anon, authenticated;
drop trigger if exists finish_driver_application on public.profiles;
create trigger finish_driver_application after insert on public.profiles
for each row execute function public.finish_driver_application();

create or replace function public.approve_driver_application(driver_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.profiles where id = auth.uid()
                 and role = 'administrator' and not is_suspended) then
    raise exception 'Administrator access required' using errcode = '42501';
  end if;
  if not exists (select 1 from public.drivers d join public.profiles p on p.id = d.profile_id
                 where p.id = driver_id and p.role = 'driver' and not p.is_suspended
                 for update of d, p) then
    raise exception 'Active driver application not found';
  end if;
  update public.drivers set is_verified = true, verified_by = auth.uid(), verified_at = now()
  where profile_id = driver_id and not is_verified;
end;
$$;
revoke all on function public.approve_driver_application(uuid) from public, anon, authenticated;
grant execute on function public.approve_driver_application(uuid) to authenticated;
commit;
