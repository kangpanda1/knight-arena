extends CharacterBody3D
## Knight pemain: WASD gerak relatif kamera, klik/spasi serang.

signal health_changed(hp: int, max_hp: int)
signal died

const SPEED: float = 5.4
const ACCEL: float = 16.0
const GRAVITY: float = 20.0
const SWING_DURATION: float = 0.38
const SWING_HIT_FROM: float = 0.26
const SWING_HIT_TO: float = 0.62
const SWING_RANGE: float = 2.7
const SWING_ARC_COS: float = 0.42
const SWORD_DAMAGE: int = 1
const MAX_HP: int = 100

var main: Node3D
var hp: int = MAX_HP
var swing_t: float = -1.0
var swing_hit_done: bool = false
var was_attack: bool = false
var walk_phase: float = 0.0
var invuln_t: float = 0.0
var touch_ctrl: Control = null

var body_root: Node3D
var sword_pivot: Node3D
var torso_mat: StandardMaterial3D
var head_mat: StandardMaterial3D
var plume_mat: StandardMaterial3D


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.7
	shape.shape = capsule
	shape.position.y = 0.85
	add_child(shape)
	body_root = Node3D.new()
	add_child(body_root)
	# torso zirah
	var torso := MeshInstance3D.new()
	var tc := CapsuleMesh.new()
	tc.radius = 0.42
	tc.height = 1.15
	torso.mesh = tc
	torso_mat = StandardMaterial3D.new()
	torso_mat.albedo_color = Color(0.35, 0.4, 0.52)
	torso_mat.metallic = 0.75
	torso_mat.roughness = 0.35
	torso.material_override = torso_mat
	torso.position.y = 1.0
	body_root.add_child(torso)
	# kepala + helm visor
	var head := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.26
	hs.height = 0.52
	head.mesh = hs
	head_mat = StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.25, 0.28, 0.36)
	head_mat.metallic = 0.8
	head_mat.roughness = 0.3
	head.material_override = head_mat
	head.position.y = 1.78
	body_root.add_child(head)
	var visor := MeshInstance3D.new()
	var vb := BoxMesh.new()
	vb.size = Vector3(0.34, 0.07, 0.06)
	visor.mesh = vb
	visor.material_override = _emit_mat(Color(1.0, 0.25, 0.2))
	visor.position = Vector3(0.0, 1.8, 0.24)
	body_root.add_child(visor)
	# bulu helm
	var plume := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.06, 0.3, 0.4)
	plume.mesh = pb
	plume_mat = StandardMaterial3D.new()
	plume_mat.albedo_color = Color(0.7, 0.15, 0.18)
	plume_mat.roughness = 0.9
	plume.material_override = plume_mat
	plume.position = Vector3(0.0, 2.06, -0.08)
	body_root.add_child(plume)
	# bahu
	for side in [-1.0, 1.0]:
		var sh := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.3, 0.24, 0.42)
		sh.mesh = sb
		sh.material_override = torso_mat
		sh.position = Vector3(side * 0.52, 1.42, 0.0)
		body_root.add_child(sh)
	# pedang
	sword_pivot = Node3D.new()
	sword_pivot.position = Vector3(0.58, 1.35, 0.0)
	sword_pivot.rotation = Vector3(-0.45, 0.0, 0.0)
	body_root.add_child(sword_pivot)
	var blade := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.07, 0.05, 1.5)
	blade.mesh = bb
	blade.material_override = _emit_mat(Color(0.75, 0.85, 1.0), 0.5)
	blade.position = Vector3(0.0, 0.0, 0.95)
	sword_pivot.add_child(blade)
	var guard := MeshInstance3D.new()
	var gb := BoxMesh.new()
	gb.size = Vector3(0.34, 0.08, 0.09)
	guard.mesh = gb
	guard.material_override = _emit_mat(Color(1.0, 0.75, 0.2), 0.8)
	guard.position = Vector3(0.0, 0.0, 0.16)
	sword_pivot.add_child(guard)
	var grip := MeshInstance3D.new()
	var grb := BoxMesh.new()
	grb.size = Vector3(0.06, 0.06, 0.3)
	grip.mesh = grb
	grip.material_override = _plain_mat(Color(0.25, 0.18, 0.12))
	grip.position = Vector3(0.0, 0.0, -0.05)
	sword_pivot.add_child(grip)
	# jubah
	var cape := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(0.62, 1.05, 0.06)
	cape.mesh = cb
	cape.material_override = plume_mat
	cape.position = Vector3(0.0, 1.05, -0.38)
	cape.rotation.x = 0.08
	body_root.add_child(cape)


