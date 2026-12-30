extends Control
signal action_down
signal action_up
@export var caption := "ACTION"
@export var glyph := "•"
var finger_id := -1
var active := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and finger_id == -1:
			finger_id = event.index
			active = true
			action_down.emit()
			queue_redraw()
			accept_event()
		elif not event.pressed and event.index == finger_id:
			_release_action()
			accept_event()
	elif event is InputEventScreenDrag and event.index == finger_id:
		accept_event()


func _release_action() -> void:
	finger_id = -1
	active = false
	action_up.emit()
	queue_redraw()


func _draw() -> void:
	var circle_height := size.y - 14.0
	var center := Vector2(size.x * 0.5, circle_height * 0.5)
	var radius := minf(size.x, circle_height) * 0.5 - 3.0
	var fill := Color(0.72, 0.82, 0.92, 0.28 if active else 0.13)
	var rim := Color(0.94, 0.97, 1.0, 0.68 if active else 0.30)
	draw_circle(center, radius + 2.0, Color(0.015, 0.025, 0.035, 0.18))
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 64, rim, 1.5, true)
	draw_arc(center, radius - 5.0, 3.8, 5.6, 24, Color(1.0, 1.0, 1.0, 0.14), 1.0, true)
	var font := ThemeDB.fallback_font
	draw_string(
		font,
		center + Vector2(0, 6),
		glyph,
		HORIZONTAL_ALIGNMENT_CENTER,
		radius * 1.5,
		19 if radius > 31 else 16,
		Color(0.96, 0.98, 1.0, 0.94)
	)
	draw_string(
		font,
		Vector2(0, size.y - 2),
		caption,
		HORIZONTAL_ALIGNMENT_CENTER,
		size.x,
		9,
		Color(0.91, 0.95, 0.98, 0.68)
	)
