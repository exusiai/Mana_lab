extends SceneTree

const Main = preload("res://game/main.tscn")
const R = preload("res://game/rules.gd")
const C = preload("res://game/config.gd")
const Roster = preload("res://world/roster.gd")

class WorldSpy extends Node3D:
	var dialogue := PackedStringArray()
	var effects: Array[Array] = []
	var monster_actions := PackedStringArray()
	var running := false
	var renders := 0

	func render(_state: Dictionary, _actor: String, _delta: float) -> void:
		renders += 1

	func set_running(value: bool) -> void:
		running = value

	func say_npc(text: String) -> void:
		dialogue.append(text)

	func show_action(kind: String, actor: String) -> void:
		effects.append([kind, actor])

	func monster_action(kind: String) -> void:
		monster_actions.append(kind)

class TestGame extends "res://game/main.gd":
	func _load_world() -> void:
		world = WorldSpy.new()
		add_child(world)

var failures := 0
var checks := 0
var capture := false

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func _key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _tap(key: Key) -> void:
	_key(key, true)
	_key(key, false)

func _click(button: Button) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = button.get_global_transform_with_canvas() * (button.size * 0.5)
		event.pressed = pressed
		root.push_input(event, true)

func _shot(label: String) -> void:
	if not capture:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://../Logs/Godot45/%s.png" % label)
	_check(root.get_texture().get_image().save_png(path) == OK, "saved " + path)

func _place(game: Node, point: Vector2) -> void:
	game.state.players.local.x = point.x
	game.state.players.local.y = point.y
	game._set_snapshot(game.state, "local")

