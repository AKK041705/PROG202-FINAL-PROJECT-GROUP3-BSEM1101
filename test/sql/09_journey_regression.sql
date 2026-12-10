-- Local disposable database only. Fixtures assume empty ride/payment tables and seeded places and modes.
begin;
insert into auth.users(id,raw_user_meta_data)
select ('00000000-0000-0000-0000-00000000000'||i)::uuid,
jsonb_build_object('username','person'||i,'full_name','Person '||i,'phone','+2327700000'||i)
from generate_series(1,4) i;
update profiles set role='driver' where username='person2';
update profiles set role='administrator' where username='person3';
insert into drivers(profile_id,driver_type,vehicle_description,plate_number,is_verified,verified_by,verified_at)
select id,'Kekeh','Test vehicle','TEST-123',true,(select id from profiles where username='person3'),now() from profiles where username='person2';
insert into transport_requests(passenger_id,driver_id,pickup_place_id,destination_place_id,pickup_label,mode_name,people,free_seats,status,pay_amount)
select p.id,d.id,1,2,'Test pickup','Kekeh',2,0,'awaiting_passenger',36 from profiles p,profiles d where p.username='person1' and d.username='person2';
set local role authenticated;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);
select publish_journey_fix(1,8.4,-13.2);
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',true);
do $$ begin assert (select b->>'lat'='8.4' from trip_board('trips') b); end $$;
select publish_journey_fix(1,8.5,-13.1);
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000004',true);
do $$ begin
assert not exists (select from trip_board('passenger'));
assert not exists (select from journey_fixes);
assert not exists (select from audit_logs);
begin perform publish_journey_fix(1,1,2); raise exception 'unexpected success' using errcode='XX000'; exception when raise_exception then null; end;
begin perform set_driver_access('00000000-0000-0000-0000-000000000002',true,'invalid'); raise exception 'unexpected success' using errcode='XX000'; exception when raise_exception then null; end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);
do $$ begin assert (select b->>'lat'='8.5' from trip_board('passenger') b); end $$;
select withdraw_journey_fix(1);
do $$ begin assert not exists (select from journey_fixes where owner_id=auth.uid()); end $$;
select change_ride(1,'confirm');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',true);
select start_trip(1); select change_ride(1,'complete');
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);
select record_trip_payment(1,'Orange Money',null); select record_trip_payment(1,'Orange Money',null);
do $$ begin
assert (select count(*)=1 from public.payments);
assert (select b->>'lat' is null from trip_board('passenger') b);
begin perform confirm_trip_payment(1); raise exception 'unexpected success' using errcode='XX000'; exception when no_data_found then null; end;
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',true);
select confirm_trip_payment(1); select confirm_trip_payment(1);
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000001',true);
do $$ begin assert (select count(*)=1 from trip_inbox() where message like 'Payment confirmed%');
assert (select b->>'payment_status'='confirmed' and b->>'confirmed_at' is not null and (b->>'amount')::numeric=36 from trip_board('passenger') b);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',true);
select set_driver_access('00000000-0000-0000-0000-000000000002',true,'Presentation test');
do $$ begin assert (select is_suspended from profiles where username='person2');
assert (select count(*)=2 from audit_logs where table_name='payments');
assert exists(select from audit_logs where actor_id=auth.uid() and action='SUSPEND' and details->'new_values'->>'is_suspended'='true');
assert (select count(*)=1 from payments);
end $$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000002',true);
do $$ begin assert not exists(select from trip_board('trips'));end $$;
select set_config('request.jwt.claim.sub','00000000-0000-0000-0000-000000000003',true);
select set_driver_access('00000000-0000-0000-0000-000000000002',false,'');
do $$ begin assert (select not is_suspended from profiles where username='person2'); end $$;
rollback;
