extends RefCounted

const Layout := preload("res://world/layout.gd")
const Assets := preload("res://world/asset_library.gd")
const MANA_POOL := preload("res://world/mana_pool.gdshader")
const RUIN_STONE := preload("res://world/ruins_stone.gdshader")
const TOWN_LAWN := preload("res://world/town_lawn.gdshader")
const TOWN_FOLIAGE := preload("res://world/town_foliage.gdshader")
const TOWN_ROAD := preload("res://world/town_road.gdshader")
const COBBLES := preload("res://world/assets/streets/cobblestone_floor_13_diff_1k.jpg")

const HOUSE_ROWS := [
	["village/Bell_Tower", -0.27, 8.8], ["village/House_3", 0.14, 8.2],
	["village/Inn", 0.63, 7.0], ["village/Blacksmith", -2.25, 6.3],
	["village/House_2", 2.63, 6.6], ["village/House_1", -1.06, 6.1],
	["village/House_2", 0.92, 7.2], ["village/House_2", -2.75, 6.3],
	["village/House_1", 0.37, 6.3], ["village/Stable", -0.36, 5.5],
	["village/House_3", 2.47, 7.0], ["village/House_1", -1.43, 6.15],
]

var art: Assets
var occluders: Array[Dictionary] = []
var ambient_lamps: Array[Dictionary] = []
var fixtures: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _init(library: Assets) -> void:
	art = library


func town(root: Node3D) -> void:
	_rng.seed = 71833
	var meadow := MeshInstance3D.new()
	var ground := PlaneMesh.new()
	ground.size = Vector2(116, 80)
	meadow.mesh = ground
	var lawn := ShaderMaterial.new()
	lawn.shader = TOWN_LAWN
	meadow.material_override = lawn
	meadow.position.y = -0.09
	root.add_child(meadow)
	var roads := _town_paving(root)
	var obstacles: Array = Layout.OBSTACLES["town"]
	_town_grass(root, roads, obstacles)
	for index in range(6):
		_wall(root, obstacles[index], index <= 1)
	for index in range(6, 18):
		var lot: Array = obstacles[index]
		var midpoint := Vector3((lot[0] + lot[2]) * 0.5, 0, (lot[1] + lot[3]) * 0.5)
		var style: Array = HOUSE_ROWS[index - 6]
		var key: String = style[0]
		var lot_size := Vector3(lot[2] - lot[0], style[2], lot[3] - lot[1])
		var raw := art.measure(key).size
		var face: float = style[1]
		var dimensions := Vector3(raw.x, raw.y, raw.z) * (lot_size.y / raw.y)
		var rotated := Transform3D(Basis(Vector3.UP, face), Vector3.ZERO) * AABB(-dimensions * 0.5, dimensions)
		var footprint_scale := minf(1.0, minf((lot_size.x - 0.35) / rotated.size.x, (lot_size.z - 0.35) / rotated.size.z))
		dimensions.x *= footprint_scale
		dimensions.z *= footprint_scale
		var structure := art.place(root, key, midpoint, dimensions, face, false)
		_occluder(structure, Vector3(rotated.size.x * footprint_scale, lot_size.y, rotated.size.z * footprint_scale) * 0.9)
		_houseyard(root, lot, midpoint, face)
		if key == "village/Blacksmith":
			structure.name = "TownForge"
			var fire_at := midpoint + Vector3(-4.9, 0, -2.6)
			art.place(root, "dressing/Woodfire", fire_at, Vector3(1.05, 0.72, 0.92))
			_add_lamp(root, fire_at + Vector3.UP * 0.85, Color("#ff984f"), 1.8, 5.0, 2.3)
		elif index == 7:
			art.place(root, "streets/windmill",
				midpoint + Vector3(0, 3.3, rotated.size.z * footprint_scale * 0.5), Vector3(0.95, 6.3, 6.3), -PI / 2, false)
	for index in range(18, obstacles.size() - 1):
		var plot: Array = obstacles[index]
		var center := Vector3((plot[0] + plot[2]) * 0.5, 0, (plot[1] + plot[3]) * 0.5)
		var face := PI / 2.0 if center.x < 0 else -0.55
		var awning := art.place(root, "village/MarketStand_%d" % (index % 2 + 1), center, Vector3(2.65, 2.65, 2.85), face)
		_occluder(awning, Vector3(2.3, 2.25, 2.4))
		art.place(root, "village/Bags", center + Vector3(-signf(center.x) * 0.78, 0, 0.88), Vector3.ONE * 0.85, face)
		art.place(root, "village/Barrel", center + Vector3(signf(center.x) * 1.02, 0, -0.8), Vector3.ONE * 0.95)
		art.place(root, "village/Crate", center + Vector3(signf(center.x) * 0.8, 0, 1.08), Vector3.ONE * 0.65)

	for x in [-4.4, 4.4]:
		art.tint(art.place(root, "castle/tower-square", Vector3(x, 0, -29), Vector3(2.8, 6.3, 2.8), 0, false), Color("#aa9784"))
		art.tint(art.place(root, "castle/tower-square", Vector3(x * 1.28, 0, 28.1), Vector3(2.65, 5.1, 2.7), 0, false), Color("#aa9784"))
	var north_arch := art.place(root, "retro/wall-gate", Vector3(0, 0, -28.65), Vector3(8, 5.7, 1.65), 0, false)
	art.tint(north_arch, Color("#d7c3a6"))
	_occluder(north_arch, Vector3(7.0, 5.5, 1.9))
	_town_gardens(root)
	var fountain: Array = Layout.TOWN_FOUNTAIN
	var basin := Vector3(fountain[2] - fountain[0], 0.56, fountain[3] - fountain[1])
	var fountain_at := Vector3((fountain[0] + fountain[2]) * 0.5, -0.027, (fountain[1] + fountain[3]) * 0.5)
	art.place(root, "streets/fountain-round", fountain_at, basin, 0.0, false)
	art.place(root, "streets/fountain-center", fountain_at + Vector3.UP * 0.28, Vector3(0.95, 1.3, 0.95))
	art.place(root, "village/Bench_1", Vector3(-5.15, 0, 0.35), Vector3(1.65, 0.9, 0.65), 0.8)
	art.place(root, "village/Cart", Vector3(13.1, 0, -6.35), Vector3(2.35, 1.4, 1.9), 0.34)
	art.place(root, "streets/banner-red", Vector3(9.7, 0, -4.95), Vector3(0.75, 2.5, 0.72), 0.3)
	art.place(root, "streets/banner-green", Vector3(-6.0, 0, 4.95), Vector3(0.75, 2.5, 0.72), -0.25)
	_shop(root, "blacksmith", Vector3(9.65, 0, -5.15), Color("#ffb454"), false)
	_shop(root, "apothecary", Vector3(-5.25, 0, 4.55), Color("#63ecc8"), true)


