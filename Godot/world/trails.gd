extends RefCounted

const L := preload("res://world/layout.gd")
const Assets := preload("res://world/asset_library.gd")

const THEMES := {
	"autumn_path": ["#544d32", "#9a8050", "#bf945e", "#dad2ac", "#ffe6bd"],
	"giant_path": ["#2c453b", "#647c55", "#a18761", "#a9c9bb", "#ffecd0"],
	"giant_valley": ["#355344", "#7b8d62", "#b7a57a", "#b6d3c6", "#ffead0"],
	"white_manor": ["#46593d", "#849561", "#c0ae90", "#d2dbce", "#fff2d4"],
}
const NOTES := {
	"autumn_path": "沿金叶大道北行；西边的旧驿站和东边的石拱各有一条岔路。",
	"giant_path": "跟着林下灯火走；巨木围成的石圈与东侧遗址都可绕行。",
	"giant_valley": "顺着水声找木桥；东岸小径可经浅滩绕回北口。",
	"white_manor": "沿砾石车道探索白石庭院、东侧果园与西侧旧马厩。",
}
const PATHS := {
	"autumn_path": [
		[2.6, [Vector2(0, 58), Vector2(-12, 37), Vector2(-23, 19), Vector2(-13, -2), Vector2(11, -14),
			Vector2(17, -34), Vector2(0, -56)]],
		[1.6, [Vector2(-15, 30), Vector2(-40, 28), Vector2(-56, 9), Vector2(-55, -8), Vector2(-41, -21), Vector2(11, -14)]],
		[1.6, [Vector2(-12, 37), Vector2(17, 32), Vector2(34, 7), Vector2(39, -9), Vector2(17, -34)]],
	],
	"giant_path": [
		[2.8, [Vector2(0, 57), Vector2(-7, 39), Vector2(-3, 20), Vector2(-9, 2), Vector2(1, -22),
			Vector2(-9, -39), Vector2(0, -57)]],
		[1.6, [Vector2(-7, 39), Vector2(-23, 29), Vector2(-44, 19), Vector2(-38, -9), Vector2(-26, -32), Vector2(-9, -39)]],
		[2.0, [Vector2(-3, 20), Vector2(18, 15), Vector2(40, 9), Vector2(56, -9), Vector2(55, -24),
			Vector2(53, -35), Vector2(32, -40), Vector2(-9, -39)]],
	],
	"giant_valley": [
		[2.7, [Vector2(0, 57), Vector2(-15, 48), Vector2(-25, 38), Vector2(-23, 22), Vector2(-13, 17),
			Vector2(13, 17), Vector2(23, 13), Vector2(27, -7), Vector2(22, -27), Vector2(13, -33),
			Vector2(-13, -33), Vector2(-21, -39), Vector2(-21, -48), Vector2(-18, -57)]],
		[1.6, [Vector2(13, 17), Vector2(35, 26), Vector2(58, 23), Vector2(62, 2), Vector2(52, -16), Vector2(22, -27)]],
		[1.5, [Vector2(-23, 22), Vector2(-51, 12), Vector2(-53, -13), Vector2(-38, -26), Vector2(-21, -39)]],
	],
	"white_manor": [
		[3.2, [Vector2(0, 57), Vector2(0, 28), Vector2(-13, 12), Vector2(-13, -2), Vector2(0, -11),
			Vector2(13, -2), Vector2(13, 12), Vector2(0, 28)]],
		[2.2, [Vector2(-13, -2), Vector2(-29, 1), Vector2(-52, -5), Vector2(-52, -25), Vector2(-48, -28),
			Vector2(-27, -33), Vector2(-20, -23), Vector2(-23, -11), Vector2(-29, 1)]],
		[2.2, [Vector2(13, -2), Vector2(31, 1), Vector2(45, 11), Vector2(53, -7), Vector2(56, -27),
			Vector2(31, -34), Vector2(23, -20), Vector2(26, -10), Vector2(31, 1)]],
	],
}

var art: Assets
var fixtures: Dictionary = {}
var occluders: Array[Dictionary] = []
var ambient_lamps: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _batches: Dictionary = {}

func _init(library: Assets) -> void:
	art = library

static func position_at(area: String, id: String) -> Vector3:
	var point: Array = L.POINTS[area][id]
	return Vector3(point[0], 0, point[1])

