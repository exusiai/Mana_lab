extends CanvasLayer

signal action_requested(action: Dictionary)
signal restart_requested
signal input_blocked
signal multiplayer_entered

const C = preload("res://game/config.gd")
const L = preload("res://world/layout.gd")
const R = preload("res://game/rules.gd")
const Atlas = preload("res://game/atlas.gd")
const Touch = preload("res://game/touch_controls.gd")
const TouchRouter = preload("res://game/touch_router.gd")
const InventoryPanel = preload("res://game/inventory_panel.gd")
const Inventory = preload("res://game/inventory.gd")
const MultiplayerManager = preload("res://net/MultiplayerManager.gd")
const GOLD := Color("#e7c38a")
const PALE := Color("#f2e6d2")
const MUTED := Color("#bfb6a0")
const MINT := Color("#a7c6ac")
const ROSE := Color("#e39e89")
const MANA_SCALE_MAX := C.AREA_DENSITY.dungeon_deep
const MANA_LOW := Color("#5fb9cc")
const MANA_HIGH := Color("#b4e58e")
const TARGET_OFFSETS := {"head": Vector2(0, -54), "body": Vector2(-64, -6),
	"claw": Vector2(64, -6), "left_leg": Vector2(-42, 44), "right_leg": Vector2(42, 44)}
const POINT_NAMES := {"npc": "与维斯佩尔交谈", "exit": "区域出口", "hospital": "医院治疗",
	"evidence": "收取调查记录", "lever": "打开西侧闸门", "anomaly": "记录异常读数",
	"blacksmith": "访问铁匠铺", "apothecary": "访问药剂店", "gem": "采集宝石", "gem_deep": "采集深层宝石",
	"chest": "拾取封存宝箱", "chest_deep": "拾取深层宝箱", "stairs": "前往回廊深层", "trail_chest": "拾取小宝箱"}
const Trails := preload("res://world/trails.gd")

var root: Control
var region: Label
var chapter: Label
var objective: Label
var goals: Label
var mana_density: Label
var mana_bar: ProgressBar
var atlas: Control
var local_label: Label
var health: ProgressBar
var stamina: ProgressBar
var spirit: ProgressBar
var health_text: Label
var stamina_text: Label
var spirit_text: Label
var monster_health_bar: ProgressBar
var monster_health_text: Label
var turn_text: Label
var combat_box: VBoxContainer
var target_card: Control
var _target_point := Vector2.INF
var attack_parts: Dictionary = {}
var spell: Button
var end_turn: Button
var retreat: Button
var context_card: PanelContainer
var primary_button: Button
var travel_button: Button
var rest_button: Button
var log_label: Label
var lock_label: Label
var toast: Label
var toast_timer: Timer
var network_dialog: Control
var network_status: Label
var network_toggle: Button
var _room_session: MultiplayerManager
var _offline_menu: VBoxContainer
var _lobby_menu: VBoxContainer
var _lobby_button: Button
var _lobby_url: LineEdit
var _lobby_code: LineEdit
var _connect_button: Button
var _create_room_button: Button
var _join_room_button: Button
var _leave_room_button: Button
var _enter_room_button: Button
var _lobby_status: Label
var _lobby_roster: Label
var _playing_online := false
var inventory_toggle: Button
var inventory_panel: ColorRect
var equipment_toggle: Button
var quest_toggle: Button
var info_panel: ColorRect
var info_title: Label
var info_text: Label
var _info_kind := ""
var touch: Control
var portrait_notice: ColorRect
var touch_enabled := false
var _touch_size := 36.0
var _player_card: Control
var _nav_card: Control
var _notice_card: Control
var ending_cover: ColorRect
var ending_title: VBoxContainer
var ending_tween: Tween
var _primary: Dictionary = {}
var _travel: Dictionary = {}
var _state: Dictionary = {}
var _actor := ""
var _online := false
var _paused := false
var _room := ""
var _host := false