func _town_paving(root: Node3D) -> Array:
	var material := ShaderMaterial.new()
	material.shader = TOWN_ROAD
	material.set_shader_parameter("cobbles", COBBLES)
	var roads: Array = []
	for spec in Layout.TOWN_STREETS:
		var width: float = spec[0]
		var path := Layout.town_street_points(spec[1])
		var elevation := -0.05 + roads.size() * 0.003
		var strip := SurfaceTool.new()
		strip.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in path.size():
			var tangent := (path[mini(i + 1, path.size() - 1)] - path[maxi(0, i - 1)]).normalized()
			var side := tangent.orthogonal() * width
			_paving_vertex(strip, path[i] - side, elevation, -1.0)
			_paving_vertex(strip, path[i] + side, elevation, 1.0)
		_paving_mesh(root, strip, material)
		roads.append([width, path])
	var square := SurfaceTool.new()
	square.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		_paving_vertex(square, Layout.TOWN_SQUARE, -0.027, 0.0)
		for j in [i, i + 1]:
			var edge := Vector2.from_angle(float(j) * TAU / 48.0) * Layout.TOWN_SQUARE_RADII
			_paving_vertex(square, Layout.TOWN_SQUARE + edge, -0.027, 1.0)
	_paving_mesh(root, square, material)
	return roads


func _paving_vertex(surface: SurfaceTool, at: Vector2, y: float, edge: float) -> void:
	surface.set_normal(Vector3.UP)
	surface.set_uv(at.rotated(0.63) * 0.17)
	surface.set_uv2(Vector2(edge, 0))
	surface.add_vertex(Vector3(at.x, y, at.y))


func _paving_mesh(root: Node3D, surface: SurfaceTool, material: Material) -> void:
	var paving := MeshInstance3D.new()
	paving.mesh = surface.commit()
	paving.material_override = material
	paving.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(paving)


