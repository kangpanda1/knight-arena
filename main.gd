extends Node3D
## Knight Arena 3D: brawler low-poly third-person.
## Semua model digambar kode (primitive mesh), audio disintesis runtime.

const ARENA_RADIUS: float = 16.0
const WAVE_GAP: float = 4.0
const MAX_WAVE_ENEMIES: int = 12

const PlayerScript := preload("res://player.gd")
const EnemyScript := preload("res://enemy.gd")

var player: CharacterBody3D
var cam: Camera3D
var cam_yaw: float = 0.0
var cam_shake: float = 0.0
var enemies: Array = []

var wave: int = 0
var kills: int = 0
var spawn_queue: int = 0
var spawn_timer: float = 0.0
var wave_state: int = 0
var wave_timer: float = 2.2
var game_over: bool = false

var hp_bar: ProgressBar
var wave_label: Label
var score_label: Label
var center_label: Label
var center_tween: Tween
var over_root: Control
var over_stats: Label
var touch_ctrl: Control = null
var restarting: bool = false
var sfx_players: Array = []
var sfx_swing: AudioStreamWAV
var sfx_hit: AudioStreamWAV
var sfx_hurt: AudioStreamWAV
var sfx_die: AudioStreamWAV
var sfx_wave: AudioStreamWAV
var sfx_spawn: AudioStreamWAV


func _ready() -> void:
	_build_environment()
	_build_arena()
	_build_audio()
	_build_player()
	_build_hud()
	_show_center("Bertahan selama bisa!")


func _process(delta: float) -> void:
	if player == null:
		return
	_update_camera(delta)
	if not game_over:
		_update_waves(delta)


func _unhandled_input(event: InputEvent) -> void:
	if game_over and event is InputEventKey and event.pressed and event.keycode == KEY_R:
		get_tree().reload_current_scene()


func _update_camera(delta: float) -> void:
	if Input.is_key_pressed(KEY_Q):
		cam_yaw += 2.4 * delta
	if Input.is_key_pressed(KEY_E):
		cam_yaw -= 2.4 * delta
	if touch_ctrl != null and touch_ctrl.cam_rot != 0.0:
		cam_yaw += 2.4 * delta * touch_ctrl.cam_rot
	var target: Vector3 = player.global_position + Vector3(0.0, 1.3, 0.0)
	var desired: Vector3 = target + Vector3(sin(cam_yaw) * 7.5, 4.3, cos(cam_yaw) * 7.5)
	if cam_shake > 0.0:
		desired += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * cam_shake
		cam_shake = maxf(cam_shake - delta * 1.2, 0.0)
	cam.global_position = cam.global_position.lerp(desired, 1.0 - pow(0.0001, delta))
	cam.look_at(target)


func _update_waves(delta: float) -> void:
	match wave_state:
		0:
			wave_timer -= delta
			if wave_timer <= 0.0:
				_start_wave()
		1:
			if spawn_queue > 0:
				spawn_timer -= delta
				if spawn_timer <= 0.0:
					_spawn_enemy()
					spawn_timer = 0.65
			elif enemies.is_empty():
				wave_state = 2
				wave_timer = WAVE_GAP
				_show_center("GELOMBANG %d AMAN! Siap-siap..." % wave)
		2:
			wave_timer -= delta
			if wave_timer <= 0.0:
				_start_wave()


func _start_wave() -> void:
	wave += 1
	wave_state = 1
	spawn_queue = mini(1 + wave * 2, MAX_WAVE_ENEMIES)
	spawn_timer = 0.3
	_show_center("GELOMBANG %d" % wave)
	_play_sfx(sfx_wave, -6.0, 1.0)
	_update_labels()