func _ready() -> void:
	var theme := Theme.new()
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", PALE)
	theme.set_color("font_color", "Button", PALE)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_disabled_color", "Button", Color("#887f70"))
	theme.set_stylebox("normal", "Button", _style(Color("#393226"), Color("#65563b"), 6, 8, 7))
	theme.set_stylebox("hover", "Button", _style(Color("#53442d"), GOLD, 6, 8, 7))
	theme.set_stylebox("pressed", "Button", _style(Color("#665033"), GOLD, 6, 8, 7))
	theme.set_stylebox("disabled", "Button", _style(Color("#2d2a24"), Color("#494235"), 6, 8, 7))
	theme.set_stylebox("normal", "LineEdit", _style(Color("#26231e"), GOLD, 6, 10, 8))
	root = Control.new()
	root.theme = theme
	_full(root)
	add_child(root)
	var quest := _dock(root, Vector2(0, 0), Vector2(24, 20), Vector2(322, 0))
	region = _label(quest, "01   /   行旅手记", 12, GOLD)
	chapter = _label(quest, C.QUEST.title, 27)
	objective = _label(quest, "", 15)
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goals = _label(quest, "", 13, MUTED)
	goals.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mana_density = _label(quest, "", 20, Color("#9de8d9"))
	mana_density.tooltip_text = "当前区域的环境 Mana 浓度，不是旅人的精神或个人法力。"
	var mana_scale := HBoxContainer.new()
	mana_scale.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quest.add_child(mana_scale)
	mana_bar = _bar(mana_scale, MANA_LOW)
	mana_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mana_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mana_bar.custom_minimum_size.y = 9
	mana_bar.max_value = MANA_SCALE_MAX
	mana_bar.step = 0.0
	mana_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nav := _dock(root, Vector2(1, 0), Vector2(-324, 20), Vector2(300, 0))
	_nav_card = nav.get_parent()
	var compass := _label(nav, "✦   区 域 图   /   地 形", 13, GOLD)
	compass.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	atlas = Atlas.new()
	atlas.custom_minimum_size = Vector2(188, 129)
	atlas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.add_child(atlas)
	var utility := HBoxContainer.new()
	nav.add_child(utility)
	utility.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inventory_toggle = _button(utility, "背包", func(): open_inventory())
	equipment_toggle = _button(utility, "装备", func(): open_info("equipment"))
	quest_toggle = _button(utility, "委托", func(): open_info("quest"))
	network_toggle = _button(utility, "设置", func(): show_menu(not menu_open()))
	network_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var player_card := _dock(root, Vector2(0, 1), Vector2(24, -22), Vector2(300, 0), true)
	_player_card = player_card.get_parent()
	local_label = _label(player_card, "", 16, GOLD)
	local_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	health_text = _label(player_card, "", 12)
	health = _bar(player_card, Color("#df8276"))
	stamina_text = _label(player_card, "", 12)
	stamina = _bar(player_card, Color("#a1b883"))
	spirit_text = _label(player_card, "", 12)
	spirit = _bar(player_card, Color("#8ab5ae"))
	log_label = _label(player_card, "", 13, MUTED)
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var ctx := _dock(root, Vector2(1, 1), Vector2(-344, -22), Vector2(320, 0), true)
	context_card = ctx.get_parent()
	turn_text = _label(ctx, "", 15, GOLD)
	turn_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	monster_health_text = _label(ctx, "", 14, ROSE)
	monster_health_text.hide()
	monster_health_bar = _bar(ctx, ROSE)
	monster_health_bar.custom_minimum_size.y = 8
	monster_health_bar.hide()
	combat_box = VBoxContainer.new()
	ctx.add_child(combat_box)
	var battle_actions := HBoxContainer.new()
	combat_box.add_child(battle_actions)
	retreat = _button(battle_actions, "撤离", func(): _send({"kind": "retreat"}))
	end_turn = _button(battle_actions, "结束回合", func(): _send({"kind": "end_turn"}))
	target_card = Control.new()
	target_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	target_card.size = Vector2(210, 180)
	root.add_child(target_card)
	for part in C.PARTS:
		var part_id: String = part
		var button := _button(target_card, C.PARTS[part].name,
			func(): _send({"kind": "attack", "part": part_id}))
		attack_parts[part] = button
		button.tooltip_text = {
			"body": "较容易命中；重击可击倒守廊兽。",
			"head": "较难命中；要害更易受到致命一击。",
			"left_leg": "限制单腿可减速，双腿受限会失去行动能力。",
			"right_leg": "限制单腿可减速，双腿受限会失去行动能力。",
			"claw": "限制前爪可降低守廊兽的命中。",
		}[part_id]
	spell = _button(target_card, "牵风式", func(): _send({"kind": "cast"}))
	spell.tooltip_text = "%.1f 米内施放；消耗 %.0f 精神与 %.0f 环境 Mana" % [C.SPELL.range, C.SPELL.mental, C.SPELL.mana]
	var actions := VBoxContainer.new()
	ctx.add_child(actions)
	primary_button = _button(actions, "", func(): primary_action())
	travel_button = _button(actions, "", func(): _send(_travel))
	rest_button = _button(actions, "", func(): _send({"kind": "rest"}))

	var banner := _dock(root, Vector2(0.5, 0), Vector2(-228, 20), Vector2(456, 0))
	_notice_card = banner.get_parent()
	toast = _label(banner, "", 15, PALE)
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.get_parent().hide()
	toast_timer = Timer.new()
	toast_timer.one_shot = true
	toast_timer.timeout.connect(func(): toast.get_parent().get_parent().hide())
	add_child(toast_timer)
	touch = Touch.new()
	root.add_child(touch)
	touch.run_button.tooltip_text = _move_cost_hint()
	touch.hide()
	_make_menu()
	_make_ending()
	inventory_panel = InventoryPanel.new()
	root.add_child(inventory_panel)
	inventory_panel.dismissed.connect(close_modal)
	inventory_panel.action_requested.connect(_send)
	_make_info_panel()
	root.move_child(network_dialog, -1)
	_make_portrait_notice()
	get_viewport().size_changed.connect(_update_layout)
	visibility_changed.connect(func():
		if not visible:
			_cancel_touch()
	)
	_update_layout()
	if OS.has_feature("web"):
		_update_layout.call_deferred()

