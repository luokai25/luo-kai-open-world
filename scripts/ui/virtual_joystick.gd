extends Control
signal vector_changed(value: Vector2)
@export var radius := 66.0
var finger_id := -1
var knob := Vector2.ZERO
var active := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(168, 168)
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


func _update_knob(point: Vector2) -> void:
	var offset := (point - size * 0.5).limit_length(radius)
	knob = offset
	var value := offset / radius
	if value.length() < 0.12:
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
	var c := size * 0.5
	var alpha := 0.20 if active else 0.12
	draw_circle(c, radius + 8.0, Color(0.025, 0.035, 0.045, 0.08))
	draw_circle(c, radius, Color(0.70, 0.78, 0.86, alpha * 0.55))
	draw_arc(c, radius, 0.0, TAU, 72, Color(0.84, 0.90, 0.96, alpha + 0.08), 1.5, true)
	draw_arc(c, radius - 9.0, 0.0, TAU, 72, Color(0.84, 0.90, 0.96, alpha * 0.38), 1.0, true)
	draw_circle(c + knob, 25.0, Color(0.80, 0.88, 0.96, 0.18 if active else 0.13))
	draw_arc(
		c + knob, 25.0, 0.0, TAU, 56, Color(0.94, 0.97, 1.0, 0.36 if active else 0.24), 1.25, true
	)
