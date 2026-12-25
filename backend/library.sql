-- Only authenticated RPCs have access. Share codes transfer one remote once.
create schema if not exists airtrol_private;
revoke all on schema airtrol_private from public, authenticated;
create table if not exists airtrol_private.backups(
  owner_id text primary key, body jsonb not null, updated_at timestamptz default now()
);
create table if not exists airtrol_private.invites(
  code uuid primary key default gen_random_uuid(), owner_id text not null,
  body jsonb not null, expires timestamptz not null default now()+interval '1 day'
);
alter table airtrol_private.backups enable row level security;
alter table airtrol_private.invites enable row level security;

create or replace function public.airtrol_library(action text, payload jsonb default null, invitation uuid default null)
returns jsonb language plpgsql security definer set search_path = pg_catalog as $$
declare uid text := auth.user_id(); result jsonb; ticket uuid;
begin
 if nullif(uid,'') is null then raise exception 'Sign in required'; end if;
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
revoke all on function public.airtrol_library(text,jsonb,uuid) from public;
grant execute on function public.airtrol_library(text,jsonb,uuid) to authenticated;
notify pgrst,'reload schema';
