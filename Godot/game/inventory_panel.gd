extends ColorRect

signal action_requested(action: Dictionary)
signal dismissed

const C = preload("res://game/config.gd")
const Inventory = preload("res://game/inventory.gd")
const SHOP_NAMES := {"blacksmith": "铁匠铺", "apothecary": "药剂店"}
const SLOT_GAP := 8

var shop := ""
var balance: Label
var feedback: Label
var rows: VBoxContainer
var slots: GridContainer
var close_button: Button
var _card: PanelContainer
var _scroll: ScrollContainer
var _starter_button: Button
var _title: Label
var _target_size := 36.0
var _touch_enabled := false
var _player: Dictionary = {}
var _battle := false
var _can_act := false
var _rows_key: Array = []

func _ready() -> void:
	color = Color("#120e0bdc")
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#262219")
	box.border_color = Color("#c3a66a")
	box.set_border_width_all(1)
	box.set_corner_radius_all(10)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_content_margin(side, 16)
	_card.add_theme_stylebox_override("panel", box)
	add_child(_card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	_card.add_child(stack)
	var header := HBoxContainer.new()
	stack.add_child(header)
	_title = _label(header, "", 24)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_starter_button = _button(header, "", func():
		action_requested.emit({"kind": "equip", "item": Inventory.DEFAULT_WEAPON}))
	_starter_button.tooltip_text = "%s · 随身装备\n%s" % [
		Inventory.ITEMS[Inventory.DEFAULT_WEAPON].name, Inventory.ITEMS[Inventory.DEFAULT_WEAPON].description]
	close_button = _button(header, "关闭", func(): dismissed.emit())
	balance = _label(stack, "", 16, Color("#e7c38a"))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(_scroll)
	var contents := VBoxContainer.new()
	contents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contents.add_theme_constant_override("separation", SLOT_GAP)
	_scroll.add_child(contents)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", SLOT_GAP)
	contents.add_child(rows)
	slots = GridContainer.new()
	slots.add_theme_constant_override("h_separation", SLOT_GAP)
	slots.add_theme_constant_override("v_separation", SLOT_GAP)
	contents.add_child(slots)
	feedback = _label(stack, "", 15, Color("#a7c6ac"))
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hide()

func layout(viewport_size: Vector2, target: float) -> void:
	var target_changed := not is_equal_approx(_target_size, target)
	_target_size = target
	_touch_enabled = target >= 48.0
	_title.add_theme_font_size_override("font_size", 30 if _touch_enabled else 24)
	balance.add_theme_font_size_override("font_size", 20 if _touch_enabled else 16)
	feedback.add_theme_font_size_override("font_size", 20 if _touch_enabled else 15)
	_starter_button.add_theme_font_size_override("font_size", 21 if _touch_enabled else 16)
	_starter_button.custom_minimum_size = Vector2(target, target)
	close_button.add_theme_font_size_override("font_size", 21 if _touch_enabled else 16)
	close_button.custom_minimum_size = Vector2(target, target)
	var card_size := Vector2(minf(640, viewport_size.x - 24), minf(500, viewport_size.y - 20))
	var slot_width := maxf(156.0, target + 20.0) if _touch_enabled else 130.0
	var scroll_width := _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var grid_width := card_size.x - _card.get_theme_stylebox("panel").get_minimum_size().x - scroll_width
	slots.columns = clampi(floori((grid_width + SLOT_GAP) / (slot_width + SLOT_GAP)), 1, 4)
	_card.size = card_size
	_card.position = (viewport_size - _card.size) * 0.5
	if visible and target_changed:
		_rows_key = []
		refresh(_player, _battle, _can_act)

func open(shop_id: String, player: Dictionary, battle: bool, can_act: bool) -> void:
	shop = shop_id
	_title.text = "行旅背包" if shop.is_empty() else SHOP_NAMES[shop]
	feedback.text = ""
	_rows_key = []
	_scroll.scroll_vertical = 0
	show()
	refresh(player, battle, can_act)

func refresh(player: Dictionary, battle: bool, can_act: bool) -> void:
	_player = player
	_battle = battle
	_can_act = can_act
	var copper := int(player.get("copper", 0))
	var stock: Dictionary = player.get("inventory", {})
	var weapon: String = player.get("weapon", Inventory.DEFAULT_WEAPON)
	var key := [copper, stock.duplicate(), weapon, battle, can_act]
	balance.text = "余额：%d 铜币   ·   当前装备：%s" % [copper, Inventory.ITEMS[weapon].name]
	if shop.is_empty():
		balance.text += "\n背包：%d / %d 格" % [Inventory.slots_used(stock), C.INVENTORY.capacity]
	if _rows_key == key:
		return
	_rows_key = key
	for container in [rows, slots]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()
	rows.visible = not shop.is_empty()
	slots.visible = shop.is_empty()
	_starter_button.visible = shop.is_empty() and int(stock.get(Inventory.DEFAULT_WEAPON, 0)) <= 0
	if not shop.is_empty():
		for id in Inventory.SHOPS[shop]:
			var price := C.quote_copper(Inventory.ITEMS[id].price, true)
			_row(rows, id, "%d 铜币" % price, "购买", {"kind": "buy", "shop": shop, "item": id}, copper < price)
		return
	if _starter_button.visible:
		_starter_button.text = "短剑已装备" if weapon == Inventory.DEFAULT_WEAPON else ("短剑（战斗中）" if battle else "换回短剑")
		_starter_button.disabled = weapon == Inventory.DEFAULT_WEAPON or battle
	for id in Inventory.ITEMS:
		var count := int(stock.get(id, 0))
		var kind: String = Inventory.ITEMS[id].kind
		var stack_size: int = C.INVENTORY.equipment_stack if kind == "weapon" else C.INVENTORY.stack
		while count > 0:
			var quantity := mini(count, stack_size)
			_slot(id, quantity, weapon, battle, can_act)
			count -= quantity
	while slots.get_child_count() < C.INVENTORY.capacity:
		_slot("", 0, weapon, battle, can_act)

func _equip_text(id: String, weapon: String, battle: bool) -> String:
	return "已装备" if id == weapon else ("战斗中" if battle else "装备")

func _slot(id: String, quantity: int, weapon: String, battle: bool, can_act: bool) -> void:
	var cell := PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.custom_minimum_size.y = maxf(76, _target_size + 20)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#302a20") if quantity > 0 else Color("#201d17")
	box.border_color = Color("#b49458") if id == weapon else Color("#554933")
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_content_margin(side, 8)
	cell.add_theme_stylebox_override("panel", box)
	slots.add_child(cell)
	var body := VBoxContainer.new()
	cell.add_child(body)
	if quantity == 0:
		body.alignment = BoxContainer.ALIGNMENT_CENTER
		var empty := _label(body, "空格", 16 if _touch_enabled else 12, Color("#8c7e69"))
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	var item: Dictionary = Inventory.ITEMS[id]
	var title := _label(body, item.name, 21 if _touch_enabled else 16)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.tooltip_text = item.name
	_label(body, "×%d" % quantity, 16 if _touch_enabled else 14, Color("#e7c38a")).name = "Quantity"
	match item.kind:
		"weapon":
			_item_button(body, _equip_text(id, weapon, battle), {"kind": "equip", "item": id}, id == weapon or battle)
		"potion", "chest":
			_item_button(body, "开箱" if item.kind == "chest" else "使用", {"kind": "use", "item": id}, battle and not can_act)
	_describe_item(body, item)

func _row(parent: Control, id: String, detail: String, action_text: String, action: Dictionary, disabled: bool) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var body := VBoxContainer.new()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(body)
	var item: Dictionary = Inventory.ITEMS[id]
	var title := _label(body, "%s   ·   %s" % [item.name, detail], 22 if _touch_enabled else 16)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_describe_item(body, item)
	_item_button(row, "余额不足" if disabled and not shop.is_empty() else action_text, action, disabled)

func _describe_item(body: Control, item: Dictionary) -> Label:
	var description := _label(body, item.description, 18 if _touch_enabled else 14, Color("#bfb6a0"))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return description

func _item_button(parent: Control, text: String, action: Dictionary, disabled: bool) -> void:
	var button := _button(parent, text, func(): action_requested.emit(action))
	button.name = "ItemAction"
	button.disabled = disabled

func _button(parent: Control, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 21 if _touch_enabled else 16)
	button.custom_minimum_size = Vector2(maxf(82, _target_size), _target_size)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _label(parent: Control, text: String, points: int, color := Color("#f2e6d2")) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label