func _town_grass(root: Node3D, roads: Array, obstacles: Array) -> void:
	var meadow: Array = [[], [], []]
	var plots: Array[Rect2] = []
	for bounds: Array in obstacles:
		var lo := Vector2(bounds[0], bounds[1])
		plots.append(Rect2(lo, Vector2(bounds[2], bounds[3]) - lo).grow(0.18))
	for ix in range(-44, 45):
		for iz in range(-30, 31):
			var at := Vector2(ix, iz) * 1.25 + Vector2(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.6, 0.6))
			if ((at - Layout.TOWN_SQUARE) / (Layout.TOWN_SQUARE_RADII + Vector2.ONE * 0.45)).length_squared() < 1.0:
				continue
			var covered := false
			for plot in plots:
				if plot.has_point(at):
					covered = true
					break
			if not covered:
				for road: Array in roads:
					var limit := pow(float(road[0]) + 0.48, 2)
					for pos: Vector2 in road[1]:
						if pos.distance_squared_to(at) < limit:
							covered = true
							break
					if covered:
						break
			if covered:
				continue
			var patch := sin(at.x * 0.20 + at.y * 0.32) * cos(at.y * 0.38 - at.x * 0.12)
			var variant := 0 if patch < -0.26 else _rng.randi_range(1, 2)
			var spread := _rng.randf_range(0.75, 1.48)
			var height := _rng.randf_range(0.12, 0.24) if variant == 0 else _rng.randf_range(0.22, 0.48)
			meadow[variant].append([Vector3(at.x, -0.087, at.y), Vector3(spread, height, spread),
				patch * 1.4 + _rng.randf_range(-0.9, 0.9)])
	for i in meadow.size():
		var grass := _foliage_material(Color.WHITE, [Color("#8d9261"), Color("#a5a66a"), Color("#7f9c6e")][i])
		grass.set_shader_parameter("meadow", true)
		art.tiles(root, "nature/" + ["Grass_Short", "Grass", "Grass_2"][i], meadow[i], Color.WHITE, false, grass)


func _town_gardens(root: Node3D) -> void:
	var amber := _foliage_material(Color("#67404b"), Color("#c9813d"))
	var olive := _foliage_material(Color("#344e40"), Color("#829552"))
	var pine := _foliage_material(Color("#29443f"), Color("#728759"))
	for at: Vector2 in [Vector2(-5.8, -5.7), Vector2(6.5, 3.1), Vector2(-6.5, 8.9), Vector2(-11.0, 15.3),
			Vector2(-2.7, 12.1), Vector2(7.6, -15.0), Vector2(-4.9, -19.2), Vector2(22.5, -4.4), Vector2(24.5, 11)]:
		var tree := "nature/CommonTree_Autumn_3" if at.x < 0 else "nature/CommonTree_2"
		var model := art.actor(root, tree, Vector3(at.x, -0.08, at.y), _rng.randf_range(4.6, 6.1), _rng.randf() * TAU)
		_town_canopy(model, amber if at.x < 0 else olive)
		art.place(root, "nature/BushBerries_1", Vector3(at.x + 0.55, 0, at.y + 0.65), Vector3.ONE * 1.05)
		for i in 3:
			art.place(root, "nature/Flowers", Vector3(at.x - 0.85 + i * 0.55, 0, at.y + 0.9), Vector3.ONE * 0.75, float(i))
	for at: Vector2 in [Vector2(-3.4, -4.4), Vector2(6.0, 1.5), Vector2(5.4, 10.9),
			Vector2(1.4, -12.2), Vector2(-2.3, -21.9), Vector2(-11.9, 0.7)]:
		var pos := Vector3(at.x, 0, at.y)
		art.place(root, "dungeon/column", pos, Vector3(0.28, 1.65, 0.28), 0, false)
		art.place(root, "streets/lantern", pos + Vector3.UP * 1.6, Vector3(0.55, 0.43, 0.55))
		_add_lamp(root, pos + Vector3.UP * 2.0, Color("#ffab60"), 1.15, 4.5, 0.2 + at.y)
	for side in [-1.0, 1.0]:
		for i in 15:
			var tree: String = ["PineTree_2", "CommonTree_2", "BirchTree_Autumn_2"][i % 3]
			var at := Vector3(side * _rng.randf_range(44, 55), 0.0, _rng.randf_range(-35, 36))
			var model := art.actor(root, "nature/" + tree, at, _rng.randf_range(3.8, 7.2), _rng.randf() * TAU)
			_town_canopy(model, [pine, olive, amber][i % 3])


