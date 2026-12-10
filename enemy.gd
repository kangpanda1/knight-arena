extends CharacterBody3D
## Musuh golem gelap: kejar pemain, serang jarak dekat, HP kecil.

signal killed(enemy)

const GRAVITY: float = 20.0
const ATTACK_RANGE: float = 1.8
const ATTACK_WINDUP: float = 0.28
const ATTACK_COOLDOWN: float = 1.1

var main: Node3D
var hp: int = 3
var damage: int = 10
var speed: float = 2.8
var attack_cd: float = 0.0
var walk_phase: float = 0.0
var dead: bool = false

var body_root: Node3D
var arm_pivot: Node3D
var body_mat: StandardMaterial3D
var attack_anim: float = -1.0


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.5
	capsule.height = 1.6
	shape.shape = capsule
	shape.position.y = 0.8
	add_child(shape)
	body_root = Node3D.new()
	add_child(body_root)
	var torso := MeshInstance3D.new()
	var tc := CapsuleMesh.new()
	tc.radius = 0.46
	tc.height = 1.2
	torso.mesh = tc
	body_mat = StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.16, 0.2, 0.17)
	body_mat.metallic = 0.3
	body_mat.roughness = 0.75
	torso.material_override = body_mat
	torso.position.y = 1.0
	body_root.add_child(torso)
	var head := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.28
	hs.height = 0.56
	head.mesh = hs
	head.material_override = body_mat
	head.position.y = 1.8
	body_root.add_child(head)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var es := SphereMesh.new()
		es.radius = 0.06
		es.height = 0.12
		eye.mesh = es
		eye.material_override = _emit_mat(Color(0.2, 1.0, 0.35), 2.2)
		eye.position = Vector3(side * 0.11, 1.84, 0.25)
		body_root.add_child(eye)
	for side in [-1.0, 1.0]:
		var spike := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.26, 0.5, 0.26)
		spike.mesh = sb
		spike.material_override = body_mat
		spike.position = Vector3(side * 0.58, 1.5, 0.0)
		spike.rotation.z = side * 0.5
		body_root.add_child(spike)
	# kapak di tangan kanan
	arm_pivot = Node3D.new()
	arm_pivot.position = Vector3(0.6, 1.35, 0.0)
	arm_pivot.rotation = Vector3(-0.5, 0.0, 0.0)
	body_root.add_child(arm_pivot)
	var handle := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.07, 0.07, 1.2)
	handle.mesh = hb
	handle.material_override = _plain_mat(Color(0.3, 0.22, 0.14))
	handle.position = Vector3(0.0, 0.0, 0.7)
	arm_pivot.add_child(handle)
	var blade := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.08, 0.5, 0.45)
	blade.mesh = bb
	blade.material_override = _emit_mat(Color(0.6, 0.9, 0.7), 0.7)
	blade.position = Vector3(0.0, 0.22, 1.25)
	arm_pivot.add_child(blade)


func _physics_process(delta: float) -> void:
	if dead:
		return
	attack_cd = maxf(attack_cd - delta, 0.0)
	var chasing: bool = main.player != null and not main.game_over
	if chasing:
		var to_p: Vector3 = main.player.global_position - global_position
		to_p.y = 0.0
		var dist := to_p.length()
		if dist > ATTACK_RANGE:
			var dir := to_p / maxf(dist, 0.001)
			velocity.x = dir.x * speed
			velocity.z = dir.z * speed
			body_root.rotation.y = lerp_angle(body_root.rotation.y, atan2(dir.x, dir.z), 8.0 * delta)
			walk_phase += delta * speed
			body_root.position.y = absf(sin(walk_phase * 4.0)) * 0.08
		else:
			velocity.x = 0.0
			velocity.z = 0.0
			if attack_cd <= 0.0:
				attack_cd = ATTACK_COOLDOWN
				attack_anim = 0.0
				get_tree().create_timer(ATTACK_WINDUP).timeout.connect(_try_hit)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	velocity.y -= GRAVITY * delta
	move_and_slide()
	var pos := global_position
	var flat := Vector2(pos.x, pos.z)
	if flat.length() > main.ARENA_RADIUS - 0.8:
		flat = flat.normalized() * (main.ARENA_RADIUS - 0.8)
		global_position = Vector3(flat.x, pos.y, flat.y)
	# pisah antar musuh biar gak numpuk
	for other in main.enemies:
		if other == self or not is_instance_valid(other) or other.dead:
			continue
		var away: Vector3 = global_position - other.global_position
		away.y = 0.0
		if away.length() < 1.3 and away.length() > 0.001:
			velocity.x += away.normalized().x * 2.5
			velocity.z += away.normalized().z * 2.5
	if attack_anim >= 0.0:
		attack_anim += delta
		var t: float = clampf(attack_anim / ATTACK_WINDUP, 0.0, 1.0)
		arm_pivot.rotation.x = lerpf(-0.5, 1.2, t)
		if attack_anim > ATTACK_WINDUP + 0.25:
			attack_anim = -1.0
			arm_pivot.rotation.x = -0.5


func _try_hit() -> void:
	if dead or main.game_over or main.player == null:
		return
	var to_p: Vector3 = main.player.global_position - global_position
	to_p.y = 0.0
	if to_p.length() <= ATTACK_RANGE + 0.6:
		main.player.take_damage(damage, global_position)
		_play_slash()


func _play_slash() -> void:
	pass


func take_hit(dmg: int, dir: Vector3) -> void:
	if dead:
		return
	hp -= dmg
	body_mat.albedo_color = Color(1.0, 0.4, 0.4)
	get_tree().create_timer(0.15).timeout.connect(_unflash)
	velocity += dir * 5.0
	velocity.y = 2.0
	if hp <= 0:
		_die()


func _unflash() -> void:
	if not dead and body_mat != null:
		body_mat.albedo_color = Color(0.16, 0.2, 0.17)


func _die() -> void:
	dead = true
	main.kills_burst(global_position + Vector3(0.0, 1.0, 0.0))
	for child in get_children():
		if child is CollisionShape3D:
			child.set_deferred("disabled", true)
	call_deferred("_emit_killed")
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(body_root, "scale", Vector3(0.05, 0.05, 0.05), 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(body_root, "rotation:y", body_root.rotation.y + 3.0, 0.4)
	tw.chain().tween_interval(0.4)
	tw.chain().tween_callback(queue_free)


func _emit_killed() -> void:
	emit_signal("killed", self)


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
