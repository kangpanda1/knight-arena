extends Control
## Virtual controller layar sentuh: joystick kiri, tombol serang + putar kamera kanan.
## Muncul otomatis hanya di perangkat touchscreen; desktop tetap WASD/klik.

const JOY_R: float = 90.0
const ATK_R: float = 78.0
const CAM_R: float = 46.0

var main: Node = null
var move_vec: Vector2 = Vector2.ZERO
var attack_held: bool = false
var cam_rot: float = 0.0

var _joy_idx: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _atk_idx: int = -1
var _cam_left_idx: int = -1
var _cam_right_idx: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = DisplayServer.is_touchscreen_available()


func _cam_centers() -> Array[Vector2]:
	var s := size
	return [Vector2(s.x - 240.0, s.y - 275.0), Vector2(s.x - 100.0, s.y - 275.0)]


func _atk_center() -> Vector2:
	return Vector2(size.x - 135.0, size.y - 125.0)


func _release(idx: int) -> void:
	if idx == _joy_idx:
		_joy_idx = -1
		move_vec = Vector2.ZERO
	elif idx == _atk_idx:
		_atk_idx = -1
		attack_held = false
	elif idx == _cam_left_idx or idx == _cam_right_idx:
		_cam_left_idx = -1
		_cam_right_idx = -1
		cam_rot = 0.0


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if main != null and main.game_over:
			if t.pressed:
				main._restart()
			return
		if t.pressed:
			var p := t.position
			var cc := _cam_centers()
			if p.distance_to(cc[0]) <= CAM_R + 12.0:
				_cam_left_idx = t.index
				cam_rot = 1.0
			elif p.distance_to(cc[1]) <= CAM_R + 12.0:
				_cam_right_idx = t.index
				cam_rot = -1.0
			elif p.distance_to(_atk_center()) <= ATK_R + 14.0:
				_atk_idx = t.index
				attack_held = true
			elif p.x < size.x * 0.5 and p.y > 120.0:
				_joy_idx = t.index
				_joy_origin = p
				move_vec = Vector2.ZERO
		else:
			_release(t.index)
		queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _joy_idx:
			var v := d.position - _joy_origin
			if v.length() > JOY_R:
				v = v.normalized() * JOY_R
			move_vec = v / JOY_R
			queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var f := ThemeDB.fallback_font
	# joystick
	var base := _joy_origin if _joy_idx >= 0 else Vector2(160.0, size.y - 170.0)
	draw_circle(base, JOY_R, Color(1.0, 1.0, 1.0, 0.06))
	draw_arc(base, JOY_R, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.4), 2.0)
	draw_circle(base + move_vec * JOY_R, 34.0, Color(1.0, 1.0, 1.0, 0.3))
	# tombol serang
	var ac := _atk_center()
	var atk_col := Color(0.85, 0.25, 0.25, 0.45) if attack_held else Color(0.85, 0.25, 0.25, 0.25)
	draw_circle(ac, ATK_R, atk_col)
	draw_arc(ac, ATK_R, 0.0, TAU, 48, Color(1.0, 0.8, 0.7, 0.65), 2.5)
	draw_string(f, ac + Vector2(-ATK_R, 7.0), "SERANG", HORIZONTAL_ALIGNMENT_CENTER, ATK_R * 2.0, 22, Color(1.0, 0.95, 0.9, 0.95))
	# tombol putar kamera
	var cc := _cam_centers()
	for i in 2:
		draw_circle(cc[i], CAM_R, Color(0.2, 0.3, 0.5, 0.35))
		draw_arc(cc[i], CAM_R, 0.0, TAU, 32, Color(0.7, 0.85, 1.0, 0.55), 2.0)
		var dir := -1.0 if i == 0 else 1.0
		var c := cc[i]
		var pts := PackedVector2Array([c + Vector2(dir * 15.0, 0.0), c + Vector2(-dir * 9.0, -13.0), c + Vector2(-dir * 9.0, 13.0)])
		draw_colored_polygon(pts, Color(0.85, 0.95, 1.0, 0.9))