func _spawn_enemy() -> void:
	spawn_queue -= 1
	var angle: float = randf() * TAU
	var spawn_pos: Vector3 = Vector3(sin(angle) * (ARENA_RADIUS - 2.0), 0.9, cos(angle) * (ARENA_RADIUS - 2.0))
	for i in 12:
		angle = randf() * TAU
		spawn_pos = Vector3(sin(angle) * (ARENA_RADIUS - 2.0), 0.9, cos(angle) * (ARENA_RADIUS - 2.0))
		if spawn_pos.distance_to(player.global_position) > 7.0:
			break
	var enemy = CharacterBody3D.new()
	enemy.set_script(EnemyScript)
	enemy.main = self
	enemy.collision_layer = 2
	enemy.collision_mask = 1 | 2 | 4
	enemy.position = spawn_pos
	enemy.hp = 3 + int(wave / 2.0)
	enemy.damage = 8 + wave * 2
	enemy.speed = minf(2.7 + wave * 0.12, 4.0)
	enemy.killed.connect(_on_enemy_killed)
	add_child(enemy)
	enemies.append(enemy)
	_spawn_flash(spawn_pos)
	_play_sfx(sfx_spawn, -9.0, randf_range(0.9, 1.15))


func _spawn_flash(pos: Vector3) -> void:
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.8
	cyl.height = 6.0
	cyl.radial_segments = 12
	beam.mesh = cyl
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.3, 1.0, 0.85, 0.4)
	m.emission_enabled = true
	m.emission = Color(0.3, 1.0, 0.85)
	m.emission_energy_multiplier = 2.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.material_override = m
	beam.position = Vector3(pos.x, 3.0, pos.z)
	add_child(beam)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.7)
	tw.tween_property(beam, "scale", Vector3(0.15, 0.02, 0.15), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(beam.queue_free)


func _on_enemy_killed(enemy) -> void:
	kills += 1
	enemies.erase(enemy)
	_play_sfx(sfx_die, -4.0, randf_range(0.85, 1.1))
	_update_labels()


func _on_player_health_changed(hp: int, max_hp: int) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = hp


func _on_player_died() -> void:
	game_over = true
	cam_shake = 0.5
	over_root.visible = true
	over_stats.text = "Tumbang di gelombang %d\nMusuh dikalahkan: %d\n\nTekan R atau tombol di bawah buat main lagi" % [wave, kills]


func _restart() -> void:
	if restarting:
		return
	restarting = true
	get_tree().reload_current_scene()


func _show_center(text: String) -> void:
	center_label.text = text
	if center_tween != null and center_tween.is_valid():
		center_tween.kill()
	center_label.modulate.a = 1.0
	center_tween = create_tween()
	center_tween.tween_interval(1.4)
	center_tween.tween_property(center_label, "modulate:a", 0.0, 0.8)


func _update_labels() -> void:
	wave_label.text = "GELOMBANG %d" % wave
	score_label.text = "Skor: %d" % kills


func _play_sfx(stream: AudioStreamWAV, db: float, pitch: float) -> void:
	var chosen: AudioStreamPlayer = null
	for p in sfx_players:
		if not p.playing:
			chosen = p
			break
	if chosen == null:
		chosen = sfx_players[0]
	chosen.stream = stream
	chosen.volume_db = db
	chosen.pitch_scale = pitch
	chosen.play()


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.025, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.45, 0.62)
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.07, 0.15)
	env.fog_density = 0.015
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.65, 0.72, 1.0)
	sun.light_energy = 0.4
	sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)


