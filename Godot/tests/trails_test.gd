extends SceneTree

const L := preload("res://world/layout.gd")
const R := preload("res://game/rules.gd")
const Trails := preload("res://world/trails.gd")
const World := preload("res://world/world.gd")
const Hud := preload("res://game/hud.gd")

var failures := 0
var checks := 0
var action: Dictionary = {}

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)

func _place(state: Dictionary, pos: Vector2) -> void:
	state.players.local.x = pos.x
	state.players.local.y = pos.y

func _apply(state: Dictionary, input: Dictionary) -> Dictionary:
	var result := R.apply(state, "local", input, true)
	if not result.has("state"):
		_check(false, str(result.error))
		return state
	return result.state

func _run() -> void:
	var world := World.new()
	root.add_child(world)
	var hud := Hud.new()
	root.add_child(hud)
	hud.action_requested.connect(func(value): action = value)
	var state := R.initial(["local"])
	var outside := {"kind": "travel", "point": "trail"}
	_check(not R.apply(state, "local", outside, true).has("state"), "Town gate requires proximity")
	_place(state, R.point("town", "trail"))
	hud.refresh(state, "local", true, false, "", false)
	hud.primary_action()
	world.render(state, "local", 0.0)
	_camera_edges(world)
	_check(action.is_empty() and not world.get("_area_data").town.fixtures.trail.visible
		and not R.apply(state, "local", outside).has("state"), "Town gate is unavailable online")
	world.set_optional_content(true)
	hud.refresh(state, "local", false, false, "", false)
	hud.primary_action()
	_check(action == outside, "Town south gate opens the trail offline")
	state = _apply(state, outside)
	var original_monster: Dictionary = state.monster.duplicate(true)
	var capture := "--screenshots" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	for area in L.TRAILS:
		_check(state.area == area and not state.battle.active, "Arrive safely at " + area)
		if state.area != area:
			break
		_check(is_equal_approx(state.mana[area].area / state.mana.town.area, 4.0), "Four times town area: " + area)
		for path in Trails.PATHS[area]:
			var route := L.town_street_points(path[1])
			var blocked := PackedVector2Array()
			for i in range(1, route.size()):
				if not R._clear(area, route[i - 1], route[i]):
					blocked.append(route[i])
			_check(blocked.is_empty(), "%s painted road must be traversable; first block: %s" %
				[area, "none" if blocked.is_empty() else str(blocked[0])])
		var chest := R.point(area, "trail_chest")
		_place(state, chest + Vector2(0, 1.2))
		world.render(state, "local", 0.0)
		var fixture: Node3D = world.get("_area_data")[area].fixtures.trail_chest
		var wolf: Node3D = world.get("_areas")[area].get_meta("wolf")
		_check(fixture.visible and wolf.visible and wolf.get_meta("clip", "") == "idle", "Chest plus animated small beast: " + area)
		var player_peer: Dictionary = state.players.local
		hud.refresh(state, "local", false, false, "", false)
		hud.primary_action()
		_check(action == {"kind": "interact", "point": "trail_chest"}, "Chest prompt: " + area)
		if capture:
			await process_frame
			await RenderingServer.frame_post_draw
			var directory := ProjectSettings.globalize_path("res://../Logs/Godot45")
			var written := DirAccess.make_dir_recursive_absolute(directory)
			if written == OK:
				written = root.get_texture().get_image().save_png(directory.path_join("trail-" + area + ".png"))
			_check(written == OK, "Save Godot screenshot for " + area)
		state = _apply(state, action)
		world.render(state, "local", 0.0)
		_check(not fixture.visible and state.loot[area].trail_chest and state.players.local.inventory.trail_chest == 1,
			"Chest pickup transfers inventory and hides fixture: " + area)
		_check(player_peer.inventory.get("trail_chest", 0) == 0 and not R.apply(state, "local", action, true).has("state"),
			"Chest cannot be collected twice: " + area)
		state = _apply(state, {"kind": "use", "item": "trail_chest"})
		var monster := R.pos(R.active_monster(state))
		_place(state, monster - Vector2(8.3, 0))
		state = _apply(state, {"kind": "move", "dx": 1, "dy": 0, "dt": 0.18})
		_check(state.battle.active, "Beast starts a real encounter: " + area)
		if state.battle.active:
			_place(state, monster - Vector2(1.0, 0))
			for attr in state.players.local.attrs:
				state.players.local.attrs[attr] = 100.0
			state = _apply(state, {"kind": "attack", "part": "body"})
			_check(not state.battle.active and R.active_monster(state).dead, "Beast defeat resolves locally: " + area)
		if L.POINTS[area].has("onward"):
			_place(state, R.point(area, "onward"))
			state = _apply(state, {"kind": "travel", "point": "onward"})
	_check(state.quest.status == "unaccepted" and not state.threat_defeated and state.monster == original_monster,
		"Side content leaves the main quest and dungeon beast unchanged")
	for i in range(L.TRAILS.size() - 1, -1, -1):
		var area: String = L.TRAILS[i]
		if state.area != area:
			_check(false, "Correct round-trip return from " + area)
			break
		_check(state.loot[area].trail_chest and state.trail_monsters[area].dead, "Local progress remains on revisit: " + area)
		_place(state, R.point(area, "exit"))
		state = _apply(state, {"kind": "travel"})
	_check(state.area == "town" and R.pos(state.players.local).distance_to(R.point("town", "trail")) < 4.0,
		"Return arrives inside town at the south gate")
	_check(not R._clear("giant_valley", Vector2(-12, 0), Vector2(12, 0))
		and R._clear("giant_valley", Vector2(-12, 17), Vector2(12, 17))
		and R._clear("giant_valley", Vector2(-12, -33), Vector2(12, -33)), "Creek blocks off-crossing movement")
	print("Manalab trails: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _camera_edges(world: Node3D) -> void:
	var camera: Camera3D = world.get("_camera")
	var viewport: SubViewport = world.get("_view")
	var previous_size := viewport.size
	for size in [Vector2i(1280, 720), Vector2i(1680, 720), Vector2i(960, 720), Vector2i(360, 640)]:
		viewport.size = size
		for area in ["town", "dungeon", "dungeon_deep", "autumn_path"]:
			var bounds: Array = L.BOUNDS[area]
			var ground: Rect2 = World.GROUND_RECTS.get(area, World.TRAIL_GROUND)
			for x in [-1, 1]:
				for z in [-1, 1]:
					var target := Vector3(x * float(bounds[0]), 0, z * float(bounds[1]))
					camera.position = target + World.CAMERA_ARM
					camera.look_at(target + Vector3.UP * 0.35)
					camera.size = 23.5
					world._constrain_camera(area)
					var visible: Rect2 = world._ground_view_rect()
					_check(ground.grow(0.01).encloses(visible),
						"camera keeps %s ground in frame at %s (%d, %d): %s" % [area, size, x, z, visible])
	viewport.size = previous_size