func build(root: Node3D, area: String, capture_transforms := false) -> void:
	var index := L.TRAILS.find(area)
	_rng.seed = 94123 + index * 173
	var palette: Array = THEMES[area]
	_ground(root, Color(palette[0]), Color(palette[1]))
	var roads: Array[PackedVector2Array] = []
	for path in PATHS[area]:
		var samples := L.town_street_points(path[1])
		roads.append(samples)
		_ribbon(root, samples, path[0], Color(palette[2]), Color(palette[0]))
	_plant(roads, area, index)
	for batch: Array in _batches.values():
		art.tiles(root, batch[0], batch[2], batch[1], false, null, capture_transforms)
	_batches.clear()
	_landmarks(root, area)
	for id in ["exit", "onward"]:
		if L.POINTS[area].has(id):
			gate(root, position_at(area, id))
	var at := position_at(area, "trail_chest")
	var chest := _prop(root, "ruins/Chest", at, Vector3(1.12, 0.75, 0.85), 0.35, Color("#ffd591"))
	fixtures.trail_chest = chest
	_prop(root, "streets/lantern", at + Vector3(-1.4, 0, 0.65), Vector3(0.42, 1.65, 0.42), 0, Color("#ffcf86"))

func gate(root: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	root.add_child(node)
	node.position = at
	for side in [-1, 1]:
		_prop(node, "retro/column-damaged", Vector3(2.65 * side, 0, 0), Vector3(0.9, 1.7, 0.9), 0.4 * side, Color("#e7d9bc"))
		_prop(node, "streets/lantern", Vector3(2.65 * side, 1.58, 0), Vector3(0.62, 0.7, 0.62), 0, Color("#ffd199"))
	return node

func _prop(root: Node3D, key: String, at: Vector3, size: Vector3, yaw := 0.0,
		tint := Color.WHITE, solid := false) -> Node3D:
	var item := art.place(root, key, at, size, yaw, false)
	if tint != Color.WHITE:
		art.tint(item, tint)
	if solid:
		occluders.append({"item": item, "box": AABB(at - Vector3(size.x, 0, size.z) * 0.5, size)})
	return item

func _batch(key: String, at: Vector3, size: Vector3, tint: Color, yaw: float) -> void:
	var id := key + tint.to_html()
	if not _batches.has(id):
		_batches[id] = [key, tint, []]
	_batches[id][2].append([at, size, yaw])

func _plant(roads: Array[PackedVector2Array], area: String, index: int) -> void:
	var trees := ["nature/CommonTree_Autumn_3", "nature/PineTree_2", "nature/PineTree_2", "nature/CommonTree_2"]
	var accents := ["nature/BirchTree_Autumn_2", "nature/CommonTree_2", "nature/CommonTree_2", "nature/BirchTree_Autumn_2"]
	var undertones := [Color("#c4aa6c"), Color("#97ad89"), Color("#9ab395"), Color("#b3b991")]
	var canopies := [Color("#d4ae80"), Color("#9fb5a2"), Color("#aabfae"), Color("#ced1ad")]
	var sunlit := [Color("#efca93"), Color("#b0c093"), Color("#bfcca1"), Color("#dfd3a3")]
	for z in range(-68, 70, 4):
		for x in range(-103, 105, 4):
			var p := Vector2(x + _rng.randf_range(-1.8, 1.8), z + _rng.randf_range(-1.8, 1.8))
			if area == "giant_valley" and absf(p.x) < 10 and p.y < 46:
				continue
			if area == "white_manor" and absf(p.x) < 58 and p.y > -42 and p.y < 37:
				continue
			if _authored_space(p, area):
				continue
			var distance := INF
			for i in roads.size():
				for sample in roads[i]:
					distance = minf(distance, p.distance_squared_to(sample))
			var at := Vector3(p.x, 0, p.y)
			var yaw := _rng.randf_range(-PI, PI)
			var clump := sin(p.x * 0.16 + cos(p.y * 0.14)) * cos(p.y * 0.10)
			if distance > 54.0 and (clump + _rng.randf() > 0.83 or (absf(p.x) > 87 and _rng.randf() > 0.24)):
				var height := _rng.randf_range(4.6, 8.7) * (1.45 if index in [1, 2] else 1.0)
				var crown := height * (0.36 if index in [1, 2] else 0.60)
				var tree: String = accents[index] if _rng.randf() < 0.24 else trees[index]
				_batch(tree, at, Vector3(crown, height, crown), sunlit[index] if clump > 0.28 else canopies[index], yaw)
			elif distance > 12.0:
				var key := "nature/Grass_Short"
				var height := _rng.randf_range(0.32, 0.72)
				if _rng.randf() < 0.21:
					key = "nature/Rock_Moss_2" if _rng.randf() < 0.40 else "nature/BushBerries_1"
					height *= 2.0
				_batch(key, at, Vector3(2.0, height, 1.6), undertones[index], yaw)
				if key == "nature/Grass_Short" and clump > 0.0:
					_batch(key, at + Vector3(1.45, 0, -0.8), Vector3(1.4, height * 0.76, 1.2), undertones[index], yaw + 1.3)
			elif distance > 7.0 and _rng.randf() < 0.48:
				_batch("nature/Flowers", at, Vector3(1.25, 0.36, 1.0), Color("#eee0bd"), yaw)

func _authored_space(p: Vector2, area: String) -> bool:
	for walls in L.OBSTACLES[area]:
		if p.x > walls[0] - 3 and p.x < walls[2] + 3 and p.y > walls[1] - 3 and p.y < walls[3] + 3:
			return true
	for point: Array in L.POINTS[area].values():
		if p.distance_squared_to(Vector2(point[0], point[1])) < 38:
			return true
	var monster: Array = L.TRAIL_MONSTERS[area]
	return p.distance_squared_to(Vector2(monster[0], monster[1])) < 49

func _landmarks(root: Node3D, area: String) -> void:
	match area:
		"autumn_path":
			_prop(root, "village/Stable", Vector3(-33, 0, 15), Vector3(6, 4.2, 6), 0, Color("#ecd09c"), true)
			_prop(root, "kaykit/wheelbarrow", Vector3(-47, 0, 11), Vector3(2.1, 0.95, 1.0), -0.55, Color("#e7bd8b"))
			_prop(root, "village/Bell_Tower", Vector3(-64, 0, -15), Vector3(10, 8, 8), 0.0, Color("#efc889"), true)
			_prop(root, "dressing/Arch", Vector3(45.5, 0, -14), Vector3(7, 6, 6), 0, Color("#e0c79f"), true)
			for at in [Vector3(-49, 0, 5), Vector3(25, 0, -8), Vector3(23, 0, 23), Vector3(-22, 0, -32)]:
				_rest_spot(root, at)
		"giant_path":
			for at in [Vector3(-16.5, 0, 17.5), Vector3(20, 0, -9), Vector3(47.5, 0, -27.5), Vector3(-51, 0, -12)]:
				_prop(root, "nature/PineTree_2", at, Vector3(9, 21, 9), 0.4, Color("#b8cfad"), true)
				for i in 6:
					var theta := i * TAU / 6.0
					_prop(root, "nature/Rock_Moss_2", at + Vector3(cos(theta), 0, sin(theta)) * 5.7,
						Vector3(1.6, 0.65, 1.15), theta, Color("#bac2a4"))
			for at in [Vector3(-5, 0, 31), Vector3(-36, 0, 22), Vector3(49, 0, -18), Vector3(-19, 0, -31)]:
				_rest_spot(root, at)
			_prop(root, "dressing/Arch", Vector3(42, 0, -34), Vector3(5.4, 4.2, 1.8), -0.35, Color("#bcc2a2"))
			_prop(root, "retro/column-damaged", Vector3(38, 0, -32.6), Vector3(0.95, 2.4, 0.95), 0.1, Color("#bcc2a2"))
			_prop(root, "kaykit/resource_lumber", Vector3(-35, 0, 19), Vector3(2.05, 0.79, 1.5), 0.41, Color("#beab85"))
		"giant_valley":
			_stream(root)
			for at in [Vector3(-35, 0, 4), Vector3(47, 0, -20), Vector3(32, 0, 32), Vector3(-32, 0, -46)]:
				var fallen := _prop(root, "nature/PineTree_2", at + Vector3.UP * 0.9, Vector3(3.5, 13, 3.5), 0.3, Color("#9e9977"))
				fallen.rotation.z = 1.45
			for at in [Vector3(-32, 0, 20), Vector3(58, 0, 28), Vector3(-33, 0, -36)]:
				_rest_spot(root, at)
			_prop(root, "kaykit/bucket_water", Vector3(-12, 0, 14), Vector3(0.62, 0.68, 0.62), 0.15, Color("#baccb8"))
			_prop(root, "kaykit/resource_lumber", Vector3(22, 0, 25), Vector3(2.5, 0.88, 1.65), -0.65, Color("#b9ab86"))
		"white_manor":
			_manor(root)

func _rest_spot(root: Node3D, at: Vector3) -> void:
	_prop(root, "village/Bench_1", at + Vector3(-1.7, 0, 0.8), Vector3(2.0, 0.95, 0.75), -0.4)
	_prop(root, "streets/lantern", at + Vector3(1.7, 0, 0.7), Vector3(0.56, 2.1, 0.56), 0, Color("#ffcb8a"))
	var lamp := OmniLight3D.new()
	lamp.position = at + Vector3(1.7, 2.2, 0.7)
	lamp.light_color = Color("#ffd69b")
	lamp.light_energy = 1.25
	lamp.omni_range = 6.0
	root.add_child(lamp)
	_prop(root, "kaykit/barrel", at, Vector3(0.78, 0.90, 0.78), 0.28, Color("#cbb391"))

func _stream(root: Node3D) -> void:
	var points := PackedVector2Array()
	for z in range(-72, 45):
		points.append(Vector2(0, z))
	_ribbon(root, points, 8.0, Color("#4e9291"), Color("#8ab5a5"), 0.045, 0.2)
	for z in range(-69, 43, 4):
		if absf(z - 17) < 4 or absf(z + 33) < 4:
			continue
		for lane: int in [-1, 1]:
			var x := lane * _rng.randf_range(1.0, 6.8)
			var ripples := PackedVector2Array([Vector2(x, z), Vector2(x + 0.24, z + 0.65), Vector2(x + 0.4, z + 1.5)])
			_ribbon(root, ripples, _rng.randf_range(0.07, 0.21), Color("#a2c9bb"), Color("#6ba29c"), 0.049, 0.0)
	for z in range(-65, 45, 3):
		for side in [-1, 1]:
			var at := Vector3(side * (8.4 + _rng.randf_range(0.05, 1.85)), 0, z)
			if absf(z - 17) > 4 and absf(z + 33) > 4:
				_prop(root, "nature/Rock_Moss_2", at, Vector3(2.1, _rng.randf_range(0.4, 1.7), 2.25),
					_rng.randf_range(-PI, PI), Color("#abc5ac"))
	for z in [17, -33]:
		if z == -33:
			_slab(root, Vector3(0, 0.035, z), Vector3(18.0, 0.08, 5.4), Color("#9f9a7c"))
			for x in [-7, -4, -1, 2, 5, 8]:
				_prop(root, "nature/Rock_Moss_2", Vector3(x, 0.06, z), Vector3(2.75, 0.28, 4.3),
					_rng.randf_range(-0.18, 0.18), Color("#bbbfaa"))
			continue
		_slab(root, Vector3(0, 0.055, z), Vector3(19.5, 0.19, 5.5), Color("#9b7653"))
		for x in range(-9, 10):
			_slab(root, Vector3(x, 0.16, z), Vector3(0.92, 0.08, 5.3), Color("#bc9468").darkened(_rng.randf_range(0, 0.24)))
		for side in [-1, 1]:
			_prop(root, "village/Fence", Vector3(0, 0.16, z + side * 2.62), Vector3(18.7, 0.9, 0.30))

func _manor(root: Node3D) -> void:
	var stone := Color("#fff1d5")
	_prop(root, "village/Inn", Vector3(0, 0, -23.5), Vector3(24, 11, 15), 0.0, stone, true)
	for x in [-10, 10]:
		_prop(root, "castle/tower-square", Vector3(x, 0, -27), Vector3(4, 12, 4), 0, stone, true)
	_prop(root, "village/Stable", Vector3(-40, 0, -14), Vector3(16, 5.2, 12), 0, stone, true)
	_prop(root, "village/House_2", Vector3(42.5, 0, -23.5), Vector3(17, 7, 13), 0.0, stone, true)
	_prop(root, "streets/fountain-round", Vector3(0, 0, 4.5), Vector3(7.5, 0.68, 6.5), 0, stone)
	_prop(root, "dressing/Pedestal2", Vector3(0, 0.5, 4.5), Vector3(1.8, 1.5, 1.8), 0, stone)
	for side in [-1, 1]:
		for z in range(-37, 37, 6):
			_prop(root, "castle/wall", Vector3(side * 61, 0, z), Vector3(6.08, 2.4, 4), PI / 2, stone)
		for x in [7, 17, 26, 36, 46]:
			for z in [20, 28, 35]:
				_prop(root, "nature/CommonTree_2" if side > 0 else "nature/Bush_1",
					Vector3(side * x, 0, z), Vector3(3.7, 4.5 if side > 0 else 1.3, 3.7), 0.35, Color("#e8e6b4"))
	for x in range(-57, 60, 6):
		_prop(root, "castle/wall", Vector3(x, 0, -41), Vector3(6.08, 2.65, 4), 0, stone)
	for at in [Vector3(-16, 0, 9), Vector3(16, 0, 9), Vector3(-27, 0, -25), Vector3(27, 0, -25)]:
		_rest_spot(root, at)
	_prop(root, "kaykit/wheelbarrow", Vector3(46, 0, 18), Vector3(2.25, 1.0, 1.1), 0.35, Color("#e2c396"))
	_prop(root, "kaykit/bucket_water", Vector3(-47, 0, -22), Vector3(0.7, 0.78, 0.7), -0.2, Color("#bfccb1"))
	for side in [-1, 1]:
		for row in range(4):
			var at := Vector3(side * (8.0 + row * 4.3), 0, -5)
			_prop(root, "nature/Flowers", at, Vector3(3.5, 0.44, 2.4), 0.0, Color("#f5cca1"))
			_prop(root, "village/Bags" if side < 0 else "village/Crate", Vector3(side * (31.0 + row * 2.1), 0, -4.8),
				Vector3(1.12, 0.83, 0.95), row * 0.2)

func _ground(root: Node3D, dark: Color, light: Color) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(-76, 76, 2):
		for x in range(-108, 108, 2):
			for offset in [Vector2(0, 0), Vector2(2, 0), Vector2(0, 2), Vector2(2, 0), Vector2(2, 2), Vector2(0, 2)]:
				var p: Vector2 = Vector2(x, z) + offset
				var shade := 0.44 + sin(p.x * 0.116 + cos(p.y * 0.146)) * 0.22 + cos(p.y * 0.176 - p.x * 0.077) * 0.16
				shade += sin(p.x * 0.63 + p.y * 0.32) * cos(p.y * 0.47 - p.x * 0.82) * 0.13
				mesh.set_color(dark.lerp(light, shade).srgb_to_linear())
				mesh.set_normal(Vector3.UP)
				mesh.add_vertex(Vector3(p.x, -0.08, p.y))
	_add_surface(root, mesh)

func _ribbon(root: Node3D, points: PackedVector2Array, width: float, center: Color, edge: Color,
		y := -0.038, ragged := 0.36) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := [-1.0, -0.69, 0.0, 0.69, 1.0]
	var rows := []
	for i in points.size():
		var across := (points[mini(i + 1, points.size() - 1)] - points[maxi(0, i - 1)]).normalized().orthogonal()
		var row := PackedVector2Array()
		for offset: float in columns:
			var wobble := sin(i * 0.32 + offset * 2.0) * cos(i * 0.117) + sin(i * 0.68) * 0.27
			row.append(points[i] + across * (offset * width + wobble * ragged))
		rows.append(row)
	for i in range(1, rows.size()):
		for j in range(1, columns.size()):
			for corner in [Vector2i(i-1, j-1), Vector2i(i-1, j), Vector2i(i, j-1),
					Vector2i(i, j-1), Vector2i(i-1, j), Vector2i(i, j)]:
				var p: Vector2 = rows[corner.x][corner.y]
				var fade := pow(absf(columns[corner.y]), 3)
				mesh.set_color(center.lerp(edge, fade).darkened(0.06 + sin(corner.x * 0.65 + corner.y) * 0.06).srgb_to_linear())
				mesh.set_normal(Vector3.UP)
				mesh.add_vertex(Vector3(p.x, y, p.y))
	_add_surface(root, mesh)

func _add_surface(root: Node3D, surface: SurfaceTool) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.95
	var instance := MeshInstance3D.new()
	surface.set_material(material)
	surface.index()
	instance.mesh = surface.commit()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)

func _slab(root: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.95
	shape.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.position = at
	root.add_child(instance)
