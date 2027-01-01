extends Node

const R = preload("res://game/rules.gd")
const C = preload("res://game/config.gd")
const Hud = preload("res://game/hud.gd")
const Creation = preload("res://game/creation.gd")
const TouchRouter = preload("res://game/touch_router.gd")
const MultiplayerManager = preload("res://net/MultiplayerManager.gd")
const WORLD_SCRIPT := "res://world/world.gd"
const LOCAL := "local"
const OFFLINE_MOVE_STEP := 0.10
const TICK_STEP := 0.20

var world: Node3D
var hud: CanvasLayer
var creation: CanvasLayer
var room_session: MultiplayerManager
var state: Dictionary
var _offline_state: Dictionary
var local_id := LOCAL
var _in_multiplayer := false
var _last_room_status := MultiplayerManager.Status.DISCONNECTED
var _move_dt := 0.0
var _tick_dt := 0.0
var _last_direction := Vector2.ZERO
var _last_move_warning := -1000
var _avatar := ""
var _display_name := ""
var _wait_for_movement_release := false
var _running_motion := false
var _touch_router := TouchRouter.new()
var _touch_enabled := false
var _surface_size := Vector2.ZERO
var _surface_poll := 0.0

func _ready() -> void:
	Input.emulate_mouse_from_touch = false
	_touch_enabled = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	if OS.has_feature("web"):
		_surface_size = TouchRouter.surface_size(get_window())
	if not _touch_enabled and not OS.has_feature("web"):
		get_window().min_size = Vector2i(640, 400)
	hud = Hud.new()
	_load_world()
	add_child(hud)
	room_session = MultiplayerManager.new()
	add_child(room_session)
	hud.bind_multiplayer(room_session)
	room_session.changed.connect(_multiplayer_changed)
	room_session.positions_changed.connect(_refresh_multiplayer_state)
	hud.multiplayer_entered.connect(_enter_multiplayer)
	hud.action_requested.connect(_action)
	hud.restart_requested.connect(_restart)
	hud.input_blocked.connect(_reset_touch_input)
	hud.set_touch_enabled(_touch_enabled)
	_restart()
	hud.hide()
	creation = Creation.new()
	creation.confirmed.connect(_embark)
	add_child(creation)
	creation.set_touch_enabled(_touch_enabled)

func _embark(avatar: String, display_name: String) -> void:
	_touch_router.clear()
	_avatar = avatar
	_display_name = display_name
	_offline_state.players[LOCAL]["avatar"] = _avatar
	_offline_state.players[LOCAL]["display_name"] = _display_name
	_wait_for_movement_release = true
	creation.hide()
	creation.queue_free()
	creation = null
	hud.show()
	hud.refresh_layout()
	_set_snapshot(_offline_state, LOCAL)

func _load_world() -> void:
	if not ResourceLoader.exists(WORLD_SCRIPT):
		return
	var script := load(WORLD_SCRIPT) as Script
	if script and script.can_instantiate():
		world = script.new()
		add_child(world)

func _restart() -> void:
	_tick_dt = 0.0
	_move_dt = 0.0
	_running_motion = false
	local_id = LOCAL
	_sync_world_mode()
	_offline_state = R.initial([LOCAL])
	if not _avatar.is_empty():
		_offline_state.players[LOCAL]["avatar"] = _avatar
		_offline_state.players[LOCAL]["display_name"] = _display_name
	hud.reset_ending()
	_set_snapshot(_offline_state, LOCAL)
	if not world:
		hud.show_notice("场景模块尚未就绪，可使用右上角区域图探索。")

