-- Apply once after 07_trip_services.sql. Safe to re-run. No historical rows removed.
begin;
alter table public.payments drop constraint if exists payments_method_check;
alter table public.payments add constraint payments_method_check check
 (method in ('Cash to driver','Mobile money (demo)','Card (demo)','Orange Money','Afrimoney'));
alter table public.payments add column if not exists confirmed_at timestamptz;

create or replace function public.record_trip_payment(ride bigint, choice text, agreed numeric default null)
returns void language plpgsql security definer set search_path='' as $$
declare r public.transport_requests%rowtype; total numeric; new_id bigint;
begin
 select * into strict r from public.transport_requests where request_id=ride and passenger_id=auth.uid()
 and status='completed' and exists(select 1 from public.profiles where id=auth.uid() and not is_suspended) for update;
 if choice is null or choice not in ('Cash to driver','Orange Money','Afrimoney') then
   raise exception 'Choose cash or an external wallet. Update older versions of the app.'; end if;
 total:=coalesce(r.pay_amount,case when r.pay_currency='NLe' then r.fare_total_nle end,agreed);
 if total is null or total::text in ('NaN','Infinity','-Infinity') or round(total,2)<=0 then raise exception 'A positive trip fare is required.'; end if;
 insert into public.payments(request_id,method,currency,amount,status) values
 (ride,choice,r.pay_currency,total,'reported; awaiting driver confirmation')
 on conflict(request_id) do nothing returning payment_id into new_id;
 if new_id is not null then
   insert into public.notifications(recipient_id,message,request_id) values
   (r.driver_id,'Payment reported. Confirm receipt · '||r.request_code,ride),
   (r.passenger_id,'Payment recorded; awaiting driver confirmation · '||r.request_code,ride);
 elsif not exists(select 1 from public.payments where request_id=ride and method=choice and amount=round(total,2)) then
   raise exception 'A different payment is already recorded. Refresh this trip.'; end if;
end $$;
create or replace function public.confirm_trip_payment(ride bigint) returns void language plpgsql security definer set search_path='' as $$
declare current_payment_status text;
begin
 select p.status into strict current_payment_status
 from public.transport_requests r join public.payments p on p.request_id=r.request_id
 where r.request_id=ride and r.driver_id=auth.uid() and r.status='completed'
 and exists(select 1 from public.profiles where id=auth.uid() and role='driver' and not is_suspended)
 for update of r,p;
 if current_payment_status='confirmed' then return; end if;
 if current_payment_status<>'reported; awaiting driver confirmation' then raise exception 'This payment cannot be confirmed.'; end if;
 update public.payments set status='confirmed' where request_id=ride and status='reported; awaiting driver confirmation';
end $$;

create or replace function public.payment_status_alert() returns trigger language plpgsql security definer set search_path='' as $$
declare passenger uuid;
begin
 if new.status='confirmed' and old.status is distinct from new.status then
   select r.passenger_id into strict passenger from public.transport_requests r where r.request_id=new.request_id;
   insert into public.notifications(recipient_id,message,request_id)
   values(passenger,'Payment confirmed by your driver · REQ-'||new.request_id,new.request_id);
 end if;
 return new;
end $$;
drop trigger if exists payment_status_alert on public.payments;
create trigger payment_status_alert after update of status on public.payments for each row execute function public.payment_status_alert();
revoke all on function public.confirm_trip_payment(bigint) from public,anon;
grant execute on function public.confirm_trip_payment(bigint) to authenticated;
create or replace function public.stamp_payment_confirmation() returns trigger language plpgsql set search_path='' as $$
begin
 if new.status='confirmed' and old.status is distinct from new.status then new.confirmed_at:=now(); end if;
 return new;
end $$;
drop trigger if exists stamp_payment_confirmation on public.payments;
create trigger stamp_payment_confirmation before update of status on public.payments for each row execute function public.stamp_payment_confirmation();

-- One short-lived foreground fix per participant. No client table access.
create table if not exists public.journey_fixes(
 request_id bigint references public.transport_requests on delete cascade,
 owner_id uuid references public.profiles on delete cascade,
 lat double precision not null check(lat between -90 and 90),
 lng double precision not null check(lng between -180 and 180),
 observed_at timestamptz not null default now(),primary key(request_id,owner_id));
alter table public.journey_fixes enable row level security;
revoke all on public.journey_fixes from public,anon,authenticated;
create or replace function public.publish_journey_fix(ride bigint, latitude double precision, longitude double precision)
returns void language plpgsql security definer set search_path='' as $$
begin
 perform 1 from public.transport_requests r join public.profiles p on p.id=r.passenger_id
 join public.profiles d on d.id=r.driver_id where r.request_id=ride and auth.uid() in (r.passenger_id,r.driver_id)
 and r.status in ('awaiting_passenger','confirmed') and not p.is_suspended and not d.is_suspended for update of r;
 if not found then raise exception 'Sharing requires an active assigned trip.'; end if;
 delete from public.journey_fixes where observed_at < now()-interval '45 seconds';
 insert into public.journey_fixes values(ride,auth.uid(),latitude,longitude,now())
 on conflict(request_id,owner_id) do update set lat=excluded.lat,lng=excluded.lng,observed_at=now();
end $$;
create or replace function public.withdraw_journey_fix(ride bigint) returns void language sql security definer set search_path='' as $$
 delete from public.journey_fixes where request_id=ride and owner_id=auth.uid()
$$;
create or replace function public.clear_journey_fixes() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.status in ('completed','cancelled') or new.driver_id is distinct from old.driver_id then
 delete from public.journey_fixes where request_id=new.request_id; end if; return new;
