-- Run after postgres_fixture.sql and the migration, as the disposable database owner.
begin;

create policy fixture_open_select on realtime.messages for select using (true);
create policy fixture_open_insert on realtime.messages for insert with check (true);

set local role authenticated;
do $$
declare
    host constant uuid := '00000000-0000-4000-8000-000000000001';
    guest constant uuid := '00000000-0000-4000-8000-000000000002';
    third constant uuid := '00000000-0000-4000-8000-000000000003';
    stranger constant uuid := '00000000-0000-4000-8000-000000000004';
    room constant uuid := '00000000-0000-4000-8000-000000000100';
    move_id constant uuid := '00000000-0000-4000-8000-000000000200';
    ballot constant uuid := '00000000-0000-4000-8000-000000000201';
    yes_a constant uuid := '00000000-0000-4000-8000-000000000202';
    yes_b constant uuid := '00000000-0000-4000-8000-000000000203';
    town constant jsonb := '{"area":"town","players":{}}';
    moved constant jsonb := '{"area":"town","players":{},"moved":true}';
    dungeon constant jsonb := '{"area":"dungeon","players":{}}';
    move constant jsonb := '{"kind":"move","dx":1,"dy":0,"dt":0.1}';
    travel constant jsonb := '{"kind":"travel"}';
    reply jsonb;
    invite text;
    receipt uuid := gen_random_uuid();
begin
    perform set_config('request.jwt.claim.sub', host::text, true);
    invite := public.ml_enter(null, room) ->> 'code';
    assert length(invite) = 8;
    assert public.ml_enter(null, room) ->> 'code' = invite;
    assert public.ml_commit(room, gen_random_uuid(), 0, 0, town, '[]', 'keep') ->> 'error' = 'host_offline';
    perform public.ml_pulse(room, '{}');
    assert public.ml_commit(room, gen_random_uuid(), 0, 0, town, '[]', 'keep') ->> 'version' = '1';
    perform set_config('realtime.topic', 'ml-room:' || room::text, true);
    assert exists(select from realtime.messages where private and extension = 'broadcast');
    insert into realtime.messages values (realtime.topic(), 'track', 'presence', true, '{}');
    begin
        insert into realtime.messages values (realtime.topic(), 'invalidate', 'broadcast', true, '{}');
        raise exception 'members must not publish authoritative-looking broadcasts';
    exception when insufficient_privilege then null;
    end;

    perform set_config('request.jwt.claim.sub', stranger::text, true);
    assert not exists(select from public.ml_rooms);
    assert not exists(select from public.ml_members);
    assert not exists(select from realtime.messages);
    assert public.ml_pulse(room, '{}') ->> 'error' = 'closed';
    begin
        insert into realtime.messages values (realtime.topic(), 'track', 'presence', true, '{}');
        raise exception 'outsider could track presence';
    exception when insufficient_privilege then null;
    end;

    perform set_config('request.jwt.claim.sub', guest::text, true);
    assert public.ml_enter(invite, null) ->> 'id' = room::text;
    perform public.ml_pulse(room, '{}');
    assert public.ml_commit(room, gen_random_uuid(), 1, 1, moved, '[]', 'keep') ->> 'error' = 'not_host';
    begin
        update public.ml_rooms set state = moved;
        raise exception 'guest bypassed RPC';
    exception when insufficient_privilege then null;
    end;
    assert public.ml_enqueue(room, move_id, 0, move, null) ->> 'error' = 'conflict';
    assert public.ml_enqueue(room, move_id, 1, move, null) = '{"result":null}'::jsonb;
    assert public.ml_enqueue(room, move_id, 1, move, null) = '{"result":null}'::jsonb;
    assert public.ml_enqueue(room, move_id, 1, travel, null) ->> 'error' = 'duplicate';

    perform set_config('request.jwt.claim.sub', third::text, true);
    assert public.ml_enter(invite, null) ->> 'id' = room::text;
    reply := public.ml_pulse(room, array[move_id]);
    assert jsonb_array_length(reply -> 'members') = 3;
    assert reply -> 'queued' = '[]'::jsonb;
    assert not exists(select from public.ml_requests);
    perform set_config('request.jwt.claim.sub', stranger::text, true);
    assert public.ml_enter(invite, null) ->> 'error' = 'full';

    perform set_config('request.jwt.claim.sub', host::text, true);
    reply := public.ml_pulse(room, '{}');
    assert jsonb_array_length(reply -> 'queued') = 1;
    assert reply -> 'queued' -> 0 ->> 'player_id' = guest::text;
    assert public.ml_commit(room, receipt, 1, 1, moved, '[]', 'keep') ->> 'error' = 'conflict';
    assert public.ml_commit(room, receipt, 1, 2, moved,
        jsonb_build_array(jsonb_build_object('id', move_id, 'error', '')), 'keep') ->> 'version' = '2';
    assert public.ml_commit(room, receipt, 1, 2, town, '[]', 'keep') ->> 'version' = '2';
    assert (public.ml_pulse(room, '{}') -> 'state') = moved;
    assert public.ml_enqueue(room, ballot, 2, travel, null) = '{"result":null}'::jsonb;
    assert public.ml_commit(room, gen_random_uuid(), 2, 2, moved,
        jsonb_build_array(jsonb_build_object('id', ballot, 'error', '')), 'keep') ->> 'version' = '2';
    assert public.ml_pulse(room, '{}') -> 'ballot' ->> 'id' = ballot::text;

    perform set_config('request.jwt.claim.sub', guest::text, true);
    assert public.ml_pulse(room, array[move_id]) -> 'finished' ->> move_id::text = '';
    assert public.ml_enqueue(room, move_id, 1, move, null) = '{"result":""}'::jsonb;
    assert public.ml_enqueue(room, yes_a, 2, travel, ballot) = '{"result":null}'::jsonb;
    perform set_config('request.jwt.claim.sub', host::text, true);
    begin
        perform public.ml_commit(room, gen_random_uuid(), 2, 2, dungeon,
            jsonb_build_array(jsonb_build_object('id', yes_a, 'error', '')), 'complete');
        raise exception 'area changed without all online confirmations';
    exception when sqlstate 'PT409' then null;
    end;
    assert public.ml_pulse(room, '{}') -> 'ballot' -> 'votes' = jsonb_build_array(host);
    assert public.ml_pulse(room, '{}') -> 'queued' -> 0 ->> 'id' = yes_a::text;

    perform set_config('request.jwt.claim.sub', third::text, true);
    assert public.ml_enqueue(room, yes_b, 2, travel, ballot) = '{"result":null}'::jsonb;
    perform set_config('request.jwt.claim.sub', host::text, true);
    assert public.ml_commit(room, gen_random_uuid(), 2, 2, dungeon,
        jsonb_build_array(jsonb_build_object('id', yes_a, 'error', ''),
            jsonb_build_object('id', yes_b, 'error', '')), 'complete') ->> 'version' = '3';
    reply := public.ml_pulse(room, '{}');
    assert reply -> 'ballot' = 'null'::jsonb and reply -> 'state' = dungeon;