func _physics_process(delta: float) -> void:
	if touch_ctrl == null and main.touch_ctrl != null:
		touch_ctrl = main.touch_ctrl
	if main.game_over:
		velocity.x = move_toward(velocity.x, 0.0, ACCEL * delta)
		velocity.z = move_toward(velocity.z, 0.0, ACCEL * delta)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	invuln_t = maxf(invuln_t - delta, 0.0)
	var touch_atk: bool = touch_ctrl != null and touch_ctrl.attack_held
	var attack_now: bool = touch_atk or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE)
	if attack_now and not was_attack and swing_t < 0.0:
		swing_t = 0.0
		swing_hit_done = false
		main._play_sfx(main.sfx_swing, -8.0, randf_range(0.9, 1.1))
	was_attack = attack_now
	if swing_t >= 0.0:
		swing_t += delta
		var t: float = clampf(swing_t / SWING_DURATION, 0.0, 1.0)
		sword_pivot.rotation.x = lerpf(-2.3, 1.1, t)
		sword_pivot.rotation.y = lerpf(0.55, -0.55, t)
		if t >= SWING_HIT_FROM and t <= SWING_HIT_TO and not swing_hit_done:
			swing_hit_done = true
			_do_swing_hit()
		if swing_t >= SWING_DURATION:
			swing_t = -1.0
			sword_pivot.rotation = Vector3(-0.45, 0.0, 0.0)
	var in_x := float(int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A)))
	var in_y := float(int(Input.is_key_pressed(KEY_W)) - int(Input.is_key_pressed(KEY_S)))
	if touch_ctrl != null and touch_ctrl.move_vec.length() > 0.08:
		in_x = touch_ctrl.move_vec.x
		in_y = -touch_ctrl.move_vec.y
	var fwd := Vector3(-sin(main.cam_yaw), 0.0, -cos(main.cam_yaw))
	var right := Vector3(cos(main.cam_yaw), 0.0, -sin(main.cam_yaw))
	var wish := fwd * float(in_y) + right * float(in_x)
	if wish.length() > 1.0:
		wish = wish.normalized()
	velocity.x = move_toward(velocity.x, wish.x * SPEED, ACCEL * delta)
	velocity.z = move_toward(velocity.z, wish.z * SPEED, ACCEL * delta)
	velocity.y -= GRAVITY * delta
	move_and_slide()
	var pos := global_position
	var flat := Vector2(pos.x, pos.z)
	if flat.length() > main.ARENA_RADIUS - 0.9:
		flat = flat.normalized() * (main.ARENA_RADIUS - 0.9)
		global_position = Vector3(flat.x, pos.y, flat.y)
	if wish.length() > 0.1:
		body_root.rotation.y = lerp_angle(body_root.rotation.y, atan2(wish.x, wish.z), 12.0 * delta)
	walk_phase += delta * velocity.length()
	body_root.position.y = absf(sin(walk_phase * 3.0)) * 0.07
	if invuln_t > 0.0:
		body_root.visible = fmod(invuln_t, 0.16) > 0.08
	else:
		body_root.visible = true


func _do_swing_hit() -> void:
	var forward := Vector3(sin(body_root.rotation.y), 0.0, cos(body_root.rotation.y))
	var hit_any: bool = false
	for e in main.enemies.duplicate():
		if not is_instance_valid(e) or e.dead:
			continue
		var to_e: Vector3 = e.global_position - global_position
		to_e.y = 0.0
		if to_e.length() <= SWING_RANGE and forward.dot(to_e.normalized()) >= SWING_ARC_COS:
			e.take_hit(SWORD_DAMAGE, to_e.normalized())
			hit_any = true
	if hit_any:
		main._play_sfx(main.sfx_hit, -3.0, randf_range(0.95, 1.1))


func take_damage(amount: int, from_pos: Vector3) -> void:
	if invuln_t > 0.0 or hp <= 0:
		return
	hp = maxi(hp - amount, 0)
	invuln_t = 0.7
	main.cam_shake = 0.35
	main._play_sfx(main.sfx_hurt, -4.0, randf_range(0.9, 1.05))
	var push := global_position - from_pos
	push.y = 0.0
	if push.length() > 0.01:
		velocity += push.normalized() * 6.0
	torso_mat.albedo_color = Color(1.0, 0.35, 0.35)
	get_tree().create_timer(0.18).timeout.connect(_unflash)
	emit_signal("health_changed", hp, MAX_HP)
	if hp <= 0:
		var tw := create_tween()
		tw.tween_property(body_root, "rotation:x", -PI / 2.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(body_root, "position:y", 0.15, 0.6)
		emit_signal("died")


func _unflash() -> void:
	torso_mat.albedo_color = Color(0.35, 0.4, 0.52)


func _plain_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	return m


func _emit_mat(color: Color, energy: float = 1.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m
