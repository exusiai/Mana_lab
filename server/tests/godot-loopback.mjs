import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { fileURLToPath } from 'node:url';
import { startRoomServer } from '../server.js';
import { advance, step, town } from '../src/movement.js';

const godot = process.argv[2];
if (!godot) throw new Error('Usage: npm run test:godot -- <Godot 4.5 console executable>');

// Scene import can block the Godot main thread longer than the transport-only test's heartbeat.
const server = await startRoomServer({ port: 0, heartbeatMs: 1000, log: () => {} });
const project = fileURLToPath(new URL('../../Godot', import.meta.url));
const cases = [];
for (const rect of town.obstacles) {
  for (const [start, offset] of [
    [[rect[0] - 0.05, (rect[1] + rect[3]) / 2], [0.1, 0]],
    [[rect[0] - 0.05, (rect[1] + rect[3]) / 2], [0.1, 0.1]],
    [[(rect[0] + rect[2]) / 2, rect[1] - 0.05], [0, 0.1]],
    [[rect[2] + 0.05, rect[3] + 0.05], [-0.1, -0.1]],
  ]) cases.push({ start, offset, result: step(start, offset) });
}
for (const [start, offset] of [[[0, 3], [0.1, 0]], [[47.99, 0], [0.1, 0]], [[0, 31.99], [0, 0.1]]]) {
  cases.push({ start, offset, result: step(start, offset) });
}
const moves = [
  { start: [0, 3], direction: [1, 0], stamina: 40, dt: 0.05 },
  { start: [4.9, 0], direction: [0.6, 0.8], stamina: 40, dt: 0.1 },
  { start: [0, 3], direction: [0.3, -0.4], stamina: 0.01, dt: 0.05 },
  { start: [0, 3], direction: [0, -1], stamina: 0, dt: 0.05 },
].map((row) => {
  const player = {
    socket: true, x: row.start[0], y: row.start[1], stamina: row.stamina,
    dx: row.direction[0], dy: row.direction[1], inputAt: 100,
  };
  advance(player, row.dt, 100, 750);
  return { ...row, result: [player.x, player.y, player.stamina] };
});
const parity = spawn(godot, [
  '--headless', '--path', project, '--script', 'res://tests/movement_parity.gd',
  '--', JSON.stringify({ town, cases, moves }),
], { stdio: 'inherit' });
const [parityCode] = await once(parity, 'exit');
if (parityCode !== 0) {
  await server.close();
  process.exit(parityCode ?? 1);
}
const child = spawn(godot, [
  '--headless', '--path', project, '--script', 'res://tests/multiplayer_test.gd',
  '--', `ws://localhost:${server.port}`,
], { stdio: 'inherit' });
const deadline = setTimeout(() => {
  console.error('Godot room integration timed out');
  child.kill();
}, 25_000);

try {
  const [code] = await once(child, 'exit');
  process.exitCode = code ?? 1;
} finally {
  clearTimeout(deadline);
  await server.close();
}
