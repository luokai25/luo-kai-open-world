extends Control
signal action_down
signal action_up

@export var caption := "ACTION"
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
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and finger_id == -1:
			finger_id = -2
			active = true
			action_down.emit()
			queue_redraw()
			accept_event()
		elif not event.pressed and finger_id == -2:
			_release_action()
			accept_event()


func _release_action() -> void:
	finger_id = -1
	active = false
	action_up.emit()
	queue_redraw()


func _draw() -> void:
	var panel_color = Color(0.69, 0.76, 0.83, 0.94) if active else Color(0.055, 0.075, 0.095, 0.78)
	var text_color = Color(0.035, 0.045, 0.055) if active else Color(0.91, 0.94, 0.97)
	draw_rect(Rect2(Vector2.ZERO, size), panel_color, true)
	draw_rect(
		Rect2(Vector2(1, 1), size - Vector2(2, 2)), Color(0.68, 0.74, 0.80, 0.9), false, 1.5, true
	)
	draw_string(
		ThemeDB.fallback_font,
		Vector2(0, size.y * 0.59),
		caption,
		HORIZONTAL_ALIGNMENT_CENTER,
		size.x,
		13,
		text_color
	)
