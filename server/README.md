# Manalab WebSocket room server

This Node.js 22+ service provides authoritative room membership and town movement. The [Godot lobby](../Godot/README.md) connects to it. Godot remains playable offline; online quests, combat and campaign persistence are not implemented.

## Phase 1: repository findings

- The repository contains both Unity and a separate [Godot 4.5 project](../Godot/project.godot); validation uses Godot 4.5.1. The entry is [game/main.tscn](../Godot/game/main.tscn), a `Node` driven by [main.gd](../Godot/game/main.gd), not a separate physics player controller. There are no autoloads.
- `main.gd` collects keyboard/touch input and routes actions to the offline state or the online session. [rules.gd](../Godot/game/rules.gd) owns movement and collisions, with speed and resource parameters in [config.gd](../Godot/game/config.gd) and geometry in [layout.gd](../Godot/world/layout.gd). [world.gd](../Godot/world/world.gd) interpolates party visuals and follows the local player with the camera.
- The same rules own attributes, turns, action/movement budgets, range, body-part effects, seeded rolls, and quests. [inventory.gd](../Godot/game/inventory.gd) and the rules hold bag and equipment state. Offline progress is process-local, not a save/load system.
- The retired online path used a player host to execute rules and stored room snapshots rather than campaign saves. The [export presets](../Godot/export_presets.cfg) target Windows x64 and single-threaded Web with GL Compatibility. [touch_controls.gd](../Godot/game/touch_controls.gd) and [touch_router.gd](../Godot/game/touch_router.gd) already provide joystick and action input; do not add a duplicate overlay.

## Incremental plan

1. Inventory the project and verify the existing offline tests and Web build.
2. Build and test a standalone room service and versioned protocol.
3. Add a Godot `WebSocketPeer` session adapter and connect it to the HUD; keep the offline path independent.
4. Run authoritative town movement in Node with fixed ticks and parity checks against Godot's movement/collision rules. Keep online interactions and all combat disabled until their existing rules can run authoritatively.
5. Reuse existing touch UI and validate Android/iOS against two desktop clients. Integrate turns using the verified authority, keeping roll state server-side while serializing only client-visible state. Preserve the game's health, stamina, spirit, and area Mana rules.
6. Add versioned GitHub campaign snapshots and recovery with server-only credentials, then Render/WSS deployment, cold-start/reconnect handling, and end-to-end verification.

## Run locally

```powershell
Set-Location .\server
npm ci
npm test
npm start
```

HTTP `GET http://127.0.0.1:8080/health` returns `{"status":"ok","protocolVersion":2}`. Connect a WebSocket client to `ws://127.0.0.1:8080/ws`. Set `PORT` to override `8080`. The executable listens on `0.0.0.0`; set `HOST=127.0.0.1` for loopback-only development. The programmatic test fixture defaults to loopback.

## Render playtest setup

The root [render.yaml](../render.yaml) describes a Free Web Service on `feature/multiplayer-playtest`, rooted at `server`, with `npm ci`, `npm start`, `/health`, and server-only build filters. After the branch is available on GitHub, create a Blueprint from that branch, or create a Web Service manually with those same settings and choose the region closest to the players. Blueprint services default to Oregon; add the appropriate `region` to the Blueprint before creation if another region is preferable. No secrets are required. Render supplies `PORT`; TLS is terminated by Render.

After deployment, check `https://<service>.onrender.com/health`, then enter `wss://<service>.onrender.com` in the Godot lobby. An HTTPS-hosted Web build must use WSS, not WS. The URL is not preconfigured: obtain it from the actual service and share it with testers. Verify protocol v2, three-player admission, fourth-player rejection, movement and reconnect against the deployed service before announcing the playtest.

Render Free instances can sleep or restart; room state and reconnect tokens are in memory and disappear on restart. A cold start can delay connections. This setup has not itself deployed or verified a public service.

## Remote playtest checklist

- On Windows, another desktop/browser, and a real mobile browser, enter the same WSS URL and join the same room.
- Verify each player controls only their own character and sees both remote players move; repeat with a late joiner.
- Disconnect and reconnect within the reservation window; confirm the identity and position return. Confirm a fourth player is rejected.
- Leave online mode and verify the independent offline game still works. Record browser/device versions and any connection or performance failures.
- Only town walking is networked; quests, scene transitions, combat and persistence remain offline.