func _run() -> void:
	capture = DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args()
	var game: Node = Main.instantiate() if capture else TestGame.new()
	root.add_child(game)
	if not is_instance_valid(game.world):
		push_error("The world must load before creation acceptance can run.")
		quit(1)
		return
	var spy: WorldSpy = game.world as WorldSpy
	root.size = Vector2i(1280, 720)
	await process_frame
	var creation: CanvasLayer = game.creation
	var initial := R.pos(game.state.players.local)
	_check(creation.intro.visible and not creation.creator.visible and not game.hud.visible,
		"Chinese prologue opens before the roster or HUD")
	await _shot("opening-prologue")
	_key(KEY_W, true)
	_tap(KEY_E)
	_tap(KEY_ESCAPE)
	await create_timer(0.3).timeout
	_check(game.state.time == 0.0 and R.pos(game.state.players.local) == initial and game.state.quest.status == "unaccepted"
		and not game.hud.menu_open() and (capture or spy.renders == 0), "modal freezes time and blocks gameplay input")
	_tap(KEY_ENTER)
	await process_frame
	_check(creation.creator.visible and not creation.intro.visible, "Enter opens character creation")
	_check(creation.preview is TextureRect and creation.preview.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED,
		"creation displays an uncropped portrait instead of a 3D viewport")
	await _shot("creation-roster")

	var expected := {
		"adventurer_m": ["redmale", "男", "res://world/assets/characters/redmale.glb"],
		"farmer": ["bluemale", "男", "res://world/assets/characters/bluemale.glb"],
		"adventurer_f": ["purple", "女", "res://world/assets/characters/purple.glb"],
		"medieval": ["cyan", "女", "res://world/assets/characters/cyan.glb"],
		"witch": ["witch", "女", "res://world/assets/women/Witch_rigged.glb"],
	}
	var ids := {}
	var models := {}
	var portraits := {}
	var stage := Node3D.new()
	root.add_child(stage)
	_check(Roster.OPTIONS.size() == 5, "exactly five characters are available")
	for i in Roster.OPTIONS.size():
		var entry: Dictionary = Roster.OPTIONS[i]
		ids[entry.id] = true
		models[entry.model] = true
		portraits[entry.portrait] = true
		var identity: Array = expected.get(entry.id, [])
		_check(creation.selected == i and creation.name_edit.placeholder_text == entry.name
			and identity.size() == 3 and entry.gender == identity[1] and entry.model == identity[2]
			and entry.portrait.ends_with("/%s.jpeg" % identity[0])
			and creation.preview.texture != null and creation.preview.texture.resource_path == entry.portrait
			and entry.model.ends_with(".glb") and ResourceLoader.exists(entry.model),
			"keyboard selects the matching portrait and model: " + entry.name)
		var active := 0
		for button: Button in creation._role_buttons:
			active += int(button.button_pressed)
		_check(active == 1 and creation._role_buttons[i].button_pressed,
			"only the current character is highlighted: " + entry.name)
		var actor := Roster.create_actor(stage, entry.id, 2.0)
		var rig := actor.find_child("Skeleton3D", true, false) as Skeleton3D
		var player := actor.find_child("CharacterAnimation", true, false) as AnimationPlayer
		var meshes := actor.find_children("*", "MeshInstance3D", true, false)
		_check(rig != null and player != null and not meshes.is_empty() and (meshes[0] as MeshInstance3D).skin != null,
			"selected character has a skinned model and animation player: " + entry.name)
		if rig and player:
			var leg := rig.find_bone("UpperLeg.L")
			_check(leg >= 0, "character has a left leg bone: " + entry.name)
			for state in [[false, false, "Idle"], [true, false, "Walk"], [true, true, "Run"]]:
				Roster.animate(actor, state[0], state[1], 0.1)
				_check(player.current_animation == state[2] and player.get_animation(state[2]).loop_mode == Animation.LOOP_LINEAR,
					"character switches to looping " + state[2] + ": " + entry.name)
				if leg >= 0 and state[0]:
					player.stop()
					player.play(state[2])
					player.seek(0.0, true)
					var start := rig.get_bone_pose_rotation(leg)
					player.seek(player.get_animation(state[2]).length * 0.25, true)
					_check(start.angle_to(rig.get_bone_pose_rotation(leg)) > 0.05,
						"character leg moves during " + state[2] + ": " + entry.name)
		actor.free()
		_tap(KEY_RIGHT)
	stage.free()
	_check(models.size() == 5 and portraits.size() == 5 and ids.size() == 5,
		"all five characters have distinct IDs, models and portraits")
	root.size = Vector2i(640, 400)
	await process_frame
	await process_frame
	_check(root.get_visible_rect().encloses(creation.creator.get_global_transform_with_canvas()
			* Rect2(Vector2.ZERO, creation.creator.size))
		and root.get_visible_rect().encloses(creation.confirm_button.get_global_transform_with_canvas()
			* Rect2(Vector2.ZERO, creation.confirm_button.size))
		and creation.preview.size.x > 0, "the preview and confirmation stay on screen in a small window")
	var last := Roster.OPTIONS.size() - 1
	_click(creation._role_buttons[last])
	_check(creation.selected == last, "mouse clicks select a different appearance")
	creation.name_edit.grab_focus()
	creation.name_edit.text = "  艾瑞希尔  "
	_tap(KEY_LEFT)
	_check(creation.selected == last, "editing the name does not change appearance")
	await _shot("creation-compact")
	_tap(KEY_ENTER)
	await create_timer(0.18).timeout
	_check(not is_instance_valid(game.creation) and game.hud.visible
		and game.state.players.local.display_name == "艾瑞希尔" and game.state.players.local.avatar == Roster.OPTIONS[last].id
		and game.hud.local_label.text.begins_with("艾瑞希尔"), "Enter confirms the selected identity and updates HUD")
	_check(R.pos(game.state.players.local) == initial, "a movement key held across confirmation cannot move the traveler")
	game.set_process(false)
	_key(KEY_W, false)
	game._process(0.01)
	_key(KEY_W, true)
	game._process(0.1)
	var walked := R.pos(game.state.players.local).distance_to(initial)
	_key(KEY_SHIFT, true)
	var before := R.pos(game.state.players.local)
	game._process(0.1)
	game._process(0.0)
	var ran := R.pos(game.state.players.local).distance_to(before)
	_check(is_equal_approx(walked, 0.6) and is_equal_approx(ran, 1.0) and (capture or spy.running),
		"physical Shift drives faster movement and the world run flag")
	_key(KEY_SHIFT, false)
	before = R.pos(game.state.players.local)
	game._process(0.1)
	_check(is_equal_approx(R.pos(game.state.players.local).distance_to(before), 0.6) and (capture or not spy.running),
		"releasing Shift immediately restores walking")
	_key(KEY_W, false)

	_place(game, R.point("town", "npc") + Vector2(0, 1.4))
	game._action({"kind": "interact", "point": "npc"})
	game._action({"kind": "interact", "point": "npc"})
	_check(game.state.quest.status == "active" and not game.hud.log_label.text.contains(C.NPC_DIALOGUE)
		and (capture or spy.dialogue == PackedStringArray([C.NPC_DIALOGUE, C.NPC_DIALOGUE])),
		"initial and repeated conversation use world dialogue, not the journal")
	if capture:
		root.size = Vector2i(1280, 720)
		game.set_process(true)
		await create_timer(0.35).timeout
		_check(game.world._speech_panel.visible, "real world displays the NPC dialogue in the scene")
		await _shot("creation-dialogue")
		game.set_process(false)
	_place(game, R.point("town", "exit"))
	game._action({"kind": "travel"})
	_check(game.state.area == "dungeon" and game.state.players.local.display_name == "艾瑞希尔"
		and game.state.players.local.avatar == Roster.OPTIONS[last].id, "area transition retains the offline player identity")
	_place(game, R.pos(game.state.monster) + Vector2(0, 3.5))
	R._start_battle(game.state)
	game._action({"kind": "attack"})
	game._action({"kind": "cast"})
	_check(game.state.battle.acted and (capture or spy.effects == [["cast", "local"]]),
		"world effects only fire after successful actions, with the acting player ID")
	_check(capture or spy.monster_actions == PackedStringArray(["hit"]),
		"a successful spell impact dispatches the monster hit reaction")
	_place(game, R.pos(game.state.monster) + Vector2(0, 1.0))
	game.state.battle.acted = false
	game._action({"kind": "attack"})
	_check(capture or spy.effects == [["cast", "local"], ["attack", "local"]],
		"successful melee also dispatches a world effect")
	game._restart()
	_check(game.state.players.local.display_name == "艾瑞希尔" and game.state.players.local.avatar == Roster.OPTIONS[last].id,
		"restarting the journey retains the confirmed traveler")
	var default_game := TestGame.new()
	root.add_child(default_game)
	await process_frame
	_click(default_game.creation.enter_button)
	await process_frame
	_click(default_game.creation.confirm_button)
	_check(not is_instance_valid(default_game.creation)
		and default_game.state.players.local.display_name == Roster.OPTIONS[0].name,
		"mouse can open and confirm creation, using the roster name when the field is empty")
	print("Manalab creation: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
