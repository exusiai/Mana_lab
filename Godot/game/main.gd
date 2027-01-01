extends Node

const R = preload("res://game/rules.gd")
const C = preload("res://game/config.gd")
const Hud = preload("res://game/hud.gd")
const Creation = preload("res://game/creation.gd")
const WORLD_SCRIPT := "res://world/world.gd"
const SESSION_SCRIPT := "res://net/session.gd"
const LOCAL := "local"
const OFFLINE_MOVE_STEP := 0.10
const ONLINE_MOVE_STEP := 0.25
const TICK_STEP := 0.20

var world: Node3D
var hud: CanvasLayer
var creation: CanvasLayer
var session: Node
var state: Dictionary
var _offline_state: Dictionary
var local_id := LOCAL
var online := false
var paused := false
var room := ""
var host := false
var _move_dt := 0.0
var _tick_dt := 0.0
var _last_direction := Vector2.ZERO
var _last_move_warning := -1000
var _avatar := ""
var _display_name := ""
var _wait_for_movement_release := false
var _running_motion := false

func _ready() -> void:
	get_window().min_size = Vector2i(640, 400)
	hud = Hud.new()
	_load_world()
	add_child(hud)
	hud.action_requested.connect(_action)
	hud.network_requested.connect(_network_request)
	hud.restart_requested.connect(_restart)
	_restart()
	hud.hide()
	creation = Creation.new()
	creation.confirmed.connect(_embark)
	add_child(creation)

func _embark(avatar: String, display_name: String) -> void:
	_avatar = avatar
	_display_name = display_name
	_offline_state.players[LOCAL]["avatar"] = _avatar
	_offline_state.players[LOCAL]["display_name"] = _display_name
	_wait_for_movement_release = true
	creation.hide()
	creation.queue_free()
	creation = null
	hud.show()
	_set_snapshot(_offline_state, LOCAL)

func _load_world() -> void:
	if not ResourceLoader.exists(WORLD_SCRIPT):
		return
	var script := load(WORLD_SCRIPT) as Script
	if script and script.can_instantiate():
		world = script.new()
		add_child(world)

func _ensure_session() -> bool:
	if is_instance_valid(session):
		return true
	if not ResourceLoader.exists(SESSION_SCRIPT):
		hud.show_notice("本地试玩已就绪，当前构建不含联机模块。")
		return false
	var script := load(SESSION_SCRIPT) as Script
	if not script or not script.can_instantiate():
		hud.show_notice("无法加载联机模块，可继续离线游戏。")
		return false
	session = script.new()
	session.connect("updated", _on_snapshot)
	session.connect("notice", _on_notice)
	session.connect("room_changed", _on_room_changed)
	session.connect("paused", _on_paused)
	add_child(session)
	return true

func _restart() -> void:
	if online:
		return
	_tick_dt = 0.0
	_move_dt = 0.0
	_running_motion = false
	local_id = LOCAL
	_offline_state = R.initial([LOCAL])
	if not _avatar.is_empty():
		_offline_state.players[LOCAL]["avatar"] = _avatar
		_offline_state.players[LOCAL]["display_name"] = _display_name
	hud.reset_ending()
	_set_snapshot(_offline_state, LOCAL)
	if not world:
		hud.show_notice("场景模块尚未就绪，可使用右上角区域图探索。")

func _process(delta: float) -> void:
	if creation:
		if world and world.has_method("set_running"):
			world.call("set_running", false)
		return
	var can_move: bool = not (hud.menu_open() or paused or state.ending or state.failed) and state.players.has(local_id)
	if can_move:
		can_move = not R.critical(state.players[local_id]) and (not state.battle.active or (
			state.battle.actor == local_id and state.battle.moved < C.MOVE_LIMIT - 0.00001))
	var direction := _direction() if can_move else Vector2.ZERO
	if _wait_for_movement_release:
		_wait_for_movement_release = _movement_key_pressed()
		direction = Vector2.ZERO
	var running := not online and not direction.is_zero_approx() and Input.is_physical_key_pressed(KEY_SHIFT)
	if world:
		if world.has_method("set_running"):
			world.call("set_running", running and _running_motion and direction == _last_direction)
		world.call("render", state, local_id, delta)
	if not online:
		_tick_dt += delta
		if _tick_dt >= TICK_STEP:
			var step := minf(C.TICK_DT_MAX, _tick_dt)
			_tick_dt = 0.0
			if not hud.menu_open() and not state.battle.active and not state.ending and not state.failed:
				_action({"kind": "tick", "dt": step})
	if direction != _last_direction:
		_move_dt = 0.0
		_last_direction = direction
	if not running:
		_running_motion = false
	if direction.is_zero_approx():
		return
	_move_dt += delta
	if _move_dt >= (ONLINE_MOVE_STEP if online else OFFLINE_MOVE_STEP):
		var step := minf(C.MOVE_DT_MAX, _move_dt)
		_move_dt = 0.0
		var move := {"kind": "move", "dx": direction.x, "dy": direction.y, "dt": step}
		if not online:
			move["running"] = running
		_action(move)