func _process(delta: float) -> void:
	if OS.has_feature("web"):
		_surface_poll += delta
		if _surface_poll >= 0.25:
			_surface_poll = 0.0
			var browser_size := TouchRouter.surface_size(get_window())
			if browser_size != _surface_size:
				_surface_size = browser_size
				hud.refresh_layout()
				if creation:
					creation.refresh_layout()
	if creation:
		if world and world.has_method("set_running"):
			world.call("set_running", false)
		return
	if _in_multiplayer:
		_process_multiplayer(delta)
		return
	var can_move: bool = not (hud.input_blocked_now() or state.failed) and state.players.has(local_id)
	if can_move:
		can_move = not R.critical(state.players[local_id]) and (not state.battle.active or (
			state.battle.actor == local_id and state.battle.moved < C.MOVE_LIMIT - 0.00001))
	var direction := _direction() if can_move else Vector2.ZERO
	if _wait_for_movement_release:
		_wait_for_movement_release = _movement_key_pressed()
		direction = Vector2.ZERO
	var running: bool = not direction.is_zero_approx() and (
		Input.is_physical_key_pressed(KEY_SHIFT) or hud.touch.run_button.button_pressed)
	if world:
		if world.has_method("set_running"):
			world.call("set_running", running and _running_motion)
		world.call("render", state, local_id, delta)
		if state.battle.active and world.has_method("monster_screen_position"):
			hud.position_combat_target(world.call("monster_screen_position"))
	_tick_dt += delta
	if _tick_dt >= TICK_STEP:
		var step := minf(C.TICK_DT_MAX, _tick_dt)
		_tick_dt = 0.0
		if not hud.input_blocked_now() and not state.battle.active and not state.failed:
			_action({"kind": "tick", "dt": step})
	if direction.is_zero_approx() != _last_direction.is_zero_approx():
		_move_dt = 0.0
	_last_direction = direction
	if not running:
		_running_motion = false
	if direction.is_zero_approx():
		return
	_move_dt += delta
	if _move_dt >= OFFLINE_MOVE_STEP:
		var step := minf(C.MOVE_DT_MAX, _move_dt)
		_move_dt = 0.0
		_action({"kind": "move", "dx": direction.x, "dy": direction.y, "dt": step, "running": running})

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
	var keyboard := Vector2(int(right) - int(left), int(down) - int(up))
	return hud.touch.direction if keyboard.is_zero_approx() else keyboard

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(hud):
		hud._cancel_touch()

func _reset_touch_input() -> void:
	_touch_router.clear()
	_move_dt = 0.0
	_last_direction = Vector2.ZERO
	_running_motion = false

func _input(event: InputEvent) -> void:
	if not is_instance_valid(hud) or not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	get_viewport().set_input_as_handled()
	if not _touch_enabled:
		_touch_enabled = true
		hud.set_touch_enabled(true)
		if creation:
			creation.set_touch_enabled(true)
	var index: int = event.index
	var point: Vector2 = event.position
	if hud.touch.finger == index:
		if event is InputEventScreenDrag:
			hud.touch.update_finger(point)
		elif not event.pressed or event.canceled:
			hud.touch.reset(false)
		return
	var layers: Array = creation.touch_layers() if creation else hud.touch_layers()
	if event is InputEventScreenDrag:
		_touch_router.drag(index, point)
	elif event.pressed and not event.canceled:
		if creation or hud.input_blocked_now() or state.failed or not hud.touch.start(index, point):
			_touch_router.press(index, layers, point)
	else:
		_touch_router.release(index, layers, point, event.canceled)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if creation:
		return
	if event.physical_keycode == KEY_ESCAPE:
		if hud.menu_open():
			hud.close_modal()
		elif not state.ending and not hud.portrait_notice.visible:
			hud.show_menu(true)
		get_viewport().set_input_as_handled()
	elif not hud.menu_open() and not state.ending:
		match event.physical_keycode:
			KEY_E, KEY_F: hud.primary_action()
			KEY_SPACE: hud.end_active_turn()