func _foliage_material(dark: Color, light: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TOWN_FOLIAGE
	material.set_shader_parameter("pigment_dark", dark)
	material.set_shader_parameter("pigment_light", light)
	return material


func _town_canopy(tree: Node3D, foliage: ShaderMaterial) -> void:
	for node in tree.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface)
			if material.resource_name.to_lower().contains("green") or material.resource_name.to_lower().contains("orange"):
				mesh.set_surface_override_material(surface, foliage)


func _shop(root: Node3D, id: String, sign_at: Vector3, color: Color, medicine: bool) -> void:
	var shop := _fixture(root, "town", id)
	var stand := sign_at - shop.position
	var wood := _flat_material(Color("#65413b"))
	var ink := _flat_material(color, true)
	var face := _flat_material(Color("#20312c") if medicine else Color("#412724"), true)
	_slab(shop, stand + Vector3(0, 1.44, 0), Vector3(0.13, 2.88, 0.13), wood)
	_slab(shop, stand + Vector3(0, 2.57, 0), Vector3(1.2, 1.04, 0.17), ink)
	_slab(shop, stand + Vector3(0, 2.57, 0.09), Vector3(1.07, 0.9, 0.10), face)
	if medicine:
		_slab(shop, stand + Vector3(0, 2.57, 0.15), Vector3(0.52, 0.15, 0.05), ink)
		_slab(shop, stand + Vector3(0, 2.57, 0.15), Vector3(0.15, 0.52, 0.05), ink)
		for offset in [-0.38, 0.32]:
			var herb := art.place(shop, "forest/plant", stand + Vector3(-0.25, 0.82, offset), Vector3.ONE * 0.48)
			art.tint(herb, color)
	else:
		_slab(shop, stand + Vector3(0, 2.67, 0.15), Vector3(0.60, 0.14, 0.05), ink)
		_slab(shop, stand + Vector3(0, 2.55, 0.15), Vector3(0.32, 0.13, 0.05), ink)
		_slab(shop, stand + Vector3(0, 2.43, 0.15), Vector3(0.50, 0.11, 0.05), ink)
	_threshold_mark(shop, Vector3.ZERO, color)


func _wall(root: Node3D, rect: Array, north: bool) -> void:
	var dx: float = rect[2] - rect[0]
	var dz: float = rect[3] - rect[1]
	var along_x := dx > dz
	var count := ceili((dx if along_x else dz) / 3.6)
	var step := (dx if along_x else dz) / float(count)
	for i in count:
		var x: float = rect[0] + (i + 0.5) * step if along_x else (rect[0] + rect[2]) * 0.5
		var z: float = (rect[1] + rect[3]) * 0.5 if along_x else rect[1] + (i + 0.5) * step
		var tower := i % 5 == 0
		var height := (6.45 if tower else 4.35) if north else (4.2 if tower else 2.75)
		var stone := art.place(root, "castle/tower-square" if tower else "castle/wall",
			Vector3(x, 0, z), Vector3(step if tower else step * 1.016, height, 2.35 if tower else 1.6),
			0 if along_x else PI / 2, false)
		art.tint(stone, Color("#a99b89"))


func _houseyard(root: Node3D, lot: Array, center: Vector3, yaw: float) -> void:
	var edge: float = lot[2] - 0.85 if center.x < 0 else lot[0] + 0.85
	art.place(root, "village/Hay", Vector3(edge, 0, lot[3] - 0.8), Vector3.ONE * 1.05, yaw)
	art.place(root, "village/Barrel", Vector3(edge, 0, lot[1] + 0.92), Vector3.ONE * 1.25, yaw)
	art.place(root, "village/Crate", Vector3(edge - 0.5 * signf(center.x), 0, lot[1] + 1.65), Vector3.ONE * 0.9, yaw + 0.13)
	art.place(root, "forest/plant", Vector3(edge - 0.88 * signf(center.x), 0, lot[3] - 1.65), Vector3.ONE * 1.05, yaw)
	for z in [lot[1] + 0.5, lot[3] - 0.65]:
		art.place(root, "nature/Rock_Moss_2", Vector3(center.x, -0.07, z), Vector3(1.75, 0.38, 0.64))