Set `MANALAB_TICK_HZ` to an integer from 10 to 60 (default `20`) before starting the server. It advances the simulation in fixed steps, with a five-step catch-up cap to avoid runaway work when the process stalls. Active clients refresh their direction every 250 ms, safely below the existing rate limit; an input expires after 750 ms without a refresh. Stop commands may take up to 250 ms to send. Position broadcasts are capped at 10 Hz and only sent when a position or the one-decimal displayed stamina value changes; the server retains full stamina precision. The existing Godot 3D renderer interpolates toward the latest position with factor `1 - exp(-14 * delta)` and snaps only beyond 6 meters. There is no client prediction.

The server's [town data](src/town.json) and movement port mirror Godot's [layout](../Godot/world/layout.gd), [configuration](../Godot/game/config.gd), and town movement collision/sliding rules. The Godot integration test compares the data and obstacle collision results against the actual rules; changes to those sources must update the server data and keep the parity test passing. Online movement is currently limited to town and walking, which does not consume stamina; it does not advance quests, time, combat, inventory, or the offline campaign.

## JSON protocol v2

Version 2 adds authoritative movement and is incompatible with the phase 3 v1 client. Update client and server together. Send one UTF-8 JSON object per text message. Every object includes `"v":2`. In requests use only the fields listed, plus `v` and `type`.

| Client `type` | Fields | Reply |
| --- | --- | --- |
| `create_room` | none | `room_joined` |
| `join_room` | `roomCode` (10 uppercase hex characters) | `room_joined` |
| `resume_room` | `roomCode`, `resumeToken` from `room_joined` | `room_joined` with the same identity |
| `leave_room` | none | `room_left` with `roomCode` |
| `player_input` | `seq` (increasing nonnegative integer), `dx`, `dy` (finite direction vector with length ≤ 1) | No acknowledgement; updates arrive in `player_state` |

For example, send `{"v":2,"type":"create_room"}`, then give the returned `roomCode` to the other clients. Do not share `resumeToken`: it authorizes resuming that seat. The server issues the `playerId`; a client cannot supply one.

- `room_joined` includes `roomCode`, `revision`, `players`, your `playerId` and your `resumeToken`. Each roster entry is `{ "playerId": "...", "connected": true }`. Each membership change increments the room revision and sends the other connected members `room_snapshot` with `roomCode`, `revision`, and the complete roster (no tokens).
- `room_joined` and `room_snapshot` additionally contain `world: {tick, players:[{playerId,x,y,stamina}]}`. Coordinates are Godot's town `(x,y)` plane (world X/Z). A joiner receives the complete current state; reserved disconnected members retain their position and stamina until the reservation expires. Connected clients receive `player_state` with `roomCode`, roster `revision`, `tick`, and the same complete `players` array. The client discards older ticks or roster revisions and removes disconnected avatars.
- Input is bound to the sender's connection, not a supplied player ID; the server rejects stale sequence numbers, invalid vectors, and extra fields. Sequence numbers restart after resuming. Inputs stop on disconnect or expiry. Positions and stamina are server-computed; clients do not send either value.
- A room has at most three seats, including disconnected reservations. `leave_room` releases the seat and invalidates its token immediately; a disconnect reserves the seat for 60 seconds after detection. Rooms have no privileged player host and disappear when their final seat is removed. Rooms and tokens do not survive a restart.
- The server sends WebSocket Ping control frames every 15 seconds and drops a client that misses a Pong by the next tick. WebSocket implementations should respond at the transport layer; no JSON heartbeat is needed.
- Invalid requests receive `error` with a stable `code` and readable `message` (e.g. `invalid_message`, `room_full`, `invalid_resume_token`). `player_connected` means the previous socket has not yet dropped; wait and retry. A burst over the per-connection budget (16 messages, replenishing 8 per second) receives `rate_limited` and closes with code 1008. Frames over 2 KiB are rejected at the WebSocket layer. The process caps active connections and in-memory rooms at 128 each.
- Combat, interactions, area transitions, and saves are deliberately not accepted by this protocol implementation.

The automated suite uses real WebSocket loopback connections. It covers three-player admission, fourth-player rejection, roster consistency, explicit leave, reconnect and reservation expiry, message validation, rate limiting, and the health endpoint. It is not a Godot or mobile-device multiplayer test.

To also test the actual Godot client against this server on an ephemeral loopback port:

```powershell
npm run test:godot -- "<Godot-4.5-console.exe>"
```

The Godot suite compares town movement data and collision cases with the original Godot rules and uses four local `WebSocketPeer` clients (one through the game HUD) to verify admission, simultaneous movement, late join, interpolation, actor lifecycle, reconnect, and leaving without altering the offline campaign. Its touch input is simulated, not an Android or iOS device test.
