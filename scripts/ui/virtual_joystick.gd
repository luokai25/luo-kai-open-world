extends Control
## Large, low-opacity glass thumbstick with independent multi-touch ownership.
signal vector_changed(value: Vector2)
@export var radius := 76.0
var finger_id := -1
var knob := Vector2.ZERO
var active := false
var opacity := 0.58


func _ready() -> void:
	custom_minimum_size = Vector2(178, 178)
	mouse_filter = Control.MOUSE_FILTER_STOP
	knob = size * 0.5
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if (
			event.pressed
			and finger_id == -1
			and Rect2(Vector2.ZERO, size).has_point(event.position)
		):
			finger_id = event.index
			active = true
			_update_knob(event.position)
			accept_event()
		elif not event.pressed and event.index == finger_id:
			_reset_stick()
			accept_event()
	elif event is InputEventScreenDrag and event.index == finger_id:
		_update_knob(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			finger_id = -2
			active = true
			_update_knob(event.position)
		else:
			_reset_stick()
	elif event is InputEventMouseMotion and finger_id == -2:
		_update_knob(event.position)


func _update_knob(point: Vector2) -> void:
	var center := size * 0.5
	var offset := (point - center).limit_length(radius)
	knob = center + offset
	var value := offset / radius
	if value.length() < 0.105:
		value = Vector2.ZERO
	vector_changed.emit(value)
	queue_redraw()


func _reset_stick() -> void:
	finger_id = -1
	active = false
	knob = size * 0.5
	vector_changed.emit(Vector2.ZERO)
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	draw_circle(center + Vector2(0, 4), radius + 8.0, Color(0.0, 0.0, 0.0, 0.18))
	draw_circle(center, radius + 4.0, Color(0.70, 0.80, 0.90, 0.035 * opacity))
	draw_circle(center, radius, Color(0.50, 0.61, 0.72, 0.10 * opacity))
	draw_arc(center, radius, 0.0, TAU, 96, Color(0.84, 0.90, 0.96, 0.48 * opacity), 1.6, true)
	draw_arc(center, radius - 7.0, 0.0, TAU, 96, Color(0.84, 0.90, 0.96, 0.15 * opacity), 1.0, true)
	draw_arc(
		center, radius - 13.0, -2.6, -0.55, 30, Color(0.92, 0.96, 1.0, 0.26 * opacity), 1.3, true
	)
	draw_circle(knob + Vector2(0, 2), 29.0, Color(0, 0, 0, 0.16))
	draw_circle(knob, 27.0, Color(0.78, 0.86, 0.94, 0.16 * opacity))
	draw_arc(knob, 27.0, 0.0, TAU, 64, Color(0.90, 0.94, 0.98, 0.50 * opacity), 1.2, true)
	draw_arc(knob, 22.0, -2.8, -0.6, 24, Color(1, 1, 1, 0.20 * opacity), 1.0, true)
	if not active:
		draw_circle(center, 3.0, Color(0.92, 0.95, 0.98, 0.22 * opacity))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset_stick()
