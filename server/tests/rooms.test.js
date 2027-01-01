import assert from 'node:assert/strict';
import { once, on } from 'node:events';
import { test } from 'node:test';
import { WebSocket } from 'ws';
import { startRoomServer } from '../server.js';

async function fixture(t, options) {
  const server = await startRoomServer({ port: 0, log: () => {}, ...options });
  t.after(() => server.close());
  return {
    port: server.port,
    async connect(options) {
      const socket = new WebSocket(`ws://127.0.0.1:${server.port}/ws`, options);
      const messages = on(socket, 'message', { close: ['close'], signal: AbortSignal.timeout(5000) });
      await once(socket, 'open');
      async function next(type) {
        const { value, done } = await messages.next();
        assert.equal(done, false, `Socket closed before ${type}`);
        const message = JSON.parse(value[0].toString());
        assert.equal(message.v, 2);
        assert.equal(message.type, type);
        return message;
      }
      function send(type, fields) {
        socket.send(JSON.stringify({ v: 2, type, ...fields }));
      }
      async function request(type, fields, reply = 'room_joined') {
        send(type, fields);
        return next(reply);
      }
      return { socket, next, send, request };
    },
  };
}

test('public listener accepts HTTP and WebSocket connections', { timeout: 6000 }, async (t) => {
  const events = [];
  const server = await fixture(t, { host: '0.0.0.0', log: (event, fields) => events.push({ event, ...fields }) });
  assert.equal(events.find(({ event }) => event === 'server_started').host, '0.0.0.0');
  assert.equal((await fetch(`http://127.0.0.1:${server.port}/health`)).status, 200);
  const client = await server.connect();
  assert.equal((await client.request('create_room')).players.length, 1);
});

test('room changes share the same roster and release a seat on leave', { timeout: 6000 }, async (t) => {
  const server = await fixture(t);
  const health = await fetch(`http://127.0.0.1:${server.port}/health`);
  assert.equal(health.status, 200);
  assert.deepEqual(await health.json(), { status: 'ok', protocolVersion: 2 });

  const [a, b, c, d] = await Promise.all(Array.from({ length: 4 }, () => server.connect()));
  const host = await a.request('create_room');
  const { roomCode } = host;
  assert.match(roomCode, /^[0-9A-F]{10}$/);
  assert.match(host.resumeToken, /^[A-Za-z0-9_-]{43}$/);
  assert.deepEqual(host.players, [{ playerId: host.playerId, connected: true }]);
  const second = await b.request('join_room', { roomCode });
  const updated = await a.next('room_snapshot');
  assert.deepEqual(updated.players, second.players);
  assert.equal('resumeToken' in updated, false);

  const third = await c.request('join_room', { roomCode });
  assert.equal(new Set(third.players.map(({ playerId }) => playerId)).size, 3);
  assert.equal(third.revision, host.revision + 2);
  const snapshot = await a.next('room_snapshot');
  assert.deepEqual(await b.next('room_snapshot'), snapshot);
  assert.deepEqual(snapshot.players, third.players);
  assert.equal((await d.request('join_room', { roomCode }, 'error')).code, 'room_full');
  assert.equal((await b.request('create_room', {}, 'error')).code, 'already_in_room');

  assert.equal((await a.request('leave_room', {}, 'room_left')).roomCode, roomCode);
  const afterLeave = await b.next('room_snapshot');
  assert.deepEqual(await c.next('room_snapshot'), afterLeave);
  assert.deepEqual(afterLeave.players.map(({ playerId }) => playerId), [second.playerId, third.playerId]);
  const replacement = await d.request('join_room', { roomCode });
  assert.equal(replacement.players.length, 3);

  await b.next('room_snapshot');
  await c.next('room_snapshot');
  await b.request('leave_room', {}, 'room_left');
  await c.next('room_snapshot');
  await d.next('room_snapshot');
  await c.request('leave_room', {}, 'room_left');
  await d.next('room_snapshot');
  await d.request('leave_room', {}, 'room_left');
  assert.equal((await a.request('join_room', { roomCode }, 'error')).code, 'room_not_found');
});

