begin;

create table public.ml_rooms (
    id uuid primary key,
    code text not null unique,
    host_id uuid not null,
    version bigint not null default 0,
    roster_version bigint not null default 0,
    player_limit smallint not null default 3 check (player_limit between 1 and 3),
    state jsonb,
    ballot jsonb,
    closed boolean not null default false
);

create table public.ml_members (
    room_id uuid not null references public.ml_rooms on delete cascade,
    player_id uuid not null,
    seat bigint generated always as identity,
    last_seen timestamptz,
    primary key (room_id, player_id)
);

create table public.ml_requests (
    room_id uuid not null references public.ml_rooms on delete cascade,
    id uuid not null,
    player_id uuid not null,
    seq bigint generated always as identity,
    expected_version bigint not null,
    action jsonb not null,
    ballot_id uuid,
    result text,
    primary key (room_id, id)
);
create index ml_pending on public.ml_requests (room_id, seq) where result is null;

create table public.ml_commits (
    room_id uuid not null references public.ml_rooms on delete cascade,
    id uuid not null,
    version bigint not null,
    primary key (room_id, id)
);

alter table public.ml_rooms enable row level security;
alter table public.ml_members enable row level security;
alter table public.ml_requests enable row level security;
alter table public.ml_commits enable row level security;
revoke all on public.ml_rooms, public.ml_members, public.ml_requests, public.ml_commits
    from public, anon, authenticated;
grant select on public.ml_rooms, public.ml_members, public.ml_requests to authenticated;

create function public.ml_is_member(p_room uuid, p_topic text default null)
returns boolean language sql stable security definer set search_path = '' as $$
    select exists (
        select from public.ml_members m
        join public.ml_rooms r on r.id = m.room_id and not r.closed
        where m.player_id = auth.uid()
          and (m.room_id = p_room or 'ml-room:' || m.room_id::text = p_topic)
    )
$$;
revoke all on function public.ml_is_member(uuid, text) from public, anon, authenticated;
grant execute on function public.ml_is_member(uuid, text) to authenticated;

create policy ml_rooms_read on public.ml_rooms for select to authenticated
    using (public.ml_is_member(id));
create policy ml_members_read on public.ml_members for select to authenticated
    using (public.ml_is_member(room_id));
create policy ml_requests_read on public.ml_requests for select to authenticated
    using (public.ml_is_member(room_id) and (
        player_id = (select auth.uid()) or exists (
            select from public.ml_rooms r where r.id = room_id and r.host_id = (select auth.uid())
        )
    ));

create policy ml_realtime_receive on realtime.messages for select to authenticated
    using (extension in ('broadcast', 'presence')
        and public.ml_is_member(null, (select realtime.topic())));
create policy ml_realtime_presence on realtime.messages for insert to authenticated
    with check (extension = 'presence'
        and public.ml_is_member(null, (select realtime.topic())));
-- Protect this namespace even when the project has other permissive Realtime policies.
create policy ml_realtime_receive_guard on realtime.messages as restrictive for select to public
    using (case when (select realtime.topic()) like 'ml-room:%'
        then extension in ('broadcast', 'presence')
            and case when (select auth.uid()) is null then false
                else public.ml_is_member(null, (select realtime.topic())) end
        else true end);
create policy ml_realtime_send_guard on realtime.messages as restrictive for insert to public
    with check (case when (select realtime.topic()) like 'ml-room:%'
        then extension = 'presence'
            and case when (select auth.uid()) is null then false
                else public.ml_is_member(null, (select realtime.topic())) end
        else true end);

create function public.ml_invalidate() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
    room uuid;
    event_name text;
begin
    if tg_table_name = 'ml_rooms' then
        room := new.id;
        event_name := 'invalidate';
    else
        room := new.room_id;
        event_name := 'request_ready';
    end if;
    perform realtime.send('{}'::jsonb, event_name, 'ml-room:' || room::text, true);
    return new;
end
$$;
revoke all on function public.ml_invalidate() from public, anon, authenticated;
create trigger ml_room_updates after update on public.ml_rooms
    for each row execute function public.ml_invalidate();