func _position_at(control: Control, anchor: Vector2, p: Vector2) -> void:
	control.anchor_left = anchor.x
	control.anchor_right = anchor.x
	control.anchor_top = anchor.y
	control.anchor_bottom = anchor.y
	control.offset_left = p.x
	control.offset_right = p.x
	control.offset_top = p.y
	control.offset_bottom = p.y

func _full(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _style(fill: Color, border: Color, radius: int, h: float, v: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = h
	box.content_margin_right = h
	box.content_margin_top = v
	box.content_margin_bottom = v
	return box

func _dock(parent: Control, anchor: Vector2, p: Vector2, minimum: Vector2, upward: bool = false) -> VBoxContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _style(Color("#24221aec"), Color("#796744"), 10, 14, 12))
	card.custom_minimum_size = minimum
	if upward:
		card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	parent.add_child(card)
	_position_at(card, anchor, p)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(stack)
	return stack

func _label(parent: Control, value: String, font_size: int, color: Color = PALE) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, handler: Callable) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.text = caption
	button.pressed.connect(handler)
	parent.add_child(button)
	return button

func set_touch_enabled(value: bool) -> void:
	if touch_enabled != value:
		touch_enabled = value
		refresh_layout()

func refresh_layout() -> void:
	_update_layout()
	if OS.has_feature("web"):
		_update_layout.call_deferred()

func _make_portrait_notice() -> void:
	portrait_notice = ColorRect.new()
	_full(portrait_notice)
	portrait_notice.color = Color("#120e0bed")
	portrait_notice.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(portrait_notice)
	var center := CenterContainer.new()
	_full(center)
	portrait_notice.add_child(center)
	var text := _label(center, "请横屏游玩\n旋转设备以显示地图、摇杆和行动按钮", 22, GOLD)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _update_layout() -> void:
	var window_size := TouchRouter.surface_size(get_window())
	var logical := get_viewport().get_visible_rect().size
	_touch_size = TouchRouter.target_size(root, minf(110.0, logical.y * 0.14)) if touch_enabled else 36.0
	for control in root.find_children("*", "Button", true, false):
		if not inventory_panel.is_ancestor_of(control):
			control.custom_minimum_size = Vector2(_touch_size, _touch_size) if touch_enabled else Vector2.ZERO
			if touch_enabled:
				control.add_theme_font_size_override("font_size", 21)
			else:
				control.remove_theme_font_size_override("font_size")
	mana_density.add_theme_font_size_override("font_size", 24 if touch_enabled else 20)
	turn_text.add_theme_font_size_override("font_size", 18 if touch_enabled else 15)
	_lobby_url.custom_minimum_size.y = _touch_size
	_lobby_code.custom_minimum_size.y = _touch_size
	health_text.add_theme_font_size_override("font_size", 16 if touch_enabled else 12)
	stamina_text.add_theme_font_size_override("font_size", 16 if touch_enabled else 12)
	spirit_text.add_theme_font_size_override("font_size", 16 if touch_enabled else 12)
	portrait_notice.visible = touch_enabled and window_size.x < window_size.y
	var portrait_text: Label = portrait_notice.get_child(0).get_child(0)
	portrait_text.add_theme_font_size_override("font_size", 36)
	atlas.custom_minimum_size.y = 96 if touch_enabled else 129
	context_card.custom_minimum_size.x = 350 if touch_enabled else 320
	_position_at(context_card, Vector2.ONE, Vector2(-374 if touch_enabled else -344, -22))
	var nav_width := maxf(300.0, _touch_size * 4.0 + 40.0)
	_nav_card.custom_minimum_size.x = nav_width
	_position_at(_nav_card, Vector2(1, 0), Vector2(-nav_width - 24.0, 20))
	_layout_combat_buttons()
	touch.resize_controls(_touch_size)
	touch.position = Vector2(24, logical.y - touch.size.y - 22)
	_position_at(_player_card, Vector2(0, 1), Vector2(24, -32 - touch.size.y if touch_enabled else -22))
	_position_at(_notice_card, Vector2(0.5, 0) if not touch_enabled else Vector2(0.5, 0.42),
		Vector2(-228, 20))
	inventory_panel.layout(logical, _touch_size)
	_cancel_touch()
	_sync_controls()
	_update_network_button()

func _cancel_touch() -> void:
	touch.reset()
	input_blocked.emit()

func _sync_controls() -> void:
	touch.visible = touch_enabled and not input_blocked_now()
	touch.run_button.visible = not _online

func input_blocked_now() -> bool:
	return not visible or menu_open() or _paused or portrait_notice.visible or _state.get("ending", false)

func touch_layers() -> Array:
	if not visible or portrait_notice.visible:
		return []
	if network_dialog.visible:
		return [network_dialog]
	if inventory_panel.visible:
		return [inventory_panel]
	if info_panel.visible:
		return [info_panel]
	if _state.get("ending", false):
		return [ending_cover] if ending_cover.visible else []
	return [root]

