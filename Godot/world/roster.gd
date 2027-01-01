extends RefCounted

const DONOR := preload("res://world/assets/locomotion/Character.glb")
const CLIPS := {&"idle": &"Idle_Neutral", &"walk": &"Walk", &"run": &"Run"}
const HEAD_SCALE := Vector3(1.29, 1.21, 1.14)
const ACCENTS := {
	"Green": Color("#568565"),
	"LightGreen": Color("#8eaf74"),
	"LightBlue": Color("#568fb9"),
	"Blue": Color("#596eb2"),
	"Purple": Color("#8650bf"),
	"Skin": Color("#c08c7f"),
}
const LIMBS := [
	["UpperArm.L", "LowerArm.L"], ["LowerArm.L", "Hand.L"],
	["UpperArm.R", "LowerArm.R"], ["LowerArm.R", "Hand.R"],
	["UpperLeg.L", "LowerLeg.L"], ["LowerLeg.L", "Foot.L"],
	["UpperLeg.R", "LowerLeg.R"], ["LowerLeg.R", "Foot.R"],
]

const OPTIONS := [
	{"id": "adventurer_m", "name": "罗兰", "gender": "男",
		"model": "res://world/assets/men/Adventurer.glb", "description": "背起行囊的遗迹探路人。"},
	{"id": "farmer", "name": "莱昂", "gender": "男",
		"model": "res://world/assets/men/Farmer.glb", "description": "来自闻风镇郊的田野帮手。"},
	{"id": "king", "name": "塞德里克", "gender": "男",
		"model": "res://world/assets/men/King.glb", "description": "戴着旧王冠的流浪贵族。"},
	{"id": "adventurer_f", "name": "凯伦", "gender": "女",
		"model": "res://world/assets/women/Adventurer.glb", "description": "专找古道与秘门的斥候。"},
	{"id": "medieval", "name": "伊瑟兰", "gender": "女",
		"model": "res://world/assets/women/Medieval.glb", "description": "熟悉村镇小路的旅人。"},
	{"id": "witch", "name": "塞拉菲恩", "gender": "女",
		"model": "res://world/assets/women/Witch.glb", "description": "戴尖帽的见习魔女。"},
]

static var _libraries: Dictionary = {}
static var _toon_materials: Dictionary = {}


static func create_actor(parent: Node3D, id: String, height: float) -> Node3D:
	var option: Dictionary = OPTIONS[0]
	for candidate: Dictionary in OPTIONS:
		if candidate.id == id:
			option = candidate
			break
	var actor := Node3D.new()
	var model := (load(option.model) as PackedScene).instantiate() as Node3D
	model.name = "Model"
	actor.add_child(model)
	var rig := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var head := rig.find_bone("Head")
	var head_pivot := (_relative_transform(rig, model) * rig.get_bone_global_rest(head)).origin.y
	_style_and_fit_model(model, height, head_pivot)
	actor.ready.connect(_configure_animation.bind(actor, option.gender))
	parent.add_child(actor)
	return actor


static func animate(actor: Node3D, moving: bool, running: bool, _delta: float) -> void:
	if not is_instance_valid(actor):
		return
	var player := actor.get_node_or_null("Locomotion") as AnimationPlayer
	if player:
		var clip := &"run" if moving and running else (&"walk" if moving else &"idle")
		if player.current_animation != clip:
			player.play(clip, 0.1)


static func _configure_animation(actor: Node3D, gender: String) -> void:
	var target := actor.find_child("Skeleton3D", true, false) as Skeleton3D
	var player := AnimationPlayer.new()
	player.name = "Locomotion"
	actor.add_child(player)
	if not _libraries.has(gender):
		_libraries[gender] = _retarget(actor, target)
	var head := target.find_bone("Head")
	target.set_bone_pose_scale(head, target.get_bone_pose_scale(head) * HEAD_SCALE)
	player.add_animation_library(&"", _libraries[gender])
	player.play(&"idle")
	player.advance(0.0)


