extends SceneTree

const World := preload("res://world/world.gd")
const Layout := preload("res://world/layout.gd")
const CAPTURE_DIR := "res://../Logs/Godot45"

var _world: Node3D
var _state := {
	"area": "town",
	"players": {"local": {"x": 0, "y": 3}, "party_a": {"x": 1.65, "y": 4.5}, "party_b": {"x": -1.35, "y": 4.9}},
	"monster": {"x": 12, "y": -7},
}
var _capture: bool


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_capture = "--screenshots" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	if _capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CAPTURE_DIR))
	_world = World.new()
	root.add_child(_world)
	if not _layout_is_walkable() or not _measure_camera():
		push_error("World preview: route clearance, camera comfort, or stable marker regression.")
		quit(1)
		return
	if not _optional_fixtures():
		push_error("World preview: optional fixtures, loot snapshot, or dungeon round-trip regression.")
		quit(1)
		return
	_world.set_optional_content(true)
	await _shot("crisp-town", 30)
	if _capture:
		await _shot("town-breeze", 30)
	var actors := _world.get("_actors") as Dictionary
	if actors.size() != 3 or str(actors.local.node.get_meta("clip", "")) != "idle":
		push_error("Town preview could not start the three adventurers and knight idle clip.")
		quit(1)
		return
	_state.players.local = {"x": 8, "y": -6}
	await _shot("shops", 45)
	_state.players.local = {"x": 2, "y": 13}
	await _shot("town-bend", 35)
	_state.area = "dungeon"
	_state.players = {"local": {"x": 0, "y": 0}, "party_a": {"x": 1.45, "y": 1.2}, "party_b": {"x": -1.6, "y": 1.4}}
	await _shot("crisp-ruins", 12)
	var wolf := _world.get("_monster") as Node3D
	if str(wolf.get_meta("clip", "")) != "idle":
		push_error("Ruins preview could not start the wolf idle clip.")
		quit(1)
		return
	_state.players.local = {"x": -10.6, "y": 6.3}
	_state.players.party_a = {"x": -12.7, "y": 7.9}
	_state.players.party_b = {"x": -9.2, "y": 6.9}
	_state.safe_route_open = true
	_state.evidence_found = true
	await _shot("mechanism", 50)
	_state.area = "dungeon_deep"
	_state.loot = {"dungeon": {"gem": false, "chest": false}, "dungeon_deep": {"gem_deep": false, "chest_deep": false}}
	_state.players = {"local": {"x": -9.7, "y": 1.5}, "party_a": {"x": -10.8, "y": 2.6}, "party_b": {"x": -8, "y": 2.05}}
	await _shot("deep-mana", 18)
	_state.players = {"local": {"x": 11.6, "y": -10.7}, "party_a": {"x": 10.1, "y": -9.5}, "party_b": {"x": 12.8, "y": -8.6}}
	await _shot("deep-vault", 51)
	_state.area = "dungeon"
	_state.players.local = {"x": -0.9, "y": -21.9}
	_state.players.party_a = {"x": 0.5, "y": -21.3}
	_state.players.party_b = {"x": -2.45, "y": -21.4}
	await _shot("", 40)
	_state.ending = true
	await _shot("dragon", 106)
	if not is_instance_valid(_world.get("_dragon")):
		push_error("Dungeon I preview no longer plays the dragon ending after returning from the deep.")
		quit(1)
		return
	_state.threat_defeated = true
	await _shot("", 2)
	_state.area = "town"
	_state.ending = false
	_state.players.erase("party_b")
	_state.players.local = {"x": 0.0, "y": -24.0}
	await _shot("gate", 12)
	print("World preview: three areas, preserved route and ending, reversible travel, loot, and camera passed.")
	quit()


func _shot(label: String, frames: int) -> void:
	for i in frames:
		_world.render(_state, "local", 1.0 / 30.0)
		await process_frame
	if _capture and not label.is_empty():
		await RenderingServer.frame_post_draw
		var path := ProjectSettings.globalize_path(CAPTURE_DIR + "/world-" + label + ".png")
		var result := root.get_texture().get_image().save_png(path)
		if result != OK:
			push_error("Could not save %s: %s" % [path, error_string(result)])
			quit(1)


func _measure_camera() -> bool:
	var probe := {"area": "town", "players": {"local": {"x": 0.0, "y": 3.0}}}
	var camera: Camera3D
	var viewport: SubViewport
	var maxima := [Vector2.ZERO, Vector2.ZERO]
	var marker_error := 0.0
	var idle_offset := 0.0
	for run in [false, true]:
		probe.area = "dungeon"
		_world.render(probe, "local", 1.0 / 60.0)
		probe.area = "town"
		probe.players.local.x = 0.0
		_world.set_running(run)
		for i in 230:
			if i < 200:
				probe.players.local.x = i / 60.0 * (1.45 if run else 0.80)
			_world.render(probe, "local", 1.0 / 60.0)
			camera = _world.get("_camera")
			viewport = _world.get("_view")
			var sway: Vector3 = _world.get("_camera_sway")
			var marker: Dictionary = _world.get("_markers").town.npc
			var label: Label = marker.label
			var center := label.position + label.size * 0.5
			var sway_projection := camera.unproject_position(marker.point)
			camera.position -= sway
			var unswayed := camera.unproject_position(marker.point)
			var expected := (unswayed / Vector2(viewport.size) * (label.get_parent() as Control).size - label.size * 0.5).round() + label.size * 0.5
			marker_error = maxf(marker_error, center.distance_to(expected))
			camera.position += sway
			var at_720 := (sway_projection - unswayed).abs() * 720.0 / viewport.size.y
			if i < 200:
				var index: int = int(run)
				maxima[index] = maxima[index].max(at_720)
			elif i == 229:
				idle_offset = maxf(idle_offset, at_720.length())
	_world.set_running(false)
	print("World plate %s; camera peak at 720p: walk %s px, run %s px; 0.5 s settle %.3f px; label error %.3f px."
		% [viewport.size, maxima[0], maxima[1], idle_offset, marker_error])
	return maxima[0].x > 2.0 and maxima[0].y > 1.3 and maxima[1].x > maxima[0].x + 1.0 \
		and maxima[1].y > maxima[0].y + 0.8 and maxima[1].length() < 5.5 and idle_offset < 0.1 and marker_error == 0.0