func _build_arena() -> void:
	# lantai luar gelap
	var outer := MeshInstance3D.new()
	var oc := CylinderMesh.new()
	oc.top_radius = 60.0
	oc.bottom_radius = 60.0
	oc.height = 0.4
	oc.radial_segments = 32
	outer.mesh = oc
	outer.material_override = _mat(Color(0.03, 0.035, 0.05), Color.BLACK, false, 0.0, 0.9)
	outer.position.y = -0.42
	add_child(outer)
	# lantai arena
	var floor_node := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = ARENA_RADIUS
	cyl.bottom_radius = ARENA_RADIUS
	cyl.height = 0.6
	cyl.radial_segments = 48
	floor_node.mesh = cyl
	floor_node.material_override = _mat(Color(0.1, 0.11, 0.16), Color.BLACK, false, 0.2, 0.85)
	floor_node.position.y = -0.3
	add_child(floor_node)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 4
	floor_body.collision_mask = 0
	var floor_shape := CollisionShape3D.new()
	var fshape := CylinderShape3D.new()
	fshape.radius = ARENA_RADIUS
	fshape.height = 0.6
	floor_shape.shape = fshape
	floor_shape.position.y = -0.3
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	# cincin glow tengah + pusat
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 3.9
	torus.outer_radius = 4.25
	ring.mesh = torus
	ring.material_override = _mat(Color(0.1, 0.4, 0.45), Color(0.2, 0.9, 0.95), true, 0.0, 0.4)
	ring.position.y = 0.03
	add_child(ring)
	var core := MeshInstance3D.new()
	var core_torus := TorusMesh.new()
	core_torus.inner_radius = 1.1
	core_torus.outer_radius = 1.4
	core.mesh = core_torus
	core.material_override = _mat(Color(0.35, 0.1, 0.1), Color(1.0, 0.25, 0.2), true, 0.0, 0.4)
	core.position.y = 0.03
	add_child(core)
	# pilar + obor
	for i in 8:
		var ang: float = TAU * float(i) / 8.0
		var px: float = sin(ang) * (ARENA_RADIUS - 0.9)
		var pz: float = cos(ang) * (ARENA_RADIUS - 0.9)
		var pillar := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.55
		pc.bottom_radius = 0.8
		pc.height = 4.6
		pc.radial_segments = 10
		pillar.mesh = pc
		pillar.material_override = _mat(Color(0.13, 0.14, 0.2), Color.BLACK, false, 0.3, 0.7)
		pillar.position = Vector3(px, 2.3, pz)
		add_child(pillar)
		var band := MeshInstance3D.new()
		var band_box := BoxMesh.new()
		band_box.size = Vector3(1.25, 0.25, 1.25)
		band.mesh = band_box
		band.material_override = _mat(Color(0.5, 0.2, 0.05), Color(1.0, 0.45, 0.1), true, 0.0, 0.4)
		band.position = Vector3(px, 4.6, pz)
		add_child(band)
		var torch := OmniLight3D.new()
		torch.light_color = Color(1.0, 0.55, 0.25)
		torch.light_energy = 2.2
		torch.omni_range = 10.0
		torch.position = Vector3(px, 4.9, pz)
		add_child(torch)
	# beberapa krat sampul
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 5:
		var ang2: float = rng.randf() * TAU
		var rad: float = 5.0 + rng.randf() * 8.0
		var bx: float = sin(ang2) * rad
		var bz: float = cos(ang2) * rad
		var crate := MeshInstance3D.new()
		var cm := BoxMesh.new()
		var s: float = rng.randf_range(0.9, 1.5)
		cm.size = Vector3(s, s, s)
		crate.mesh = cm
		crate.material_override = _mat(Color(0.2, 0.16, 0.12), Color.BLACK, false, 0.0, 0.9)
		crate.position = Vector3(bx, s * 0.5, bz)
		crate.rotation.y = rng.randf() * TAU
		add_child(crate)
		var cb := StaticBody3D.new()
		cb.collision_layer = 4
		cb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(s, s, s)
		cs.shape = bs
		cs.position.y = s * 0.5
		cb.add_child(cs)
		cb.position = crate.position
		cb.rotation.y = crate.rotation.y
		add_child(cb)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.main = self
	player.collision_layer = 1
	player.collision_mask = 2 | 4
	player.position = Vector3(0.0, 0.9, 3.0)
	player.health_changed.connect(_on_player_health_changed)
	player.died.connect(_on_player_died)
	add_child(player)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.position = player.position + Vector3(0.0, 4.3, 7.5)
	add_child(cam)
	cam.make_current()


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	hp_bar = ProgressBar.new()
	hp_bar.min_value = 0
	hp_bar.max_value = 100
	hp_bar.value = 100
	hp_bar.show_percentage = false
	hp_bar.position = Vector2(24, 20)
	hp_bar.size = Vector2(300, 22)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.08, 0.1, 0.85)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.2, 0.25)
	fill.set_corner_radius_all(4)
	hp_bar.add_theme_stylebox_override("background", bg)
	hp_bar.add_theme_stylebox_override("fill", fill)
	canvas.add_child(hp_bar)
	wave_label = _make_label("GELOMBANG 1", 26, Color(1, 0.95, 0.85))
	wave_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	wave_label.offset_top = 18
	canvas.add_child(wave_label)
	score_label = _make_label("Skor: 0", 26, Color(0.85, 0.95, 1.0))
	score_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	score_label.offset_top = 18
	canvas.add_child(score_label)
	center_label = _make_label("", 52, Color(1, 0.9, 0.4))
	center_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	canvas.add_child(center_label)
	var touch_script := preload("res://touch_controls.gd")
	touch_ctrl = touch_script.new()
	touch_ctrl.main = self
	canvas.add_child(touch_ctrl)
	var hint_text := "WASD gerak | Q/E putar kamera | klik/spasi serang"
	if touch_ctrl.visible:
		hint_text = "kiri: joystick | kanan: SERANG & putar kamera"
	var hint := _make_label(hint_text, 18, Color(0.75, 0.8, 0.9))
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 20)
	hint.offset_bottom = -14
	canvas.add_child(hint)
	# layar game over
	over_root = CenterContainer.new()
	over_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over_root.visible = false
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	var title := _make_label("KAU GUGUR", 64, Color(1, 0.35, 0.3))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_stats = _make_label("", 26, Color(0.9, 0.9, 0.95))
	over_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var btn := Button.new()
	btn.text = "Main Lagi (R)"
	btn.custom_minimum_size = Vector2(220, 48)
	btn.pressed.connect(_restart)
	var btn_center := CenterContainer.new()
	btn_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_center.add_child(btn)
	vbox.add_child(title)
	vbox.add_child(over_stats)
	vbox.add_child(btn_center)
	over_root.add_child(vbox)
	canvas.add_child(over_root)