create trigger ml_request_arrivals after insert on public.ml_requests
    for each row execute function public.ml_invalidate();

-- All mutation RPCs serialize on the room row and derive callers from the Auth JWT.
create function public.ml_enter(p_code text, p_room uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
    who uuid := auth.uid();
    r public.ml_rooms%rowtype;
begin
    if who is null then return jsonb_build_object('error', 'auth'); end if;
    if p_room is not null and p_code is null then
        loop
            insert into public.ml_rooms (id, code, host_id)
            values (p_room, upper(left(replace(gen_random_uuid()::text, '-', ''), 8)), who)
            on conflict do nothing returning * into r;
            if found then exit; end if;
            select * into r from public.ml_rooms where id = p_room for update;
            if found then
                if r.host_id <> who or r.closed then
                    return jsonb_build_object('error', 'unavailable');
                end if;
                exit;
            end if;
        end loop;
        insert into public.ml_members(room_id, player_id) values (r.id, who) on conflict do nothing;
    elsif p_room is null and p_code ~ '^[0-9A-F]{8}$' then
        select * into r from public.ml_rooms where code = p_code and not closed for update;
        if not found then return jsonb_build_object('error', 'unavailable'); end if;
        if not exists (select from public.ml_members where room_id = r.id and player_id = who) then
            if r.state ->> 'area' is distinct from 'town' or r.ballot is not null
                or r.state -> 'ending' = 'true'::jsonb then
                return jsonb_build_object('error', 'not_admitting');
            end if;
            if (select count(*) from public.ml_members where room_id = r.id) >= r.player_limit then
                return jsonb_build_object('error', 'full');
            end if;
            insert into public.ml_members(room_id, player_id) values (r.id, who);
            update public.ml_rooms set roster_version = roster_version + 1 where id = r.id;
        end if;
    else
        return jsonb_build_object('error', 'bad_code');
    end if;
    return jsonb_build_object('id', r.id, 'code', r.code, 'host', r.host_id = who);
end
$$;

create function public.ml_leave(p_room uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
    who uuid := auth.uid();
    r public.ml_rooms%rowtype;
begin
    select * into r from public.ml_rooms where id = p_room and not closed for update;
    if found and who is not null then
        if r.host_id = who then
            update public.ml_rooms set closed = true where id = r.id;
        else
            delete from public.ml_members where room_id = r.id and player_id = who;
            if found then
                update public.ml_requests set result = 'left'
                    where room_id = r.id and player_id = who and result is null;
                update public.ml_rooms set roster_version = roster_version + 1 where id = r.id;
            end if;
        end if;
    end if;
    return '{}'::jsonb;
end
$$;

create function public.ml_pulse(p_room uuid, p_waiting uuid[]) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
    who uuid := auth.uid();
    r public.ml_rooms%rowtype;
    t timestamptz := statement_timestamp();
    members jsonb;
    queued jsonb := '[]'::jsonb;
    finished jsonb;
    ballot jsonb;
begin
    select * into r from public.ml_rooms where id = p_room and not closed for update;
    if not found or who is null then return jsonb_build_object('error', 'closed'); end if;
    -- Throttle heartbeat writes; all lease computations use Postgres time, not peer timestamps.
    if not exists (select from public.ml_members where room_id = p_room and player_id = who) then
        return jsonb_build_object('error', 'closed');
    end if;
    update public.ml_members set last_seen = t where room_id = p_room and player_id = who
        and (last_seen is null or last_seen < t - interval '1 second');
    select coalesce(jsonb_agg(jsonb_build_object('id', player_id,
        'online', coalesce(last_seen > t - interval '10 seconds', false)) order by seat), '[]'::jsonb)
    into members from public.ml_members where room_id = p_room;
    if who = r.host_id then
        select coalesce(jsonb_agg(to_jsonb(q) order by q.seq), '[]'::jsonb) into queued
        from (select id, seq, player_id, expected_version, action, ballot_id
            from public.ml_requests where room_id = p_room and result is null order by seq limit 24) q;
    end if;
    select coalesce(jsonb_object_agg(id::text, result), '{}'::jsonb) into finished
    from public.ml_requests where room_id = p_room and player_id = who
        and id = any(p_waiting[1:24]) and result is not null;
    ballot := r.ballot;
    if ballot is not null then
        ballot := ballot || jsonb_build_object('expired', (ballot ->> 'deadline')::timestamptz <= t);
    end if;
    return jsonb_build_object('version', r.version, 'roster_version', r.roster_version,
        'host', r.host_id, 'members', members, 'state', r.state, 'ballot', ballot,
        'queued', queued, 'finished', finished);
end
$$;

create function public.ml_enqueue(p_room uuid, p_id uuid, p_version bigint, p_action jsonb, p_ballot uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
    who uuid := auth.uid();
    r public.ml_rooms%rowtype;
    req public.ml_requests%rowtype;
begin
    select * into r from public.ml_rooms where id = p_room and not closed for update;
    if not found or who is null or not public.ml_is_member(p_room) then
        return jsonb_build_object('error', 'closed');
    end if;
    select * into req from public.ml_requests where room_id = p_room and id = p_id;
    if found then
        if req.player_id = who and req.action = p_action and req.expected_version = p_version
            and req.ballot_id is not distinct from p_ballot then
            return jsonb_build_object('result', req.result);
        end if;
        return jsonb_build_object('error', 'duplicate');
    end if;
    if p_id is null or p_version is null or jsonb_typeof(p_action) is distinct from 'object'
        or octet_length(p_action::text) > 2048 or coalesce(p_action ->> 'kind', '') not in
        ('move', 'travel', 'interact', 'attack', 'cast', 'rescue', 'end_turn', 'retreat', 'rest', 'retry') then
        return jsonb_build_object('error', 'bad_action');
    end if;
    if r.version <> p_version then return jsonb_build_object('error', 'conflict'); end if;
    if not exists (select from public.ml_members where room_id = p_room and player_id = r.host_id
        and last_seen > statement_timestamp() - interval '10 seconds') then
        return jsonb_build_object('error', 'host_offline');
    end if;
    if (select count(*) from public.ml_requests
        where room_id = p_room and player_id = who and result is null) >= 8 then
        return jsonb_build_object('error', 'busy');
    end if;
    insert into public.ml_requests(room_id, id, player_id, expected_version, action, ballot_id)
        values (p_room, p_id, who, p_version, p_action, p_ballot);
    return jsonb_build_object('result', null);
end
$$;

create function public.ml_commit(p_room uuid, p_id uuid, p_version bigint, p_roster bigint,
    p_state jsonb, p_results jsonb, p_ballot_mode text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
    r public.ml_rooms%rowtype;
    req public.ml_requests%rowtype;
    t timestamptz := statement_timestamp();
    receipt bigint;
    entry jsonb;
    reason text;
    next_ballot jsonb;
    changed_area boolean;
    expired boolean;
    next_version bigint;
begin
    select * into r from public.ml_rooms where id = p_room and not closed for update;
    if not found or r.host_id is distinct from auth.uid() then
        return jsonb_build_object('error', 'not_host');
    end if;
    select version into receipt from public.ml_commits where room_id = p_room and id = p_id;
    if found then return jsonb_build_object('version', receipt); end if;
    if r.version is distinct from p_version or r.roster_version is distinct from p_roster then
        return jsonb_build_object('error', 'conflict');
    end if;
    if not exists (select from public.ml_members where room_id = p_room and player_id = r.host_id
        and last_seen > t - interval '10 seconds') then
        return jsonb_build_object('error', 'host_offline');
    end if;
    if p_id is null or jsonb_typeof(p_state) is distinct from 'object'
        or coalesce(p_state ->> 'area', '') not in ('town', 'dungeon')
        or (r.state is null and p_state ->> 'area' <> 'town')
        or jsonb_typeof(p_state -> 'players') is distinct from 'object'
        or jsonb_typeof(p_results) is distinct from 'array'
        or jsonb_array_length(p_results) > 24 or octet_length(p_state::text) > 65536
        or coalesce(p_ballot_mode, '') not in ('keep', 'cancel', 'complete', 'evacuate') then
        return jsonb_build_object('error', 'invalid_commit');
    end if;
    next_ballot := r.ballot;
    expired := next_ballot is not null and (next_ballot ->> 'deadline')::timestamptz <= t;
    -- Exceptions roll back all request resolution if a later check in this batch fails.
    for entry in select value from jsonb_array_elements(p_results) loop
        select * into req from public.ml_requests
            where room_id = p_room and id = (entry ->> 'id')::uuid and result is null;
        reason := entry ->> 'error';
        if not found or reason is null or octet_length(reason) > 512 then
            raise sqlstate 'PT409' using message = 'conflict';
        end if;
        if reason = '' then
            if req.expected_version <> r.version
                or not exists (select from public.ml_members
                    where room_id = p_room and player_id = req.player_id) then
                raise sqlstate 'PT409' using message = 'conflict';
            end if;
            if req.action ->> 'kind' = 'travel' then
                if next_ballot is null and req.ballot_id is null and req.player_id = r.host_id then
                    next_ballot := jsonb_build_object('id', req.id, 'actor', req.player_id,
                        'deadline', t + interval '30 seconds', 'votes', jsonb_build_array(req.player_id));
                elsif not expired and req.ballot_id::text = next_ballot ->> 'id' then
                    if not (next_ballot -> 'votes' ? req.player_id::text) then
                        next_ballot := jsonb_set(next_ballot, '{votes}', (next_ballot -> 'votes') || to_jsonb(req.player_id));
                    end if;
                else
                    raise sqlstate 'PT409' using message = 'conflict';
                end if;
            elsif next_ballot is not null then
                raise sqlstate 'PT409' using message = 'conflict';
            end if;
        end if;
        update public.ml_requests set result = reason where room_id = p_room and id = req.id;
    end loop;
    changed_area := r.state is not null and r.state ->> 'area' <> p_state ->> 'area';
    if p_ballot_mode = 'complete' then
        if next_ballot is null or expired or not changed_area or exists (
            select from public.ml_members where room_id = p_room and last_seen > t - interval '10 seconds'
                and not (next_ballot -> 'votes' ? player_id::text)
        ) then
            raise sqlstate 'PT409' using message = 'conflict';
        end if;
        next_ballot := null;
    elsif p_ballot_mode = 'evacuate' then
        -- A rules-driven party wipe is not voluntary travel. Only allow a full wipe back to town.
        if not changed_area or r.state ->> 'area' <> 'dungeon' or p_state ->> 'area' <> 'town'
            or p_state -> 'players' = '{}'::jsonb or exists (
                select from jsonb_each(p_state -> 'players') as player
                where player.value -> 's_max' is distinct from '0'::jsonb
                    or player.value -> 'm_max' is distinct from '0'::jsonb
            ) then
            raise sqlstate 'PT409' using message = 'conflict';
        end if;
        next_ballot := null;
    elsif changed_area then
        raise sqlstate 'PT409' using message = 'conflict';
    elsif p_ballot_mode = 'cancel' then
        next_ballot := null;
    end if;
    next_version := r.version + case when r.state is distinct from p_state then 1 else 0 end;
    if r.version <> next_version or r.ballot is distinct from next_ballot
        or jsonb_array_length(p_results) > 0 then
        update public.ml_rooms set state = p_state, version = next_version, ballot = next_ballot
            where id = p_room;
    end if;
    insert into public.ml_commits values (p_room, p_id, next_version);
    return jsonb_build_object('version', next_version);
end
$$;

revoke all on function public.ml_enter(text, uuid), public.ml_leave(uuid),
    public.ml_pulse(uuid, uuid[]), public.ml_enqueue(uuid, uuid, bigint, jsonb, uuid),
    public.ml_commit(uuid, uuid, bigint, bigint, jsonb, jsonb, text) from public, anon, authenticated;
grant execute on function public.ml_enter(text, uuid), public.ml_leave(uuid),
    public.ml_pulse(uuid, uuid[]), public.ml_enqueue(uuid, uuid, bigint, jsonb, uuid),
    public.ml_commit(uuid, uuid, bigint, bigint, jsonb, jsonb, text) to authenticated;

commit;