func _optional_fixtures() -> bool:
	var sample := {"area": "town", "players": {}, "loot": {"dungeon": {"gem": true},
		"dungeon_deep": {"gem_deep": false, "chest_deep": false}}}
	_world.set_optional_content(false)
	_world.render(sample, "local", 0.0)
	if _fixture_visible("town", "apothecary") or _fixture_visible("town", "blacksmith"):
		return false
	_world.set_optional_content(true)
	_world.render(sample, "local", 0.0)
	if not _fixture_visible("town", "apothecary") or not _fixture_visible("town", "blacksmith"):
		return false
	sample.area = "dungeon"
	_world.render(sample, "local", 0.0)
	var wolf: Node3D = _world.get("_monster")
	if _fixture_visible("dungeon", "gem") or not _fixture_visible("dungeon", "chest"):
		return false
	sample.erase("loot")
	_world.render(sample, "local", 0.0)
	if not _fixture_visible("dungeon", "gem"):
		return false
	_world.set_optional_content(false)
	_world.render(sample, "local", 0.0)
	if _fixture_visible("dungeon", "stairs") or _fixture_visible("dungeon", "gem") or _fixture_visible("dungeon", "chest"):
		return false
	_world.set_optional_content(true)
	sample.area = "dungeon_deep"
	sample.ending = true
	sample.monster = {"x": -3, "y": 11}
	sample.loot = {"dungeon_deep": {"gem_deep": false, "chest_deep": true}}
	_world.render(sample, "local", 0.0)
	if wolf.is_visible_in_tree() or is_instance_valid(_world.get("_dragon")) \
			or not _fixture_visible("dungeon_deep", "gem_deep") or _fixture_visible("dungeon_deep", "chest_deep"):
		return false
	sample.area = "dungeon"
	sample.ending = false
	sample.loot.dungeon = {"chest": true}
	_world.render(sample, "local", 0.0)
	if not wolf.is_visible_in_tree() or _fixture_visible("dungeon_deep", "gem_deep") \
			or not _fixture_visible("dungeon", "stairs") or _fixture_visible("dungeon", "chest"):
		return false
	sample.area = "town"
	_world.render(sample, "local", 0.0)
	return not wolf.is_visible_in_tree()


func _fixture_visible(area: String, id: String) -> bool:
	return (_world.get("_area_data")[area].fixtures[id] as Node3D).is_visible_in_tree()


func _layout_is_walkable() -> bool:
	for area in Layout.POINTS:
		var points: Array = Layout.POINTS[area].values()
		points.append(Layout.SPAWNS[area])
		for at in points:
			if not _clear(area, Vector2(at[0], at[1])):
				return false
	for street in Layout.TOWN_STREETS:
		var points := Layout.town_street_points(street[1])
		for i in range(1, points.size()):
			var half_lane := (points[i] - points[i - 1]).normalized().orthogonal() * 0.8
			if not (_clear("town", points[i] - half_lane) and _clear("town", points[i] + half_lane)):
				push_error("Town street has blocked passage at %s." % [points[i]])
				return false
	return _route_clear("dungeon", [Vector2(0, 0), Vector2(-5, 1.5), Vector2(-12, 2), Vector2(-12, 6),
		Vector2(-12, -11), Vector2(-12, -21), Vector2(0, -23)], true) \
		and _route_clear("dungeon", [Vector2(-12, 6), Vector2(-15, 4)], true) \
		and _route_clear("dungeon", [Vector2(0, 0), Vector2(4.8, -0.7)], true) \
		and _route_clear("dungeon", [Vector2(4.8, -0.7), Vector2(12, -0.7),
			Vector2(16, -7), Vector2(15.5, -14), Vector2(9, -19), Vector2(0, -23)]) \
		and _route_clear("dungeon_deep", [Vector2(-6, 13), Vector2(-3, 11), Vector2(-10, 3),
			Vector2(-17, -7), Vector2(-10, -10.5), Vector2(9, -11), Vector2(16, -14)])


func _route_clear(area: String, route: Array, avoid_wolf := false) -> bool:
	var wolf := Vector2(Layout.MONSTER[0], Layout.MONSTER[1])
	for i in range(1, route.size()):
		for j in range(41):
			var at: Vector2 = route[i - 1].lerp(route[i], float(j) / 40.0)
			if (avoid_wolf and at.distance_to(wolf) <= 8.0) or not _clear(area, at):
				return false
	return true


func _clear(area: String, point: Vector2) -> bool:
	var limits: Array = Layout.BOUNDS[area]
	if absf(point.x) > limits[0] or absf(point.y) > limits[1]:
		return false
	for obstacle in Layout.OBSTACLES[area]:
		if Rect2(obstacle[0], obstacle[1], obstacle[2] - obstacle[0], obstacle[3] - obstacle[1]).grow(0.25).has_point(point):
			return false
	return true
