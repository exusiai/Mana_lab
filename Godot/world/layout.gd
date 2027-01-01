extends RefCounted

# All values are in meters. State (x, y) maps to world (x, height, z).
const TRAILS := ["autumn_path", "giant_path", "giant_valley", "white_manor"]
const TRAIL_BOUNDS := [96, 64]
const AREA_NAMES := {"town": "闻风镇", "dungeon": "失声回廊", "dungeon_deep": "回廊深层",
	"autumn_path": "秋日森径", "giant_path": "巨木森径", "giant_valley": "巨木溪谷", "white_manor": "白石庄园"}
const BOUNDS := {"town": [48, 32], "dungeon": [40, 32], "dungeon_deep": [32, 26],
	"autumn_path": TRAIL_BOUNDS, "giant_path": TRAIL_BOUNDS, "giant_valley": TRAIL_BOUNDS, "white_manor": TRAIL_BOUNDS}
const POINTS := {
	"town": {"npc": [0, 0], "exit": [0, -24], "hospital": [-8, -8],
		"blacksmith": [8, -6], "apothecary": [-4, 3], "trail": [0, 25]},
	"dungeon": {"exit": [0, 3], "evidence": [-12, -11], "lever": [-12, 6], "anomaly": [0, -23],
		"gem": [15.5, -14], "chest": [-15, 4], "stairs": [4.8, -0.7]},
	"dungeon_deep": {"exit": [-6, 13], "gem_deep": [-17, -7], "chest_deep": [16, -14]},
	"autumn_path": {"exit": [0, 54], "onward": [0, -54], "trail_chest": [-56, 9]},
	"giant_path": {"exit": [0, 54], "onward": [0, -54], "trail_chest": [55, -24]},
	"giant_valley": {"exit": [0, 54], "onward": [-18, -54], "trail_chest": [58, 23]},
	"white_manor": {"exit": [0, 54], "trail_chest": [-48, -28]},
}
const TRAIL_SPAWN := [0, 51]
const SPAWNS := {"town": [0, 3], "dungeon": [0, 0], "dungeon_deep": [-3, 11],
	"autumn_path": TRAIL_SPAWN, "giant_path": TRAIL_SPAWN, "giant_valley": TRAIL_SPAWN, "white_manor": TRAIL_SPAWN}
const MONSTER := [12, -7]
const TRAIL_MONSTERS := {"autumn_path": [34, 7], "giant_path": [-38, -9],
	"giant_valley": [36, -11], "white_manor": [45, 11]}
const STREAM := [[-8, -64, 8, -36], [-8, -30, 8, 14], [-8, 20, 8, 44]]
const TOWN_STREETS := [
	[1.6, [Vector2(0, 30), Vector2(-4, 21), Vector2(2, 13), Vector2(1, 6),
		Vector2(-1, 0), Vector2(3, -5), Vector2(5.5, -11), Vector2(3, -18), Vector2(0, -24), Vector2(0, -29)]],
	[1.05, [Vector2(0, 2), Vector2(-4, 3), Vector2(-10, 2), Vector2(-17, -2),
		Vector2(-24, -3), Vector2(-30, 0), Vector2(-35, 5)]],
	[0.95, [Vector2(-10, 2), Vector2(-8, -2), Vector2(-7, -5), Vector2(-8, -8)]],
	[1.25, [Vector2(3, -5), Vector2(8, -6), Vector2(14, -9.5), Vector2(22, -10),
		Vector2(29, -6), Vector2(33, 1), Vector2(32, 8), Vector2(23, 14), Vector2(15, 17),
		Vector2(7, 22), Vector2(-4, 21)]],
]
const TOWN_SQUARE := Vector2(-1.15, 1.0)
const TOWN_SQUARE_RADII := Vector2(5.0, 3.9)
const TOWN_FOUNTAIN := [-4.75, -1.55, -2.85, 0.35]
const OBSTACLES := {
	"town": [
		[-48, -32, -4, -28], [4, -32, 48, -28],
		[-48, 27, -5, 32], [5, 27, 48, 32],
		[-48, -28, -43, 27], [43, -28, 48, 27],
		[-16, -25, -7, -17], [8, -25, 17, -18],
		[-19, -16, -10, -8.5], [9, -4.5, 21, 3],
		[-11, 5.5, -4, 13], [8, 4, 18, 11],
		[-19, 11, -11.5, 21], [24, 18, 34, 25],
		[-35, -20, -24, -10], [24, -24, 36, -15],
		[-37, 9, -26, 20], [36, -3, 41, 8],
		[-13, -7, -10, -4], [-22, 1, -18, 4],
		[17, -17, 20, -13.5], [8, 12.5, 11, 15.5],
		TOWN_FOUNTAIN,
	],
	"dungeon": [
		[-40, -32, 40, -27], [-40, 19, 40, 32],
		[-40, -27, -31, 19], [31, -27, 40, 19],
		[-30, -19, -21, -8], [-29, -3, -20, 7], [-29, 10, -17, 18],
		[20, -20, 29, -11], [22, -4, 30, 4], [16, 9, 30, 18],
		[-7, -17, 6, -9], [-7, -8, -4, -3], [4, -8, 7, -3],
		[-8, -5, -6, 1], [7, 2, 10, 7],
		[-20, -23, -13, -18], [11, -25, 18, -18],
		[-5, 12, 5, 18],
	],
	"dungeon_deep": [
		[-32, -26, 32, -20], [-32, 18, 32, 26],
		[-32, -20, -25, 18], [25, -20, 32, 18],
		[-25, 5, -13, 10], [-25, -15, -19, -10],
		[11, 3, 25, 9], [19, -12, 25, -5],
		[-6, -9, 7, 1], [-2, -16, 2, -13], [1, 8, 6, 15],
	],
	"autumn_path": [[-36, 12, -30, 18], [42, -17, 49, -11], [-69, -19, -59, -11]],
	"giant_path": [[-19, 15, -14, 20], [17, -12, 23, -6], [45, -30, 50, -25], [-54, -15, -48, -9]],
	"giant_valley": STREAM,
	"white_manor": [[-12, -31, 12, -16], [-48, -20, -32, -8], [34, -30, 51, -17], [-4, 1, 4, 8],
		[-63, -41, -59, 38], [59, -41, 63, 38], [-61, -43, 61, -39]],
}

static func trail_destination(area: String, id: String) -> String:
	if area == "town" and id == "trail":
		return TRAILS[0]
	var index := TRAILS.find(area)
	if index < 0:
		return ""
	if id == "exit":
		return "town" if index == 0 else TRAILS[index - 1]
	if id == "onward" and index < TRAILS.size() - 1:
		return TRAILS[index + 1]
	return ""

static func town_street_points(knots: Array) -> PackedVector2Array:
	var curve := Curve2D.new()
	curve.bake_interval = 0.65
	for i in knots.size():
		var point: Vector2 = knots[i]
		var tangent: Vector2 = (knots[mini(i + 1, knots.size() - 1)] - knots[maxi(0, i - 1)]) / 6.0
		curve.add_point(point, -tangent, tangent)
	return curve.get_baked_points()
