extends SceneTree

const Manager := preload("res://net/MultiplayerManager.gd")
const Status := Manager.Status

class TestGame extends "res://game/main.gd":
	var test_direction := Vector2.ZERO
	func _load_world() -> void:
		pass
	func _direction() -> Vector2:
		return test_direction

var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func _wait(predicate: Callable, description: String, seconds := 4.0) -> bool:
	var limit := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < limit:
		if predicate.call():
			_check(true, description)
			return true
		await process_frame
	_check(false, description)
	return false

func _tap(control: Control) -> void:
	var point := control.get_global_transform_with_canvas() * (control.size * 0.5)
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 8
		event.position = point
		event.pressed = down
		root.push_input(event, true)

func _client(address: String) -> Manager:
	var client := Manager.new()
	root.add_child(client)
	client.connect_to_server(address)
	return client

func _positions_match(a: Manager, b: Manager, c: Manager) -> bool:
	for id: String in [a.player_id, b.player_id, c.player_id]:
		if not a.positions.has(id) or not b.positions.has(id) or not c.positions.has(id):
			return false
		var first := Vector2(a.positions[id].x, a.positions[id].y)
		if first.distance_to(Vector2(b.positions[id].x, b.positions[id].y)) > 0.02 \
				or first.distance_to(Vector2(c.positions[id].x, c.positions[id].y)) > 0.02:
			return false
	return true

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Pass the loopback room server URL after --")
		quit(1)
		return
	_check(Manager.endpoint("wss://example.invalid/") == "wss://example.invalid/ws", "WSS URL uses the server path")
	_check(Manager.endpoint("ws://example.invalid").is_empty(), "non-loopback plaintext URL rejected")

	var game := TestGame.new()
	root.add_child(game)
	game._embark("farmer", "Offline")
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(640, 360)
	game._touch_enabled = true
	var hud := game.hud
	hud.set_touch_enabled(true)
	var a := game.room_session
	_check(a.status == Status.DISCONNECTED, "offline game does not connect automatically")
	hud.show_menu(true)
	var offline := game.state.duplicate(true)
	await process_frame
	_tap(hud._lobby_button)
	await process_frame
	await process_frame
	_check(hud._lobby_menu.visible, "touch opens online lobby")
	_check(root.get_visible_rect().encloses(hud._lobby_menu.get_global_rect()), "lobby fits compact landscape")
	_tap(hud._lobby_url)
	_check(hud._lobby_url.has_focus() and hud._lobby_url.is_editing(),
		"touch opens the lobby server URL editor")
	hud._lobby_url.text = args[0]
	_tap(hud._connect_button)
	if not await _wait(func(): return a.status == Status.READY, "Godot UI connects to the Node server"):
		push_error("Connection status: %s; %s" % [a.status, a.error_message])
		_finish()
		return
	_tap(hud._create_room_button)
	if not await _wait(func(): return a.status == Status.IN_ROOM, "Godot UI creates a room"):
		_finish()
		return
	_check(Manager.valid_code(a.room_code) and hud._lobby_status.text.contains(a.room_code), "room code displayed")
	var b := _client(args[0])
	var c := _client(args[0])
	if not await _wait(func(): return [b.status, c.status] == [Status.READY, Status.READY],
		"two other Godot transports connect"):
		_finish()
		return
	b.join_room(a.room_code.to_lower())
	await _wait(func(): return b.players.size() == 2 and a.players == b.players, "two clients see the same room")
	_tap(hud._enter_room_button)
	await _wait(func(): return game._in_multiplayer and not hud.menu_open(), "enters the shared town")
	_check(not hud.travel_button.visible and hud.atlas.goal.is_empty() \
		and hud.objective.text.contains("暂不可转场"), "shared town HUD does not advertise offline travel")
	var a_start: Dictionary = a.positions[a.player_id].duplicate()
	var b_start: Dictionary = a.positions[b.player_id].duplicate()
	game.test_direction = Vector2.UP
	b.set_movement(Vector2.LEFT)
	await _wait(func(): return a.positions[a.player_id].y < a_start.y - 0.3 \
		and a.positions[b.player_id].x < b_start.x - 0.3, "two players move simultaneously")
	c.join_room(a.room_code)
	await _wait(func(): return c.players.size() == 3 and a.players == c.players and b.players == c.players,
		"third player admitted and roster broadcast")
	_check(c.positions[a.player_id].y < a_start.y - 0.3, "late join receives current authoritative positions")
	var c_start: float = c.positions[c.player_id].x
	c.set_movement(Vector2.RIGHT)
	await _wait(func(): return c.positions[c.player_id].x > c_start + 0.3 \
		and a.positions[a.player_id].y < a_start.y - 0.6 \
		and b.positions[b.player_id].x < b_start.x - 0.6, "three clients move simultaneously")
	game.test_direction = Vector2.ZERO
	b.set_movement(Vector2.ZERO)
	c.set_movement(Vector2.ZERO)
	await create_timer(0.5).timeout
	await _wait(func(): return _positions_match(a, b, c), "all three clients converge on the same positions")
	_check(game.state.players.size() == 3 and game.local_id == a.player_id,
		"game state contains each server identity once with local ownership")
	var world := preload("res://world/world.gd").new()
	game.add_child(world)
	world.render(game.state, a.player_id, 0.1)
	var actors: Dictionary = world._actors.duplicate()
	_check(actors.size() == 3 and actors.has(a.player_id) and actors.has(b.player_id) and actors.has(c.player_id),
		"existing 3D world spawns exactly one actor per player")
	var visual_state: Dictionary = game.state.duplicate(true)
	var actor: Node3D = actors[b.player_id].node
	var before: Vector3 = actor.position
	visual_state.players[b.player_id].x += 2.0
	var target: float = visual_state.players[b.player_id].x
	var camera_before: Vector3 = world._look
	world.render(visual_state, a.player_id, 0.05)
	_check(actor.position.x > before.x and actor.position.x < target,
		"remote actor interpolates rather than snapping")
	_check(world._actors[b.player_id].node == actor and world._look == camera_before,
		"updates reuse actors and camera remains focused on local player")
	var last_tick: int = a._world_tick
	var last_positions: Dictionary = a.positions.duplicate(true)
	var stale := {"v": Manager.PROTOCOL_VERSION, "type": "player_state", "roomCode": a.room_code, "revision": a._revision,
		"tick": last_tick - 1, "players": []}
	for member: Dictionary in a.players:
		stale.players.append({"playerId": member.playerId, "x": 40, "y": 0, "stamina": 60})
	a._receive(JSON.stringify(stale))
	_check(a.positions == last_positions, "stale positions are ignored")
	var d := _client(args[0])
	if not await _wait(func(): return d.status == Status.READY, "fourth Godot transport connects"):
		_finish()
		return
	d.join_room(a.room_code)
	await _wait(func(): return d.error_code == "room_full" and d.status == Status.READY, "fourth player rejected")
	_check(hud._lobby_roster.text.contains("3/3"), "HUD displays roster capacity")
	await create_timer(2.1).timeout
	_check(a.status == Status.IN_ROOM and b.status == Status.IN_ROOM and c.status == Status.IN_ROOM,
		"Godot handles server WebSocket heartbeats without JSON pings")

	var old_id := b.player_id
	var old_position: Dictionary = b.positions[old_id].duplicate()
	b._peer.close()
	await _wait(func(): return b.status == Status.RECONNECTING and a.players.size() == 3 and not a.players[1].connected,
		"transport interruption reserves the old seat")
	_check(not game.state.players.has(old_id), "disconnected player is removed from the game scene state")
	world.render(game.state, a.player_id, 0.05)
	_check(not world._actors.has(old_id) and world._actors.size() == 2, "3D actor removed after disconnect")
	await _wait(func(): return b.status == Status.IN_ROOM and b.player_id == old_id and a.players == b.players \
		and a.players[1].connected, "reconnect restores the old identity and roster")
	_check(game.state.players.has(old_id) and Vector2(b.positions[old_id].x, b.positions[old_id].y).distance_to(
		Vector2(old_position.x, old_position.y)) < 0.5, "reconnect restores the player and last position")
	world.render(game.state, a.player_id, 0.05)
	_check(world._actors.has(old_id) and world._actors.size() == 3, "reconnected actor is spawned exactly once")

	hud.show_menu(true)
	await process_frame
	_tap(hud._leave_room_button)
	await _wait(func(): return a.status == Status.READY and a.players.is_empty() and b.players.size() == 2,
		"leave confirmation clears the UI client and releases its seat")
	_check(not game._in_multiplayer and game.state == offline, "leaving restores the original offline state")
	a.join_room(c.room_code)
	await _wait(func(): return a.status == Status.IN_ROOM, "client can join again without reconnecting")
	game.set_process(false)
	hud.show_menu(false)
	await _wait(func(): return a.status == Status.DISCONNECTED and b.players.size() == 2,
		"return to offline leaves the room and disconnects")
	_check(game._offline_state == offline, "joining, leaving and reconnecting preserve the local campaign")
	_finish()

func _finish() -> void:
	print("Manalab Godot multiplayer: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