func _make_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = 8
	ls.outline_color = Color(0.0, 0.0, 0.0, 0.85)
	l.label_settings = ls
	l.text = text
	return l


func _build_audio() -> void:
	sfx_swing = _synth_noise(0.16, 22.0)
	sfx_hit = _synth_tone(200.0, 0.1, "square", 26.0)
	sfx_hurt = _synth_tone(110.0, 0.22, "saw", 14.0)
	sfx_die = _synth_tone(90.0, 0.35, "saw", 10.0)
	sfx_wave = _synth_tone(330.0, 0.4, "tri", 8.0)
	sfx_spawn = _synth_tone(440.0, 0.25, "sine", 12.0)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx_players.append(p)


func _synth_tone(freq: float, dur: float, kind: String, decay: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase: float = 0.0
	for i in n:
		var t := float(i) / float(rate)
		var amp := exp(-t * decay)
		phase += freq / float(rate)
		var s: float = 0.0
		match kind:
			"square":
				s = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			"saw":
				s = 2.0 * fmod(phase, 1.0) - 1.0
			"tri":
				s = 2.0 * abs(fmod(phase, 1.0) * 2.0 - 1.0) - 1.0
			_:
				s = sin(phase * TAU)
		var v := int(clampf(s * amp, -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, v)
	return _wav_from(data)


func _synth_noise(dur: float, decay: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in n:
		var t := float(i) / float(rate)
		var amp := exp(-t * decay)
		var v := int(clampf(rng.randf_range(-1.0, 1.0) * amp, -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, v)
	return _wav_from(data)


func _wav_from(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.stereo = false
	wav.data = data
	return wav


func _mat(color: Color, emit_color: Color = Color.BLACK, emit: bool = false, metallic: float = 0.35, rough: float = 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	if emit:
		m.emission_enabled = true
		m.emission = emit_color
		m.emission_energy_multiplier = 1.6
	return m


func kills_burst(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 26
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 80.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0.0, -12.0, 0.0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.0
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 0.12)
	p.mesh = bm
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.4, 1.0, 0.6)
	pm.emission_enabled = true
	pm.emission = Color(0.4, 1.0, 0.6)
	pm.emission_energy_multiplier = 2.0
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = pm
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)
