begin;
alter table public.profiles enable row level security;
alter table public.drivers enable row level security;
alter table public.places enable row level security;
alter table public.fares enable row level security;
alter table public.fare_history enable row level security;
alter table public.driver_types enable row level security;
alter table public.transport_modes enable row level security;
alter table public.transport_requests enable row level security;
alter table public.payments enable row level security;
alter table public.notifications enable row level security;
alter table public.reviews enable row level security;
alter table public.user_reports enable row level security;
alter table public.fare_reports enable row level security;
alter table public.declined_drivers enable row level security;
alter table public.audit_logs enable row level security;

-- Install the profile trigger on a fresh project, preserving the existing trigger on a deployed project.
do $$ begin
 if not exists(select 1 from pg_trigger where tgrelid='auth.users'::regclass and tgfoid='public.handle_new_user()'::regprocedure and not tgisinternal) then
 create trigger salone_new_user after insert on auth.users for each row execute function public.handle_new_user();
 end if;
end $$;
-- Latest profile picture only. Reads are scoped to the owner or a visible driver.
create table if not exists public.profile_photos (
  owner_id uuid primary key references public.profiles on delete cascade,
  picture text not null check(length(picture) between 1 and 700000)
);
alter table public.profile_photos enable row level security;
revoke all on public.profile_photos from anon, authenticated;
create or replace function public.profile_photo(handle text) returns text
language sql stable security definer set search_path='' as $$
 select f.picture from public.profile_photos f join public.profiles p on p.id=f.owner_id
 where p.username=handle and not p.is_suspended and
 (p.id=auth.uid() or exists(select 1 from public.transport_requests r where r.passenger_id=p.id and r.driver_id=auth.uid() and r.status in ('awaiting_passenger','confirmed')) or exists(select 1 from public.drivers d where d.profile_id=p.id and d.is_verified))
