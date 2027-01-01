extends Node3D

const Layout := preload("res://world/layout.gd")
const Assets := preload("res://world/asset_library.gd")
const Scenery := preload("res://world/scenery.gd")
const Roster := preload("res://world/roster.gd")
const PRESENTATION := preload("res://world/presentation.gdshader")
const SPELL_TEXTURE := preload("res://world/assets/effects/magic_05.png")
const SLASH_TEXTURE := preload("res://world/assets/effects/slash_02.png")
const WIND_TEXTURE := preload("res://world/assets/effects/twirl_02.png")
const PARTY := ["knight/KnightCharacter", "women/Adventurer", "men/Adventurer"]
const CAMERA_ARM := Vector3(10.5, 19.5, 25.5)
const MARKER_TEXT := {
	"town": {"npc": "◆  协会联络员 · 维斯佩尔", "exit": "◆  通往遗迹", "hospital": "✚  医院"},
	"dungeon": {"exit": "◆  返回小镇", "evidence": "◆  遗迹记录", "lever": "◆  安全机关", "anomaly": "◆  Mana 异常"},
}

var _view: SubViewport
var _plate: TextureRect
var _marker_canvas: Control
var _world_font: SystemFont
var _speech_panel: Panel
var _speech_label: Label
var _speech_text := ""
var _speech_until := 0.0
var _presentation: ShaderMaterial
var _stage: Node3D
var _camera: Camera3D
var _light: DirectionalLight3D
var _env: Environment
var _assets := Assets.new()
var _areas: Dictionary = {}
var _area_data: Dictionary = {}
var _actors: Dictionary = {}
var _markers: Dictionary = {}
var _monster: Node3D
var _dragon: Node3D
var _look := Vector3.ZERO
var _previous_local := Vector3.ZERO
var _running := false
var _sway_phase := 0.0
var _sway_weight := 0.0
var _camera_sway := Vector3.ZERO
var _effects: Array[Dictionary] = []
var _area := ""
var _time := 0.0
var _ending_time := -1.0


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	_plate = TextureRect.new()
	_plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(_plate)
	_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_presentation = ShaderMaterial.new()
	_presentation.shader = PRESENTATION
	_plate.material = _presentation
	_marker_canvas = Control.new()
	_marker_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_marker_canvas)
	_marker_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_world_font = SystemFont.new()
	_world_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC",
		"PingFang SC", "WenQuanYi Micro Hei", "SimHei"])
	_make_speech_panel()

	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.handle_input_locally = false
	add_child(_view)
	_plate.texture = _view.get_texture()
	_presentation.set_shader_parameter("scene_plate", _plate.texture)
	get_viewport().size_changed.connect(_resize)
	_resize()
	_stage = Node3D.new()
	_view.add_child(_stage)
	var atmosphere := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_sky_contribution = 0.0
	_env.adjustment_enabled = true
	atmosphere.environment = _env
	_stage.add_child(atmosphere)

	_light = DirectionalLight3D.new()
	_light.shadow_enabled = true
	_light.directional_shadow_max_distance = 55.0
	_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_light.shadow_bias = 0.22
	_light.shadow_normal_bias = 1.15
	_stage.add_child(_light)

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 23.5
	_camera.near = 0.2
	_camera.far = 148.0
	_stage.add_child(_camera)
	_camera.make_current()


func set_running(value: bool) -> void:
	_running = value


func say_npc(text: String) -> void:
	if _area != "town":
		return
	_speech_text = text.strip_edges().trim_prefix("维斯佩尔：").strip_edges()
	_speech_until = 0.0 if _speech_text.is_empty() else \
		_time + clampf(2.0 + _speech_text.length() * 0.12, 4.0, 10.0)
	_fit_speech()
	_update_speech()


func _make_speech_panel() -> void:
	_speech_panel = Panel.new()
	_speech_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speech_panel.z_index = 1
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#23212bf5")
	style.border_color = Color("#bc9c67")
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.shadow_color = Color(0.03, 0.02, 0.02, 0.55)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 3)
	_speech_panel.add_theme_stylebox_override("panel", style)
	_marker_canvas.add_child(_speech_panel)
	_speech_label = Label.new()
	_speech_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speech_label.add_theme_font_override("font", _world_font)
	_speech_label.add_theme_font_size_override("font_size", 19)
	_speech_label.add_theme_color_override("font_color", Color("#fff1d4"))
	_speech_panel.add_child(_speech_label)
	_speech_label.position = Vector2(14, 9)
	_speech_panel.hide()
	_marker_canvas.resized.connect(_fit_speech)


