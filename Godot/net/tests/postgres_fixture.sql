-- For an empty, disposable local PostgreSQL database only. Never apply to Supabase.
create role anon nologin;
create role authenticated nologin;
create schema auth;
create schema realtime;
grant usage on schema auth, realtime to anon, authenticated;
create function auth.uid() returns uuid language sql stable as $$
    select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid
$$;
create function realtime.topic() returns text language sql stable as $$
    select current_setting('realtime.topic', true)
$$;
create table realtime.messages (topic text, event text, extension text, private boolean, payload jsonb);
alter table realtime.messages enable row level security;
grant select, insert on realtime.messages to anon, authenticated;
create function realtime.send(p_payload jsonb, p_event text, p_topic text, p_private boolean)
returns void language sql as $$
    insert into realtime.messages values (p_topic, p_event, 'broadcast', p_private, p_payload)
$$;
