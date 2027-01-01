extends CanvasLayer

signal action_requested(action: Dictionary)
signal network_requested(operation: String, code: String)
signal restart_requested

const C = preload("res://game/config.gd")
const L = preload("res://world/layout.gd")
const R = preload("res://game/rules.gd")
const Atlas = preload("res://game/atlas.gd")
const GOLD := Color("#e7c38a")
const PALE := Color("#f2e6d2")
const MUTED := Color("#bfb6a0")
const MINT := Color("#a7c6ac")
const ROSE := Color("#e39e89")
const POINT_NAMES := {"npc": "与维斯佩尔交谈", "exit": "区域出口", "hospital": "医院治疗",
	"evidence": "收取调查记录", "lever": "打开西侧闸门", "anomaly": "记录异常读数"}

var root: Control
var region: Label
var chapter: Label
var objective: Label
var goals: Label
var atlas: Control
var local_label: Label
var stamina: ProgressBar
var spirit: ProgressBar
var stamina_text: Label
var spirit_text: Label
var turn_text: Label
var controls_hint: Label
var combat_box: VBoxContainer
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
var room_code: LineEdit
var host_button: Button
var join_button: Button
var reconnect_button: Button
var leave_button: Button
var network_toggle: Button
var ending_cover: ColorRect
var ending_title: VBoxContainer
var ending_tween: Tween
var _primary: Dictionary = {}
var _state: Dictionary = {}
var _actor := ""
var _online := false
var _paused := false
var _room := ""
var _host := false

func _ready() -> void:
	var cjk := SystemFont.new()
	cjk.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC",
		"PingFang SC", "WenQuanYi Micro Hei", "SimHei"])
	var theme := Theme.new()
	theme.default_font = cjk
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
	var nav := _dock(root, Vector2(1, 0), Vector2(-240, 20), Vector2(216, 0))
	var compass := _label(nav, "✦   区 域 图   /   地 形", 13, GOLD)
	compass.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	atlas = Atlas.new()
	atlas.custom_minimum_size = Vector2(188, 129)
	atlas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav.add_child(atlas)
	network_toggle = _button(nav, "联机与设置", func(): show_menu(not menu_open()))

	var player_card := _dock(root, Vector2(0, 1), Vector2(24, -22), Vector2(300, 0), true)
	local_label = _label(player_card, "", 16, GOLD)
	local_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	combat_box = VBoxContainer.new()
	ctx.add_child(combat_box)
	var targets := HFlowContainer.new()
	combat_box.add_child(targets)
	for part in C.PARTS:
		var part_id: String = part
		var button := _button(targets, C.PARTS[part].name,
			func(): _send({"kind": "attack", "part": part_id}))
		attack_parts[part] = button
		button.tooltip_text = {
			"body": "较容易命中；重击可击倒守廊兽。",
			"head": "较难命中；要害更易受到致命一击。",
			"left_leg": "限制单腿可减速，双腿受限会失去行动能力。",
			"right_leg": "限制单腿可减速，双腿受限会失去行动能力。",
			"claw": "限制前爪可降低守廊兽的命中。",
		}[part_id]
	var battle_actions := HBoxContainer.new()
	combat_box.add_child(battle_actions)
	spell = _button(battle_actions, "牵风式", func(): _send({"kind": "cast"}))
	spell.tooltip_text = "4.5 米内使用环境魔力；消耗 5 精神与 5 Mana"
	retreat = _button(battle_actions, "撤离", func(): _send({"kind": "retreat"}))
	end_turn = _button(battle_actions, "结束回合", func(): _send({"kind": "end_turn"}))
	var actions := VBoxContainer.new()
	ctx.add_child(actions)
	primary_button = _button(actions, "", func(): primary_action())
	travel_button = _button(actions, "", func(): _send({"kind": "travel"}))
	rest_button = _button(actions, "", func(): _send({"kind": "rest"}))
	controls_hint = _label(ctx, "", 12, MUTED)

	var banner := _dock(root, Vector2(0.5, 0), Vector2(-228, 20), Vector2(456, 0))
	toast = _label(banner, "", 15, PALE)
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.get_parent().hide()
	toast_timer = Timer.new()
	toast_timer.one_shot = true
	toast_timer.timeout.connect(func(): toast.get_parent().get_parent().hide())
	add_child(toast_timer)
	_make_menu()
	_make_ending()
	root.move_child(network_dialog, -1)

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