func dungeon(root: Node3D) -> void:
	_rng.seed = 39217
	var floor_paint := _stone_paint(Color("#303a42"), Color("#65726b"), Color("#485345"), 1)
	var cliff_paint := _stone_paint(Color("#2d3b46"), Color("#63706a"), Color("#425851"))
	var wall_paint := _stone_paint(Color("#434952"), Color("#868575"), Color("#4e6255"), 2)
	_surface(root, Vector3(0, -0.04, -3), Vector2(102, 77), floor_paint)

	var blocks: Array = Layout.OBSTACLES["dungeon"]
	for index in blocks.size():
		var rect: Array = blocks[index]
		var midpoint := Vector3((rect[0] + rect[2]) * 0.5, 0, (rect[1] + rect[3]) * 0.5)
		var width: float = rect[2] - rect[0]
		var depth: float = rect[3] - rect[1]
		var along_x := width >= depth
		var count := ceili(maxf(width, depth) / 2.8)
		var step := maxf(width, depth) / float(count)
		for i in count:
			var offset := (float(i) + 0.5 - float(count) * 0.5) * step
			var pos := midpoint + (Vector3(offset, 0, 0) if along_x else Vector3(0, 0, offset))
			var chunk := index < 4 or i % 3 != 0
			var y := _rng.randf_range(2.45, 4.65) if chunk else _rng.randf_range(1.2, 2.0)
			if index == 1 or index == blocks.size() - 1:
				y *= 0.61
			var thickness := minf(2.6, minf(width, depth))
			var wall: Node3D
			if index < 4:
				var cliff_y := _rng.randf_range(4.3, 8.3) if index == 0 else _rng.randf_range(2.4, 4.1)
				wall = art.place(root, "cave/template-wall-detail-a", pos, Vector3(step * 1.18, cliff_y, thickness * 1.06), 0.0 if along_x else PI / 2.0, false)
				_paint_stone(wall, cliff_paint)
				y = cliff_y
				if i % 3 == 0:
					var rock := art.place(root, "castle/rocks-large", pos + Vector3(0, 0, 0.55), Vector3(step * 1.3, cliff_y * 0.66, thickness * 2.4), i, false)
					_paint_stone(rock, cliff_paint)
			else:
				wall = art.place(root, "retro/wall-half" if chunk else "retro/wall-low", pos, Vector3(step + 0.025, y, thickness), 0.0 if along_x else PI / 2.0, false)
				_paint_stone(wall, wall_paint)
			_occluder(wall, Vector3(step, y, thickness) if along_x else Vector3(thickness, y, step))
			if index >= 4 and i % 2 == 0:
				var rock_pos := pos + (Vector3(0, 0, minf(depth * 0.29, 1.15)) if along_x else Vector3(-minf(width * 0.29, 1.15), 0, 0))
				art.place(root, "ruins/Rock1", rock_pos, Vector3(1.5, 0.7, 1.25), _rng.randf() * TAU)
		if index >= 4 and index != 11 and index != 12:
			var pillar_at := Vector3(rect[0] + 0.45, 0, rect[3] - 0.43)
			var pillar := art.place(root, "retro/column-damaged", pillar_at, Vector3(0.8, 3.3, 0.8), 0, false)
			_paint_stone(pillar, wall_paint)

	for row in [[-5.0, -2.8], [5.0, -2.8], [-6.8, -16.7], [6.1, -15.8], [-16.7, 12.1], [16.9, 10.1]]:
		var pt := Vector3(row[0], 1.8, row[1])
		art.place(root, "ruins/Torch_wall", pt, Vector3(0.52, 0.68, 0.52), PI / 2.0)
		_add_lamp(root, pt + Vector3(0.07, 0.58, 0.36), Color("#ffc47e"), 2.8, 8.5, pt.x)
	for at in [Vector3(-4.9, 0, 6.9), Vector3(5.6, 0, 4.8), Vector3(-10.9, 0, -14.6), Vector3(-2.8, 0, -23.75), Vector3(3.5, 0, -22.6)]:
		art.place(root, "dressing/Woodfire", at, Vector3(0.7, 0.65, 0.7))
		_add_lamp(root, at + Vector3(0, 0.84, 0), Color("#e88c4c"), 2.8, 5.5, at.x)
	for row in [[-12.0, -11.0], [0.0, -23.0], [12.0, -7.0], [-18.7, -12.0], [-18.7, 5.0], [-10.0, 8.0], [8.2, -16.1], [22.5, -8.0]]:
		var pt := Vector3(row[0], 0, row[1])
		if row[0] != 0 and row[0] != 12:
			var vein := art.place(root, "relics/Crystal3", pt + Vector3(-0.72, 0, 0.36), Vector3(0.66, 0.85, 0.7), row[0])
			art.tint(vein, Color("#6ee3c4"), 0.24)
		_add_lamp(root, pt + Vector3(0, 2.4, 0.22), Color("#64b6c3"), 2.25, 8.2, row[0] + row[1])
	for i in 56:
		var x := _rng.randf_range(-31.0, 31.0)
		var z := _rng.randf_range(-25.0, 16.0)
		if (absf(x) < 4.3 and z > -11.0) or Vector2(x + 12, z - 6).length() < 2.2:
			continue
		var key := "nature/Rock_Moss_2" if i % 4 == 0 else ("dungeon/pot" if i % 3 == 0 else "ruins/Rock3")
		art.place(root, key, Vector3(x, 0.012, z), Vector3.ONE * _rng.randf_range(0.23, 0.7), _rng.randf() * TAU)

	var threshold := art.place(root, "dressing/Arch", Vector3(0, 0, 7.7), Vector3(5.35, 3.8, 1.22), PI, false)
	_paint_stone(threshold, wall_paint)
	_occluder(threshold, Vector3(4.7, 3.55, 1.03))
	art.place(root, "dressing/Pedestal2", Vector3(-12, 0, -11), Vector3(0.94, 0.87, 0.94), 0, false)
	fixtures.evidence = art.place(root, "ruins/Book_Open", Vector3(-12, 0.86, -11), Vector3(0.85, 0.38, 0.67), -0.12)
	art.place(root, "dungeon/pot", Vector3(-13.45, 0, -10.5), Vector3(0.74, 0.62, 0.74), 0.17)
	art.place(root, "dressing/Pedestal2", Vector3(-12, 0, 6), Vector3(0.88, 0.65, 0.88), 0, false)
	fixtures.lever = art.place(root, "mechanism/Lever", Vector3(-12, 0.62, 6), Vector3(0.78, 0.72, 0.68), 0.43)
	art.place(root, "dressing/Pedestal2", Vector3(0, 0, -23), Vector3(1.48, 0.96, 1.48), 0, false)
	fixtures.anomaly = art.place(root, "relics/Crystal1", Vector3(0, 1.47, -23), Vector3(1.6, 1.8, 1.6))
	art.tint(fixtures.anomaly, Color("#72bade"), 0.6)
	for side in [-1, 1]:
		art.place(root, "dungeon/column", Vector3(side * 2.8, 0, -25.2), Vector3(0.84, 3.15, 0.84), 0, false)
		art.place(root, "ruins/Rock1", Vector3(side * 3.4, 0, -24.4), Vector3(2.0, 1.7, 1.72), -side)
	var lintel := art.place(root, "retro/wall-gate", Vector3(0, 0, -25.15), Vector3(5.5, 4.35, 1.25), PI, false)
	_paint_stone(lintel, wall_paint)
	_loot(root, "dungeon", "gem", "chest", Color("#71ffe0"))
	_stair(root, "dungeon", "stairs", Color("#c3a9ff"))


