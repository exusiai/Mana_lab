extends CanvasLayer

signal confirmed(avatar: String, display_name: String)

const Roster = preload("res://world/roster.gd")
const C = preload("res://game/config.gd")
const TouchRouter = preload("res://game/touch_router.gd")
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
var preview: TextureRect
var selected := 0
var _role_title: Label
var _role_description: Label
var _role_counter: Label
var _role_buttons: Array[Button] = []
var _shell: MarginContainer
var _theme: Theme
var _touch_enabled := false
var _input_help: Label
var _guide_scroll: ScrollContainer
var _name_actions: BoxContainer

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
	_guide_scroll = ScrollContainer.new()
	_guide_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	backdrop.add_child(_guide_scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_guide_scroll.add_child(center)
	_shell = MarginContainer.new()
	_shell.theme = _theme
	center.add_child(_shell)
	_make_intro()
	_make_creator()
	get_viewport().size_changed.connect(_resize)
	refresh_layout()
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
	var window_size := TouchRouter.surface_size(get_window())
	var target := TouchRouter.target_size(_guide_scroll, 136.0)
	for control in _shell.find_children("*", "Button", true, false):
		if _touch_enabled:
			control.custom_minimum_size.y = target
	if _touch_enabled:
		name_edit.custom_minimum_size.y = target
	_name_actions.vertical = not _touch_enabled
	_input_help.text = "左侧摇杆移动 · 奔跑开关 · 右侧按钮交互。建议横屏游玩。" if _touch_enabled else \
		"WASD / 方向键移动 · 按住 Shift 奔跑 · E 交互"
	var zoom := 1.0 if _touch_enabled else lerpf(1.16, 1.0, clampf((window_size.x - 640.0) / 260.0, 0.0, 1.0))
	zoom = minf(zoom, width / (creator.custom_minimum_size.x + 24.0))
	transform = Transform2D(0.0, Vector2.ONE * zoom, 0.0, Vector2.ZERO)
	_guide_scroll.size = logical / zoom

func set_touch_enabled(value: bool) -> void:
	_touch_enabled = value
	refresh_layout()

func refresh_layout() -> void:
	_resize()
	if OS.has_feature("web"):
		_resize.call_deferred()

func touch_layers() -> Array:
	return [_guide_scroll] if visible else []

func _make_intro() -> void:
	var card := _panel(_shell, "#14232e", "#62716c", 28, 24)
	intro = card
	var stack := _stack(card, 10)
	_label(stack, "M A N A L A B   /   行 旅 协 会", 14, GOLD)
	_label(stack, "低语魔力遗迹", 44, IVORY)
	_label(stack, "序章  /  闻风镇", 19, TEAL)
	_rule(stack)
	_label(stack, "北境石廊失去了回声，采集队只送回一封残信。你循着线索来到闻风镇，行旅协会的维斯佩尔正在中央广场等你。", 19, IVORY, true)
	_label(stack, "回合与消耗", 16, GOLD)
	_label(stack, "战斗每轮 %.0f 秒；你的回合可移动至多 %.0f 米并做 1 次主要行动。步行不消耗体力，奔跑每米消耗 %.1f（负重会增加消耗）。" % [
		C.ROUND_SECONDS, C.MOVE_LIMIT, C.RUN_COST], 16, IVORY, true)
	_label(stack, "近战不消耗体力；牵风式消耗 %.0f 精神和 %.0f 环境 Mana。怪物攻击减少生命；生命可用药剂或在医院恢复。" % [
		C.SPELL.mental, C.SPELL.mana], 16, IVORY, true)
	_input_help = _label(stack, "", 15, MUTED, true)
	enter_button = _button(stack, "创建旅人   ›", _open_creator, true)
	_label(stack, "离线旅程 · 无需账号或网络", 13, MUTED)

func _make_creator() -> void:
	var card := _panel(_shell, "#14232e", "#62716c", 22, 18)
	creator = card
	creator.hide()
	var stack := _stack(card, 9)
	var header := HBoxContainer.new()
	stack.add_child(header)
	var heading := _stack(header, 4)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(heading, "M A N A L A B   /   旅 人 登 记   /   01", 13, GOLD)
	_label(heading, "选择你的旅人", 31, IVORY)
	_button(header, "‹  返回序章", _go_back)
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
	_name_actions = BoxContainer.new()
	_name_actions.add_theme_constant_override("separation", 8)
	form.add_child(_name_actions)
	name_edit = LineEdit.new()
	name_edit.add_theme_font_size_override("font_size", 18)
	name_edit.max_length = 12
	name_edit.custom_minimum_size.y = 38
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_submitted.connect(func(_text: String): _embark())
	_name_actions.add_child(name_edit)
	confirm_button = _button(_name_actions, "确认出发   ›", _embark, true)
	confirm_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(form, "姓名最多 12 个字符；留空使用名册姓名。", 13, MUTED, true)
	_label(form, "方向键切换外观   ·   Tab 切换焦点", 13, MUTED, true)

func _make_preview(parent: Control) -> void:
	preview = TextureRect.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.custom_minimum_size = Vector2(210, 310)
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(preview)

func _select(index: int) -> void:
	if index == selected and preview.texture:
		return
	selected = index
	var option: Dictionary = OPTIONS[selected]
	for i in _role_buttons.size():
		_role_buttons[i].set_pressed_no_signal(i == selected)
	_role_counter.text = "✦   角色立绘   /   %02d  ―  %02d" % [selected + 1, OPTIONS.size()]
	_role_title.text = "%s  /  %s" % [option.name, option.gender]
	_role_description.text = option.description
	name_edit.placeholder_text = option.name
	preview.texture = load(option.portrait) as Texture2D

func _open_creator() -> void:
	intro.hide()
	creator.show()
	_guide_scroll.set_deferred("scroll_vertical", 0)
	if not preview.texture:
		_select(selected)
	_role_buttons[selected].grab_focus()

func _go_back() -> void:
	creator.hide()
	intro.show()
	_guide_scroll.set_deferred("scroll_vertical", 0)
	enter_button.grab_focus()

func _embark() -> void:
	if not creator.visible:
		return
	var option: Dictionary = OPTIONS[selected]
	var traveler_name := name_edit.text.strip_edges()
	confirmed.emit(option.id, option.name if traveler_name.is_empty() else traveler_name)

func _make_theme() -> Theme:
	var theme := Theme.new()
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