end
$$;

reset role;
update public.ml_members set last_seen = statement_timestamp() - interval '20 seconds'
    where player_id = '00000000-0000-4000-8000-000000000001';
set local role authenticated;
do $$
declare
    host constant uuid := '00000000-0000-4000-8000-000000000001';
    guest constant uuid := '00000000-0000-4000-8000-000000000002';
    room constant uuid := '00000000-0000-4000-8000-000000000100';
    healthy constant jsonb := '{"area":"town","players":{"host":{"s_max":3,"m_max":0}}}';
    exhausted constant jsonb := '{"area":"town","players":{"host":{"s_max":0,"m_max":0}}}';
    snap jsonb;
begin
    perform set_config('request.jwt.claim.sub', guest::text, true);
    snap := public.ml_pulse(room, '{}');
    assert snap -> 'members' -> 0 ->> 'online' = 'false';
    assert snap -> 'state' ->> 'area' = 'dungeon';
    assert public.ml_enqueue(room, gen_random_uuid(), 3, '{"kind":"rest"}', null) ->> 'error' = 'host_offline';
    perform set_config('request.jwt.claim.sub', host::text, true);
    assert public.ml_commit(room, gen_random_uuid(), 3, 2, snap -> 'state', '[]', 'keep')
        ->> 'error' = 'host_offline';
    assert public.ml_pulse(room, '{}') -> 'members' -> 0 ->> 'online' = 'true';
    begin
        perform public.ml_commit(room, gen_random_uuid(), 3, 2, healthy, '[]', 'evacuate');
        raise exception 'voluntary travel was accepted as an evacuation';
    exception when sqlstate 'PT409' then null;
    end;
    assert public.ml_commit(room, gen_random_uuid(), 3, 2, exhausted, '[]', 'evacuate')
        ->> 'version' = '4';
    perform public.ml_leave(room);
    perform set_config('request.jwt.claim.sub', guest::text, true);
    assert public.ml_pulse(room, '{}') ->> 'error' = 'closed';
    assert not exists(select from public.ml_rooms);
    assert not exists(select from realtime.messages);
end
$$;

rollback;
