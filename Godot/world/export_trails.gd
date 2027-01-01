extends SceneTree

const L := preload("res://world/layout.gd")
const Assets := preload("res://world/asset_library.gd")
const Trails := preload("res://world/trails.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_absolute_path():
		push_error("Pass an absolute output directory after --.")
		quit(1)
		return
	var output := args[0]
	var err := DirAccess.make_dir_recursive_absolute(output)
	if err != OK:
		push_error("Cannot create %s: %s" % [output, error_string(err)])
		quit(1)
		return
	var art := Assets.new()
	var maps := []
	for area in L.TRAILS:
		var map := Node3D.new()
		map.name = area
		root.add_child(map)
		Trails.new(art).build(map, area, true)
		var monster: Array = L.TRAIL_MONSTERS[area]
		var wolf := art.actor(map, "animals/Wolf", Vector3(monster[0], 0, monster[1]), 1.32, -0.55)
		art.tint(wolf, Color("#d3bd98"))
		var batches := _export_batches(map)
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		err = document.append_from_scene(map, state)
		if err == OK:
			err = document.write_to_filesystem(state, output.path_join(area + ".glb"))
		map.free()
		if err != OK:
			push_error("Cannot export %s: %s" % [area, error_string(err)])
			quit(1)
			return
		var colors: Array = Trails.THEMES[area]
		maps.append({"id": area, "name": L.AREA_NAMES[area], "notes": Trails.NOTES[area],
			"bounds": L.BOUNDS[area], "sky": colors[3], "sun": colors[4],
			"entrance": L.POINTS[area].exit, "chest": L.POINTS[area].trail_chest, "monster": monster, "batches": batches})
	var manifest := FileAccess.open(output.path_join("maps.json"), FileAccess.WRITE)
	if not manifest:
		push_error("Cannot write preview manifest: %s" % error_string(FileAccess.get_open_error()))
		quit(1)
		return
	manifest.store_string(JSON.stringify(maps))
	manifest.close()
	print("Exported %d trails to %s" % [maps.size(), output])
	quit()

func _export_batches(map: Node3D) -> Dictionary:
	var batches := {}
	for child in map.get_children():
		if not child is MultiMeshInstance3D:
			continue
		var multi: MultiMesh = child.multimesh
		# Export one prototype mesh; keep its original instance transforms in the manifest.
		var prototype := MeshInstance3D.new()
		prototype.name = "TrailBatch%d" % batches.size()
		prototype.mesh = multi.mesh
		map.add_child(prototype)
		var instances := []
		for transform: Transform3D in child.get_meta("transforms"):
			var x := transform.basis.x
			var y := transform.basis.y
			var z := transform.basis.z
			var at := transform.origin
			instances.append([x.x, x.y, x.z, y.x, y.y, y.z, z.x, z.y, z.z, at.x, at.y, at.z])
		batches[prototype.name] = instances
		child.free()
	return batches
