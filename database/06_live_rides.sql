begin;
alter table public.transport_requests
  add column if not exists submission_key uuid,
  add column if not exists pickup_label text,
  add column if not exists destination_label text;
create unique index if not exists requests_submission_key
  on public.transport_requests(passenger_id,submission_key);

-- Two different landmarks may share a listed pickup/destination anchor.
do $$
declare item record;
begin
  for item in select conname from pg_constraint
    where conrelid='public.transport_requests'::regclass and contype='c'
      and pg_get_expr(conbin,conrelid)='(pickup_place_id <> destination_place_id)'
  loop
    execute format('alter table public.transport_requests drop constraint %I',item.conname);
  end loop;
end $$;
alter table public.transport_requests drop constraint if exists requests_distinct_endpoints;
alter table public.transport_requests add constraint requests_distinct_endpoints check (
  pickup_place_id <> destination_place_id or
  (pickup_label is not null and destination_label is not null
   and lower(trim(pickup_label)) <> lower(trim(destination_label))));

create or replace function public.send_ride(form jsonb, submission uuid)
returns text language plpgsql security invoker set search_path='' as $$
declare
  start_id smallint; end_id smallint; code text;
  mode public.transport_modes%rowtype;
  seats int := (form->>'people')::int;
  extra int := (form->>'free_seats')::int;
begin
  select request_code into code from public.transport_requests
    where passenger_id=auth.uid() and submission_key=submission;
  if found then return code; end if;
  select * into strict mode from public.transport_modes where mode_name=form->>'mode';
  if submission is null or seats < 1 or extra < 0 or seats+extra > mode.seat_capacity
     or (not mode.is_per_passenger and extra <> 0) then
    raise exception 'Check vehicle capacity and seat counts.';
  end if;
  select place_id into start_id from public.places where name=form->>'pickup_anchor';
  select place_id into end_id from public.places where name=form->>'destination_anchor';
  if start_id is null or end_id is null then raise exception 'One of the selected places is missing from the database.'; end if;
  insert into public.transport_requests(passenger_id, submission_key, pickup_place_id,destination_place_id,
    pickup_label,destination_label,mode_name,people,free_seats,scheduled_at,note,fare_text,fare_total_nle,pay_currency,pay_amount,pay_rate_nle)
    values(auth.uid(),submission,start_id,end_id,form->>'pickup',form->>'destination',mode.mode_name,seats,extra,
      (form->>'scheduled_at')::timestamptz,form->>'note',form->>'fare_text',(form->>'total')::numeric,
      form->>'currency',(form->>'pay_amount')::numeric,(form->>'rate')::numeric)
    returning request_code into code;
  return code;
exception when unique_violation then
  select request_code into code from public.transport_requests where passenger_id=auth.uid() and submission_key=submission;
  if found then return code; end if;
  raise;
end $$;
grant insert(submission_key,pickup_label,destination_label) on public.transport_requests to authenticated;

create or replace function public.ride_board(board text)
returns table(id bigint, code text, pickup text, destination text, mode text, status text,
  seats int, free_seats int, fare text, scheduled_at timestamptz, note text, contact_name text)
language sql stable security definer set search_path='' as $$
  select r.request_id,r.request_code,coalesce(r.pickup_label,a.name),coalesce(r.destination_label,b.name),
    r.mode_name,r.status::text,r.people::int,r.free_seats::int,r.fare_text,r.scheduled_at,r.note,
    case when board='passenger' then assigned.full_name else passenger.full_name end
  from public.transport_requests r
  join public.profiles passenger on passenger.id=r.passenger_id
  left join public.profiles assigned on assigned.id=r.driver_id
  join public.places a on a.place_id=r.pickup_place_id
  join public.places b on b.place_id=r.destination_place_id
  join public.profiles me on me.id=auth.uid() and not me.is_suspended
  where (board='passenger' and me.role='passenger' and r.passenger_id=me.id)
     or (board='trips' and me.role='driver' and r.driver_id=me.id)
     or (board='incoming' and r.request_id in (select v.request_id from public.get_available_requests() v))
  order by r.created_at desc
$$;

create or replace function public.change_ride(ride bigint, action text)
returns text language plpgsql security definer set search_path='' as $$
declare r public.transport_requests%rowtype; new_status public.request_status;
begin
  select * into r from public.transport_requests where request_id=ride for update;
  if not found or not exists(select 1 from public.profiles where id=auth.uid() and not is_suspended) then
    raise exception 'Ride unavailable.';
  end if;
  if action in ('accept','decline') and exists(select 1 from public.get_available_requests() v where v.request_id=ride) then
    if action='decline' then
      insert into public.declined_drivers(request_id,driver_id) values(ride,auth.uid()) on conflict do nothing;
      return 'declined';
    end if;
    new_status:='awaiting_passenger'; r.driver_id:=auth.uid();
  elsif action='confirm' and r.passenger_id=auth.uid() and r.status='awaiting_passenger' then new_status:='confirmed';
  elsif action='cancel' and r.passenger_id=auth.uid() and r.status in ('pending','awaiting_passenger') then new_status:='cancelled';
  elsif action='complete' and r.driver_id=auth.uid() and r.status='confirmed' then new_status:='completed';
  else raise exception 'This ride has changed or the action is unavailable. Refresh the list.';
  end if;
  update public.transport_requests set status=new_status,driver_id=r.driver_id,
    completed_at=case when new_status='completed' then now() end where request_id=ride;
  return new_status::text;
end $$;
revoke all on function public.send_ride(jsonb,uuid),public.ride_board(text),public.change_ride(bigint,text) from public,anon;
grant execute on function public.send_ride(jsonb,uuid),public.ride_board(text),public.change_ride(bigint,text) to authenticated;
commit;
