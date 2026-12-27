begin;
create table if not exists airtrol_private.google_profiles(
  subject text primary key, email text not null, display_name text not null
);
create table if not exists airtrol_private.mobile_sessions(
  digest text primary key, subject text not null references airtrol_private.google_profiles(subject) on delete cascade,
  expires timestamptz not null default now()+interval '30 days'
);
create index if not exists mobile_session_expiry on airtrol_private.mobile_sessions(expires);
alter table airtrol_private.google_profiles enable row level security;
alter table airtrol_private.mobile_sessions enable row level security;
revoke all on airtrol_private.google_profiles, airtrol_private.mobile_sessions from public, authenticated;
-- Keep the same backup and single-use invite validation as the Data API.
-- Only the mobile service selects the owner from a verified Google subject.
create or replace function airtrol_private.mobile_library(uid text, action text, payload jsonb default null, invitation uuid default null)
returns jsonb language plpgsql security invoker set search_path = pg_catalog as $$
declare result jsonb; ticket uuid;
begin
 if uid is null or uid !~ '^google:[0-9]{1,64}$' then raise exception 'Sign in required'; end if;
 if action in ('save','share') then
   if payload is null or jsonb_typeof(payload)<>'object' or octet_length(payload::text)>500000
    or jsonb_path_exists(payload,'$.**.key') or jsonb_path_exists(payload,'$.**.address')
    or jsonb_path_exists(payload,'$.**.entity') then raise exception 'Invalid remote data'; end if;
 end if;
 if action='save' then
   insert into airtrol_private.backups(owner_id,body) values(uid,payload)
   on conflict(owner_id) do update set body=excluded.body,updated_at=now();
 elsif action='restore' then
   select body into result from airtrol_private.backups where owner_id=uid;
   return coalesce(result,'{}'::jsonb);
 elsif action='share' then
   delete from airtrol_private.invites where expires<=now();
   if (select count(*) from airtrol_private.invites where owner_id=uid)>=20 then raise exception 'Invite limit reached';end if;
   insert into airtrol_private.invites(owner_id,body) values(uid,payload) returning code into ticket;
   return jsonb_build_object('code',ticket);
 elsif action='join' then
   delete from airtrol_private.invites where code=invitation and expires>now() and owner_id<>uid returning body into result;
   if result is null then raise exception 'Invalid invitation'; end if;
   return result;
 elsif action='clear' then
   delete from airtrol_private.backups where owner_id=uid;
   delete from airtrol_private.invites where owner_id=uid;
 else raise exception 'Unknown action';
 end if;
 return jsonb_build_object('ok',true);
end;
$$;

revoke all on function airtrol_private.mobile_library(text,text,jsonb,uuid) from public, authenticated;
commit;
