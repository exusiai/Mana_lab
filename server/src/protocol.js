export const VERSION = 2;

const FIELDS = {
  create_room: [],
  join_room: ['roomCode'],
  resume_room: ['roomCode', 'resumeToken'],
  leave_room: [],
  player_input: ['seq', 'dx', 'dy'],
};

export const ERRORS = {
  invalid_message: 'Expected a JSON text message matching the protocol.',
  unsupported_version: 'This server requires protocol version 2.',
  unknown_type: 'This message type is not supported.',
  rate_limited: 'Too many messages. Wait before retrying.',
  not_in_room: 'Join a room first.',
  already_in_room: 'Leave your current room first.',
  server_busy: 'The server has reached its room limit. Try again later.',
  room_not_found: 'This room does not exist or has expired.',
  room_full: 'All three seats are occupied or reserved.',
  invalid_resume_token: 'This token does not match a reserved seat.',
  player_connected: 'The previous connection is still active. Retry after it disconnects.',
  invalid_movement: 'Movement must have a newer sequence and a finite direction of length at most one.',
};

export function decode(data, isBinary) {
  if (isBinary) return { error: 'invalid_message' };
  let message;
  try {
    message = JSON.parse(data.toString());
  } catch (error) {
    if (!(error instanceof SyntaxError)) throw error;
    return { error: 'invalid_message' };
  }
  if (message === null || typeof message !== 'object' || Array.isArray(message)
    || !Object.hasOwn(message, 'v') || typeof message.type !== 'string') {
    return { error: 'invalid_message' };
  }
  if (message.v !== VERSION) return { error: 'unsupported_version' };
  if (!Object.hasOwn(FIELDS, message.type)) return { error: 'unknown_type' };
  const fields = FIELDS[message.type];
  if (Object.keys(message).length !== 2 + fields.length
    || fields.some((key) => !Object.hasOwn(message, key))) {
    return { error: 'invalid_message' };
  }
  if (fields.includes('roomCode')
    && (typeof message.roomCode !== 'string' || !/^[0-9A-F]{10}$/.test(message.roomCode))) {
    return { error: 'invalid_message' };
  }
  if (fields.includes('resumeToken')
    && (typeof message.resumeToken !== 'string' || !/^[A-Za-z0-9_-]{43}$/.test(message.resumeToken))) {
    return { error: 'invalid_message' };
  }
  if (message.type === 'player_input'
    && (!Number.isSafeInteger(message.seq) || message.seq < 0
      || typeof message.dx !== 'number' || typeof message.dy !== 'number'
      || !Number.isFinite(message.dx) || !Number.isFinite(message.dy)
      || Math.hypot(message.dx, message.dy) > 1.00001)) {
    return { error: 'invalid_movement' };
  }
  return { message };
}
