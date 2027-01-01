import assert from 'node:assert/strict';
import { once } from 'node:events';
import { test } from 'node:test';
import { WebSocket } from 'ws';
import { advance, step, town } from '../src/movement.js';
import { startRoomServer } from '../server.js';

function client(port) {
  const socket = new WebSocket(`ws://127.0.0.1:${port}/ws`);
  const queue = [];
  socket.on('message', (data) => queue.push(JSON.parse(data)));
  return {
    socket,
    send(type, fields = {}) { socket.send(JSON.stringify({ v: 2, type, ...fields })); },
    async wait(predicate) {
      const end = Date.now() + 4000;
      while (Date.now() < end) {
        const index = queue.findIndex(predicate);
        if (index >= 0) return queue.splice(index, 1)[0];
        await new Promise((resolve) => setTimeout(resolve, 10));
      }
      assert.fail(`Timed out waiting for message; received ${JSON.stringify(queue)}`);
    },
  };
}

test('town movement follows obstacles, sliding, stamina and fixed distance', () => {
  assert.deepEqual(step([8.99, 0], [0.1, 0]), [8.99, 0]);
  assert.deepEqual(step([8.99, 0], [0.1, 0.1]), [8.99, 0.1]);
  const p = { socket: {}, x: 0, y: 3, stamina: 60, dx: 1, dy: 0, inputAt: 0 };
  for (let i = 1; i <= 20; i++) advance(p, 0.05, i * 50, 1000);
  assert.ok(Math.abs(p.x - 6) < 0.001, 'one second of walking uses the configured speed');
  assert.equal(p.stamina, town.maxStamina, 'walking does not consume stamina');
  p.stamina = 0;
  p.inputAt = 1000;
  const before = p.x;
  advance(p, 0.05, 1050, 1000);
  assert.ok(p.x > before, 'walking remains available without stamina');
  const x = p.x;
  advance(p, 0.05, 2000, 750);
  assert.equal(p.x, x, 'expired input does not continue moving');
});

test('three sockets move authoritatively, late join and resume from last position', { timeout: 10000 }, async (t) => {
  const server = await startRoomServer({ port: 0, log: () => {} });
  t.after(() => server.close());
  const clients = Array.from({ length: 4 }, () => client(server.port));
  await Promise.all(clients.map(({ socket }) => once(socket, 'open')));
  const [a, b, c, d] = clients;
  a.send('create_room');
  const host = await a.wait((m) => m.type === 'room_joined');
  b.send('join_room', { roomCode: host.roomCode });
  const second = await b.wait((m) => m.type === 'room_joined');
  await a.wait((m) => m.type === 'room_snapshot');
  a.send('player_input', { seq: 0, dx: 0, dy: -1 });
  b.send('player_input', { seq: 0, dx: -1, dy: 0 });
  const moving = await a.wait((m) => m.type === 'player_state'
    && m.players.find((p) => p.playerId === host.playerId).y < 2.5
    && m.players.find((p) => p.playerId === second.playerId).x < -0.5);
  c.send('join_room', { roomCode: host.roomCode });
  const third = await c.wait((m) => m.type === 'room_joined');
  assert.ok(third.world.players.find((p) => p.playerId === host.playerId).y
    <= moving.players.find((p) => p.playerId === host.playerId).y);
  c.send('player_input', { seq: 0, dx: 1, dy: 0 });
  const all = await c.wait((m) => m.type === 'player_state'
    && m.players.find((p) => p.playerId === third.playerId).x > 0.5);
  assert.equal(all.players.length, 3);
  d.send('join_room', { roomCode: host.roomCode });
  assert.equal((await d.wait((m) => m.type === 'error')).code, 'room_full');
  d.send('player_input', { seq: 0, dx: 1, dy: 0 });
  assert.equal((await d.wait((m) => m.type === 'error')).code, 'not_in_room');
  c.send('player_input', { seq: 0, dx: 0, dy: 0 });
  assert.equal((await c.wait((m) => m.type === 'error')).code, 'invalid_movement');
  c.send('player_input', { seq: 1, dx: 1, dy: 1 });
  assert.equal((await c.wait((m) => m.type === 'error')).code, 'invalid_movement');
  c.send('player_input', { seq: 1, dx: 0, dy: 0, x: 40 });
  assert.equal((await c.wait((m) => m.type === 'error')).code, 'invalid_message');
  c.socket.terminate();
  const lost = await a.wait((m) => m.type === 'room_snapshot'
    && m.players.some((p) => p.playerId === third.playerId && !p.connected));
  const old = lost.world.players.find((p) => p.playerId === third.playerId);
  d.send('resume_room', { roomCode: host.roomCode, resumeToken: third.resumeToken });
  const resumed = await d.wait((m) => m.type === 'room_joined');
  assert.equal(resumed.playerId, third.playerId);
  assert.deepEqual(resumed.world.players.find((p) => p.playerId === third.playerId), old);
});
