extends Control

const L = preload("res://world/layout.gd")
const R = preload("res://game/rules.gd")
const Trails = preload("res://world/trails.gd")
const GOLD := Color("#e7c38a")
const PALE := Color("#e9deca")
const LABELS := {"npc": "协会", "hospital": "医院", "exit": "出口", "lever": "闸门",
	"evidence": "记录", "anomaly": "异常", "blacksmith": "铁匠", "apothecary": "药店",
	"gem": "宝石", "chest": "宝箱", "stairs": "楼梯", "gem_deep": "宝石", "chest_deep": "宝箱",
	"trail": "南门", "onward": "前路", "trail_chest": "小宝箱"}
const OPTIONAL := ["blacksmith", "apothecary", "gem", "chest", "stairs", "gem_deep", "chest_deep", "trail"]
const LEFT_LABELS := ["hospital", "apothecary", "chest"]
const ABOVE_LABELS := ["hospital", "blacksmith", "chest", "stairs"]
const BELOW_LABELS := ["npc", "apothecary", "exit", "lever"]
var state: Dictionary = {}
var local_id := ""
var goal := ""
var online := false
var _town_streets: Array[PackedVector2Array] = []
var _trails: Dictionary = {}

func _ready() -> void:
	for road in L.TOWN_STREETS:
		_town_streets.append(L.town_street_points(road[1]))
	for area in L.TRAILS:
		var routes: Array[PackedVector2Array] = []
		for road in Trails.PATHS[area]:
			routes.append(L.town_street_points(road[1]))
		_trails[area] = routes

func update_map(snapshot: Dictionary, actor: String, point_id: String, is_online := false) -> void:
	state = snapshot
	local_id = actor
	goal = point_id
	online = is_online
	queue_redraw()

func _project(map_point: Vector2, bounds: Array, region: Rect2) -> Vector2:
	return region.get_center() + map_point * region.size / Vector2(2 * bounds[0], 2 * bounds[1])

func _draw() -> void:
	if state.is_empty():
		return
	var area: String = state.area
	var trail: bool = area in L.TRAILS
	var bounds: Array = L.BOUNDS[area]
	var region := Rect2(Vector2(5, 4), size - Vector2(10, 8))
	draw_rect(region, Color(Trails.THEMES[area][0]).darkened(0.42) if trail else Color("#20251f"))
	if area == "town":
		for i in _town_streets.size():
			var path := PackedVector2Array()
			for at in _town_streets[i]:
				path.append(_project(at, bounds, region))
			var width: float = L.TOWN_STREETS[i][0]
			draw_polyline(path, Color("#76654b"), width * region.size.x / float(bounds[0]), true)
	elif trail:
		for route: PackedVector2Array in _trails[area]:
			var path := PackedVector2Array()
			for i in range(0, route.size(), 3):
				path.append(_project(route[i], bounds, region))
			path.append(_project(route[-1], bounds, region))
			draw_polyline(path, Color(Trails.THEMES[area][2]), 2.0, true)
	else:
		for offset in [-0.25, 0, 0.25]:
			var p: Vector2 = region.position + (Vector2.ONE * (offset + 0.5)) * region.size
			draw_line(Vector2(region.position.x, p.y), Vector2(region.end.x, p.y), Color("#393d31"))
			draw_line(Vector2(p.x, region.position.y), Vector2(p.x, region.end.y), Color("#393d31"))
	for walls in L.OBSTACLES[area]:
		var a := _project(Vector2(walls[0], walls[1]), bounds, region)
		var b := _project(Vector2(walls[2], walls[3]), bounds, region)
		draw_rect(Rect2(a, b - a), Color("#528f89") if area == "giant_valley" else Color("#47483a"))
	var face := get_theme_default_font()
	var collected: Dictionary = state.get("loot", {}).get(area, {})
	for id in L.POINTS[area]:
		if (online and id in OPTIONAL) or collected.get(id, false):
			continue
		var mark := _project(R.point(area, id), bounds, region)
		var color := GOLD if id == goal else Color("#aaa58e")
		draw_circle(mark, 3.0, color, true, -1, true)
		if id == goal:
			draw_arc(mark, 6.0, 0.0, TAU, 24, color, 1.0, true)
		var caption: String = LABELS.get(id, id)
		var label_width := face.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var offset := -label_width - 5.0 if id in LEFT_LABELS else 6.0
		var baseline := -4.0 if id in ABOVE_LABELS else (12.0 if id in BELOW_LABELS else 4.0)
		var text_pos := Vector2(clampf(mark.x + offset, region.position.x + 2.0, region.end.x - label_width - 2.0),
			clampf(mark.y + baseline, region.position.y + 12.0, region.end.y - 2.0))
		draw_string(face, text_pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
	var monster := R.active_monster(state)
	if (trail and not monster.dead and not monster.disabled) or (area == "dungeon" and not state.threat_defeated):
		draw_circle(_project(R.pos(monster), bounds, region), 4, Color("#dc8773"), true, -1, true)
	for id in state.order:
		var mark := _project(R.pos(state.players[id]), bounds, region)
		draw_circle(mark, 4.0 if id == local_id else 3.0, PALE if id == local_id else Color("#a1c4b0"), true, -1, true)
		if id == local_id:
			draw_arc(mark, 7.0, 0.0, TAU, 24, PALE, 1.0, true)
	draw_rect(region, Color("#797354"), false)
	draw_string(face, region.position + Vector2(5, 13), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PALE)
