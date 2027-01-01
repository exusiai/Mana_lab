extends RefCounted

const OPTIONS := [
	{"id": "adventurer_m", "name": "罗兰", "gender": "男",
		"model": "res://world/assets/characters/redmale.glb", "portrait": "res://world/assets/portraits/redmale.jpeg",
		"description": "挥剑探寻遗迹的旅人。"},
	{"id": "farmer", "name": "莱昂", "gender": "男",
		"model": "res://world/assets/characters/bluemale.glb", "portrait": "res://world/assets/portraits/bluemale.jpeg",
		"description": "研习冰晶魔法的旅人。"},
	{"id": "adventurer_f", "name": "凯伦", "gender": "女",
		"model": "res://world/assets/characters/purple.glb", "portrait": "res://world/assets/portraits/purple.jpeg",
		"description": "循星光前行的弓手。"},
	{"id": "medieval", "name": "伊瑟兰", "gender": "女",
		"model": "res://world/assets/characters/cyan.glb", "portrait": "res://world/assets/portraits/cyan.jpeg",
		"description": "与水之魔力同行的旅人。"},
	{"id": "witch", "name": "塞拉菲恩", "gender": "女",
		"model": "res://world/assets/women/Witch_rigged.glb", "portrait": "res://world/assets/portraits/witch.jpeg",
		"description": "戴尖帽的见习魔女。"},
]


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
	_fit_model(model, height)
	actor.ready.connect(_configure_animation.bind(actor))
	parent.add_child(actor)
	return actor


static func animate(actor: Node3D, moving: bool, running: bool, _delta: float) -> void:
	if not is_instance_valid(actor):
		return
	var player := actor.find_child("CharacterAnimation", true, false) as AnimationPlayer
	if player:
		var clip := &"Run" if moving and running else (&"Walk" if moving else &"Idle")
		if player.current_animation != clip:
			player.play(clip, 0.1)


static func _configure_animation(actor: Node3D) -> void:
	var player := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
	player.name = "CharacterAnimation"
	for clip in [&"Idle", &"Walk", &"Run"]:
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	player.play(&"Idle")
	player.advance(0.0)


static func _fit_model(model: Node3D, height: float) -> void:
	var bounds := AABB()
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		var box := _relative_transform(mesh, model) * mesh.get_aabb()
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