$$;
create or replace function public.save_photo(picture_text text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if not exists(select 1 from public.profiles where id=auth.uid() and not is_suspended) then raise exception 'Sign in again.'; end if;
 if picture_text is null then delete from public.profile_photos where owner_id=auth.uid();
 else insert into public.profile_photos values(auth.uid(),picture_text)
 on conflict(owner_id) do update set picture=excluded.picture; end if;
end $$;

create or replace function public.driver_directory(handle text default null)
returns table(username text,full_name text,vehicle text,plate text,driver_type text,verified boolean,rating numeric, reviews jsonb)
language sql stable security definer set search_path='' as $$
 select p.username,p.full_name,d.vehicle_description,d.plate_number,d.driver_type,d.is_verified,
 (select round(avg(r.rating),1) from public.reviews r where r.driver_id=p.id),
 case when handle is null then '[]'::jsonb else coalesce((select jsonb_agg(jsonb_build_object('rating',r.rating,'comment',r.comment) order by r.created_at desc)
 from public.reviews r where r.driver_id=p.id),'[]'::jsonb) end
 from public.drivers d join public.profiles p on p.id=d.profile_id
 where not p.is_suspended and (d.is_verified or p.id=auth.uid()) and (handle is null or p.username=handle) order by p.full_name
$$;

alter table public.transport_requests add column if not exists started_at timestamptz;
-- Keep coordinates separate from the request audit snapshots. Remove them at trip end.
create table if not exists public.trip_positions (
 request_id bigint primary key references public.transport_requests on delete cascade,
 lat double precision not null check(lat between -90 and 90),
 lng double precision not null check(lng between -180 and 180), observed_at timestamptz not null
);
alter table public.trip_positions enable row level security;
revoke all on public.trip_positions from anon,authenticated;

create or replace function public.share_trip_position(ride bigint, latitude double precision, longitude double precision) returns void
language plpgsql security definer set search_path='' as $$
begin
 perform 1 from public.transport_requests r join public.profiles p on p.id=r.driver_id
 where r.request_id=ride and r.driver_id=auth.uid() and r.status='confirmed' and not p.is_suspended for update of r;
 if not found then raise exception 'Location sharing is available to the assigned driver during a confirmed ride.'; end if;
 insert into public.trip_positions values(ride,latitude,longitude,now()) on conflict(request_id)
 do update set lat=excluded.lat,lng=excluded.lng,observed_at=excluded.observed_at;
end $$;

create or replace function public.trip_board(board text) returns setof jsonb
language sql stable security definer set search_path='' as $$
 select to_jsonb(b)||jsonb_build_object('started_at',r.started_at,'driver_handle',d.username,
 'passenger_handle',case when auth.uid()=r.driver_id then p.username end,
 'expired',r.status='pending' and coalesce(r.scheduled_at,r.created_at+interval '1 hour')<=now(),
 'phone',case when r.status in ('confirmed','awaiting_passenger') and auth.uid() in (r.driver_id,r.passenger_id)
 then case when auth.uid()=r.driver_id then p.phone else d.phone end end,
 'lat',pos.lat,'lng',pos.lng,'observed_at',pos.observed_at,'amount',coalesce(pay.amount,r.pay_amount,r.fare_total_nle),
 'currency',r.pay_currency,'paid',pay.method,'payment_status',pay.status,'paid_at',pay.paid_at)
 from public.ride_board(board) b join public.transport_requests r on r.request_id=b.id
 join public.profiles p on p.id=r.passenger_id left join public.profiles d on d.id=r.driver_id
 left join public.trip_positions pos on pos.request_id=r.request_id and r.status='confirmed'
 left join public.payments pay on pay.request_id=r.request_id
 where board<>'incoming' or coalesce(r.scheduled_at,r.created_at+interval '1 hour')>now()
 order by r.created_at desc
$$;

create or replace function public.trip_transition_guard() returns trigger
language plpgsql set search_path='' as $$
begin
 if old.status='pending' and new.status='awaiting_passenger' and coalesce(old.scheduled_at,old.created_at+interval '1 hour')<=now()
 then raise exception 'The pickup window has expired.'; end if;
 if new.status='completed' and old.status<>'completed' and new.started_at is null then raise exception 'Start this trip before completing it.'; end if;
 return new;
end $$;
drop trigger if exists trip_transition_guard on public.transport_requests;
create trigger trip_transition_guard before update on public.transport_requests for each row execute function public.trip_transition_guard();

create or replace function public.start_trip(ride bigint) returns void language plpgsql security definer set search_path='' as $$
begin
 update public.transport_requests r set started_at=now() where r.request_id=ride and r.driver_id=auth.uid()
 and r.status='confirmed' and r.started_at is null and exists(select 1 from public.profiles where id=auth.uid() and not is_suspended);
 if not found then raise exception 'This trip is unavailable or has already started.'; end if;
end $$;

create or replace function public.trip_alert() returns trigger language plpgsql security definer set search_path='' as $$
declare recipient uuid; body text;
begin
 if tg_op='INSERT' then
 insert into public.notifications(recipient_id,message,request_id)
 select d.profile_id,'New '||new.mode_name||' request · '||new.request_code,new.request_id
 from public.drivers d join public.profiles p on p.id=d.profile_id join public.transport_modes m on m.driver_type=d.driver_type
 where m.mode_name=new.mode_name and d.is_verified and not p.is_suspended;
 return new;
 end if;
 if new.status is distinct from old.status then
 case new.status when 'awaiting_passenger' then recipient:=new.passenger_id; body:='Driver accepted';
 when 'confirmed' then recipient:=new.driver_id; body:='Passenger confirmed';
 when 'completed' then recipient:=new.passenger_id; body:='Trip completed. Payment and review are available';
 when 'cancelled' then recipient:=new.driver_id; body:='Passenger cancelled';
 else return new; end case;
 elsif old.started_at is null and new.started_at is not null then recipient:=new.passenger_id; body:='Trip started';
 else return new; end if;
 if recipient is not null then insert into public.notifications(recipient_id,message,request_id)
 values(recipient,body||' · '||new.request_code,new.request_id); end if;
 if new.status in ('completed','cancelled') then delete from public.trip_positions where request_id=new.request_id; end if;
 return new;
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
drop trigger if exists send_trip_alert on public.transport_requests;
create trigger send_trip_alert after insert or update on public.transport_requests for each row execute function public.trip_alert();

create or replace function public.trip_inbox() returns setof public.notifications language sql stable security definer set search_path='' as $$
 select n.* from public.notifications n where n.recipient_id=auth.uid()
 and (n.message not like 'New % request · REQ-%' or exists(select 1 from public.trip_board('incoming') b where (b->>'id')::bigint=n.request_id))
 order by n.notification_id desc limit 100
$$;
create or replace function public.record_trip_payment(ride bigint, choice text, agreed numeric default null) returns void language plpgsql security definer set search_path='' as $$
declare r public.transport_requests%rowtype;
begin
 select * into strict r from public.transport_requests where request_id=ride and passenger_id=auth.uid() and status='completed'
 and exists(select 1 from public.profiles where id=auth.uid() and not is_suspended) for update;
 if r.pay_amount is null and r.fare_total_nle is null and (agreed is null or agreed <= 0) then raise exception 'Enter the fare agreed with the driver.'; end if;
 if choice not in ('Cash to driver','Mobile money (demo)','Card (demo)') then raise exception 'Unsupported payment method.'; end if;
 insert into public.payments(request_id,method,currency,amount,status)
 values(ride,choice,r.pay_currency,coalesce(r.pay_amount,r.fare_total_nle,agreed),
   case when choice in ('Cash to driver','Mobile money (demo)') then 'reported; awaiting driver confirmation' else 'demo only; not charged' end)
 on conflict(request_id) do nothing;
end $$;

-- External payments require the assigned driver to confirm receipt. This RPC
-- is idempotent and only changes a passenger-reported payment once.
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

create or replace function public.published_fares() returns table(id bigint,mode text,origin text,destination text,amount numeric,kind text,source text)
language sql stable security definer set search_path='' as $$
 select f.fare_id,f.mode_name,coalesce(a.name,'*'),coalesce(b.name,'*'),f.amount_nle,f.fare_type,f.source
 from public.fares f left join public.places a on a.place_id=f.from_place_id left join public.places b on b.place_id=f.to_place_id order by f.fare_id
$$;
create or replace function public.edit_published_fare(target bigint,mode text,origin text,destination text,amount numeric,remove_row boolean)
returns void language plpgsql security definer set search_path='' as $$
declare a smallint; b smallint;
begin
 if not exists(select 1 from public.profiles where id=auth.uid() and role='administrator' and not is_suspended) then raise exception 'Administrator access required.'; end if;
 if origin <> '*' then select place_id into strict a from public.places where name=origin; select place_id into strict b from public.places where name=destination; end if;
 if remove_row then delete from public.fares where fare_id=target and not is_flat;
 elsif target is null then insert into public.fares(mode_name,from_place_id,to_place_id,amount_nle,fare_type,source,updated_by)
 select mode,a,b,amount,case when m.is_per_passenger then 'Per passenger' else 'Whole vehicle' end,'Administrator update',auth.uid() from public.transport_modes m where m.mode_name=mode;
 else update public.fares set from_place_id=a,to_place_id=b,amount_nle=amount,updated_by=auth.uid(),updated_at=now(),source='Administrator update' where fare_id=target;
 end if;
 if not found then raise exception 'Fare has changed. Reopen the price list.'; end if;
 insert into public.audit_logs(actor_id,action,table_name,record_id,details) values(auth.uid(),case when remove_row then 'DELETE' when target is null then 'INSERT' else 'UPDATE' end,'fares',target::text,jsonb_build_object('mode',mode,'from',origin,'to',destination,'amount',amount));
end $$;
revoke all on function public.published_fares() from public;
grant execute on function public.published_fares() to anon, authenticated;
revoke all on function public.profile_photo(text),public.save_photo(text),public.driver_directory(text),public.trip_board(text),public.trip_inbox(),public.start_trip(bigint),public.record_trip_payment(bigint,text,numeric),public.confirm_trip_payment(bigint),public.share_trip_position(bigint,double precision,double precision),public.edit_published_fare(bigint,text,text,text,numeric,boolean) from public,anon;
grant execute on function public.profile_photo(text),public.save_photo(text),public.driver_directory(text),public.trip_board(text),public.trip_inbox(),public.start_trip(bigint),public.record_trip_payment(bigint,text,numeric),public.confirm_trip_payment(bigint),public.share_trip_position(bigint,double precision,double precision),public.edit_published_fare(bigint,text,text,text,numeric,boolean) to authenticated;
create or replace function public.live_reports() returns table(id bigint,origin text,destination text,mode text,amount numeric,note text,status text,response text)
language sql stable security invoker set search_path='' as $$
 select r.report_id,a.name,b.name,r.mode_name,r.reported_amount_nle,r.note,r.status::text,r.admin_response
 from public.fare_reports r join public.places a on a.place_id=r.pickup_place_id join public.places b on b.place_id=r.destination_place_id
 where r.passenger_id=auth.uid() or exists(select 1 from public.profiles p where p.id=auth.uid() and p.role='administrator' and not p.is_suspended)
 order by r.created_at desc
$$;
create or replace function public.answer_report(report bigint,response text) returns void language plpgsql security definer set search_path='' as $$
declare owner_id uuid;
begin
 if not exists(select 1 from public.profiles where id=auth.uid() and role='administrator' and not is_suspended) then raise exception 'Administrator access required.'; end if;
 if coalesce(length(trim(response)),0) not between 1 and 500 then raise exception 'Enter a response up to 500 characters.'; end if;
 update public.fare_reports set status='closed',admin_response=trim(response),reviewed_by=auth.uid() where report_id=report and status<>'closed' returning passenger_id into strict owner_id;
 insert into public.notifications(recipient_id,message) values(owner_id,'Fare report #'||report||': '||trim(response));
end $$;

create or replace function public.admin_overview() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if not exists(select 1 from public.profiles where id=auth.uid() and role='administrator' and not is_suspended) then raise exception 'Administrator access required.'; end if;
 return jsonb_build_object('Passengers',(select count(*) from public.profiles where role='passenger'),
 'Drivers awaiting approval',(select count(*) from public.drivers where not is_verified),
 'Verified drivers',(select count(*) from public.drivers where is_verified),
 'Total rides',(select count(*) from public.transport_requests),
 'Completed rides',(select count(*) from public.transport_requests where status='completed'),
 'Open fare reports',(select count(*) from public.fare_reports where status<>'closed'));
end $$;
revoke all on function public.admin_overview(),public.live_reports(),public.answer_report(bigint,text) from public,anon;
grant execute on function public.admin_overview(),public.live_reports(),public.answer_report(bigint,text) to authenticated;
create or replace function public.driver_verified_notice() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.notifications(recipient_id,message) values(new.profile_id,'Your driver account is verified. Matching requests are available.');
 insert into public.notifications(recipient_id,message,request_id)
 select new.profile_id,'New '||r.mode_name||' request · '||r.request_code,r.request_id
 from public.transport_requests r join public.transport_modes m on m.mode_name=r.mode_name
 where m.driver_type=new.driver_type and r.status='pending'
 and coalesce(r.scheduled_at,r.created_at+interval '1 hour')>now()
 and not exists(select 1 from public.notifications n where n.recipient_id=new.profile_id and n.request_id=r.request_id);
 insert into public.audit_logs(actor_id,action,table_name,record_id) values(auth.uid(),'VERIFY','drivers',new.profile_id::text);
 return new;
end $$;
drop trigger if exists driver_verified_notice on public.drivers;
create trigger driver_verified_notice after update of is_verified on public.drivers for each row when(new.is_verified and not old.is_verified) execute function public.driver_verified_notice();
-- Existing open matching rides should be discoverable immediately after upgrade.
insert into public.notifications(recipient_id,message,request_id)
 select d.profile_id,'New '||r.mode_name||' request · '||r.request_code,r.request_id
 from public.transport_requests r join public.transport_modes m on m.mode_name=r.mode_name
 join public.drivers d on d.driver_type=m.driver_type and d.is_verified
 join public.profiles p on p.id=d.profile_id and not p.is_suspended
 where r.status='pending' and coalesce(r.scheduled_at,r.created_at+interval '1 hour')>now()
 and not exists(select 1 from public.notifications n where n.recipient_id=d.profile_id and n.request_id=r.request_id);
-- Lock the published price into the ride at submission. A quote already shown on
-- another device can become stale while the passenger is filling in the form.
create or replace function public.check_published_quote() returns trigger
language plpgsql security definer set search_path='' as $$
declare a public.places%rowtype; b public.places%rowtype; price numeric; per_seat boolean; expected numeric;
begin
 select * into a from public.places where place_id=new.pickup_place_id;
 select * into b from public.places where place_id=new.destination_place_id;
 if coalesce(new.pickup_label,a.name)<>a.name or coalesce(new.destination_label,b.name)<>b.name then return new; end if;
 select f.amount_nle,m.is_per_passenger into price,per_seat from public.fares f join public.transport_modes m using(mode_name)
 where f.mode_name=new.mode_name and (
 (not f.is_flat and least(f.from_place_id,f.to_place_id)=least(a.place_id,b.place_id) and greatest(f.from_place_id,f.to_place_id)=greatest(a.place_id,b.place_id))
 or (f.is_flat and a.area='City' and b.area='City')) order by f.is_flat limit 1;
 if found then
 expected:=price*case when per_seat then new.people+new.free_seats else 1 end;
 if new.fare_total_nle is distinct from expected then raise exception 'The published fare changed. Review the updated quote and send again.'; end if;
 end if;
 return new;
end $$;
drop trigger if exists check_published_quote on public.transport_requests;
create trigger check_published_quote before insert on public.transport_requests for each row execute function public.check_published_quote();
commit;