end $$;
drop trigger if exists clear_journey_fixes on public.transport_requests;
create trigger clear_journey_fixes after update of status,driver_id on public.transport_requests for each row execute function public.clear_journey_fixes();

create or replace function public.set_driver_access(driver uuid, suspend boolean, reason text)
returns void language plpgsql security definer set search_path='' as $$
declare previous public.profiles%rowtype;
begin
 if not public.is_active_admin() then raise exception 'Administrator access required.'; end if;
 if suspend is null or (suspend and coalesce(length(trim(reason)),0) not between 3 and 300) then raise exception 'Give a reason (3–300 characters).'; end if;
 select * into strict previous from public.profiles where id=driver and role='driver' for update;
 if previous.is_suspended=suspend then return; end if;
 update public.profiles set is_suspended=suspend,suspend_reason=case when suspend then trim(reason) end where id=driver;
 if suspend then delete from public.journey_fixes where request_id in (select request_id from public.transport_requests where driver_id=driver); end if;
 insert into public.audit_logs(actor_id,action,table_name,record_id,details)
 values(auth.uid(),case when suspend then 'SUSPEND' else 'REINSTATE' end,'profiles',driver::text,
 jsonb_build_object('old_values',jsonb_build_object('is_suspended',previous.is_suspended,'reason',previous.suspend_reason),
 'new_values',jsonb_build_object('is_suspended',suspend,'reason',case when suspend then trim(reason) end)));
 insert into public.notifications(recipient_id,message) values(driver,case when suspend then 'Driver access suspended: '||trim(reason) else 'Driver access restored' end);
end $$;
create or replace function public.audit_payment_change() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.audit_logs(actor_id,action,table_name,record_id,details) values
 (auth.uid(),tg_op,'payments',new.payment_id::text,jsonb_build_object('old_values',case when tg_op='UPDATE' then to_jsonb(old) end,'new_values',to_jsonb(new)));
 return new;
end $$;
drop trigger if exists audit_payment_change on public.payments;
create trigger audit_payment_change after insert or update of status on public.payments for each row execute function public.audit_payment_change();
create or replace function public.trip_board(board text) returns setof jsonb
language sql stable security definer set search_path='' as $$
 select to_jsonb(b)||jsonb_build_object('started_at',r.started_at,'driver_handle',d.username,
 'passenger_handle',case when auth.uid()=r.driver_id then p.username end,
 'expired',r.status='pending' and coalesce(r.scheduled_at,r.created_at+interval '1 hour')<=now(),
 'phone',case when r.status in ('confirmed','awaiting_passenger') and auth.uid() in (r.driver_id,r.passenger_id)
 then case when auth.uid()=r.driver_id then p.phone else d.phone end end,
 'lat',pos.lat,'lng',pos.lng,'observed_at',pos.observed_at,
 'receipt_id',pay.payment_id,'confirmed_at',pay.confirmed_at,'passenger_name',case when auth.uid() in (r.driver_id,r.passenger_id) then p.full_name end,'amount',coalesce(pay.amount,r.pay_amount,case when r.pay_currency='NLe' then r.fare_total_nle end),
 'currency',r.pay_currency,'paid',pay.method,'payment_status',pay.status,'paid_at',pay.paid_at)
 from public.ride_board(board) b join public.transport_requests r on r.request_id=b.id
 join public.profiles p on p.id=r.passenger_id left join public.profiles d on d.id=r.driver_id
 left join public.journey_fixes pos on pos.request_id=r.request_id and r.status in ('awaiting_passenger','confirmed')
 and not p.is_suspended and not d.is_suspended and pos.observed_at>now()-interval '45 seconds'
 and pos.owner_id=case when auth.uid()=r.driver_id then r.passenger_id when auth.uid()=r.passenger_id then r.driver_id end
 left join public.payments pay on pay.request_id=r.request_id
 where board<>'incoming' or coalesce(r.scheduled_at,r.created_at+interval '1 hour')>now()
 order by r.created_at desc
$$;

revoke all on function public.publish_journey_fix(bigint,double precision,double precision), public.withdraw_journey_fix(bigint), public.set_driver_access(uuid,boolean,text) from public,anon;
grant execute on function public.publish_journey_fix(bigint,double precision,double precision), public.withdraw_journey_fix(bigint), public.set_driver_access(uuid,boolean,text) to authenticated;
-- Realtime evaluates SELECT policies for each subscriber. The other party
-- sees only fresh fixes for rides they currently share with an active account.
create or replace function public.can_watch_journey(ride bigint, owner uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.transport_requests r
 join public.profiles p on p.id=r.passenger_id and not p.is_suspended
 join public.profiles d on d.id=r.driver_id and not d.is_suspended
 where r.request_id=ride and r.status in ('awaiting_passenger','confirmed')
 and auth.uid() in (r.passenger_id,r.driver_id) and owner in (r.passenger_id,r.driver_id))
$$;
revoke all on function public.can_watch_journey(bigint,uuid) from public,anon;
grant execute on function public.can_watch_journey(bigint,uuid) to authenticated;
drop policy if exists participant_fresh_fix on public.journey_fixes;
create policy participant_fresh_fix on public.journey_fixes for select to authenticated using
 (observed_at>now()-interval '45 seconds' and public.can_watch_journey(request_id,owner_id));
grant select on public.journey_fixes to authenticated;
do $$ begin
 if exists(select 1 from pg_publication where pubname='supabase_realtime' and not puballtables) then
   if not exists(select from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='journey_fixes') then
     alter publication supabase_realtime add table public.journey_fixes;
   end if;
 end if;
end $$;
notify pgrst,'reload schema';
commit;
