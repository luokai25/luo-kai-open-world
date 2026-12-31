extends Control
## Unified glass action button. Signals preserve independent touch IDs for multi-touch play.
signal action_down
signal action_up
@export var caption := "ACTION"
@export var glyph := "•"
@export_range(0.2, 1.0) var opacity := 0.82
var finger_id := -1
var active := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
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
			action_down.emit()
			queue_redraw()
			accept_event()
		elif not event.pressed and event.index == finger_id:
			_release_action()
			accept_event()
	elif event is InputEventScreenDrag and event.index == finger_id:
		if not Rect2(Vector2.ZERO, size).grow(24.0).has_point(event.position):
			_release_action()
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and finger_id == -1:
			finger_id = -2
			active = true
			action_down.emit()
			queue_redraw()
		else:
			_release_action()


func _release_action() -> void:
	if finger_id == -1:
		return
	finger_id = -1
	active = false
	action_up.emit()
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y - 12.0) * 0.43
	var alpha := opacity * (1.0 if active else 0.82)
	var fill := Color(0.045, 0.065, 0.085, 0.48 * alpha)
	var rim := Color(0.82, 0.88, 0.94, 0.52 * alpha)
	if caption == "ATTACK":
		rim = Color(0.86, 0.72, 0.48, 0.72 * alpha)
	if active:
		fill = Color(0.28, 0.34, 0.40, 0.60)
	draw_circle(center + Vector2(0, 3), radius + 3, Color(0, 0, 0, 0.22 * alpha))
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 72, rim, 1.5, true)
	draw_arc(center, radius - 5.0, -2.75, -0.52, 28, Color(1, 1, 1, 0.22 * alpha), 1.0, true)
	draw_arc(center, radius - 8.0, 0.0, TAU, 72, Color(0.78, 0.85, 0.92, 0.12 * alpha), 1.0, true)
	var font := ThemeDB.fallback_font
	var glyph_size := 26 if caption == "ATTACK" else 21
	var glyph_width := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, glyph_size).x
	draw_string(
		font,
		center + Vector2(-glyph_width * 0.5, 4),
		glyph,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		glyph_size,
		Color(0.94, 0.96, 0.98, alpha)
	)
	var caption_width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	draw_string(
		font,
		Vector2(center.x - caption_width * 0.5, size.y - 2.0),
		caption,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		8,
		Color(0.78, 0.84, 0.90, 0.74 * alpha)
	)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_action()
