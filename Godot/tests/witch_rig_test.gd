extends SceneTree

const Roster = preload("res://world/roster.gd")
const CAMERAS := {"front": Vector3(0, 1.0, 4), "side": Vector3(4, 1.0, 0), "sword_side": Vector3(-4, 1.0, 0)}
const FRAMES := [
	[&"Idle", 0.0, "idle"],
	[&"Walk", 0.0, "walk_contact"], [&"Walk", 0.82, "walk_swing"],
	[&"Run", 0.0, "run_contact"], [&"Run", 0.70, "run_drive"], [&"Run", 0.46, "run_flight"],
]

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _sample(player: AnimationPlayer, rig: Skeleton3D, clip: StringName, fraction: float) -> void:
	if player.current_animation != clip:
		player.stop()
		player.play(clip, 0.0)
		player.advance(0.0)
	player.seek(player.get_animation(clip).length * fraction, true, true)
	rig.force_update_all_bone_transforms()


func _mesh_motion(mesh: MeshInstance3D, rig: Skeleton3D) -> Dictionary:
	var skin := mesh.skin
	var transforms: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var bone := rig.find_bone(skin.get_bind_name(i)) if skin.get_bind_name(i) != &"" else skin.get_bind_bone(i)
		transforms.append(rig.global_transform * rig.get_bone_global_pose(bone) * skin.get_bind_pose(i))
	var arrays := mesh.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var hands := Vector3.ZERO
	var boots := Vector3.ZERO
	var hand_count := 0
	var boot_count := 0
	var sole_y := INF
	# Skin actual imported cuff/boot vertices with the same four bind matrices the renderer uses.
	for i in vertices.size():
		var point := vertices[i]
		var cuff := point.x > 0.285 and point.y > 0.5 and point.y < 0.7
		var sole := point.y < 0.016
		if not cuff and not sole:
			continue
		var posed := Vector3.ZERO
		for influence in 4:
			var offset := i * 4 + influence
			posed += (transforms[joints[offset]] * point) * weights[offset]
		if cuff:
			hands += posed
			hand_count += 1
		if sole:
			sole_y = minf(sole_y, posed.y)
			if point.x > 0.0:
				boots += posed
				boot_count += 1
	_check(hand_count > 0 and boot_count > 0, "sampled actual cuff and boot vertices")
	return {"hand": hands / maxi(1, hand_count), "boot": boots / maxi(1, boot_count), "sole_y": sole_y}


func _measure(player: AnimationPlayer, rig: Skeleton3D, mesh: MeshInstance3D, clip: StringName) -> Dictionary:
	var knee := rig.find_bone("LowerLeg.L")
	var elbow := rig.find_bone("LowerArm.L")
	var hips := rig.find_bone("Hips")
	_sample(player, rig, clip, 0.0)
	var knee_start := rig.get_bone_pose_rotation(knee)
	var elbow_rest := rig.get_bone_rest(elbow).basis.get_rotation_quaternion()
	var hips_start := rig.get_bone_pose_position(hips)
	var first := _mesh_motion(mesh, rig)
	var result := {"knee": 0.0, "elbow": 0.0, "hips": 0.0, "hand": 0.0, "boot": 0.0,
		"boot_lift": 0.0, "floor_min": INF, "floor_max": -INF}
	for i in range(1, 32):
		_sample(player, rig, clip, i / 32.0)
		var motion := _mesh_motion(mesh, rig)
		result.knee = maxf(result.knee, knee_start.angle_to(rig.get_bone_pose_rotation(knee)))
		result.elbow = maxf(result.elbow, elbow_rest.angle_to(rig.get_bone_pose_rotation(elbow)))
		result.hips = maxf(result.hips, hips_start.distance_to(rig.get_bone_pose_position(hips)))
		result.hand = maxf(result.hand, first.hand.distance_to(motion.hand))
		result.boot = maxf(result.boot, first.boot.distance_to(motion.boot))
		result.boot_lift = maxf(result.boot_lift, motion.boot.y - first.boot.y)
		result.floor_min = minf(result.floor_min, motion.sole_y)
		result.floor_max = maxf(result.floor_max, motion.sole_y)
	_sample(player, rig, clip, 0.99999)
	var last := _mesh_motion(mesh, rig)
	_check(last.boot.distance_to(first.boot) < 0.003 and last.hand.distance_to(first.hand) < 0.003,
		"%s ends at its starting cuff and boot positions before it wraps" % clip)
	print("%s motion: %s" % [clip, result])
	return result


