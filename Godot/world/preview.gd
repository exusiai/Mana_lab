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
	if not _layout_is_walkable():
		push_error("World layout: a point is blocked or the western route crosses the encounter.")
		quit(1)
		return
	await _shot("town", 12)
	var actors := _world.get("_actors") as Dictionary
	if actors.size() != 3 or str(actors.local.node.get_meta("clip", "")) != "idle":
		push_error("Town preview could not start the three adventurers and knight idle clip.")
		quit(1)
		return
	_state.area = "dungeon"
	_state.players = {"local": {"x": 0, "y": 0}, "party_a": {"x": 1.45, "y": 1.2}, "party_b": {"x": -1.6, "y": 1.4}}
	await _shot("ruins", 12)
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
	_state.players.local = {"x": -0.9, "y": -21.9}
	_state.players.party_a = {"x": 0.5, "y": -21.3}
	_state.players.party_b = {"x": -2.45, "y": -21.4}
	await _shot("", 40)
	_state.ending = true
	await _shot("dragon", 106)
	_state.threat_defeated = true
	await _shot("", 2)
	_state.area = "town"
	_state.ending = false
	_state.players.erase("party_b")
	_state.players.local = {"x": 0.0, "y": -24.0}
	await _shot("gate", 12)
	print("World preview: layout, both areas, state transitions and ending rendered.")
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


func _layout_is_walkable() -> bool:
	for area in Layout.POINTS:
		var points: Array = Layout.POINTS[area].values()
		points.append(Layout.SPAWNS[area])
		for at in points:
			if not _clear(area, Vector2(at[0], at[1])):
				return false
	var route: Array[Vector2] = [Vector2(0, 0), Vector2(-5.0, 1.5), Vector2(-12, 2), Vector2(-12, 6),
		Vector2(-12, -11), Vector2(-12, -21), Vector2(0, -23)]
	var center := Vector2(Layout.MONSTER[0], Layout.MONSTER[1])
	for i in range(1, route.size()):
		for j in range(41):
			var at := route[i - 1].lerp(route[i], float(j) / 40.0)
			if at.distance_to(center) <= 8.0 or not _clear("dungeon", at):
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