func _bar(parent: Control, tone: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 5.0
	bar.add_theme_stylebox_override("background", _style(Color("#3c3930"), Color("#3c3930"), 2, 0, 0))
	bar.add_theme_stylebox_override("fill", _style(tone, tone, 2, 0, 0))
	parent.add_child(bar)
	return bar

func _update_mana_density(density: float) -> void:
	mana_density.text = "环境 Mana"
	var value := clampf(density, 0.0, MANA_SCALE_MAX)
	if mana_bar.value != value:
		mana_bar.value = value
		var tone := MANA_LOW.lerp(MANA_HIGH, mana_bar.ratio)
		var fill := mana_bar.get_theme_stylebox("fill") as StyleBoxFlat
		fill.bg_color = tone
		fill.border_color = tone

func _make_menu() -> void:
	var shade := ColorRect.new()
	shade.color = Color("#120e0bbd")
	_full(shade)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(shade)
	network_dialog = shade
	var center := CenterContainer.new()
	_full(center)
	shade.add_child(center)
	var card := _dock(center, Vector2.ZERO, Vector2.ZERO, Vector2(530, 0))
	var banner := _label(card, "旅 人 驿 站    /    M A N A L A B", 14, GOLD)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offline_menu = VBoxContainer.new()
	card.add_child(_offline_menu)
	_label(_offline_menu, "旅程设置", 30)
	network_status = _label(_offline_menu, "当前：离线旅程", 15, MINT)
	network_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(_offline_menu, "继续离线旅程", func(): show_menu(false))
	_lobby_button = _button(_offline_menu, "联机大厅", func(): _show_lobby(true))
	_lobby_button.disabled = true
	_button(_offline_menu, "开始新的离线旅程", func():
		if _online:
			show_notice("请先离开当前房间。")
		else:
			show_menu(false)
			restart_requested.emit()
	)
	_make_lobby(card)
	shade.hide()

func _make_lobby(card: VBoxContainer) -> void:
	_lobby_menu = VBoxContainer.new()
	card.add_child(_lobby_menu)
	_label(_lobby_menu, "联机大厅 · 当前仅支持城镇移动", 16, GOLD)
	var connection := HBoxContainer.new()
	_lobby_menu.add_child(connection)
	_lobby_url = LineEdit.new()
	_lobby_url.placeholder_text = "WebSocket 服务地址"
	_lobby_url.virtual_keyboard_enabled = true
	_lobby_url.virtual_keyboard_show_on_focus = true
	_lobby_url.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	_lobby_url.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	connection.add_child(_lobby_url)
	_connect_button = _button(connection, "连接", _toggle_connection)
	_lobby_url.text_submitted.connect(func(_value):
		if _room_session.status == MultiplayerManager.Status.DISCONNECTED:
			_toggle_connection()
	)
	var room_controls := HBoxContainer.new()
	_lobby_menu.add_child(room_controls)
	_lobby_code = LineEdit.new()
	_lobby_code.placeholder_text = "10 位房间码"
	_lobby_code.max_length = 10
	_lobby_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_controls.add_child(_lobby_code)
	_lobby_code.text_submitted.connect(func(value): _room_session.join_room(value))
	_join_room_button = _button(room_controls, "加入房间", func(): _room_session.join_room(_lobby_code.text))
	_create_room_button = _button(room_controls, "创建房间", func(): _room_session.create_room())
	_lobby_status = _label(_lobby_menu, "", 15, MINT)
	_lobby_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lobby_roster = _label(_lobby_menu, "", 15)
	var navigation := HBoxContainer.new()
	_lobby_menu.add_child(navigation)
	_enter_room_button = _button(navigation, "进入城镇", _enter_multiplayer)
	_leave_room_button = _button(navigation, "离开房间", func(): _room_session.leave_room())
	_button(navigation, "返回离线", func(): _show_lobby(false))
	_lobby_menu.hide()

func bind_multiplayer(manager: MultiplayerManager) -> void:
	_room_session = manager
	_lobby_url.text = manager.configured_url()
	_lobby_button.disabled = false
	manager.changed.connect(_refresh_lobby)
	_refresh_lobby()

func _show_lobby(value: bool) -> void:
	if not value and not _lobby_menu.visible:
		return
	_offline_menu.visible = not value
	_lobby_menu.visible = value
	if not value:
		_lobby_url.release_focus()
		_lobby_code.release_focus()
		_room_session.disconnect_from_server()
	_cancel_touch()
	_sync_controls()

func _toggle_connection() -> void:
	if _room_session.status == MultiplayerManager.Status.DISCONNECTED:
		_lobby_url.release_focus()
		_room_session.connect_to_server(_lobby_url.text)
	else:
		_room_session.disconnect_from_server()

func _enter_multiplayer() -> void:
	_playing_online = true
	_offline_menu.hide()
	_lobby_menu.hide()
	inventory_panel.hide()
	info_panel.hide()
	network_dialog.hide()
	_cancel_touch()
	_sync_controls()
	multiplayer_entered.emit()

func _refresh_lobby() -> void:
	var session := _room_session
	var disconnected := session.status == MultiplayerManager.Status.DISCONNECTED
	var ready_for_room := session.status == MultiplayerManager.Status.READY and session.pending.is_empty()
	var in_room := session.status == MultiplayerManager.Status.IN_ROOM
	if session.room_code.is_empty():
		_playing_online = false
	_lobby_url.editable = disconnected
	_connect_button.text = "连接" if disconnected else "断开"
	_connect_button.disabled = session.status == MultiplayerManager.Status.CLOSING
	_lobby_code.editable = ready_for_room
	if not ready_for_room:
		_lobby_code.release_focus()
	_join_room_button.disabled = not ready_for_room
	_create_room_button.disabled = not ready_for_room
	_leave_room_button.disabled = not in_room or not session.pending.is_empty()
	_enter_room_button.disabled = not in_room or not session.pending.is_empty()
	var captions := ["未连接", "正在连接…", "已连接", "已加入房间", "正在重连…", "正在断开…"]
	var text: String = captions[session.status]
	if not session.room_code.is_empty():
		text += " · 房间码 " + session.room_code
	if not session.error_code.is_empty():
		var messages := {
			"room_full": "房间已满（最多三人，含重连保留席位）。",
			"room_not_found": "房间不存在或已失效。",
			"invalid_resume_token": "原席位已失效，可重新加入。",
			"player_connected": "正在等待旧连接释放。",
		}
		text += "\n" + messages.get(session.error_code, session.error_message)
	_lobby_status.text = text
	var members := PackedStringArray()
	for player: Dictionary in session.players:
		var name := "你" if player.playerId == session.player_id else str(player.playerId).left(8)
		members.append("%s %s" % [name, "在线" if player.connected and (in_room or player.playerId != session.player_id) else "暂离"])
	_lobby_roster.text = "成员 %d/3  %s" % [members.size(), "  ·  ".join(members)] if not members.is_empty() else "尚未加入房间"

func _make_ending() -> void:
	ending_cover = ColorRect.new()
	ending_cover.color = Color.BLACK
	_full(ending_cover)
	ending_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(ending_cover)
	var center := CenterContainer.new()
	_full(center)
	ending_cover.add_child(center)
	ending_title = VBoxContainer.new()
	ending_title.add_theme_constant_override("separation", 16)
	center.add_child(ending_title)
	var kicker := _label(ending_title, "—   低 语 魔 力 遗 迹   —", 16, GOLD)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var mark := _label(ending_title, "MANALAB", 54)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(ending_title, "风记住了来过的人。", 15, MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(ending_title, "返回旅人驿站", func(): show_menu(true))
	ending_cover.hide()

func play_ending() -> void:
	show_menu(false)
	for node in root.get_children():
		if node != ending_cover:
			node.hide()
	ending_cover.hide()
	ending_cover.modulate.a = 0.0
	ending_title.modulate.a = 0.0
	ending_title.hide()
	ending_tween = create_tween()
	ending_tween.tween_interval(C.ENDING.show)
	ending_tween.tween_callback(ending_cover.show)
	ending_tween.tween_property(ending_cover, "modulate:a", 1.0, C.ENDING.fade)
	ending_tween.tween_callback(ending_title.show)
	ending_tween.tween_property(ending_title, "modulate:a", 1.0, C.ENDING.title)

func reset_ending() -> void:
	_show_lobby(false)
	if ending_tween and ending_tween.is_valid():
		ending_tween.kill()
	for node in root.get_children():
		node.show()
	ending_cover.hide()
	network_dialog.hide()
	inventory_panel.hide()
	info_panel.hide()
	target_card.hide()
	toast.get_parent().get_parent().hide()
	_cancel_touch()
	_sync_controls()

func menu_open() -> bool:
	return network_dialog.visible or inventory_panel.visible or info_panel.visible

func show_menu(visible: bool) -> void:
	if visible and _playing_online:
		_show_lobby(true)
	elif not visible and not _playing_online:
		_show_lobby(false)
	inventory_panel.hide()
	info_panel.hide()
	network_dialog.visible = visible
	_cancel_touch()
	_sync_controls()

func close_modal() -> void:
	show_menu(false)

func open_inventory(shop_id := "") -> void:
	if input_blocked_now() or _online or not _state.get("players", {}).has(_actor):
		return
	network_dialog.hide()
	var battle: Dictionary = _state.battle
	inventory_panel.open(shop_id, _state.players[_actor], battle.active, battle.actor == _actor and not battle.acted)
	_cancel_touch()
	_sync_controls()

func _make_info_panel() -> void:
	info_panel = ColorRect.new()
	_full(info_panel)
	info_panel.color = Color("#120e0bdc")
	info_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(info_panel)
	var center := CenterContainer.new()
	_full(center)
	info_panel.add_child(center)
	var stack := _dock(center, Vector2.ZERO, Vector2.ZERO, Vector2(360, 0))
	info_title = _label(stack, "", 24, GOLD)
	info_text = _label(stack, "", 16)
	info_text.custom_minimum_size.x = 320
	info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(stack, "关闭", close_modal)
	info_panel.hide()

func open_info(kind: String) -> void:
	if input_blocked_now() or _online or not _state.get("players", {}).has(_actor):
		return
	_info_kind = kind
	_refresh_info()
	info_panel.show()
	_cancel_touch()
	_sync_controls()

func _refresh_info() -> void:
	if _info_kind == "equipment":
		var weapon: String = _state.players[_actor].weapon
		var item: Dictionary = Inventory.ITEMS[weapon]
		info_title.text = "当前装备"
		info_text.text = "武器 · %s\n%s" % [item.name, item.description]
	else:
		info_title.text = "当前委托"
		if _state.quest.status != "active":
			info_text.text = "目前没有进行中的委托。"
		else:
			info_text.text = "%s\n%s\n\n记录：%s\n通路：%s" % [
				C.QUEST.title, C.QUEST.brief,
				"已取得" if _state.evidence_found else "未取得",
				"已确保安全" if _state.safe_route_open or _state.threat_defeated else "尚未确保安全"]

func position_combat_target(point: Vector2) -> void:
	_target_point = point
	if not point.is_finite():
		target_card.hide()
		return
	target_card.visible = not _online and _state.get("battle", {}).get("active", false) and not _state.get("ending", false)
	var card_size := target_card.size
	var bounds := root.size
	target_card.position = Vector2(
		clampf(point.x - card_size.x * 0.5, 8.0, maxf(8.0, bounds.x - card_size.x - 8.0)),
		clampf(point.y - card_size.y * (76.0 / 180.0), 8.0, maxf(8.0, bounds.y - card_size.y - 8.0))).round()

func _layout_combat_buttons() -> void:
	var pixel_scale := _combat_pixel_scale()
	target_card.size = Vector2(210, 180) * pixel_scale
	for part: String in attack_parts:
		_place_combat_button(attack_parts[part], TARGET_OFFSETS[part], pixel_scale)
	_place_combat_button(spell, Vector2(0, 82), pixel_scale)
	if _target_point.is_finite():
		position_combat_target(_target_point)

func _combat_pixel_scale() -> float:
	if DisplayServer.get_name() == "headless":
		return 1.0
	var surface := TouchRouter.surface_size(get_window())
	var logical := get_viewport().get_visible_rect().size
	return 1.0 / maxf(0.1, minf(surface.x / logical.x, surface.y / logical.y))

func _place_combat_button(button: Button, offset: Vector2, pixel_scale: float) -> void:
	var font_size := roundi((16.0 if touch_enabled else 14.0) * pixel_scale)
	var minimum := Vector2(56, 36) * pixel_scale if touch_enabled else Vector2(48, 32) * pixel_scale
	if button.get_theme_font_size("font_size") != font_size or button.custom_minimum_size != minimum:
		button.add_theme_font_size_override("font_size", font_size)
		button.custom_minimum_size = minimum
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			var style := button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			style.content_margin_left = 6.0 * pixel_scale
			style.content_margin_right = 6.0 * pixel_scale
			style.content_margin_top = 3.0 * pixel_scale
			style.content_margin_bottom = 3.0 * pixel_scale
			button.add_theme_stylebox_override(state, style)
	button.reset_size()
	button.scale = Vector2.ONE
	button.position = (Vector2(105, 76) + offset) * pixel_scale - button.size * 0.5

func show_notice(text: String) -> void:
	if inventory_panel.visible:
		inventory_panel.feedback.text = text
		return
	toast.text = text
	toast.get_parent().get_parent().show()
	if network_dialog.visible:
		network_status.text = text
	toast_timer.start(5.0)

func _send(action: Dictionary) -> void:
	if not _online:
		action_requested.emit(action)

func primary_action() -> void:
	if input_blocked_now():
		return
	if not _primary.is_empty() and primary_button.visible and not primary_button.disabled:
		_send(_primary)
	elif travel_button.visible and not travel_button.disabled:
		_send(_travel)

func end_active_turn() -> void:
	if not input_blocked_now() and end_turn.is_visible_in_tree() and not end_turn.disabled:
		_send({"kind": "end_turn"})

func refresh(state: Dictionary, actor: String, online: bool, paused: bool, room: String, host: bool) -> void:
	if online != _online or paused != _paused or state.get("ending", false):
		_cancel_touch()
	_state = state
	_actor = actor
	_online = online
	_paused = paused
	_room = room
	_host = host
	if online and (inventory_panel.visible or info_panel.visible):
		close_modal()
	if not network_dialog.visible:
		network_status.text = _network_summary()
	_update_network_button()
	inventory_toggle.visible = not online
	equipment_toggle.visible = not online
	quest_toggle.visible = not online
	_sync_controls()
	if not state.players.has(actor):
		return
	var p: Dictionary = state.players[actor]
	var battle: Dictionary = state.battle
	var own_turn: bool = battle.active and battle.actor == actor
	var incapacitated := R.critical(p)
	var need_help: bool = p.hp < p.hp_max or p.s_max < p.s_base or p.m_max < p.m_base
	var area: String = state.area
	var trail: bool = area in L.TRAILS
	var goal := "" if online else _objective(state, p)
	var number: int = L.TRAILS.find(area) + 4 if trail else ["town", "dungeon", "dungeon_deep"].find(area) + 1
	region.text = "%02d   /   %s" % [number, L.AREA_NAMES[area]]
	var source: Dictionary = state.mana[area]
	var density := float(source.density) if source.has("density") else float(source.amount) / float(source.area)
	_update_mana_density(density)
	chapter.text = "联机探索" if online else ("林间小径" if trail else C.QUEST.title)
	goals.visible = not online
	if online:
		objective.text = "仅开放城镇移动；暂不可转场"
	elif trail:
		objective.text = POINT_NAMES.trail_chest if goal == "trail_chest" else _travel_label(area, goal)
		if not R.can_reach(state, p, goal):
			objective.text += "  %.0f m" % R.pos(p).distance_to(R.point(area, goal))
		goals.text = Trails.NOTES[area]
	else:
		var phase: String = {"unaccepted": "未接取", "active": "调查中", "completed": "已完成"}.get(state.quest.status, "未结算")
		objective.text = "%s   ·   %s" % [phase, POINT_NAMES[goal]]
		if state.failed:
			objective.text = "本次探索失败 · 先重整，再治疗"
		elif not R.can_reach(state, p, goal):
			objective.text += "  %.0f m" % R.pos(p).distance_to(R.point(area, goal))
		goals.text = "%s 记录   %s 通路" % [
			"◆" if state.evidence_found else "◇",
			"◆" if state.threat_defeated or state.safe_route_open else "◇"]
		if area == "dungeon" and not state.threat_defeated:
			goals.text += "\n向南再往西绕行，或往东直面守廊兽。"
		elif state.quest.status == "completed":
			goals.text += "  ·  " + ("安全侧廊" if state.quest.result == "safe_route" else "威胁解除")
		if area == "town" and not state.failed:
			goals.text += "\n南门 · 林间小径"
	atlas.update_map(state, actor, goal, online)
	var traveler_name: String = p.get("display_name", "旅人 %02d" % (int(p.slot) + 1))
	local_label.text = "%s  ·  Lv.%d" % [traveler_name, int(p.level)]
	if incapacitated:
		local_label.text += "  ·  濒死"
	elif need_help:
		local_label.text += "  ·  受伤"
	health.max_value = p.hp_max
	health.value = p.hp
	health_text.text = "生命  %.0f / %.0f" % [p.hp, p.hp_max]
	stamina.max_value = p.s_base
	spirit.max_value = p.m_base
	stamina.value = p.s
	spirit.value = p.m
	stamina_text.text = "体力  %.1f / %.0f   %s" % [p.s, p.s_max, "↓" if p.s_max < p.s_base else ""]
	spirit_text.text = "精神  %.1f / %.0f   %s" % [p.m, p.m_max, "↓" if p.m_max < p.m_base else ""]
	log_label.visible = not online
	if online:
		_primary = {}
		_travel = {}
		turn_text.text = "联机暂停 · 等待连接恢复" if paused else "联机城镇 · 仅移动"
		rest_button.hide()
		travel_button.hide()
		primary_button.hide()
		combat_box.hide()
		target_card.hide()
		monster_health_text.hide()
		monster_health_bar.hide()
		return
	log_label.text = "手记 · " + str(state.log.back())
	if battle.active and state.log.size() >= 2 and not touch_enabled:
		log_label.text += "\n" + str(state.log[state.log.size() - 2])
	log_label.max_lines_visible = 2 if touch_enabled else -1
	log_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if touch_enabled else TextServer.OVERRUN_NO_TRIMMING
	turn_text.text = "自由探索"
	var monster := R.active_monster(state)
	var monster_dist := R.pos(p).distance_to(R.pos(monster))
	if battle.active:
		var current: Dictionary = state.players[battle.actor]
		var label := "你的回合" if own_turn else "旅人 %02d 的回合" % (int(current.slot) + 1)
		turn_text.text = "第 %d 轮  ·  %s\n移动 %.1f m  /  行动 %d  ·  %s %.1f m" % [
			int(battle.round), label, C.MOVE_LIMIT - float(battle.moved), 0 if battle.acted else 1,
			R.monster_name(area), monster_dist]
		monster_health_text.text = "%s 生命  %.0f / %.0f" % [
			R.monster_name(area), float(monster.hp), float(monster.hp_max)]
		monster_health_bar.max_value = float(monster.hp_max)
		monster_health_bar.value = float(monster.hp)
	elif state.failed:
		turn_text.text = "委托仍有效，伤势需在医院治疗。"
	elif p.resting:
		turn_text.text = "休息中  ·  体力与精神恢复加倍"
	elif R.can_reach(state, p, "hospital") and p.s < 10 and not need_help:
		turn_text.text = "伤势已愈。出发前请先原地休息。"
	monster_health_text.visible = battle.active
	monster_health_bar.visible = battle.active
	combat_box.visible = battle.active
	target_card.visible = battle.active
	var available: bool = own_turn and not battle.acted and not paused
	for part in attack_parts:
		var hit_button: Button = attack_parts[part]
		hit_button.text = C.PARTS[part].name + (" ↓" if monster.limited.has(part) else "")
		hit_button.disabled = not available or monster_dist > R.melee_range(p)
	spell.disabled = not available or monster_dist > float(C.SPELL.range) or p.m < float(C.SPELL.mental)
	_layout_combat_buttons()
	end_turn.disabled = not own_turn or paused
	retreat.disabled = not own_turn or paused or not R.can_reach(state, p, "exit")
	rest_button.visible = not battle.active and not state.failed and not incapacitated
	rest_button.text = "结束休息" if p.resting else "原地休息"
	rest_button.disabled = paused
	var exit_id := ""
	for id in ["stairs", "trail", "onward", "exit"]:
		if R.can_reach(state, p, id):
			exit_id = id
			break
	_travel = {} if exit_id.is_empty() else {"kind": "travel", "point": exit_id}
	travel_button.visible = not state.failed and not battle.active and not exit_id.is_empty()
	travel_button.disabled = paused
	travel_button.text = _travel_label(area, exit_id)
	if not touch_enabled:
		travel_button.text += "   [E]"
	_update_primary(state, p, incapacitated, available)
	if inventory_panel.visible:
		inventory_panel.refresh(p, battle.active, own_turn and not battle.acted)
	if info_panel.visible:
		_refresh_info()

func _update_network_button() -> void:
	network_toggle.text = "设置" if not _online else _network_summary()

func _move_cost_hint() -> String:
	return "步行不消耗体力；奔跑每米消耗 %.1f（受负重影响）" % C.RUN_COST

func _travel_label(area: String, id: String) -> String:
	var target := L.trail_destination(area, id)
	if not target.is_empty():
		return ("返回" if id == "exit" else "前往") + L.AREA_NAMES[target]
	if id == "stairs":
		return POINT_NAMES.stairs
	return {"town": "进入失声回廊", "dungeon": "返回闻风镇", "dungeon_deep": "返回回廊一层"}.get(area, "")

func _objective(state: Dictionary, p: Dictionary) -> String:
	if state.area in L.TRAILS:
		if state.area == L.TRAILS.back() and not state.get("loot", {}).get(state.area, {}).get("trail_chest", false):
			return "trail_chest"
		return "onward" if L.POINTS[state.area].has("onward") else "exit"
	if state.area == "town":
		if state.failed or p.hp < p.hp_max or p.s_max < p.s_base or p.m_max < p.m_base:
			return "hospital"
		return "npc" if state.quest.status == "unaccepted" else "exit"
	if state.area == "dungeon_deep":
		for id in ["gem_deep", "chest_deep"]:
			if not state.get("loot", {}).get(state.area, {}).get(id, false):
				return id
		return "exit"
	if state.quest.status == "completed":
		return "anomaly"
	if not state.safe_route_open and not state.threat_defeated:
		return "lever"
	return "evidence"

func _update_primary(state: Dictionary, p: Dictionary, critical_player: bool, available: bool) -> void:
	_primary = {}
	primary_button.hide()
	if state.failed:
		_primary_button("重整队伍   [E]", {"kind": "retry"}, not _paused)
		return
	var nearest := ""
	var distance := INF
	for id in L.POINTS[state.area]:
		if id in ["exit", "stairs", "trail", "onward"] or (id == "evidence" and state.evidence_found) or (id == "lever" and state.safe_route_open):
			continue
		if state.get("loot", {}).get(state.area, {}).get(id, false):
			continue
		var d := R.pos(p).distance_to(R.point(state.area, id))
		if d < distance and d <= C.INTERACT_RANGE and (not critical_player or id == "hospital") and R.can_reach(state, p, id):
			distance = d
			nearest = id
	if not critical_player and (state.area == "dungeon" or state.area in L.TRAILS):
		for id in state.order:
			var target: Dictionary = state.players[id]
			if R.critical(target) and not target.rescued and R.pos(p).distance_to(R.pos(target)) <= C.RESCUE_RANGE:
				_primary_button("传送伤员至入口 · 25 Mana   [E]", {"kind": "rescue", "target": id}, not _paused and (
					not state.battle.active or available))
				return
	if not nearest.is_empty():
		_primary_button(POINT_NAMES.get(nearest, nearest) + "   [E]", {"kind": "interact", "point": nearest},
			not _paused and (not state.battle.active or available))

func _primary_button(text: String, action: Dictionary, enabled: bool) -> void:
	_primary = action
	primary_button.text = text.trim_suffix("   [E]") if touch_enabled else text
	primary_button.disabled = not enabled
	primary_button.show()

func _network_summary() -> String:
	if not _online:
		return "当前：离线旅程"
	if _room.is_empty():
		return "正在连接房间…"
	return "%s  %s%s" % ["房主" if _host else "房间", _room, " · 暂停" if _paused else ""]

func network_updated(online: bool, paused: bool, room: String, host: bool) -> void:
	if not _state.is_empty():
		refresh(_state, _actor, online, paused, room, host)
	network_status.text = _network_summary()
