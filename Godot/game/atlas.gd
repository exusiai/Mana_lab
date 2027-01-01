extends Control

const L = preload("res://world/layout.gd")
const R = preload("res://game/rules.gd")
const GOLD := Color("#e7c38a")
const PALE := Color("#e9deca")
var state: Dictionary = {}
var local_id := ""
var goal := ""

func update_map(snapshot: Dictionary, actor: String, point_id: String) -> void:
	state = snapshot
	local_id = actor
	goal = point_id
	queue_redraw()

func _project(map_point: Vector2, bounds: Array, region: Rect2) -> Vector2:
	return region.get_center() + map_point * region.size / Vector2(2 * bounds[0], 2 * bounds[1])

func _draw() -> void:
	if state.is_empty():
		return
	var area: String = state.area
	var bounds: Array = L.BOUNDS[area]
	var region := Rect2(Vector2(5, 4), size - Vector2(10, 8))
	draw_rect(region, Color("#20251f"))
	for offset in [-0.25, 0, 0.25]:
		var p: Vector2 = region.position + (Vector2.ONE * (offset + 0.5)) * region.size
		draw_line(Vector2(region.position.x, p.y), Vector2(region.end.x, p.y), Color("#393d31"))
		draw_line(Vector2(p.x, region.position.y), Vector2(p.x, region.end.y), Color("#393d31"))
	for walls in L.OBSTACLES[area]:
		var a := _project(Vector2(walls[0], walls[1]), bounds, region)
		var b := _project(Vector2(walls[2], walls[3]), bounds, region)
		draw_rect(Rect2(a, b - a), Color("#47483a"))
	var face := get_theme_default_font()
	var label_points := {"npc": "协会", "hospital": "医院", "exit": "出口", "lever": "闸门",
		"evidence": "记录", "anomaly": "异常"}
	for id in L.POINTS[area]:
		var mark := _project(R.point(area, id), bounds, region)
		var color := GOLD if id == goal else Color("#aaa58e")
		draw_circle(mark, 3.0, color, true, -1, true)
		if id == goal:
			draw_arc(mark, 6.0, 0.0, TAU, 24, color, 1.0, true)
		draw_string(face, mark + Vector2(8, 4), label_points[id], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)
	if area == "dungeon" and not state.threat_defeated:
		draw_circle(_project(R.pos(state.monster), bounds, region), 4, Color("#dc8773"), true, -1, true)
	for id in state.order:
		var mark := _project(R.pos(state.players[id]), bounds, region)
		draw_circle(mark, 4.0 if id == local_id else 3.0, PALE if id == local_id else Color("#a1c4b0"), true, -1, true)
		if id == local_id:
			draw_arc(mark, 7.0, 0.0, TAU, 24, PALE, 1.0, true)
	draw_rect(region, Color("#797354"), false)
	draw_string(face, region.position + Vector2(5, 13), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, PALE)
