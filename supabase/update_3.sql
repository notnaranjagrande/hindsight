-- Update 3 (run once in the Supabase SQL Editor, after schema.sql and update_2.sql).
-- "Request access" on the page people see without a player code.
-- Visitors can only ADD a request through hs_request_access; nobody can read the table through the API.
-- Read the requests in the Supabase dashboard: Table Editor → access_requests, or:
--   select created_at, name, contact, note from access_requests order by created_at desc;
-- Delete them after the course: delete from access_requests;

create table if not exists access_requests (
  id bigserial primary key,
  name text not null,
  contact text not null,
  note text,
  lang text,
  created_at timestamptz default now()
);
alter table access_requests enable row level security;  -- no policies: no direct access for anon

create or replace function hs_request_access(p_name text, p_contact text, p_note text default null, p_lang text default null)
returns void
language plpgsql volatile security definer set search_path = public as $$
begin
  if coalesce(length(trim(p_name)), 0) = 0 or coalesce(length(trim(p_contact)), 0) = 0 then
    raise exception 'name and contact are required';
  end if;
  if length(p_name) > 60 or length(p_contact) > 120 or length(coalesce(p_note, '')) > 300 then
    raise exception 'too long';
  end if;
  -- simple brake against a script filling the table
  if (select count(*) from access_requests where created_at > now() - interval '1 hour') >= 30 then
    raise exception 'too many requests, try later';
  end if;
  insert into access_requests (name, contact, note, lang)
  values (trim(p_name), trim(p_contact), nullif(trim(coalesce(p_note, '')), ''), left(p_lang, 5));
end;
$$;

revoke execute on function hs_request_access from public;
grant execute on function hs_request_access to anon;
