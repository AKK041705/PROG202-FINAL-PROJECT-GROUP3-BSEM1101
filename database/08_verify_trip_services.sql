-- Read-only checks for the project owner in Supabase SQL Editor after migration 07.
select t.relname as app_table, t.relrowsecurity as row_security_enabled
from pg_class t join pg_namespace s on s.oid=t.relnamespace
where s.nspname='public' and t.relname in ('profiles','transport_requests','payments','notifications','reviews','fares','audit_logs','profile_photos','trip_positions')
order by 1;
select tablename,policyname,cmd from pg_policies where schemaname='public' and tablename in
 ('profiles','transport_requests','reviews','notifications','audit_logs') order by tablename,cmd;
select p.proname as operation, pg_get_function_identity_arguments(p.oid) as arguments,
 has_function_privilege('anon',p.oid,'EXECUTE') as guest_access,
 has_function_privilege('authenticated',p.oid,'EXECUTE') as signed_in_access
from pg_proc p join pg_namespace s on s.oid=p.pronamespace
where s.nspname='public' and p.proname in ('trip_board','trip_inbox','published_fares','edit_published_fare','record_trip_payment','confirm_trip_payment','admin_overview')
order by 1;
select trigger_name,event_object_table,event_manipulation from information_schema.triggers
where trigger_name in ('audit_transport_request_changes','send_trip_alert','driver_verified_notice','check_published_quote')
order by 1,3;
select action, table_name, record_id,created_at from public.audit_logs order by log_id desc limit 20;
