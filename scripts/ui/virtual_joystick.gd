extends Control
signal vector_changed(value: Vector2)

@export var radius := 66.0
var finger_id := -1
var knob := Vector2.ZERO
var active := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(176, 176)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and finger_id == -1:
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
		if event.pressed and finger_id == -1:
			finger_id = -2
			active = true
			_update_knob(event.position)
			accept_event()
		elif not event.pressed and finger_id == -2:
			_reset_stick()
			accept_event()
	elif event is InputEventMouseMotion and finger_id == -2:
		_update_knob(event.position)
		accept_event()


func _update_knob(point: Vector2) -> void:
	var center = size * 0.5
	var offset = point - center
	if offset.length() > radius:
		offset = offset.normalized() * radius
	knob = offset
	var value = offset / radius
	if value.length() < 0.13:
		value = Vector2.ZERO
	vector_changed.emit(value.limit_length(1.0))
	queue_redraw()


func _reset_stick() -> void:
	finger_id = -1
	active = false
	knob = Vector2.ZERO
	vector_changed.emit(Vector2.ZERO)
	queue_redraw()


func _draw() -> void:
	var center = size * 0.5
	draw_circle(center, radius + 9.0, Color(0.035, 0.045, 0.055, 0.55))
	draw_arc(center, radius, 0.0, TAU, 64, Color(0.72, 0.77, 0.82, 0.72), 2.0, true)
	draw_circle(center, radius - 2.0, Color(0.18, 0.21, 0.24, 0.25))
	draw_circle(center + knob, 27.0, Color(0.78, 0.82, 0.86, 0.88))
	draw_arc(center + knob, 27.0, 0.0, TAU, 48, Color(0.95, 0.97, 1.0, 0.9), 2.0, true)
