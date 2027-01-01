import { once } from 'node:events';
import { createServer } from 'node:http';
import { performance } from 'node:perf_hooks';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { WebSocket, WebSocketServer } from 'ws';
import { decode, ERRORS, VERSION } from './src/protocol.js';
import { createRooms } from './src/rooms.js';

const MAX_CONNECTIONS = 128;
const MESSAGE_BURST = 16;
const MESSAGES_PER_SECOND = 8;

function jsonLog(event, fields = {}) {
  console.log(JSON.stringify({ timestamp: new Date().toISOString(), event, ...fields }));
}

export async function startRoomServer({
  port = 8080,
  host = '127.0.0.1',
  heartbeatMs = 15_000,
  reconnectMs = 60_000,
  tickHz = 20,
  log = jsonLog,
} = {}) {
  if (!Number.isInteger(tickHz) || tickHz < 10 || tickHz > 60) throw new RangeError('tickHz must be 10–60');
  const http = createServer((request, response) => {
    const healthy = request.method === 'GET' && request.url === '/health';
    response.writeHead(healthy ? 200 : 404, { 'Content-Type': 'application/json' });
    response.end(JSON.stringify(healthy ? { status: 'ok', protocolVersion: VERSION } : { error: 'not_found' }));
  });
  const sockets = new WebSocketServer({ server: http, path: '/ws', maxPayload: 2048 });
  sockets.on('error', (error) => log('websocket_server_error', { code: error.code ?? 'unknown' }));

  function send(socket, type, fields) {
    if (socket.readyState !== WebSocket.OPEN) return;
    if (socket.bufferedAmount > 64 * 1024) {
      socket.terminate();
      return;
    }
    socket.send(JSON.stringify({ v: VERSION, type, ...fields }));
  }

  function reject(socket, code) {
    send(socket, 'error', { code, message: ERRORS[code] });
  }

  const rooms = createRooms({ reconnectMs, send, log, tickHz });
  const alive = new Set();

  sockets.on('connection', (socket) => {
    socket.on('error', (error) => log('socket_error', { code: error.code ?? 'unknown' }));
    if (sockets.clients.size > MAX_CONNECTIONS) {
      log('connection_limit');
      socket.close(1013, 'Server busy');
      return;
    }
    alive.add(socket);
    socket.on('pong', () => alive.add(socket));
    socket.on('close', () => {
      alive.delete(socket);
      rooms.disconnect(socket);
    });
    let budget = MESSAGE_BURST;
    let last = performance.now();
    socket.on('message', (data, isBinary) => {
      if (socket.readyState !== WebSocket.OPEN) return;
      const now = performance.now();
      budget = Math.min(MESSAGE_BURST, budget + (now - last) * MESSAGES_PER_SECOND / 1000);
      last = now;
      if (budget < 1) {
        log('rate_limited');
        reject(socket, 'rate_limited');
        socket.close(1008, 'Rate limit');
        return;
      }
      budget--;
      const { message, error } = decode(data, isBinary);
      const code = error ?? rooms.handle(socket, message);
      if (code) reject(socket, code);
    });
  });

  http.listen(port, host);
  await once(http, 'listening');
  const heartbeat = setInterval(() => {
    for (const socket of sockets.clients) {
      if (!alive.delete(socket)) {
        socket.terminate();
        continue;
      }
      socket.ping();
    }
  }, heartbeatMs);
  const stepMs = 1000 / tickHz;
  let lastTick = performance.now();
  let accumulator = 0;
  const simulation = setInterval(() => {
    const now = performance.now();
    accumulator = Math.min(accumulator + now - lastTick, stepMs * 5);
    lastTick = now;
    while (accumulator >= stepMs) {
      rooms.tick();
      accumulator -= stepMs;
    }
  }, Math.floor(stepMs));
  const address = http.address();
  log('server_started', { host: address.address, port: address.port, protocolVersion: VERSION });

  let closing;
  function close() {
    if (closing) return closing;
    closing = Promise.all([
      new Promise((done, fail) => http.close((error) => error ? fail(error) : done())),
      new Promise((done) => sockets.close(done)),
    ]);
    clearInterval(heartbeat);
    clearInterval(simulation);
    rooms.clear();
    for (const socket of sockets.clients) socket.terminate();
    return closing;
  }

  return { port: address.port, close };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    const port = Number(process.env.PORT ?? 8080);
    if (!Number.isInteger(port) || port < 1 || port > 65535) throw new RangeError('PORT must be 1–65535');
    const tickHz = Number(process.env.MANALAB_TICK_HZ ?? 20);
    const host = process.env.HOST ?? '0.0.0.0';
    const server = await startRoomServer({ port, host, tickHz });
    function stop() {
      server.close().catch((error) => {
        jsonLog('shutdown_failed', { code: error.code, message: error.message });
        process.exitCode = 1;
      });
    }
    process.once('SIGINT', stop);
    process.once('SIGTERM', stop);
  } catch (error) {
    jsonLog('startup_failed', { code: error.code, message: error.message });
    process.exitCode = 1;
  }
}
