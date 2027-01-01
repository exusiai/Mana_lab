import { readFileSync } from 'node:fs';

export const town = JSON.parse(readFileSync(new URL('./town.json', import.meta.url), 'utf8'));

function crosses(from, to, rect) {
  let enter = 0;
  let exit = 1;
  for (let axis = 0; axis < 2; axis++) {
    const diff = to[axis] - from[axis];
    if (Math.abs(diff) < 0.00001) {
      if (from[axis] < rect[axis] || from[axis] > rect[axis + 2]) return false;
    } else {
      const a = (rect[axis] - from[axis]) / diff;
      const b = (rect[axis + 2] - from[axis]) / diff;
      enter = Math.max(enter, Math.min(a, b));
      exit = Math.min(exit, Math.max(a, b));
      if (enter > exit) return false;
    }
  }
  return true;
}

function clear(from, to) {
  return Math.abs(to[0]) <= town.bounds[0] && Math.abs(to[1]) <= town.bounds[1]
    && !town.obstacles.some((rect) => crosses(from, to, rect));
}

export function step(start, offset) {
  const destination = [start[0] + offset[0], start[1] + offset[1]];
  if (clear(start, destination)) return destination;
  let axes = [[offset[0], 0], [0, offset[1]]];
  if (Math.abs(offset[1]) > Math.abs(offset[0])) axes = axes.reverse();
  for (const axis of axes) {
    if (Math.hypot(...axis) < 0.00001) continue;
    const next = [start[0] + axis[0], start[1] + axis[1]];
    if (clear(start, next)) return next;
  }
  return start;
}

export function advance(player, dt, now, leaseMs) {
  if (!player.socket) return false;
  const before = [player.x, player.y, player.stamina];
  player.stamina = Math.min(town.maxStamina, player.stamina + town.regen * dt);
  if (now - player.inputAt <= leaseMs) {
    const { dx, dy } = player;
    const magnitude = Math.hypot(dx, dy);
    if (magnitude > 0.00001) {
      let remaining = town.speed * dt * Math.min(magnitude, 1);
      let position = [player.x, player.y];
      let traveled = 0;
      while (remaining > 0.00001) {
        const distance = Math.min(town.stride, remaining);
        const next = step(position, [dx / magnitude * distance, dy / magnitude * distance]);
        traveled += Math.hypot(next[0] - position[0], next[1] - position[1]);
        position = next;
        remaining -= distance;
      }
      const cost = traveled * town.cost;
      if (cost <= player.stamina + 0.00001) {
        [player.x, player.y] = position;
        player.stamina = Math.max(0, player.stamina - cost);
      }
    }
  }
  return Math.abs(player.x - before[0]) > 1e-8 || Math.abs(player.y - before[1]) > 1e-8
    || Math.abs(player.stamina - before[2]) > 1e-8;
}