func _fit_speech() -> void:
	var paragraph := TextParagraph.new()
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.width = clampf(_marker_canvas.size.x - 52.0, 56.0, 350.0)
	paragraph.add_string(_speech_text, _world_font, 19)
	var lines := PackedStringArray()
	for i in paragraph.get_line_count():
		var bounds := paragraph.get_line_range(i)
		lines.append(_speech_text.substr(bounds.x, bounds.y - bounds.x).strip_edges())
	_speech_label.text = "\n".join(lines)
	_speech_label.size = _speech_label.get_minimum_size().max(Vector2(56, 0))
	_speech_panel.size = _speech_label.size + Vector2(28, 18)


func _update_speech() -> void:
	if _area != "town" or _time >= _speech_until:
		_speech_panel.hide()
		return
	var nameplate: Label = _markers.town.npc.label
	var screen := Rect2(Vector2.ZERO, _marker_canvas.size)
	var anchor := nameplate.position + Vector2(nameplate.size.x * 0.5, 0.0)
	var x := clampf(anchor.x - _speech_panel.size.x * 0.5, 8.0, maxf(8.0, screen.size.x - _speech_panel.size.x - 8.0))
	var y := anchor.y - _speech_panel.size.y - 7.0
	if y < 8.0:
		y = anchor.y + nameplate.size.y + 7.0
	_speech_panel.position = Vector2(x, y).round()
	_speech_panel.visible = nameplate.visible and screen.has_point(anchor + Vector2(0, nameplate.size.y * 0.5)) \
		and y + _speech_panel.size.y <= screen.size.y - 8.0


func _resize() -> void:
	var rect := get_viewport().get_visible_rect().size
	_view.size = Vector2i(clampi(roundi(420.0 * rect.x / maxf(rect.y, 1.0)), 420, 1120), 420)
	_presentation.set_shader_parameter("plate_size", Vector2(_view.size))


func _make_area(area: String) -> void:
	var root := Node3D.new()
	root.name = area.capitalize()
	_stage.add_child(root)
	var props := Scenery.new(_assets)
	if area == "town":
		props.town(root)
		var npc := Roster.create_actor(root, "medieval", 2.03)
		npc.position = _point(area, "npc")
		npc.rotation.y = 0.20
		_actor_fill(npc, true)
		for spot in [Vector3(-10.27, 0, -3.35), Vector3(9.1, 0, -0.85), Vector3(-9.85, 0, 9.2)]:
			var vendor := _assets.actor(root, "men/Farmer", spot, 1.62, (PI * 0.5) if spot.x < 0 else -(PI * 0.5))
			_pose_modular(vendor, 0.0, 0.0)
	else:
		props.dungeon(root)
		var origin := Vector3(Layout.MONSTER[0], 0, Layout.MONSTER[1])
		_monster = _assets.actor(root, "animals/Wolf", origin, 2.48, -0.55)
		_actor_fill(_monster, false)
		_play(_monster, "idle")
	var markers: Dictionary = {}
	for key: String in MARKER_TEXT[area]:
		var marker := Label.new()
		marker.text = MARKER_TEXT[area][key]
		marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		marker.size = Vector2(224, 32)
		marker.add_theme_font_override("font", _world_font)
		marker.add_theme_font_size_override("font_size", 20)
		marker.add_theme_constant_override("outline_size", 7)
		marker.add_theme_color_override("font_color", Color("#ffe7ab") if area == "town" else Color("#b3f8e9"))
		marker.add_theme_color_override("font_outline_color", Color("#141623"))
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.hide()
		var height := 2.55 if key == "npc" else 1.72
		if key == "anomaly":
			height = 3.42
		_marker_canvas.add_child(marker)
		markers[key] = {"label": marker, "point": _point(area, key) + Vector3.UP * height}
	_areas[area] = root
	_area_data[area] = props
	_markers[area] = markers


