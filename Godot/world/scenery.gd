extends RefCounted

const Layout := preload("res://world/layout.gd")
const Assets := preload("res://world/asset_library.gd")

const HOUSE_ROWS := [
	"Bell_Tower", "House_2", "Inn", "House_1", "House_2", "House_1",
	"House_2", "House_2", "Blacksmith", "Stable", "House_3", "House_1",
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
	art.tiles(root, "castle/ground", [[Vector3(0, -0.24, 0), Vector3(116, 1, 80), 0.0]], Color("#576447"), true)
	var paving: Array = [[], [], []]
	var lanes: Array = []
	var verge: Array = [[], []]
	var grass: Array = []
	var cell := 3.0
	for ix in range(-14, 14):
		for iz in range(-10, 11):
			var x := (float(ix) + 0.5) * cell
			var z := float(iz) * cell
			var is_street := absf(x) < 6.0
			var is_lane := absf(z + 15.0) < 1.6 or absf(z - 9.0) < 1.6 or absf(x - 22.5) < 1.6 or absf(x + 22.5) < 1.6
			if not is_street and not is_lane:
				for j in 2:
					if (ix + iz * 3 + j) % 3 == 0:
						grass.append([Vector3(x + _rng.randf_range(-0.7, 0.7), -0.23, z + _rng.randf_range(-0.65, 0.65)), Vector3(1.1, 0.14, 0.95), _rng.randi_range(0, 3) * PI / 2.0])
				continue
			var tile := [Vector3(x, -0.11, z), Vector3(cell, 0.105, cell), 0.0]
			if is_street:
				paving[_rng.randi_range(0, 2)].append(tile)
			else:
				lanes.append(tile)
	for i in 3:
		art.tiles(root, "retro/floor-flat", paving[i], [Color("#dbcca9"), Color("#daccae"), Color("#cbbda8")][i])
	art.tiles(root, "retro/floor-flat", lanes, Color("#ad9e83"))
	art.tiles(root, "nature/Grass_Short", grass, Color("#93804e"))
	for i in range(-9, 10):
		var z: float = i * cell
		if absf(z + 15.0) < 1.6 or absf(z - 9.0) < 1.6:
			continue
		var x := 6.26
		for j in 2:
			verge[j].append([Vector3(x * (-1 if j == 0 else 1), -0.13, z), Vector3(cell * 0.99, 0.28, 0.58), PI / 2.0 if j == 0 else -PI / 2.0])
	for line in verge:
		art.tiles(root, "streets/road-curb", line, Color("#afa286"))

	var obstacles: Array = Layout.OBSTACLES["town"]
	for index in range(6):
		_wall(root, obstacles[index], index <= 1)
	for index in range(6, 18):
		var lot: Array = obstacles[index]
		var midpoint := Vector3((lot[0] + lot[2]) * 0.5, 0, (lot[1] + lot[3]) * 0.5)
		var face := PI / 2.0 if midpoint.x < 0 else -PI / 2.0
		var house: String = HOUSE_ROWS[index - 6]
		var height := 9.2 if house == "Bell_Tower" else (7.75 if midpoint.z < 1.0 else 6.3)
		var dimensions := Vector3(lot[3] - lot[1] - 1.5, height, lot[2] - lot[0] - 2.2)
		var structure := art.place(root, "village/" + house, midpoint, dimensions, face, false)
		_occluder(structure, Vector3(dimensions.z * 0.76, height * 0.82, dimensions.x * 0.78))
		_houseyard(root, lot, midpoint, face)
	for index in range(18, obstacles.size()):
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
	for side in [-1.0, 1.0]:
		for z in [-23.0, -10.0, 6.4, 17.0, 24.5]:
			var x: float = side * (9.8 if z == 6.4 else 8.8)
			art.actor(root, "nature/CommonTree_Autumn_3" if side < 0 else "nature/CommonTree_2", Vector3(x, -0.16, z), 4.25 if z > 0 else 5.5, z)
			art.place(root, "nature/BushBerries_1", Vector3(x + side * 0.75, 0, z + 0.55), Vector3.ONE * 1.15)
			for j in 3:
				art.place(root, "nature/Flowers", Vector3(x - side * (0.6 + 0.32 * j), 0, z + 0.82 * j), Vector3.ONE * 0.85, z)
		for z in [-17.0, -3.2, 7.8, 20.4]:
			var x: float = side * (9.3 if z > -5 else 8.3)
			art.place(root, "dungeon/column", Vector3(x, 0, z), Vector3(0.29, 1.6, 0.29), 0, false)
			art.place(root, "streets/lantern", Vector3(x, 1.54, z), Vector3(0.55, 0.41, 0.55))
			if z < 10:
				_add_lamp(root, Vector3(x, 1.96, z), Color("#ff9b4d"), 1.1, 4.5, 0.2 + z)
		for z in [-11.6, -4.2, 10.6, 18.0]:
			var x: float = side * (12.8 if z != -4.2 else 13.5)
			art.place(root, "village/Fence", Vector3(x, 0, z), Vector3(0.6, 0.85, 2.8), PI / 2)
			art.place(root, "nature/Bush_1", Vector3(x + side * 0.9, 0, z - 0.45), Vector3(2.0, 1.3, 1.45), z)
		for j in range(19):
			var x: float = side * _rng.randf_range(33, 53)
			var z := _rng.randf_range(-34, 35)
			var close_to_road := absf(z + 13.5) < 2 or absf(z - 10.0) < 2
			if not close_to_road:
				var tree: String = ["PineTree_2", "CommonTree_2", "BirchTree_Autumn_2"][j % 3]
				art.actor(root, "nature/" + tree, Vector3(x, 0, z), _rng.randf_range(3.5, 7.0), _rng.randf() * TAU)
	art.place(root, "village/Well", Vector3(-9.05, 0, -4.65), Vector3(2.0, 2.1, 2.0), 0.6)
	art.place(root, "village/Cart", Vector3(8.75, 0, 4.6), Vector3(2.3, 1.4, 2.0), -0.38)
	art.place(root, "village/Bench_1", Vector3(-8.7, 0, -6.25), Vector3(1.65, 0.9, 0.65), PI / 2.0)
	art.place(root, "village/Bench_1", Vector3(9.25, 0, 10.1), Vector3(1.55, 0.9, 0.65), PI / 2.0)
	art.actor(root, "nature/CommonTree_Autumn_3", Vector3(-8.35, -0.18, 11.4), 5.5, -0.46)
	art.actor(root, "nature/CommonTree_2", Vector3(8.5, -0.19, -10.15), 5.3, 0.95)
	art.place(root, "streets/banner-red", Vector3(-7.9, 0, -7.6), Vector3(0.75, 2.5, 0.72), 0.3)
	art.place(root, "streets/banner-green", Vector3(7.75, 0, -8.6), Vector3(0.75, 2.5, 0.72), -0.25)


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
	art.tiles(root, "dungeon/floor", [[Vector3(0, -0.29, -3), Vector3(102, 1, 77), 0.0]], Color("#232e32"), true)
	var rock_tiles: Array = [[], [], []]
	var rubble: Array = []
	var interval := 2.75
	for ix in range(-14, 15):
		for iz in range(-11, 8):
			var x := float(ix) * interval
			var z := float(iz) * interval
			var on_route := absf(x + 12.0) < 2.3 or absf(x) < 4.0 or absf(z + 21.5) < 2.2
			var tile := [Vector3(x, -0.17, z), Vector3(interval, 0.17, interval), 0.0]
			rock_tiles[0 if on_route else _rng.randi_range(1, 2)].append(tile)
			if not on_route and _rng.randf() > 0.9:
				rubble.append([Vector3(x + 0.37, 0.045, z + 0.12), Vector3(1.1, 0.045, 1.1), _rng.randi_range(0, 3) * PI / 2.0])
	for i in 3:
		art.tiles(root, "retro/floor-flat", rock_tiles[i], [Color("#838f97"), Color("#5f7277"), Color("#6a7e79")][i])
	art.tiles(root, "cave/template-floor-detail", rubble, Color("#6b7e74"))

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
				art.tint(wall, Color("#404b51"))
				y = cliff_y
				if i % 3 == 0:
					var rock := art.place(root, "castle/rocks-large", pos + Vector3(0, 0, 0.55), Vector3(step * 1.3, cliff_y * 0.66, thickness * 2.4), i, false)
					art.tint(rock, Color("#627070"))
			else:
				wall = art.place(root, "retro/wall-half" if chunk else "retro/wall-low", pos, Vector3(step + 0.025, y, thickness), 0.0 if along_x else PI / 2.0, false)
				art.tint(wall, Color("#989b91") if chunk else Color("#85907f"))
			_occluder(wall, Vector3(step, y, thickness) if along_x else Vector3(thickness, y, step))
			if index >= 4 and i % 2 == 0:
				var rock_pos := pos + (Vector3(0, 0, minf(depth * 0.29, 1.15)) if along_x else Vector3(-minf(width * 0.29, 1.15), 0, 0))
				art.place(root, "ruins/Rock1", rock_pos, Vector3(1.5, 0.7, 1.25), _rng.randf() * TAU)
		if index >= 4 and index != 11 and index != 12:
			var pillar_at := Vector3(rect[0] + 0.45, 0, rect[3] - 0.43)
			var pillar := art.place(root, "retro/column-damaged", pillar_at, Vector3(0.8, 3.3, 0.8), 0, false)
			art.tint(pillar, Color("#8e9b96"))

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
	art.tint(threshold, Color("#99a19b"))
	_occluder(threshold, Vector3(4.7, 3.55, 1.03))
	art.place(root, "dressing/Pedestal2", Vector3(-12, 0, -11), Vector3(0.94, 0.87, 0.94), 0, false)
	fixtures.evidence = art.place(root, "ruins/Book_Open", Vector3(-12, 0.86, -11), Vector3(0.85, 0.38, 0.67), -0.12)
	art.place(root, "ruins/Chest", Vector3(-13.45, 0, -10.5), Vector3(1.24, 0.95, 0.85), 0.17)
	art.place(root, "dressing/Pedestal2", Vector3(-12, 0, 6), Vector3(0.88, 0.65, 0.88), 0, false)
	fixtures.lever = art.place(root, "mechanism/Lever", Vector3(-12, 0.62, 6), Vector3(0.78, 0.72, 0.68), 0.43)
	art.place(root, "dressing/Pedestal2", Vector3(0, 0, -23), Vector3(1.48, 0.96, 1.48), 0, false)
	fixtures.anomaly = art.place(root, "relics/Crystal1", Vector3(0, 1.47, -23), Vector3(1.6, 1.8, 1.6))
	art.tint(fixtures.anomaly, Color("#72bade"), 0.6)
	for side in [-1, 1]:
		art.place(root, "dungeon/column", Vector3(side * 2.8, 0, -25.2), Vector3(0.84, 3.15, 0.84), 0, false)
		art.place(root, "ruins/Rock1", Vector3(side * 3.4, 0, -24.4), Vector3(2.0, 1.7, 1.72), -side)
	var lintel := art.place(root, "retro/wall-gate", Vector3(0, 0, -25.15), Vector3(5.5, 4.35, 1.25), PI, false)
	art.tint(lintel, Color("#819491"))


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