test('disconnect reserves the seat; a valid token restores the same identity', { timeout: 6000 }, async (t) => {
  const server = await fixture(t);
  const [a, b, c, d] = await Promise.all(Array.from({ length: 4 }, () => server.connect()));
  const { roomCode, playerId, resumeToken } = await a.request('create_room');
  await b.request('join_room', { roomCode });
  await a.next('room_snapshot');
  await c.request('join_room', { roomCode });
  await a.next('room_snapshot');
  await b.next('room_snapshot');

  const resume = { roomCode, resumeToken };
  assert.equal((await d.request('resume_room', resume, 'error')).code, 'player_connected');
  a.socket.terminate();
  const disconnected = await b.next('room_snapshot');
  assert.deepEqual(disconnected.players.find((p) => p.playerId === playerId), { playerId, connected: false });
  assert.equal((await d.request('join_room', { roomCode }, 'error')).code, 'room_full');
  assert.equal((await d.request('resume_room', { roomCode, resumeToken: 'A'.repeat(43) }, 'error')).code,
    'invalid_resume_token');
  const resumed = await d.request('resume_room', resume);
  assert.equal(resumed.playerId, playerId);
  assert.equal(resumed.revision, disconnected.revision + 1);
  assert.equal(resumed.players.length, 3);
  assert.deepEqual((await b.next('room_snapshot')).players, resumed.players);
  await d.request('leave_room', {}, 'room_left');
  assert.equal((await d.request('resume_room', resume, 'error')).code, 'invalid_resume_token');
});

test('heartbeat drops an unresponsive client and its reservation expires', { timeout: 6000 }, async (t) => {
  const server = await fixture(t, { heartbeatMs: 120, reconnectMs: 100 });
  const [responsive, silent, observer] = await Promise.all([
    server.connect(), server.connect({ autoPong: false }), server.connect(),
  ]);
  const { roomCode } = await responsive.request('create_room');
  const { playerId, resumeToken } = await silent.request('join_room', { roomCode });
  await responsive.next('room_snapshot');
  assert.equal((await responsive.next('room_snapshot')).players.find((p) => p.playerId === playerId).connected, false);
  assert.equal((await responsive.next('room_snapshot')).players.length, 1);
  assert.equal((await observer.request('resume_room', { roomCode, resumeToken }, 'error')).code, 'invalid_resume_token');
  assert.equal((await responsive.request('leave_room', {}, 'room_left')).roomCode, roomCode);
});

test('invalid or excessive messages cannot change membership', { timeout: 6000 }, async (t) => {
  const server = await fixture(t);
  const client = await server.connect();
  client.socket.send('{');
  assert.equal((await client.next('error')).code, 'invalid_message');
  client.socket.send(Buffer.from('{"v":2,"type":"create_room"}'));
  assert.equal((await client.next('error')).code, 'invalid_message');
  for (const [type, fields, code] of [
    ['join_room', { roomCode: 'invalid' }, 'invalid_message'],
    ['create_room', { v: 1 }, 'unsupported_version'],
    ['create_room', { playerId: 'spoofed' }, 'invalid_message'],
    ['unsupported_action', { dx: 1 }, 'unknown_type'],
    ['leave_room', {}, 'not_in_room'],
  ]) assert.equal((await client.request(type, fields, 'error')).code, code);
  assert.equal((await client.request('create_room')).players.length, 1);

  const flooded = await server.connect();
  const closed = once(flooded.socket, 'close');
  for (let i = 0; i < 24; i++) flooded.send('leave_room');
  for (let i = 0; i < 16; i++) assert.equal((await flooded.next('error')).code, 'not_in_room');
  assert.equal((await flooded.next('error')).code, 'rate_limited');
  assert.equal((await closed)[0], 1008);
});