func _switch(area: String, center: Vector3) -> void:
	_speech_text = ""
	_speech_until = 0.0
	_speech_panel.hide()
	for effect: Dictionary in _effects:
		(effect.node as Node3D).free()
	_effects.clear()
	if not _areas.has(area):
		_make_area(area)
	for key: String in _areas:
		(_areas[key] as Node3D).visible = key == area
		for marker: Dictionary in _markers[key].values():
			(marker.label as Label).hide()
	for entry: Dictionary in _actors.values():
		(entry.node as Node3D).free()
	_actors.clear()
	_area = area
	_look = center
	_previous_local = center
	_sway_phase = 0.0
	_sway_weight = 0.0
	_camera_sway = Vector3.ZERO
	_ending_time = -1.0
	if is_instance_valid(_dragon):
		_dragon.queue_free()
		_dragon = null

	var town := area == "town"
	_presentation.set_shader_parameter("dusk", 0.0 if town else 1.0)
	_env.background_color = Color("#928264") if town else Color("#14202c")
	_env.ambient_light_color = Color("#d3e0fa") if town else Color("#a2bccd")
	_env.ambient_light_energy = 0.75 if town else 0.62
	_env.adjustment_brightness = 1.03 if town else 1.06
	_env.adjustment_contrast = 1.01
	_env.adjustment_saturation = 1.02 if town else 0.91
	_light.rotation_degrees = Vector3(-49, -52, 0) if town else Vector3(-53, -23, 0)
	_light.light_color = Color("#ffce93") if town else Color("#97bccb")
	_light.light_energy = 1.06 if town else 0.58


func render(state: Dictionary, local_id: String, delta: float) -> void:
	if not is_node_ready():
		return
	var area: String = str(state.get("area", "town"))
	if not Layout.SPAWNS.has(area):
		return
	var step := clampf(delta, 0.0, 0.12)
	_time += step
	var players: Dictionary = state.get("players", {})
	var spawn: Array = Layout.SPAWNS[area]
	var local_pos := _world_pos(players.get(local_id), Vector3(spawn[0], 0, spawn[1]))
	var changed := area != _area
	if changed:
		_switch(area, local_pos)
	_update_party(players, local_id, step)

	var target := local_pos + Vector3(0, 0, -1.8)
	var zoom := 19.1 if area == "town" else 21.0
	var arm := CAMERA_ARM
	if area == "dungeon":
		_update_ruins(state, step)
		if bool(state.get("ending", false)):
			_update_dragon(step)
			var reveal := smoothstep(0.0, 2.6, _ending_time)
			target = target.lerp(Vector3(-3.15, 3.1, -22.0), reveal * 0.86)
			zoom = lerpf(zoom, 21.0, reveal)
			arm = arm.lerp(Vector3(5.0, 14.0, 26.0), reveal)
		elif is_instance_valid(_dragon):
			_dragon.queue_free()
			_dragon = null
			_ending_time = -1.0
	_look = target if changed else _look.lerp(target, 1.0 - exp(-step * 5.5))
	_camera.position = _look + arm
	_camera.look_at(_look + Vector3.UP * 0.35)
	_camera.size = zoom if changed else lerpf(_camera.size, zoom, 1.0 - exp(-step * 3.3))
	_update_camera_sway(local_pos, step)
	var tracked := local_pos + Vector3.UP * 1.2
	var entry: Dictionary = _actors.get(local_id, {})
	if not entry.is_empty():
		tracked = (entry.node as Node3D).position + Vector3.UP * 1.2
	_presentation.set_shader_parameter("focus", _camera.unproject_position(tracked) / Vector2(_view.size))
	_update_scenery(tracked)
	_update_speech()
	_update_effects(step)


func _update_camera_sway(local_pos: Vector3, step: float) -> void:
	var move := local_pos.distance_to(_previous_local)
	_previous_local = local_pos
	var stride := smoothstep(0.08, 0.75, move / maxf(step, 0.001)) if move < 3.0 and _ending_time < 0.0 else 0.0
	_sway_weight = lerpf(_sway_weight, stride, 1.0 - exp(-step * 9.0))
	_sway_phase = fposmod(_sway_phase + step * (6.2 if _running else 4.6), TAU)
	var right := _camera.basis.x * sin(_sway_phase) * (0.043 if _running else 0.027)
	var up := _camera.basis.y * sin(_sway_phase * 2.0) * (0.032 if _running else 0.019)
	_camera_sway = _camera_sway.lerp((right + up) * _sway_weight, 1.0 - exp(-step * 15.0))
	_camera.position += _camera_sway