func dungeon_deep(root: Node3D) -> void:
	_rng.seed = 62013
	var floor_paint := _stone_paint(Color("#30374b"), Color("#676c81"), Color("#3c5e65"), 1)
	var cliff_paint := _stone_paint(Color("#2c3848"), Color("#5f6074"), Color("#3d5562"))
	var wall_paint := _stone_paint(Color("#3c465d"), Color("#7c788a"), Color("#487278"), 2)
	_surface(root, Vector3(0, -0.04, -1), Vector2(72, 55), floor_paint)
	var blocks: Array = Layout.OBSTACLES["dungeon_deep"]
	var borders: Array = []
	var scree: Array = []
	var partitions: Array = []
	for i in blocks.size():
		var rect: Array = blocks[i]
		var center := Vector3((rect[0] + rect[2]) * 0.5, 0, (rect[1] + rect[3]) * 0.5)
		var size := Vector3(rect[2] - rect[0], 0, rect[3] - rect[1])
		if i == 8:
			_mana_pool(root, center, size)
			continue
		var horizontal := size.x >= size.z
		var length := maxf(size.x, size.z)
		var count := ceili(length / (3.8 if i < 4 else 2.8))
		var step := length / count
		for j in count:
			var shift := (j + 0.5) * step - length * 0.5
			var at := center + (Vector3(shift, 0, 0) if horizontal else Vector3(0, 0, shift))
			var width := minf(size.x, size.z)
			var y := _rng.randf_range(3.5, 7.0) if i == 0 else _rng.randf_range(0.72, 1.65)
			var row := [at, Vector3(step * 1.035, y, width), 0.0 if horizontal else PI / 2.0]
			if i < 4:
				borders.append(row)
				if j % 2 == 0:
					var inward := (Vector3.BACK if i == 0 else Vector3.FORWARD) if horizontal \
						else (Vector3.RIGHT if i == 2 else Vector3.LEFT)
					scree.append([at + inward * (width * 0.32), Vector3(step * 1.3, y * 0.46, width * 0.53), j * 1.72])
			else:
				partitions.append(row)
	art.tiles(root, "cave/template-wall-detail-a", borders, Color.WHITE, false, cliff_paint)
	art.tiles(root, "castle/rocks-large", scree, Color.WHITE, false, cliff_paint)
	art.tiles(root, "retro/wall-low", partitions, Color.WHITE, false, wall_paint)
	for spot in [Vector3(-19, 0, -6.7), Vector3(-11, 0, 2), Vector3(-11, 0, -12),
		Vector3(-3, 0, -15), Vector3(5, 0, -12.5), Vector3(8, 0, 2), Vector3(13, 0, -15.8), Vector3(10, 0, 6)]:
		var column := art.place(root, "retro/column-damaged", spot, Vector3(1.0, 2.3, 1.0), spot.x, false)
		_paint_stone(column, wall_paint)
	for i in 8:
		var at: Vector3 = [Vector3(-20, 0, -8), Vector3(-12, 0, 7.6), Vector3(-23, 0, 3),
			Vector3(16, 0, 5), Vector3(20, 0, -12), Vector3(14, 0, -17),
			Vector3(-14, 0, -17), Vector3(2.5, 0, 10)][i]
		_crystal_cluster(root, at, i, 2.2 if i % 3 == 0 else 1.4)
	for at: Vector3 in [Vector3(-8.3, 0, 12.4), Vector3(8.5, 0, -10.8), Vector3(-14, 0, -10.4)]:
		art.place(root, "dressing/Woodfire", at, Vector3(0.62, 0.54, 0.62))
		_add_lamp(root, at + Vector3.UP * 0.82, Color("#f3b77a"), 2.05, 5.5, at.x)
	_stair(root, "dungeon_deep", "exit", Color("#c5b0ff"))
	_loot(root, "dungeon_deep", "gem_deep", "chest_deep", Color("#a9ffe8"))