func _action(action: Dictionary) -> void:
	if creation:
		return
	if _in_multiplayer:
		if action.get("kind") != "tick":
			hud.show_notice("联机模式目前仅支持城镇移动。")
		return
	var kind: String = action.kind
	var point: String = action.get("point", "")
	if kind == "interact" and point in ["blacksmith", "apothecary"]:
		if state.area == "town" and not state.battle.active and not state.failed and not R.critical(state.players[local_id]) \
			and R.can_reach(state, state.players[local_id], point):
			hud.open_inventory(point)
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
	var previous_monster := R.active_monster(state).duplicate(true) if state.battle.active else {}
	_offline_state = result.state
	_set_snapshot(_offline_state, LOCAL)
	if action.kind == "move":
		_running_motion = action.get("running", false)
	elif npc:
		_say_npc(C.NPC_DIALOGUE)
	elif kind in ["buy", "equip", "use"]:
		hud.show_notice(str(state.log.back()))
	elif action.kind in ["cast", "attack"] and world and world.has_method("show_action"):
		world.call("show_action", action.kind, local_id)
		var monster := R.active_monster(state)
		if not previous_monster.is_empty() and (
				monster.hp < previous_monster.hp or monster.limited != previous_monster.limited or monster.dead):
			world.call("monster_action", "hit")
	if result.get("enemy_action", "") == "attack" and world and world.has_method("monster_action"):
		world.call("monster_action", "attack")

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
	hud.refresh(state, local_id, _in_multiplayer,
		_in_multiplayer and room_session.status != MultiplayerManager.Status.IN_ROOM,
		room_session.room_code if _in_multiplayer else "", false)
	if not was_ending and state.ending:
		hud.play_ending()

func _sync_world_mode() -> void:
	if world and world.has_method("set_optional_content"):
		world.call("set_optional_content", not _in_multiplayer)

func _enter_multiplayer() -> void:
	if room_session.status != MultiplayerManager.Status.IN_ROOM or not room_session.positions.has(room_session.player_id):
		hud.show_notice("尚未收到房间位置。")
		return
	_in_multiplayer = true
	_last_room_status = room_session.status
	_wait_for_movement_release = true
	_sync_world_mode()
	_refresh_multiplayer_state()

func _multiplayer_changed() -> void:
	if not _in_multiplayer:
		return
	var previous_status := _last_room_status
	_last_room_status = room_session.status
	if room_session.room_code.is_empty():
		_in_multiplayer = false
		_sync_world_mode()
		_set_snapshot(_offline_state, LOCAL)
		if not room_session.error_message.is_empty():
			hud.show_notice(room_session.error_message)
	else:
		_refresh_multiplayer_state()
		if previous_status != MultiplayerManager.Status.RECONNECTING \
				and room_session.status == MultiplayerManager.Status.RECONNECTING:
			hud.show_notice("连接中断，正在重连房间。")

func _refresh_multiplayer_state() -> void:
	if not _in_multiplayer or not room_session.positions.has(room_session.player_id):
		return
	var ids: Array = []
	for member: Dictionary in room_session.players:
		if member.connected or member.playerId == room_session.player_id:
			ids.append(member.playerId)
	var next := R.initial(ids)
	for id: String in ids:
		if not room_session.positions.has(id):
			continue
		var pos: Dictionary = room_session.positions[id]
		next.players[id].x = pos.x
		next.players[id].y = pos.y
		next.players[id].s = pos.stamina
		if id == room_session.player_id:
			next.players[id]["avatar"] = _avatar
			next.players[id]["display_name"] = _display_name
	_set_snapshot(next, room_session.player_id)

func _process_multiplayer(delta: float) -> void:
	var can_move: bool = room_session.status == MultiplayerManager.Status.IN_ROOM and not hud.input_blocked_now()
	var direction := _direction() if can_move else Vector2.ZERO
	if _wait_for_movement_release:
		_wait_for_movement_release = _movement_key_pressed() or not hud.touch.direction.is_zero_approx()
		direction = Vector2.ZERO
	room_session.set_movement(direction)
	if world:
		world.call("set_running", false)
		world.call("render", state, local_id, delta)