func _movement_key_pressed() -> bool:
	for key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT, KEY_SHIFT]:
		if Input.is_physical_key_pressed(key):
			return true
	return false

func _direction() -> Vector2:
	var right := Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
	var left := Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
	var down := Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
	var up := Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
	return Vector2(int(right) - int(left), int(down) - int(up))

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if creation:
		return
	if event.physical_keycode == KEY_ESCAPE:
		if not state.ending or hud.menu_open():
			hud.show_menu(not hud.menu_open())
		get_viewport().set_input_as_handled()
	elif not hud.menu_open() and not paused and not state.ending:
		match event.physical_keycode:
			KEY_E, KEY_F: hud.primary_action()
			KEY_SPACE: hud.end_active_turn()

func _action(action: Dictionary) -> void:
	if creation:
		return
	if online:
		if not paused and is_instance_valid(session):
			session.call("submit", action)
		return
	var result := R.apply(state, local_id, action, true)
	var npc: bool = action.kind == "interact" and action.get("point") == "npc"
	if not result.has("state"):
		if npc and result.error == C.NPC_DIALOGUE:
			_say_npc(result.error)
		elif action.kind != "move":
			hud.show_notice(result.error)
		elif result.error.begins_with("体力不足"):
			var now := Time.get_ticks_msec()
			if now - _last_move_warning >= 2500:
				_last_move_warning = now
				hud.show_notice(result.error)
		if action.kind == "move":
			_running_motion = false
		return
	_offline_state = result.state
	_set_snapshot(_offline_state, LOCAL)
	if action.kind == "move":
		_running_motion = action.get("running", false)
	elif npc:
		_say_npc(C.NPC_DIALOGUE)
	elif action.kind in ["cast", "attack"] and world and world.has_method("show_action"):
		world.call("show_action", action.kind, local_id)

func _say_npc(text: String) -> void:
	if world and world.has_method("say_npc"):
		world.call("say_npc", text)
	else:
		hud.show_notice(text)

func _set_snapshot(next: Dictionary, id: String) -> void:
	var was_ending: bool = not state.is_empty() and state.ending
	state = next
	local_id = id
	if was_ending and not state.ending:
		hud.reset_ending()
	hud.refresh(state, local_id, online, paused, room, host)
	if not was_ending and state.ending:
		hud.play_ending()

func _network_request(operation: String, code: String) -> void:
	if not _ensure_session():
		return
	match operation:
		"host", "join":
			if online:
				return
			online = true
			paused = true
			hud.network_updated(online, paused, room, host)
			if operation == "host":
				session.call("host_room")
			else:
				session.call("join_room", code)
		"reconnect":
			if online:
				session.call("reconnect")
		"leave":
			if online:
				session.call("leave")

func _on_snapshot(snapshot: Dictionary, id: String) -> void:
	if not online or not snapshot.has("players") or not snapshot.players.has(id):
		return
	_set_snapshot(snapshot, id)

func _on_notice(text: String) -> void:
	if online:
		hud.show_notice(text)

func _on_room_changed(code: String, is_host: bool) -> void:
	room = code
	host = is_host
	if room.is_empty():
		online = false
		paused = false
		_set_snapshot(_offline_state, LOCAL)
	hud.network_updated(online, paused, room, host)

func _on_paused(value: bool) -> void:
	if not online:
		return
	paused = value
	hud.network_updated(online, paused, room, host)
	if not paused and not room.is_empty():
		hud.show_menu(false)
