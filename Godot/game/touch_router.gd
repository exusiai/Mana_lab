extends RefCounted

var _presses: Dictionary = {}

static func surface_size(window: Window) -> Vector2:
	if OS.has_feature("web"):
		var browser := JavaScriptBridge.get_interface("window")
		if browser:
			var css_size := Vector2(float(browser.innerWidth), float(browser.innerHeight))
			if css_size.x > 0 and css_size.y > 0:
				return css_size
		var display_size := Vector2(DisplayServer.window_get_size(window.get_window_id()))
		if display_size.x > 0 and display_size.y > 0:
			return display_size
	return Vector2(window.size)

static func target_size(control: Control, maximum: float) -> float:
	var window_size := surface_size(control.get_window())
	var logical := control.get_viewport_rect().size
	var scale := minf(window_size.x / logical.x, window_size.y / logical.y)
	return clampf(48.0 / maxf(0.1, scale), 48.0, maximum)

func clear() -> void:
	_presses.clear()

func press(index: int, layers: Array, point: Vector2) -> void:
	for layer in layers:
		var hit := _target(layer, point)
		if hit.is_empty():
			continue
		_presses[index] = {"target": hit.target, "scroll": hit.scroll, "start": point, "last": point}
		return

func drag(index: int, point: Vector2) -> void:
	if not _presses.has(index):
		return
	var gesture: Dictionary = _presses[index]
	var scroll: ScrollContainer = gesture.scroll if is_instance_valid(gesture.scroll) else null
	if scroll and point.distance_to(gesture.start) > 12.0:
		gesture.target = null
		scroll.scroll_vertical += roundi(gesture.last.y - point.y)
	elif is_instance_valid(gesture.target) and not _inside(gesture.target, point):
		gesture.target = null
	gesture.last = point

func release(index: int, layers: Array, point: Vector2, canceled: bool) -> void:
	var gesture: Dictionary = _presses.get(index, {})
	_presses.erase(index)
	if canceled or gesture.is_empty() or not is_instance_valid(gesture.target):
		return
	var target: Control = gesture.target
	for layer in layers:
		var hit := _target(layer, point)
		if not hit.is_empty():
			if hit.target == target:
				if target is Button and not target.disabled:
					if target.toggle_mode:
						target.button_pressed = not target.button_pressed or target.button_group != null
					target.pressed.emit()
				elif target is LineEdit and target.editable:
					target.grab_focus()
					target.edit()
			return

func _inside(control: Control, point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, control.size).has_point(
		control.get_global_transform_with_canvas().affine_inverse() * point)

func _target(control: Control, point: Vector2, scroll: ScrollContainer = null) -> Dictionary:
	if not control.is_visible_in_tree():
		return {}
	var inside := _inside(control, point)
	if not inside and control.clip_contents:
		return {}
	if control is ScrollContainer and inside:
		scroll = control
	for i in range(control.get_child_count() - 1, -1, -1):
		var child := control.get_child(i) as Control
		if child:
			var hit := _target(child, point, scroll)
			if not hit.is_empty():
				return hit
	if inside:
		if control is Button or control is LineEdit:
			return {"target": control, "scroll": scroll}
		if control is ScrollContainer:
			return {"target": null, "scroll": scroll}
	return {}