func _update_party(players: Dictionary, local_id: String, step: float) -> void:
	for id: String in _actors.keys():
		if not players.has(id):
			(_actors[id].node as Node3D).queue_free()
			_actors.erase(id)
	var ordered := players.keys()
	ordered.sort()
	if ordered.has(local_id):
		ordered.erase(local_id)
		ordered.push_front(local_id)
	var physical_positions: Array[Vector3] = []
	for id: String in ordered:
		var at := _world_pos(players[id], Vector3.ZERO)
		var visual := at
		for prior in physical_positions:
			if at.distance_squared_to(prior) < 0.20:
				var flank := -1.0 if physical_positions.size() % 2 != 0 else 1.0
				visual += Vector3(flank * 0.72, 0.0, 0.47)
				break
		physical_positions.append(at)
		var player: Variant = players[id]
		var desired_avatar := _known_avatar(str(player.get("avatar", ""))) if player is Dictionary else ""
		var previous: Dictionary = _actors.get(id, {})
		if previous.is_empty() or previous.avatar != desired_avatar:
			var slot := int(previous.get("slot", 0))
			var start := visual
			var yaw := 0.35
			var assigned := []
			if previous.is_empty():
				for row: Dictionary in _actors.values():
					assigned.append(row.slot)
				while slot in assigned:
					slot += 1
			else:
				var old := previous.node as Node3D
				start = old.position
				yaw = old.rotation.y
				old.free()
			var height := 2.18 if slot == 0 else 2.04
			var character: Node3D
			if desired_avatar.is_empty():
				character = _assets.actor(_areas[_area], PARTY[slot % PARTY.size()], start, height)
			else:
				character = Roster.create_actor(_areas[_area], desired_avatar, height)
				character.position = start
			character.rotation.y = yaw
			_actor_fill(character, _area == "town")
			_actors[id] = {"node": character, "slot": slot, "avatar": desired_avatar}
		var actor := _actors[id].node as Node3D
		var movement := visual - actor.position
		var is_moving := movement.length_squared() > 0.0016
		if is_moving:
			var heading := atan2(movement.x, movement.z)
			actor.rotation.y = lerp_angle(actor.rotation.y, heading, 1.0 - exp(-step * 17.0))
		actor.position = visual if movement.length_squared() > 36.0 else actor.position.lerp(visual, 1.0 - exp(-step * 14.0))
		var sprint := id == local_id and _running and is_moving
		if not desired_avatar.is_empty():
			Roster.animate(actor, is_moving, sprint, step)
		elif int(_actors[id].slot) % PARTY.size() == 0:
			_play(actor, "walking" if is_moving else "idle", true, 1.35 if sprint else 1.0)
		else:
			_pose_modular(actor, _time * 10.7, clampf(movement.length() * (3.5 if sprint else 2.6), 0.0, 1.0))


func _known_avatar(id: String) -> String:
	for option: Dictionary in Roster.OPTIONS:
		if option.id == id:
			return id
	return ""


func show_action(kind: String, actor: String) -> void:
	if _area != "dungeon" or not _actors.has(actor) or (kind != "cast" and kind != "attack"):
		return
	var spell := kind == "cast"
	var source := (_actors[actor].node as Node3D).position
	var towards := source.direction_to(_monster.position)
	var start := source + Vector3.UP * 1.2 + towards * 0.30
	var end := _monster.position + Vector3.UP * 1.2 - towards * 0.43
	var effect := Node3D.new()
	_areas[_area].add_child(effect)
	var color := Color("#baffea") if spell else Color("#ffe1a0")
	var main := _effect_sprite(effect, SPELL_TEXTURE if spell else SLASH_TEXTURE, color)
	var flash := _effect_sprite(effect, WIND_TEXTURE if spell else SPELL_TEXTURE, color)
	var trail: Array[Sprite3D] = []
	if spell:
		for i in 3:
			trail.append(_effect_sprite(effect, SPELL_TEXTURE, Color("#58f2cf")))
	_effects.append({"node": effect, "main": main, "flash": flash, "trail": trail,
		"start": start, "end": end, "elapsed": 0.0, "spell": spell})


func _effect_sprite(parent: Node3D, texture: Texture2D, color: Color) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = texture
	sprite.pixel_size = 1.0 / float(texture.get_width())
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	sprite.modulate = color
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sprite)
	sprite.hide()
	return sprite