func _capture(stage: Node3D, player: AnimationPlayer, rig: Skeleton3D) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(520, 650)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	stage.reparent(viewport)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.24
	var lighting := WorldEnvironment.new()
	lighting.environment = Environment.new()
	lighting.environment.background_mode = Environment.BG_COLOR
	lighting.environment.background_color = Color("#444954")
	lighting.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	lighting.environment.ambient_light_color = Color.WHITE
	lighting.environment.ambient_light_energy = 0.65
	stage.add_child(lighting)
	var light := DirectionalLight3D.new()
	stage.add_child(light)
	light.rotation_degrees = Vector3(-28, 28, 0)
	light.light_energy = 1.25
	for frame: Array in FRAMES:
		_sample(player, rig, frame[0], frame[1])
		var position := player.current_animation_position
		for view: String in CAMERAS:
			camera.position = CAMERAS[view]
			camera.look_at(Vector3.UP)
			await process_frame
			await RenderingServer.frame_post_draw
			_check(is_equal_approx(player.current_animation_position, position), "capture holds the intended pose")
			var path := "res://../Logs/Godot45/witch_motion_%s_%s.png" % [frame[2], view]
			_check(viewport.get_texture().get_image().save_png(ProjectSettings.globalize_path(path)) == OK, "saved " + path)


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var actor := Roster.create_actor(stage, "witch", 2.0)
	var rig := actor.find_child("Skeleton3D", true, false) as Skeleton3D
	var player := actor.find_child("CharacterAnimation", true, false) as AnimationPlayer
	var mesh := actor.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
	if not rig or not player or not mesh or not mesh.skin:
		push_error("Witch must have an imported skeleton, animation player and skinned mesh.")
		quit(1)
		return
	_check(rig.get_bone_count() >= 20, "witch skeleton exists")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var knee := rig.find_bone("LowerLeg.L")
	var transitions := {}
	for state in [[false, false, "Idle"], [true, false, "Walk"], [true, true, "Run"], [false, false, "Idle"]]:
		Roster.animate(actor, state[0], state[1], 0.1)
		_check(player.current_animation == state[2], "witch switches to " + state[2])
		if not player.has_animation(state[2]):
			quit(1)
			return
		_check(player.get_animation(state[2]).loop_mode == Animation.LOOP_LINEAR, "witch animation loops: " + state[2])
		for step in 8:
			player.advance(1.0 / 60.0)
		transitions[state[2]] = [player.current_animation_position, rig.get_bone_pose_rotation(knee)]
	for clip in [&"Walk", &"Run"]:
		var transition: Array = transitions[String(clip)]
		_sample(player, rig, clip, transition[0] / player.get_animation(clip).length)
		_check(rig.get_bone_pose_rotation(knee).angle_to(transition[1]) < 0.01,
			"%s uses its own pose after the roster blend ends" % clip)
	player.stop()
	var idle := _measure(player, rig, mesh, &"Idle")
	var walk := _measure(player, rig, mesh, &"Walk")
	var run := _measure(player, rig, mesh, &"Run")
	_check(idle.boot < 0.02 and idle.hand > 0.007, "idle keeps the boots in place while the upper body breathes")
	_check(walk.knee > 0.3 and walk.hand > 0.06 and walk.hips > 0.008, "walk bends the knee, swings the cuff and shifts the pelvis")
	_check(run.elbow > walk.elbow + 0.35 and run.hand > walk.hand * 1.3, "run flexes the elbows and drives the arms more than walk")
	_check(run.boot > walk.boot * 1.25 and run.boot_lift > walk.boot_lift * 1.5, "run moves the boot mesh farther and lifts it higher than walk")
	_check(walk.floor_min > -0.045 and walk.floor_max < 0.055, "walk maintains one foot close to the floor")
	_check(run.floor_min > -0.045 and run.floor_max > walk.floor_max + 0.008, "run clears the floor briefly without deep penetration")
	if DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args():
		await _capture(stage, player, rig)
	print("Witch rig test: %d failures" % failures)
	quit(1 if failures else 0)