func _bar(parent: Control, tone: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 5.0
	bar.add_theme_stylebox_override("background", _style(Color("#3c3930"), Color("#3c3930"), 2, 0, 0))
	bar.add_theme_stylebox_override("fill", _style(tone, tone, 2, 0, 0))
	parent.add_child(bar)
	return bar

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
	var card := _dock(center, Vector2.ZERO, Vector2.ZERO, Vector2(460, 0))
	var banner := _label(card, "旅 人 驿 站    /    M A N A L A B", 14, GOLD)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(card, "同行与设置", 30)
	var info := _label(card, "离线直接游玩。联机可供最多三人同行；由房主发起转场，所有在线队友确认后一起前往。", 15, MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	network_status = _label(card, "当前：离线旅程", 15, MINT)
	network_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	room_code = LineEdit.new()
	room_code.placeholder_text = "输入 8 位房间码"
	room_code.max_length = 8
	room_code.text_submitted.connect(func(_value): _join())
	card.add_child(room_code)
	var ops := HBoxContainer.new()
	card.add_child(ops)
	host_button = _button(ops, "创建房间", func(): _network("host"))
	join_button = _button(ops, "加入房间", _join)
	reconnect_button = _button(ops, "重新连接", func(): _network("reconnect"))
	leave_button = _button(ops, "离开房间", func(): _network("leave"))
	_button(card, "继续旅程", func(): show_menu(false))
	_button(card, "开始新的离线旅程", func():
		if _online:
			show_notice("请先离开当前房间。")
		else:
			show_menu(false)
			restart_requested.emit()
	)
	shade.hide()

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
	if ending_tween and ending_tween.is_valid():
		ending_tween.kill()
	for node in root.get_children():
		node.show()
	ending_cover.hide()
	network_dialog.hide()
	toast.get_parent().get_parent().hide()

func menu_open() -> bool:
	return network_dialog.visible

func show_menu(visible: bool) -> void:
	network_dialog.visible = visible
	if not visible:
		room_code.release_focus()

func show_notice(text: String) -> void:
	toast.text = text
	toast.get_parent().get_parent().show()
	if menu_open():
		network_status.text = text
	toast_timer.start(5.0)

func _join() -> void:
	var code := room_code.text.strip_edges().to_upper()
	if code.is_empty():
		show_notice("请输入房间码。")
		return
	network_requested.emit("join", code)

func _network(op: String) -> void:
	network_requested.emit(op, "")

func _send(action: Dictionary) -> void:
	if not _paused or not _online:
		action_requested.emit(action)

func primary_action() -> void:
	if not _primary.is_empty() and primary_button.visible and not primary_button.disabled:
		_send(_primary)
	elif travel_button.visible and not travel_button.disabled:
		_send({"kind": "travel"})

func end_active_turn() -> void:
	if end_turn.is_visible_in_tree() and not end_turn.disabled:
		_send({"kind": "end_turn"})

func refresh(state: Dictionary, actor: String, online: bool, paused: bool, room: String, host: bool) -> void:
	_state = state
	_actor = actor
	_online = online
	_paused = paused
	_room = room
	_host = host
	if not menu_open():
		network_status.text = _network_summary()
	network_toggle.text = _network_summary() if online else "联机与设置"
	host_button.disabled = online
	join_button.disabled = online
	room_code.editable = not online
	reconnect_button.disabled = not online or room.is_empty()
	leave_button.disabled = not online
	if not state.players.has(actor):
		return
	var p: Dictionary = state.players[actor]
	var battle: Dictionary = state.battle
	var own_turn: bool = battle.active and battle.actor == actor
	var incapacitated := R.critical(p)
	var need_help: bool = p.s_max < p.s_base or p.m_max < p.m_base
	var area: String = state.area
	var goal := _objective(state, p)
	var meter := R.pos(p).distance_to(R.point(area, goal))
	var headline := "闻风镇" if area == "town" else "失声回廊"
	region.text = "%s   /   %s" % ["01" if area == "town" else "02", headline]
	chapter.text = C.QUEST.title
	var phase: String = {"unaccepted": "未接取", "active": "调查中", "completed": "已完成"}.get(state.quest.status, "未结算")
	objective.text = "%s   ·   %s" % [phase, POINT_NAMES[goal]]
	if state.failed:
		objective.text = "本次探索失败 · 先重整，再治疗"
	elif not R.can_reach(state, p, goal):
		objective.text += "  %.0f m" % meter
	goals.text = "%s 记录   %s 通路" % [
		"◆" if state.evidence_found else "◇",
		"◆" if state.threat_defeated or state.safe_route_open else "◇"]
	if area == "dungeon" and not state.threat_defeated:
		goals.text += "\n向南再往西绕行，或往东直面守廊兽。"
	elif state.quest.status == "completed":
		goals.text += "  ·  " + ("安全侧廊" if state.quest.result == "safe_route" else "威胁解除")
	atlas.update_map(state, actor, goal)
	var traveler_name: String = p.get("display_name", "旅人 %02d" % (int(p.slot) + 1))
	local_label.text = "%s  ·  Lv.%d" % [traveler_name, int(p.level)]
	controls_hint.text = "WASD / 方向键 · 移动    E · 交互    Esc · 菜单" if online else \
		"WASD · 移动    Shift · 跑    E · 交互    Esc · 菜单"
	if incapacitated:
		local_label.text += "  ·  濒死"
	elif need_help:
		local_label.text += "  ·  受伤"
	stamina.max_value = p.s_base
	spirit.max_value = p.m_base
	stamina.value = p.s
	spirit.value = p.m
	stamina_text.text = "体力  %.1f / %.0f   %s" % [p.s, p.s_max, "↓" if p.s_max < p.s_base else ""]
	spirit_text.text = "精神  %.1f / %.0f   %s" % [p.m, p.m_max, "↓" if p.m_max < p.m_base else ""]
	log_label.text = "手记 · " + str(state.log.back())
	if battle.active and state.log.size() >= 2:
		log_label.text += "\n" + str(state.log[state.log.size() - 2])
	turn_text.text = "自由探索  ·  Mana %.1f" % float(state.mana[area].density)
	if battle.active:
		var current: Dictionary = state.players[battle.actor]
		var label := "你的回合" if own_turn else "旅人 %02d 的回合" % (int(current.slot) + 1)
		turn_text.text = "第 %d 轮  ·  %s\n移动 %.1f m  /  行动 %d  ·  守廊兽 %.1f m" % [
			int(battle.round), label, C.MOVE_LIMIT - float(battle.moved), 0 if battle.acted else 1,
			R.pos(p).distance_to(R.pos(state.monster))]
	elif state.failed:
		turn_text.text = "委托仍有效，伤势需在医院治疗。"
	elif p.resting:
		turn_text.text = "休息中  ·  体力与精神恢复加倍"
	elif R.can_reach(state, p, "hospital") and p.s < 10 and not need_help:
		turn_text.text = "伤势已愈。出发前请先原地休息。"
	combat_box.visible = battle.active
	var monster_dist := R.pos(p).distance_to(R.pos(state.monster))
	var available: bool = own_turn and not battle.acted and not paused
	for part in attack_parts:
		var hit_button: Button = attack_parts[part]
		hit_button.text = C.PARTS[part].name + (" ↓" if state.monster.limited.has(part) else "")
		hit_button.disabled = not available or monster_dist > C.MELEE_RANGE or p.s < C.ATTACK_COST
	spell.disabled = not available or monster_dist > float(C.SPELL.range) or p.m < float(C.SPELL.mental)
	end_turn.disabled = not own_turn or paused
	retreat.disabled = not own_turn or paused or not R.can_reach(state, p, "exit")
	rest_button.visible = not battle.active and not state.failed and not incapacitated
	rest_button.text = "结束休息" if p.resting else "原地休息"
	rest_button.disabled = paused
	var near_exit := R.can_reach(state, p, "exit")
	travel_button.visible = not state.failed and not battle.active and (near_exit or online)
	travel_button.disabled = paused
	travel_button.text = "确认转场" if online and not host else ("召集同行 · 转场" if online else (
		"进入失声回廊   [E]" if area == "town" else "返回闻风镇   [E]"))
	_update_primary(state, p, incapacitated, available)

func _objective(state: Dictionary, p: Dictionary) -> String:
	if state.area == "town":
		if state.failed or p.s_max < p.s_base or p.m_max < p.m_base:
			return "hospital"
		return "npc" if state.quest.status == "unaccepted" else "exit"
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
		if id == "exit" or (id == "evidence" and state.evidence_found) or (id == "lever" and state.safe_route_open):
			continue
		var d := R.pos(p).distance_to(R.point(state.area, id))
		if d < distance and d <= C.INTERACT_RANGE and (not critical_player or id == "hospital") and R.can_reach(state, p, id):
			distance = d
			nearest = id
	if not critical_player and state.area == "dungeon":
		for id in state.order:
			var target: Dictionary = state.players[id]
			if R.critical(target) and not target.rescued and R.pos(p).distance_to(R.pos(target)) <= C.RESCUE_RANGE:
				_primary_button("传送伤员至入口 · 25 Mana   [E]", {"kind": "rescue", "target": id}, not _paused and (
					not state.battle.active or available))
				return
	if not nearest.is_empty():
		_primary_button(POINT_NAMES[nearest] + "   [E]", {"kind": "interact", "point": nearest},
			not _paused and (not state.battle.active or available))

func _primary_button(text: String, action: Dictionary, enabled: bool) -> void:
	_primary = action
	primary_button.text = text
	primary_button.disabled = not enabled
	primary_button.show()

func _network_summary() -> String:
	if not _online:
		return "当前：离线旅程"
	if _room.is_empty():
		return "正在连接房间…"
	return "%s  %s%s" % ["房主" if _host else "房间", _room, " · 暂停" if _paused else ""]

func network_updated(online: bool, paused: bool, room: String, host: bool) -> void:
	_online = online
	_paused = paused
	_room = room
	_host = host
	network_status.text = _network_summary()
	if not _state.is_empty():
		refresh(_state, _actor, online, paused, room, host)