func _update_effects(step: float) -> void:
	for i in range(_effects.size() - 1, -1, -1):
		var effect := _effects[i]
		effect.elapsed += step
		var elapsed: float = effect.elapsed
		var spell: bool = effect.spell
		var duration := 0.73 if spell else 0.47
		if elapsed >= duration:
			(effect.node as Node3D).queue_free()
			_effects.remove_at(i)
			continue
		var start: Vector3 = effect.start
		var end: Vector3 = effect.end
		var main: Sprite3D = effect.main
		if spell:
			var flight := 0.36
			var progress := clampf(elapsed / flight, 0.0, 1.0)
			var arc := Vector3.UP * sin(progress * PI) * 0.76
			_place_effect(main, start.lerp(end, progress) + arc, 2.9, elapsed * 8.0, 1.0 - smoothstep(0.9, 1.0, progress))
			var trail: Array[Sprite3D] = effect.trail
			for j in trail.size():
				var tail := (elapsed - 0.045 * float(j + 1)) / flight
				var tail_arc := Vector3.UP * sin(tail * PI) * (0.74 + float(j) * 0.12)
				var opacity := (0.68 - float(j) * 0.15) * (1.0 - smoothstep(0.80, 1.0, tail)) if tail > 0.0 else 0.0
				_place_effect(trail[j], start.lerp(end, tail) + tail_arc, 1.8 - float(j) * 0.36, tail * 4.0, opacity)
		else:
			var travel := end - start
			var angle := Vector2(travel.dot(_camera.basis.x), travel.dot(_camera.basis.y)).angle()
			var arc := smoothstep(0.0, 0.29, elapsed)
			_place_effect(main, start.lerp(end, 0.30 + arc * 0.40), lerpf(2.7, 3.85, arc),
				angle + lerpf(2.3, 0.7, arc), 1.0 - smoothstep(0.18, 0.38, elapsed))
		var impact := clampf(inverse_lerp(0.29 if spell else 0.10, duration, elapsed), 0.0, 1.0)
		var flash: Sprite3D = effect.flash
		var opacity := smoothstep(0.0, 0.14, impact) * (1.0 - smoothstep(0.2, 1.0, impact))
		_place_effect(flash, end + Vector3.UP * (0.17 + impact * 0.22), lerpf(1.5, 4.3 if spell else 2.5, impact),
			impact * (6.2 if spell else 2.5), opacity)


func _place_effect(sprite: Sprite3D, center: Vector3, width: float, spin: float, opacity: float) -> void:
	sprite.visible = opacity > 0.002
	if sprite.visible:
		# Pull the card slightly in front of the contact point so it reads over fur, not through scenery.
		var front := center + _camera.basis.z * 0.9
		sprite.transform = Transform3D(_camera.basis.rotated(_camera.basis.z, spin).scaled(Vector3.ONE * width), front)
		sprite.modulate.a = opacity


func _update_ruins(state: Dictionary, step: float) -> void:
	var dead := bool(state.get("threat_defeated", false))
	_monster.visible = true
	var fallback := Vector3(Layout.MONSTER[0], 0, Layout.MONSTER[1])
	var pos := _world_pos(state.get("monster"), fallback)
	var movement := pos - _monster.position
	if movement.length_squared() > 0.003 and not dead:
		_monster.rotation.y = lerp_angle(_monster.rotation.y, atan2(movement.x, movement.z), 1.0 - exp(-step * 8.0))
	_monster.position = pos if movement.length_squared() > 64.0 else _monster.position.lerp(pos, 1.0 - exp(-step * 9.0))
	_play(_monster, "death" if dead else ("walk" if movement.length_squared() > 0.003 else "idle"), not dead)
	var props: Scenery = _area_data["dungeon"]
	var found := bool(state.get("evidence_found", false))
	var open := bool(state.get("safe_route_open", false))
	(props.fixtures.evidence as Node3D).visible = not found
	(_markers.dungeon.evidence.label as Label).text = "✓  记录已取得" if found else MARKER_TEXT.dungeon.evidence
	(_markers.dungeon.lever.label as Label).text = "✓  安全路线已打开" if open else MARKER_TEXT.dungeon.lever
	var lever := props.fixtures.lever as Node3D
	_play(lever, "lever_on" if open else "lever_off", false)
	var anomaly := props.fixtures.anomaly as Node3D
	anomaly.rotation.y = _time * 0.48
	anomaly.position.y = 1.50 + sin(_time * 1.7) * 0.18


func _update_dragon(step: float) -> void:
	if not is_instance_valid(_dragon):
		_ending_time = 0.0
		_dragon = _assets.actor(_areas["dungeon"], "creatures/low-poly-fantasy-dragon", Vector3.ZERO, 6.95, -0.3)
		_assets.tint(_dragon, Color("#f2ae82"), 0.12)
		var light := OmniLight3D.new()
		light.light_color = Color("#e7bb92")
		light.light_energy = 8.8
		light.omni_range = 17.0
		_dragon.add_child(light)
		light.position = Vector3(-4.2, 4.5, 5.5)
	_ending_time += step
	var emergence := smoothstep(0.0, 3.55, _ending_time)
	_dragon.position = Vector3(lerpf(-17.5, -1.2, emergence), lerpf(1.4, 6.2, emergence) + sin(_ending_time * 2.1) * 0.28, lerpf(-30.5, -18.25, emergence))
	_dragon.rotation.y = lerpf(-0.76, -0.2, emergence)
	_dragon.rotation.z = -0.24 * sin(emergence * PI)
	_dragon.rotation.x = -0.2 * sin(emergence * PI)