func _mana_pool(root: Node3D, at: Vector3, size: Vector3) -> void:
	var water := ShaderMaterial.new()
	water.shader = MANA_POOL
	_surface(root, at + Vector3.UP * 0.035, Vector2(size.x - 0.22, size.z - 0.22), water)
	var bank := _stone_paint(Color("#3b465c"), Color("#777586"), Color("#40606c"), 2)
	for side in [-1.0, 1.0]:
		_slab(root, at + Vector3(side * (size.x * 0.5 - 0.16), 0.10, 0), Vector3(0.32, 0.20, size.z), bank)
		_slab(root, at + Vector3(0, 0.10, side * (size.z * 0.5 - 0.16)), Vector3(size.x, 0.20, 0.32), bank)
	_crystal_cluster(root, at + Vector3(-3.7, 0, -1.15), 1, 3.6)
	_crystal_cluster(root, at + Vector3(1.8, 0, 1.1), 0, 2.6)
	_crystal_cluster(root, at + Vector3(4.65, 0, -2.75), 2, 1.8)


func _surface(root: Node3D, at: Vector3, size: Vector2, material: Material) -> void:
	var plane := MeshInstance3D.new()
	var surface := PlaneMesh.new()
	surface.size = size
	plane.mesh = surface
	plane.material_override = material
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(plane)
	plane.position = at


