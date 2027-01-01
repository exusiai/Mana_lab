extends CanvasLayer

signal confirmed(avatar: String, display_name: String)

const Roster = preload("res://world/roster.gd")
const IVORY := Color("#f2e6cf")
const GOLD := Color("#e7bd79")
const MUTED := Color("#b4c4c8")
const TEAL := Color("#97d5ca")
const OPTIONS = Roster.OPTIONS

var intro: Control
var creator: Control
var enter_button: Button
var confirm_button: Button
var name_edit: LineEdit
var preview: SubViewport
var preview_camera: Camera3D
var preview_actor: Node3D
var selected := 0
var _stage: Node3D
var _role_title: Label
var _role_description: Label
var _role_counter: Label
var _role_buttons: Array[Button] = []
var _shell: MarginContainer
var _theme: Theme

func _ready() -> void:
	layer = 10
	_theme = _make_theme()
	var backdrop := TextureRect.new()
	var wash := GradientTexture2D.new()
	wash.gradient = Gradient.new()
	wash.gradient.colors = PackedColorArray([Color("#263e46"), Color("#101c26"), Color("#091017")])
	wash.gradient.offsets = PackedFloat32Array([0.0, 0.53, 1.0])
	wash.fill_from = Vector2(0.03, 0.0)
	wash.fill_to = Vector2(0.9, 1.0)
	backdrop.texture = wash
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	backdrop.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shell = MarginContainer.new()
	_shell.theme = _theme
	center.add_child(_shell)
	_make_intro()
	_make_creator()
	get_viewport().size_changed.connect(_resize)
	_resize()
	enter_button.grab_focus.call_deferred()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	if intro.visible and key in [KEY_ENTER, KEY_KP_ENTER]:
		_open_creator()
	elif creator.visible and not name_edit.has_focus():
		if key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			var offset := {KEY_LEFT: -1, KEY_RIGHT: 1, KEY_UP: -2, KEY_DOWN: 2}
			_select(posmod(selected + offset[key], OPTIONS.size()))
			_role_buttons[selected].grab_focus()
		elif key == KEY_ESCAPE:
			_go_back()
	get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	# Capture the roster arrows before built-in GUI focus navigation.
	if not creator or not creator.visible or name_edit.has_focus() or not event is InputEventKey or not event.pressed:
		return
	var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	if key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		_unhandled_key_input(event)
		get_viewport().set_input_as_handled()

func _resize() -> void:
	var logical := get_viewport().get_visible_rect().size
	var width := logical.x
	intro.custom_minimum_size.x = minf(680.0, width - 32.0)
	creator.custom_minimum_size.x = minf(1000.0, width - 24.0)
	var zoom := lerpf(1.16, 1.0, clampf((get_window().size.x - 640.0) / 260.0, 0.0, 1.0))
	zoom = minf(zoom, width / (creator.custom_minimum_size.x + 24.0))
	transform = Transform2D(0.0, Vector2.ONE * zoom, 0.0, logical * (0.5 * (1.0 - zoom)))

func _make_intro() -> void:
	var card := _panel(_shell, "#14232e", "#62716c", 28, 24)
	intro = card
	var stack := _stack(card, 13)
	_label(stack, "M A N A L A B   /   行 旅 协 会", 14, GOLD)
	_label(stack, "低语魔力遗迹", 44, IVORY)
	_label(stack, "序章  /  闻风镇", 19, TEAL)
	_rule(stack)
	_label(stack, "北境石廊失去了回声，采集队只送回一封残信。你循着线索来到闻风镇，行旅协会的维斯佩尔正在中央广场等你。", 19, IVORY, true)
	_label(stack, "WASD / 方向键移动   ·   按住 Shift 奔跑   ·   E 交互", 15, MUTED, true)
	enter_button = _button(stack, "创建旅人   ›", _open_creator, true)
	_label(stack, "离线旅程 · 无需账号或网络", 13, MUTED)

func _make_creator() -> void:
	var card := _panel(_shell, "#14232e", "#62716c", 22, 18)
	creator = card
	creator.hide()
	var stack := _stack(card, 9)
	_label(stack, "M A N A L A B   /   旅 人 登 记   /   01", 13, GOLD)
	_label(stack, "选择你的旅人", 31, IVORY)
	_rule(stack)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 16)
	stack.add_child(columns)
	var gallery := _panel(columns, "#101d27", "#445c61", 8, 8)
	gallery.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gallery.size_flags_stretch_ratio = 1.15
	var portrait := _stack(gallery, 5)
	_role_counter = _label(portrait, "", 12, TEAL)
	_make_preview(portrait)
	_role_title = _label(portrait, "", 21, IVORY)
	_role_description = _label(portrait, "", 14, MUTED, true)
	_role_description.custom_minimum_size.y = 42
	var form := _stack(columns, 9)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(form, "外观名册", 17, GOLD)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 7)
	form.add_child(grid)
	var group := ButtonGroup.new()
	for i in OPTIONS.size():
		var option: Dictionary = OPTIONS[i]
		var choice := _button(grid, "%s  ·  %s" % [option.name, option.gender], func(): _select(i))
		choice.add_theme_font_size_override("font_size", 19)
		choice.toggle_mode = true
		choice.button_group = group
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.tooltip_text = option.description
		_role_buttons.append(choice)
	_label(form, "登记姓名", 17, GOLD)
	name_edit = LineEdit.new()
	name_edit.add_theme_font_size_override("font_size", 18)
	name_edit.max_length = 12
	name_edit.custom_minimum_size.y = 38
	name_edit.text_submitted.connect(func(_text: String): _embark())
	form.add_child(name_edit)
	_label(form, "姓名最多 12 个字符；留空使用名册姓名。", 13, MUTED, true)
	confirm_button = _button(form, "确认出发   ›", _embark, true)
	_label(form, "方向键切换外观   ·   Tab 切换焦点", 13, MUTED, true)
	_button(stack, "‹  返回序章", _go_back)

