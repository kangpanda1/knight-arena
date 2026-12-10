extends Control
## Virtual controller: joystick kiri, tombol serang + putar kamera kanan.
## Tahan banting soal index sentuhan: di web mobile, engine bisa kirim index
## yang tidak konsisten per jari (bug iOS web), jadi peran ditentukan dari
## zona layar dan semua kontrol dilepas saat jumlah jari aktif balik ke nol.
## Di desktop tetap bisa pakai mouse (klik-tahan sisi kiri = joystick).

const JOY_R: float = 90.0
const ATK_R: float = 78.0
const CAM_R: float = 46.0
const MOUSE_IDX: int = -100

var main: Node = null
var move_vec: Vector2 = Vector2.ZERO
var attack_held: bool = false
var cam_rot: float = 0.0

var _joy_active: bool = false
var _joy_idx: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _atk_idx: int = -1
var _cam_idx: int = -1
var _fingers: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = true


func _cam_centers() -> Array[Vector2]:
	var s := size
	return [Vector2(s.x - 240.0, s.y - 275.0), Vector2(s.x - 100.0, s.y - 275.0)]


func _atk_center() -> Vector2:
	return Vector2(size.x - 135.0, size.y - 125.0)


func _in_joy_zone(p: Vector2) -> bool:
	return p.x < size.x * 0.5 and p.y > 120.0


func _release_all() -> void:
	_joy_active = false
	_joy_idx = -1
	move_vec = Vector2.ZERO
	attack_held = false
	cam_rot = 0.0
	_atk_idx = -1
	_cam_idx = -1
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_fingers = 0
		_release_all()


func _update_drag(p: Vector2) -> void:
	if not _joy_active:
		return
	var v := p - _joy_origin
	if v.length() > JOY_R:
		v = v.normalized() * JOY_R
	move_vec = v / JOY_R
	queue_redraw()


func _is_emulated(ev: InputEvent) -> bool:
	return ev.device == InputEvent.DEVICE_ID_EMULATION


func _press(p: Vector2, idx: int) -> void:
	var cc := _cam_centers()
	if p.distance_to(cc[0]) <= CAM_R + 14.0:
		cam_rot = 1.0
		_cam_idx = idx
	elif p.distance_to(cc[1]) <= CAM_R + 14.0:
		cam_rot = -1.0
		_cam_idx = idx
	elif p.distance_to(_atk_center()) <= ATK_R + 16.0:
		attack_held = true
		_atk_idx = idx
	elif _in_joy_zone(p) and not _joy_active:
		_joy_active = true
		_joy_idx = idx
		_joy_origin = p
		move_vec = Vector2.ZERO
	queue_redraw()


func _release_role(idx: int) -> void:
	if idx == _joy_idx:
		_joy_active = false
		_joy_idx = -1
		move_vec = Vector2.ZERO
	if idx == _atk_idx:
		_atk_idx = -1
		attack_held = false
	if idx == _cam_idx:
		_cam_idx = -1
		cam_rot = 0.0


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_fingers += 1
			if main != null and main.game_over:
				main._restart()
			else:
				_press(t.position, t.index)
		else:
			_fingers = maxi(0, _fingers - 1)
			if _fingers == 0:
				_release_all()
			else:
				_release_role(t.index)
				queue_redraw()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _joy_active and (sd.index == _joy_idx or sd.position.x < size.x * 0.5):
			_update_drag(sd.position)
	elif event is InputEventMouseButton:
		var b := event as InputEventMouseButton
		if b.button_index != MOUSE_BUTTON_LEFT:
			return
		if _is_emulated(b) and _fingers > 0:
			return  # jalur sentuhan asli yang lagi pegang kendali
		if b.pressed:
			if main != null and main.game_over:
				return  # tombol "Main Lagi" di HUD yang menangani mouse
			_press(b.position, MOUSE_IDX)
		else:
			_release_all()
	elif event is InputEventMouseMotion:
		var d := event as InputEventMouseMotion
		if _joy_active and (_joy_idx == MOUSE_IDX or _is_emulated(d)):
			_update_drag(d.position)


func _draw() -> void:
	if not visible:
		return
	var f := ThemeDB.fallback_font
	# joystick
	var base := _joy_origin if _joy_active else Vector2(160.0, size.y - 170.0)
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