func _stone_paint(dark: Color, light: Color, growth: Color, pattern := 0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = RUIN_STONE
	material.set_shader_parameter("pigment_dark", dark)
	material.set_shader_parameter("pigment_light", light)
	material.set_shader_parameter("growth", growth)
	material.set_shader_parameter("pattern", pattern)
	return material


func _paint_stone(model: Node3D, material: ShaderMaterial) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = material


func _crystal_cluster(root: Node3D, at: Vector3, index: int, height: float) -> void:
	var tint := Color("#72cdd1") if index % 2 == 0 else Color("#a6a1dd")
	for side in [-1, 0, 1]:
		var h := height * (1.0 if side == 0 else 0.55)
		var crystal := art.place(root, "relics/Crystal3", at + Vector3(side * height * 0.31, 0, side * 0.5),
			Vector3(h * 0.8, h, h * 0.8), index + side)
		art.tint(crystal, tint, 0.34)
	_add_lamp(root, at + Vector3.UP * (height + 0.6), tint, 2.8, 7.35, index * 1.2)


func _loot(root: Node3D, area: String, gem_id: String, chest_id: String, color: Color) -> void:
	var gem := _fixture(root, area, gem_id)
	art.place(gem, "dressing/Pedestal2", Vector3.ZERO, Vector3(1.1, 0.53, 1.1), 0, false)
	var crystal := art.place(gem, "relics/Crystal1", Vector3.ZERO, Vector3(0.86, 1.12, 0.86))
	art.tint(crystal, color, 0.7)
	gem.set_meta("crystal", crystal)
	var chest := _fixture(root, area, chest_id)
	var box := art.place(chest, "ruins/Chest", Vector3.ZERO, Vector3(1.47, 1.0, 1.05), 0.36, false)
	art.tint(box, Color("#ffce83"), 0.22)
	_threshold_mark(chest, Vector3.ZERO, Color("#deb17e"))


func _stair(root: Node3D, area: String, key: String, color: Color) -> void:
	var entrance := _fixture(root, area, key)
	var stone := _flat_material(Color("#58516a"))
	var cue := _flat_material(color, true)
	var dark := _flat_material(Color("#232032"), true)
	_slab(entrance, Vector3(0, 0.027, 0), Vector3(3.0, 0.048, 2.05), dark)
	for i in 5:
		var x := (i - 2) * 0.49
		var y := (i if area == "dungeon_deep" else 4 - i) * 0.031 + 0.052
		_slab(entrance, Vector3(x, y * 0.5, 0), Vector3(0.47, y, 1.70), stone)
		_slab(entrance, Vector3(x + 0.19, y + 0.01, 0), Vector3(0.038, 0.02, 1.72), cue)
	for side in [-1, 1]:
		var at := Vector3(0, 0, side * 1.18)
		_slab(entrance, at + Vector3.UP * 0.11, Vector3(3.15, 0.22, 0.19), stone)
		_slab(entrance, at + Vector3.UP * 0.23, Vector3(3.02, 0.035, 0.085), cue)


func _fixture(root: Node3D, area: String, id: String) -> Node3D:
	var node := Node3D.new()
	node.name = id.capitalize().replace(" ", "")
	root.add_child(node)
	var at: Array = Layout.POINTS[area][id]
	node.position = Vector3(at[0], 0, at[1])
	fixtures[id] = node
	return node


func _threshold_mark(root: Node3D, at: Vector3, color: Color) -> void:
	var material := _flat_material(color, true)
	for side in [-1, 1]:
		_slab(root, at + Vector3(side * 0.87, 0.025, 0), Vector3(0.065, 0.035, 1.8), material)
		_slab(root, at + Vector3(0, 0.025, side * 0.87), Vector3(1.8, 0.035, 0.065), material)


func _flat_material(color: Color, unshaded := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.96
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _slab(root: Node3D, at: Vector3, size: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(part)
	part.position = at


func _occluder(item: Node3D, size: Vector3) -> void:
	occluders.append({"item": item, "box": AABB(item.position + Vector3(-size.x / 2.0, 0.2, -size.z / 2.0), size)})


func _add_lamp(root: Node3D, at: Vector3, hue: Color, energy: float, radius: float, phase: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = hue
	lamp.light_energy = energy
	lamp.omni_range = radius
	lamp.omni_attenuation = 1.65
	root.add_child(lamp)
	ambient_lamps.append({"node": lamp, "energy": energy, "phase": phase})