static func _retarget(actor: Node3D, target: Skeleton3D) -> AnimationLibrary:
	var source := DONOR.instantiate() as Node3D
	source.hide()
	actor.add_child(source)
	var donor := source.find_child("Skeleton3D", true, false) as Skeleton3D
	var player := source.get_node("AnimationPlayer") as AnimationPlayer
	var library := AnimationLibrary.new()
	var path := actor.get_path_to(target)
	var root := target.find_bone("Root")
	var hips := target.find_bone("Hips")
	var chest := target.find_bone("Chest")
	var feet := [target.find_bone("Foot.L"), target.find_bone("Foot.R")]
	var donor_feet := [donor.find_bone("Foot.L"), donor.find_bone("Foot.R")]
	var target_floor := _lowest_foot(target, feet)
	player.play(&"CharacterArmature|Idle_Neutral")
	player.advance(0.0)
	donor.force_update_all_bone_transforms()
	var donor_floor := _lowest_foot(donor, donor_feet)
	var donor_foot_reference: Array[Basis] = []
	for foot: int in donor_feet:
		donor_foot_reference.append(donor.get_bone_global_pose(foot).basis.orthonormalized().transposed())
	var rest_spine := _rest_direction(target, "Hips", "Neck")
	var rest_shoulders := _rest_direction(target, "Shoulder.R", "Shoulder.L")
	var rest_root := target.get_bone_pose_position(root)
	var legs_ratio := target.get_bone_global_rest(hips).origin.z / \
		donor.get_bone_global_rest(donor.find_bone("Hips")).origin.z
	var rotations := [hips, chest]
	for pair in LIMBS:
		rotations.append(target.find_bone(pair[0]))
	rotations.append_array(feet)
	for key: StringName in CLIPS:
		var original := StringName("CharacterArmature|%s" % CLIPS[key])
		var clip := Animation.new()
		clip.length = player.get_animation(original).length
		clip.loop_mode = Animation.LOOP_LINEAR
		var position_track := clip.add_track(Animation.TYPE_POSITION_3D)
		clip.track_set_path(position_track, NodePath("%s:Root" % path))
		var rotation_tracks: Array[int] = []
		for bone: int in rotations:
			var track := clip.add_track(Animation.TYPE_ROTATION_3D)
			clip.track_set_path(track, NodePath("%s:%s" % [path, target.get_bone_name(bone)]))
			rotation_tracks.append(track)

		player.play(original)
		player.advance(0.0)
		var steps := ceili(clip.length * 30.0)
		for frame in steps + 1:
			var time := clip.length * frame / steps
			player.seek(time, true)
			donor.force_update_all_bone_transforms()
			target.reset_bone_poses()

			# Transfer motion directions, not absolute rotations, across the IK and FK rigs.
			var spine := _pose_direction(donor, "Hips", "Neck")
			_swing(target, hips, Quaternion(rest_spine, spine))
			var shoulders := _pose_direction(donor, "Shoulder.R", "Shoulder.L")
			var yaw := rest_shoulders.signed_angle_to(Vector3(shoulders.x, shoulders.y, 0.0).normalized(), Vector3.BACK)
			_swing(target, chest, Quaternion(Vector3.BACK, yaw) * Quaternion(rest_spine, spine))
			for pair in LIMBS:
				var bone := target.find_bone(pair[0])
				var swing := Quaternion(_rest_direction(target, pair[0], pair[1]), _pose_direction(donor, pair[0], pair[1]))
				_swing(target, bone, swing)
			for i in feet.size():
				var foot: int = donor_feet[i]
				var pose := donor.get_bone_global_pose(foot).basis.orthonormalized()
				_swing(target, feet[i], (pose * donor_foot_reference[i]).get_rotation_quaternion())

			# Leave horizontal displacement to world.gd and retain the source's foot lift.
			var lift := maxf(_lowest_foot(donor, donor_feet) - donor_floor, 0.0) * legs_ratio
			var offset := target_floor - _lowest_foot(target, feet) + lift
			clip.position_track_insert_key(position_track, time, rest_root + Vector3.BACK * offset)
			for i in rotation_tracks.size():
				clip.rotation_track_insert_key(rotation_tracks[i], time, target.get_bone_pose_rotation(rotations[i]))
		target.reset_bone_poses()
		library.add_animation(key, clip)

	actor.remove_child(source)
	source.queue_free()
	return library


static func _swing(rig: Skeleton3D, bone: int, swing: Quaternion) -> void:
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis.orthonormalized()
	var rest := rig.get_bone_global_rest(bone).basis.orthonormalized()
	rig.set_bone_pose_rotation(bone, (parent.transposed() * Basis(swing) * rest).get_rotation_quaternion())


static func _pose_direction(rig: Skeleton3D, from: String, to: String) -> Vector3:
	return (rig.get_bone_global_pose(rig.find_bone(to)).origin - rig.get_bone_global_pose(rig.find_bone(from)).origin).normalized()


static func _rest_direction(rig: Skeleton3D, from: String, to: String) -> Vector3:
	return (rig.get_bone_global_rest(rig.find_bone(to)).origin - rig.get_bone_global_rest(rig.find_bone(from)).origin).normalized()


static func _lowest_foot(rig: Skeleton3D, feet: Array) -> float:
	return minf(rig.get_bone_global_pose(feet[0]).origin.z, rig.get_bone_global_pose(feet[1]).origin.z)


static func _style_and_fit_model(model: Node3D, height: float, head_pivot: float) -> void:
	var bounds := AABB()
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		_apply_toon(mesh)
		if mesh.name == &"Backpack":
			continue
		var box := _relative_transform(mesh, model) * mesh.get_aabb()
		if String(mesh.name).ends_with("_Head"):
			# The head accessories follow the head bone; only extend the top for height fitting.
			var top := box.end
			top.y = head_pivot + (top.y - head_pivot) * HEAD_SCALE.y
			box = box.expand(top)
		bounds = bounds.merge(box) if bounds.has_volume() else box
	var factor := height / bounds.size.y
	model.scale *= factor
	model.position.y -= bounds.position.y * factor


static func _relative_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var transform := Transform3D.IDENTITY
	while node != ancestor:
		transform = node.transform * transform
		node = node.get_parent() as Node3D
	return transform


static func _apply_toon(mesh: MeshInstance3D) -> void:
	for surface in mesh.mesh.get_surface_count():
		var original := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
		if not original:
			continue
		if not _toon_materials.has(original):
			var toon := original.duplicate() as BaseMaterial3D
			var color := toon.albedo_color
			var accent: Color = ACCENTS.get(original.resource_name, color)
			color = color.lerp(accent, 0.70)
			toon.albedo_color = Color.from_hsv(color.h, color.s, minf(color.v * 1.12, 1.0), color.a)
			toon.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			toon.specular_mode = BaseMaterial3D.SPECULAR_TOON
			toon.metallic = 0.0
			toon.metallic_specular = 0.22
			toon.roughness = 0.85
			toon.rim_enabled = true
			toon.rim = 0.17
			toon.rim_tint = 0.35
			_toon_materials[original] = toon
		mesh.set_surface_override_material(surface, _toon_materials[original])
