-- No individual event rows, user identifiers or free-form input.
create table if not exists airtrol_private.compatibility (
  kind text not null, brand text not null,
  route text not null check (route in ('Phone','Hub')),
  result text not null check (result in ('Worked','No match')),
  reports bigint not null default 1,
  primary key(kind,brand,route,result)
);
alter table airtrol_private.compatibility enable row level security;
revoke all on airtrol_private.compatibility from public, anonymous, authenticated;