func _make_preview(parent: Control) -> void:
	var surface := SubViewportContainer.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.stretch = true
	surface.custom_minimum_size = Vector2(210, 310)
	surface.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(surface)
	preview = SubViewport.new()
	preview.own_world_3d = true
	preview.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	preview.msaa_3d = Viewport.MSAA_4X
	surface.add_child(preview)
	_stage = Node3D.new()
	preview.add_child(_stage)
	var atmosphere := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#28424b")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#edf4ff")
	environment.ambient_light_energy = 0.85
	atmosphere.environment = environment
	_stage.add_child(atmosphere)
	_preview_light(Vector3(2.7, 3.4, 4.5), Color("#fff1d5"), 1.35)
	_preview_light(Vector3(-3.4, 2.0, 2.4), Color("#c9e9ff"), 0.65)
	_preview_light(Vector3(-1.5, 3.6, -3.1), Color("#b4ffdc"), 0.8)
	preview_camera = Camera3D.new()
	preview_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	preview_camera.size = 2.18
	_stage.add_child(preview_camera)
	preview_camera.position = Vector3(0.0, 1.04, 4.8)
	preview_camera.look_at(Vector3(0.0, 0.9, 0.0))
	preview_camera.make_current()

func _preview_light(from: Vector3, tint: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	_stage.add_child(light)
	light.position = from
	light.look_at(Vector3(0.0, 0.95, 0.0))

func _select(index: int) -> void:
	if index == selected and is_instance_valid(preview_actor):
		return
	selected = index
	var option: Dictionary = OPTIONS[selected]
	_role_buttons[selected].set_pressed_no_signal(true)
	_role_counter.text = "✦   正面预览   /   %02d  ―  %02d" % [selected + 1, OPTIONS.size()]
	_role_title.text = "%s  /  %s" % [option.name, option.gender]
	_role_description.text = option.description
	name_edit.placeholder_text = option.name
	if is_instance_valid(preview_actor):
		preview_actor.free()
	preview_actor = Roster.create_actor(_stage, option.id, 1.8)

func _open_creator() -> void:
	intro.hide()
	creator.show()
	if not is_instance_valid(preview_actor):
		_select(selected)
	_role_buttons[selected].grab_focus()

func _go_back() -> void:
	creator.hide()
	intro.show()
	enter_button.grab_focus()

func _embark() -> void:
	if not creator.visible:
		return
	var option: Dictionary = OPTIONS[selected]
	var traveler_name := name_edit.text.strip_edges()
	confirmed.emit(option.id, option.name if traveler_name.is_empty() else traveler_name)

func _make_theme() -> Theme:
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC",
		"PingFang SC", "WenQuanYi Micro Hei", "SimHei"])
	theme.default_font = font
	theme.default_font_size = 16
	theme.set_color("font_color", "Button", IVORY)
	theme.set_color("font_pressed_color", "Button", Color("#fff1c9"))
	theme.set_stylebox("normal", "Button", _style("#223742", "#4b6066", 9, 5))
	theme.set_stylebox("hover", "Button", _style("#314a54", "#9bc4bd", 9, 5))
	theme.set_stylebox("pressed", "Button", _style("#51432e", "#e7bd79", 9, 5))
	var focus := _style("#00000000", "#a2c9bd", 9, 5)
	focus.draw_center = false
	focus.set_border_width_all(2)
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_color("font_color", "LineEdit", IVORY)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_stylebox("normal", "LineEdit", _style("#0d1923", "#627978", 10, 6))
	return theme

func _style(fill: String, border: String, h: float, v: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(fill)
	box.border_color = Color(border)
	box.set_border_width_all(1)
	box.set_corner_radius_all(7)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		box.set_content_margin(side, h)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		box.set_content_margin(side, v)
	return box

func _panel(parent: Control, fill: String, border: String, h: float, v: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(fill, border, h, v))
	parent.add_child(panel)
	return panel

func _stack(parent: Control, gap: int) -> VBoxContainer:
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", gap)
	parent.add_child(stack)
	return stack

func _label(parent: Control, text: String, points: int, tint: Color, wrap := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", tint)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _rule(parent: Control) -> void:
	var separator := ColorRect.new()
	separator.color = Color("#586868")
	separator.custom_minimum_size.y = 1
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(separator)

func _button(parent: Control, text: String, callback: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = text
	if primary:
		button.custom_minimum_size.y = 42
		button.add_theme_stylebox_override("normal", _style("#e7bd79", "#ffe0a9", 12, 6))
		button.add_theme_stylebox_override("hover", _style("#f6d39b", "#ffe7bc", 12, 6))
		button.add_theme_stylebox_override("pressed", _style("#c59b61", "#ffe0a9", 12, 6))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(state, Color("#20232a"))
	button.pressed.connect(callback)
	parent.add_child(button)
	return button
