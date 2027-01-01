import { randomBytes, randomUUID } from 'node:crypto';
import { performance } from 'node:perf_hooks';
import { advance, town } from './movement.js';

export const ROOM_SIZE = 3;
const MAX_ROOMS = 128;

export function createRooms({ reconnectMs, send, log, tickHz }) {
  const rooms = new Map();
  const memberships = new Map();

  function snapshot(room) {
    return {
      roomCode: room.code,
      revision: room.revision,
      players: [...room.players.values()].map(({ id, socket }) => ({
        playerId: id,
        connected: socket !== null,
      })),
      world: world(room),
    };
  }

  function world(room) {
    return {
      tick: room.tick,
      players: [...room.players.values()].map(({ id, x, y, stamina }) => ({
        playerId: id, x, y, stamina: Math.round(stamina * 10) / 10,
      })),
    };
  }

  function tick() {
    const now = performance.now();
    for (const room of rooms.values()) {
      room.tick++;
      for (const player of room.players.values()) {
        room.dirty = advance(player, 1 / tickHz, now, 750) || room.dirty;
      }
      if (room.dirty && now - room.lastBroadcast >= 100) {
        const state = world(room);
        const comparable = JSON.stringify(state.players);
        if (comparable !== room.lastPlayers) {
          for (const player of room.players.values()) {
            if (player.socket) send(player.socket, 'player_state', {
              roomCode: room.code, revision: room.revision, ...state,
            });
          }
          room.lastPlayers = comparable;
          room.lastBroadcast = now;
        }
        room.dirty = false;
      }
    }
  }

  function publish(room, event, player, except = null) {
    room.revision++;
    const state = snapshot(room);
    room.lastPlayers = JSON.stringify(state.world.players);
    room.dirty = false;
    room.lastBroadcast = performance.now();
    for (const { socket } of room.players.values()) {
      if (socket !== null && socket !== except) send(socket, 'room_snapshot', state);
    }
    log(event, { playerId: player.id, playerCount: room.players.size });
    return state;
  }

  function joined(socket, room, player, event) {
    memberships.set(socket, { room, player });
    send(socket, 'room_joined', {
      ...publish(room, event, player, socket),
      playerId: player.id,
      resumeToken: player.token,
    });
  }

  function remove(room, player, event) {
    clearTimeout(player.expiry);
    room.players.delete(player.token);
    if (room.players.size === 0) rooms.delete(room.code);
    publish(room, event, player);
  }

  function handle(socket, message) {
    const member = memberships.get(socket);
    if (message.type === 'player_input') {
      if (!member) return 'not_in_room';
      if (message.seq <= member.player.inputSeq) return 'invalid_movement';
      member.player.inputSeq = message.seq;
      member.player.dx = message.dx;
      member.player.dy = message.dy;
      member.player.inputAt = performance.now();
      return null;
    }
    if (message.type === 'leave_room') {
      if (!member) return 'not_in_room';
      memberships.delete(socket);
      remove(member.room, member.player, 'player_left');
      send(socket, 'room_left', { roomCode: member.room.code });
      return null;
    }
    if (member) return 'already_in_room';

    let room;
    if (message.type === 'create_room') {
      if (rooms.size >= MAX_ROOMS) return 'server_busy';
      let code;
      do {
        code = randomBytes(5).toString('hex').toUpperCase();
      } while (rooms.has(code));
      room = { code, revision: 0, players: new Map(), tick: 0, dirty: false, lastBroadcast: 0, lastPlayers: '' };
      rooms.set(code, room);
    } else {
      room = rooms.get(message.roomCode);
      if (!room) return 'room_not_found';
    }

    if (message.type === 'resume_room') {
      const player = room.players.get(message.resumeToken);
      if (!player) return 'invalid_resume_token';
      if (player.socket !== null) return 'player_connected';
      clearTimeout(player.expiry);
      player.expiry = null;
      player.socket = socket;
      player.inputSeq = -1;
      joined(socket, room, player, 'player_resumed');
    } else {
      if (room.players.size >= ROOM_SIZE) return 'room_full';
      const player = {
        id: randomUUID(), token: randomBytes(32).toString('base64url'), socket, expiry: null,
        x: town.spawn[0], y: town.spawn[1], stamina: town.maxStamina,
        dx: 0, dy: 0, inputAt: -Infinity, inputSeq: -1,
      };
      room.players.set(player.token, player);
      joined(socket, room, player, message.type === 'create_room' ? 'room_created' : 'player_joined');
    }
    return null;
  }

  function disconnect(socket) {
    const member = memberships.get(socket);
    if (!member) return;
    memberships.delete(socket);
    const { room, player } = member;
    player.socket = null;
    player.dx = 0;
    player.dy = 0;
    player.inputAt = -Infinity;
    player.expiry = setTimeout(() => remove(room, player, 'player_expired'), reconnectMs);
    publish(room, 'player_disconnected', player);
  }

  function clear() {
    memberships.clear();
    for (const room of rooms.values()) {
      for (const player of room.players.values()) clearTimeout(player.expiry);
    }
    rooms.clear();
  }

  return { handle, disconnect, clear, tick };
}
