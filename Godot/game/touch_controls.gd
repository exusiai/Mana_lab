extends Control

const DEAD_ZONE := 0.15
var finger := -1
var direction := Vector2.ZERO
var run_button: Button
var radius := 52.0
var _offset := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	run_button = Button.new()
	run_button.text = "奔跑：关"
	run_button.toggle_mode = true
	run_button.focus_mode = Control.FOCUS_NONE
	run_button.toggled.connect(func(on: bool): run_button.text = "奔跑：开" if on else "奔跑：关")
	add_child(run_button)

func resize_controls(target: float) -> void:
	radius = maxf(48.0, target * 0.82)
	run_button.position = Vector2(radius * 2.0 + 10.0, radius * 2.0 - target)
	run_button.size = Vector2(target + 33.0, target)
	size = Vector2(run_button.position.x + run_button.size.x, radius * 2.0)
	queue_redraw()

func start(index: int, screen_position: Vector2) -> bool:
	if finger != -1 or not is_visible_in_tree():
		return false
	var local := get_global_transform_with_canvas().affine_inverse() * screen_position
	if local.distance_to(Vector2.ONE * radius) > radius:
		return false
	finger = index
	update_finger(screen_position)
	return true

func update_finger(screen_position: Vector2) -> void:
	var local := get_global_transform_with_canvas().affine_inverse() * screen_position
	_offset = local - Vector2.ONE * radius
	if not get_viewport_rect().has_point(screen_position):
		reset(false)
		return
	_offset = _offset.limit_length(radius)
	var strength := maxf(0.0, (_offset.length() / radius - DEAD_ZONE) / (1.0 - DEAD_ZONE))
	direction = _offset.normalized() * strength
	queue_redraw()

func reset(reset_run: bool = true) -> void:
	finger = -1
	direction = Vector2.ZERO
	_offset = Vector2.ZERO
	if reset_run and run_button:
		run_button.button_pressed = false
	queue_redraw()

func _draw() -> void:
	var center := Vector2.ONE * radius
	draw_circle(center, radius, Color("#201d17cb"), true, -1, true)
	draw_arc(center, radius - 1.0, 0, TAU, 48, Color("#b79d64"), 2.0, true)
	draw_circle(center + _offset, radius * 0.37, Color("#dfbf82"), true, -1, true)
	draw_circle(center + _offset, radius * 0.17, Color("#604a30"), true, -1, true)