func _update_scenery(tracked: Vector3) -> void:
	var props: Scenery = _area_data[_area]
	for entry: Dictionary in props.occluders:
		var box: AABB = entry.box
		var item: Node3D = entry.item
		var near_actor := item.position.distance_squared_to(tracked) < 59.0
		item.visible = not near_actor or box.intersects_segment(tracked, _camera.position) == null
	for entry: Dictionary in props.ambient_lamps:
		(entry.node as OmniLight3D).light_energy = float(entry.energy) * (1.0 + sin(_time * 4.3 + float(entry.phase)) * 0.09)
	for key: String in _markers[_area]:
		var entry: Dictionary = _markers[_area][key]
		var label: Label = entry.label
		var point: Vector3 = entry.point
		var range_to := Vector2(tracked.x - point.x, tracked.z - point.z).length()
		var projected := _camera.unproject_position(point + _camera_sway) / Vector2(_view.size)
		label.position = (projected * _marker_canvas.size - label.size * 0.5).round()
		label.visible = range_to < 12.0 and (key == "anomaly" or _ending_time < 0.0)
		label.modulate.a = 1.0 - smoothstep(8.0, 12.0, range_to)


func _actor_fill(item: Node3D, town: bool) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#ffe4ba") if town else Color("#b3d4ff")
	lamp.light_energy = 1.35 if town else 1.85
	lamp.omni_range = 4.5
	lamp.omni_attenuation = 2.2
	item.add_child(lamp)
	lamp.position = Vector3(0.95, 2.8, 1.05)


func _play(item: Node3D, clip: String, looping := true, speed := 1.0) -> void:
	if str(item.get_meta("clip", "")) == clip:
		var active := item.get_meta("clip_player") as AnimationPlayer
		active.speed_scale = speed
		return
	var player := item.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if not player:
		return
	for name: String in player.get_animation_list():
		var candidate := name.to_lower().split("|")[-1]
		if candidate != clip and not candidate.ends_with("_" + clip):
			continue
		var animation := player.get_animation(name)
		if looping:
			animation.loop_mode = Animation.LOOP_LINEAR
		player.speed_scale = speed
		player.play(name, 0.15)
		item.set_meta("clip", clip)
		item.set_meta("clip_player", player)
		return


func _pose_modular(item: Node3D, phase: float, stride: float) -> void:
	var rig: Skeleton3D = item.get_meta("rig") if item.has_meta("rig") else null
	if not is_instance_valid(rig):
		rig = item.find_child("Skeleton3D", true, false) as Skeleton3D
		if not rig:
			return
		item.set_meta("rig", rig)
	var swing := sin(phase) * stride
	for i in rig.get_bone_count():
		var name := rig.get_bone_name(i).to_lower()
		var side := 1.0 if name.ends_with(".l") else -1.0
		var pose := Quaternion.IDENTITY
		if name.begins_with("upperarm"):
			pose = Quaternion(Vector3.UP, side * 1.29) * Quaternion(Vector3.RIGHT, side * swing * 0.38)
		elif name.begins_with("upperleg"):
			pose = Quaternion(Vector3.RIGHT, side * swing * 0.55)
		elif name.begins_with("lowerleg"):
			pose = Quaternion(Vector3.RIGHT, maxf(0.0, -side * swing) * 0.45)
		else:
			continue
		var parent_rot := rig.get_bone_global_rest(rig.get_bone_parent(i)).basis.orthonormalized().get_rotation_quaternion()
		var rest_rot := rig.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
		rig.set_bone_pose_rotation(i, parent_rot.inverse() * pose * parent_rot * rest_rot)


func _point(area: String, key: String) -> Vector3:
	var pos: Array = Layout.POINTS[area][key]
	return Vector3(pos[0], 0, pos[1])


func _world_pos(data: Variant, fallback: Vector3) -> Vector3:
	if typeof(data) != TYPE_DICTIONARY:
		return fallback
	return Vector3(float(data.get("x", fallback.x)), 0.0, float(data.get("y", fallback.z)))
