class_name Enemy
extends CharacterBody3D
## A failed droid experiment left on the dump world. A melee enemy with a
## readable attack pattern:
## it notices you, walks over, winds up (glowing orange as a warning),
## then lunges. Dodge right as it lunges for a perfect dodge.
##
## Pick a preset with `kind`, or set kind to "custom" and tune the values yourself.

signal defeated(enemy: Enemy)

## "crawler" = small and quick, "junker" = big, slow and hard to stagger.
@export_enum("crawler", "junker", "custom") var kind := "crawler"
@export var enemy_name := "Scrap Crawler"
@export var max_health := 40.0
@export var move_speed := 4.5
@export var attack_damage := 12.0
@export var attack_range := 1.7
@export var lunge_speed := 9.0
@export var windup_time := 0.6
@export var attack_time := 0.25
@export var recover_time := 0.8
@export var aggro_range := 15.0
## How much hit "force" it takes to interrupt this enemy. 0 = any hit staggers it.
@export var poise := 0.0
@export var size := 1.0
@export var respawn_time := 25.0

enum State { IDLE, CHASE, WINDUP, ATTACK, RECOVER, STAGGER, DEAD }

const GRAVITY := 24.0

var state: State = State.IDLE
var health := 40.0
var radius := 0.6
var lock_height := 1.2
var home := Vector3.ZERO

var _state_time := 0.0
var _wander_target := Vector3.ZERO
var _wander_wait := 0.0
var _knockback := Vector3.ZERO
var _attack_checked := false
var _model: Node3D
var _bar: MeshInstance3D
var _bar_mat: ShaderMaterial
var _label: Label3D
var _player: Player


func _ready() -> void:
	add_to_group("enemies")
	_apply_preset()
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	health = max_health
	home = global_position
	_wander_target = home
	radius = 0.6 * size
	lock_height = 1.6 * size

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55 * size
	cap.height = 1.5 * size
	col.shape = cap
	col.position.y = 0.75 * size
	add_child(col)

	if has_node("Model"):
		_model = get_node("Model")
	else:
		_build_placeholder_model()
	_build_health_bar()


func is_alive() -> bool:
	return state != State.DEAD


func _apply_preset() -> void:
	match kind:
		"crawler":
			enemy_name = "Scrap Crawler"
			max_health = 40.0
			move_speed = 4.5
			attack_damage = 12.0
			attack_range = 1.7
			lunge_speed = 9.0
			windup_time = 0.55
			recover_time = 0.8
			poise = 0.0
			size = 1.0
		"junker":
			enemy_name = "Junker Mk-II"
			max_health = 130.0
			move_speed = 3.0
			attack_damage = 25.0
			attack_range = 2.8
			lunge_speed = 6.0
			windup_time = 0.9
			attack_time = 0.3
			recover_time = 1.2
			poise = 45.0
			size = 1.7


func _physics_process(raw_delta: float) -> void:
	# During Focus Time the world (and enemies) slow down.
	var ts := GameState.world_time_scale
	var delta := raw_delta * ts
	_state_time += delta
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Player

	match state:
		State.IDLE: _state_idle(delta)
		State.CHASE: _state_chase(delta)
		State.WINDUP: _state_windup(delta)
		State.ATTACK: _state_attack(delta)
		State.RECOVER: _state_recover(delta)
		State.STAGGER: _state_stagger(delta)
		State.DEAD: return

	velocity.y -= GRAVITY * delta
	var kb := _knockback
	velocity += kb
	velocity *= ts
	move_and_slide()
	velocity /= maxf(ts, 0.001)
	velocity -= kb
	_knockback = _knockback.move_toward(Vector3.ZERO, 40.0 * delta)
	_update_bar()


func _set_state(s: State) -> void:
	state = s
	_state_time = 0.0


func _to_player() -> Vector3:
	var d := _player.global_position - global_position
	d.y = 0.0
	return d


func _player_targetable() -> bool:
	return _player != null and _player.state != Player.State.DEAD


func _face(dir: Vector3, delta: float, speed: float = 8.0) -> void:
	if dir.length_squared() < 0.0001:
		return
	_model.rotation.y = lerp_angle(_model.rotation.y, atan2(-dir.x, -dir.z), clampf(speed * delta, 0.0, 1.0))


func _move(dir: Vector3, speed: float, delta: float) -> void:
	var target := dir.normalized() * speed if dir.length() > 0.01 else Vector3.ZERO
	var horiz := Vector3(velocity.x, 0, velocity.z).move_toward(target, 30.0 * delta)
	velocity.x = horiz.x
	velocity.z = horiz.z


func _state_idle(delta: float) -> void:
	_wander_wait -= delta
	var to := _wander_target - global_position
	to.y = 0.0
	if to.length() < 0.8 or _wander_wait < -6.0:
		_move(Vector3.ZERO, 0.0, delta)
		if _wander_wait <= 0.0:
			_wander_wait = randf_range(2.0, 4.0)
			_wander_target = home + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
	else:
		_move(to, move_speed * 0.35, delta)
		_face(to, delta, 4.0)
	_animate_walk(delta)
	if _player_targetable() and _to_player().length() < aggro_range:
		_set_state(State.CHASE)


func _state_chase(delta: float) -> void:
	if not _player_targetable():
		_set_state(State.IDLE)
		return
	var to := _to_player()
	var dist := to.length()
	if dist > aggro_range * 1.6 or global_position.distance_to(home) > 45.0:
		_wander_target = home
		_set_state(State.IDLE)
		return
	_face(to, delta)
	if dist <= attack_range + 0.4:
		_move(Vector3.ZERO, 0.0, delta)
		if _state_time > 0.3:
			_set_state(State.WINDUP)
	else:
		_move(to, move_speed, delta)
	_animate_walk(delta)


func _state_windup(delta: float) -> void:
	_move(Vector3.ZERO, 0.0, delta)
	_face(_to_player(), delta, 6.0)
	# Telegraph: rear back and glow orange.
	var t := clampf(_state_time / windup_time, 0.0, 1.0)
	_model.rotation.x = lerpf(0.0, 0.35, t)
	Toon.set_flash(_model, t * 0.6, Color(1.0, 0.55, 0.1))
	if _state_time >= windup_time:
		Toon.set_flash(_model, 0.0)
		_attack_checked = false
		_set_state(State.ATTACK)


func _state_attack(delta: float) -> void:
	var fwd := -_model.global_basis.z
	_model.rotation.x = lerpf(_model.rotation.x, -0.4, 20.0 * delta)
	velocity.x = fwd.x * lunge_speed
	velocity.z = fwd.z * lunge_speed
	if not _attack_checked and _state_time >= attack_time * 0.5:
		_attack_checked = true
		_try_hit_player(fwd)
	if _state_time >= attack_time:
		_set_state(State.RECOVER)


func _try_hit_player(fwd: Vector3) -> void:
	if not _player_targetable():
		return
	var to := _to_player()
	var dist := to.length()
	# Close call while the player is dodging = perfect dodge.
	if dist <= attack_range + 2.5 and _player.try_perfect_dodge():
		return
	if dist <= attack_range + 0.6 and (dist < 0.6 or rad_to_deg(fwd.angle_to(to)) < 75.0):
		_player.take_hit(attack_damage, to.normalized() * 6.0)


func _state_recover(delta: float) -> void:
	_move(Vector3.ZERO, 0.0, delta)
	_model.rotation.x = lerpf(_model.rotation.x, 0.0, 6.0 * delta)
	if _state_time >= recover_time:
		_set_state(State.CHASE)


func _state_stagger(delta: float) -> void:
	_move(Vector3.ZERO, 0.0, delta)
	_model.rotation.x = lerpf(_model.rotation.x, 0.0, 6.0 * delta)
	if _state_time >= 0.5:
		_set_state(State.CHASE)


## Called by the player's attacks.
func take_hit(damage: float, push: Vector3, force: float) -> void:
	if state == State.DEAD:
		return
	health -= damage
	_show_damage_number(damage)
	Toon.set_flash(_model, 1.0, Color.WHITE)
	get_tree().create_timer(0.08, true, false, true).timeout.connect(_clear_flash)
	if health <= 0.0:
		_die()
		return
	if force >= poise:
		_knockback = push / (1.0 + poise * 0.02)
		_set_state(State.STAGGER)
		Toon.set_flash(_model, 0.0)
		_model.rotation.x = -0.3
	elif state == State.IDLE:
		_set_state(State.CHASE)


func _clear_flash() -> void:
	if state != State.WINDUP:
		Toon.set_flash(_model, 0.0)


func _die() -> void:
	_set_state(State.DEAD)
	defeated.emit(self)
	collision_layer = 0
	_bar.visible = false
	_label.visible = false
	var tw := create_tween()
	tw.tween_property(_model, "scale", Vector3(1.3, 0.2, 1.3), 0.15)
	tw.tween_property(_model, "scale", Vector3.ZERO, 0.25)
	tw.tween_callback(_spawn_puff)
	tw.tween_interval(respawn_time)
	tw.tween_callback(_respawn)


func _respawn() -> void:
	global_position = home + Vector3.UP * 0.5
	velocity = Vector3.ZERO
	health = max_health
	collision_layer = 4
	_model.scale = Vector3.ONE
	_model.rotation = Vector3.ZERO
	_set_state(State.IDLE)


func _spawn_puff() -> void:
	for k in 6:
		var p := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.25 * size
		s.height = 0.5 * size
		p.mesh = s
		p.material_override = Toon.material(Color(0.85, 0.82, 0.95), 0.0)
		get_parent().add_child(p)
		p.global_position = global_position + Vector3.UP * 0.6 * size
		var dir := Vector3(randf_range(-1, 1), randf_range(0.3, 1.2), randf_range(-1, 1)).normalized()
		var tw := p.create_tween().set_parallel()
		tw.tween_property(p, "global_position", p.global_position + dir * 1.5 * size, 0.5)
		tw.tween_property(p, "scale", Vector3.ZERO, 0.5)
		tw.chain().tween_callback(p.queue_free)


func _show_damage_number(amount: float) -> void:
	var l := Label3D.new()
	l.text = str(roundi(amount))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 56
	l.outline_size = 12
	l.modulate = Color(1.0, 0.95, 0.7)
	get_parent().add_child(l)
	l.global_position = global_position + Vector3(randf_range(-0.3, 0.3), lock_height + 0.3, 0)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "global_position:y", l.global_position.y + 1.0, 0.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.chain().tween_callback(l.queue_free)


func _animate_walk(delta: float) -> void:
	var speed := Vector3(velocity.x, 0, velocity.z).length()
	var t := Time.get_ticks_msec() * 0.001
	_model.position.y = absf(sin(t * 10.0)) * 0.1 * minf(speed / 4.0, 1.0)
	_model.rotation.x = lerpf(_model.rotation.x, 0.0, 6.0 * delta)


func _build_health_bar() -> void:
	_bar = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.2, 0.14)
	_bar.mesh = q
	_bar_mat = ShaderMaterial.new()
	_bar_mat.shader = preload("res://shaders/health_bar.gdshader")
	_bar.material_override = _bar_mat
	_bar.position.y = lock_height + 0.35
	_bar.visible = false
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bar)
	_label = Label3D.new()
	_label.text = enemy_name
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 28
	_label.outline_size = 8
	_label.position.y = lock_height + 0.6
	_label.visible = false
	add_child(_label)


func _update_bar() -> void:
	var locked := _player != null and _player.lock_target == self
	var show := (health < max_health or locked) and state != State.DEAD
	_bar.visible = show
	_label.visible = show
	_bar_mat.set_shader_parameter("fill", clampf(health / max_health, 0.0, 1.0))


func _build_placeholder_model() -> void:
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)
	var s := size
	var eye_glow := Color(1.0, 0.25, 0.15)
	if kind == "junker":
		# Big rusty hauler droid with a visor and a crusher arm.
		var metal := Color(0.62, 0.42, 0.30)
		var steel := Color(0.48, 0.50, 0.56)
		var dark := Color(0.20, 0.20, 0.24)
		Toon.shape(_model, "box", Vector3(1.1, 0.9, 0.8) * s, metal, Vector3(0, 0.95, 0) * s, 0.04)
		Toon.shape(_model, "box", Vector3(1.2, 0.18, 0.9) * s, dark, Vector3(0, 0.45, 0) * s, 0.04)
		Toon.shape(_model, "box", Vector3(0.6, 0.45, 0.55) * s, steel, Vector3(0, 1.62, -0.05) * s, 0.04)
		var visor := Toon.shape(_model, "box", Vector3(0.5, 0.1, 0.05) * s, eye_glow, Vector3(0, 1.66, -0.34) * s, 0.0)
		(visor.material_override as ShaderMaterial).set_shader_parameter("glow_color", eye_glow * 1.5)
		Toon.shape(_model, "cylinder", Vector3(0.05, 0.4, 0.05) * s, dark, Vector3(0.2, 2.0, 0) * s, 0.0)
		Toon.shape(_model, "box", Vector3(0.35, 0.5, 0.45) * s, dark, Vector3(-0.32, 0.22, 0) * s, 0.04)
		Toon.shape(_model, "box", Vector3(0.35, 0.5, 0.45) * s, dark, Vector3(0.32, 0.22, 0) * s, 0.04)
		Toon.shape(_model, "sphere", Vector3(0.35, 0.35, 0) * s, steel, Vector3(-0.72, 1.25, 0) * s, 0.03)
		Toon.shape(_model, "sphere", Vector3(0.35, 0.35, 0) * s, steel, Vector3(0.72, 1.25, 0) * s, 0.03)
		Toon.shape(_model, "box", Vector3(0.22, 0.8, 0.22) * s, steel, Vector3(-0.74, 0.8, 0) * s, 0.03)
		# Crusher arm
		var arm := Toon.shape(_model, "box", Vector3(0.45, 0.45, 1.1) * s, dark, Vector3(0.78, 0.9, -0.45) * s, 0.04)
		arm.rotation.x = 0.2
		Toon.shape(_model, "box", Vector3(0.12, 0.12, 0.12) * s, Color(0.95, 0.75, 0.2), Vector3(0.0, 1.2, -0.41) * s, 0.0)
	else:
		# Small scuttling scrap droid with one red eye.
		var shell := Color(0.55, 0.58, 0.64)
		var rust := Color(0.70, 0.45, 0.30)
		var dark := Color(0.18, 0.18, 0.22)
		var body := Toon.shape(_model, "sphere", Vector3(1.0, 0.7, 0) * s, shell, Vector3(0, 0.6, 0) * s, 0.035)
		body.scale = Vector3(1.0, 1.0, 1.2)
		Toon.shape(_model, "cylinder", Vector3(1.05, 0.12, 1.05) * s, rust, Vector3(0, 0.55, 0) * s, 0.03)
		Toon.shape(_model, "sphere", Vector3(0.36, 0.36, 0) * s, dark, Vector3(0, 0.72, -0.52) * s, 0.02)
		var eye := Toon.shape(_model, "sphere", Vector3(0.2, 0.2, 0) * s, eye_glow, Vector3(0, 0.74, -0.66) * s, 0.0)
		(eye.material_override as ShaderMaterial).set_shader_parameter("glow_color", eye_glow * 1.5)
		Toon.shape(_model, "cylinder", Vector3(0.04, 0.45, 0.04) * s, dark, Vector3(0.18, 1.1, 0.1) * s, 0.0)
		Toon.shape(_model, "sphere", Vector3(0.1, 0.1, 0) * s, eye_glow, Vector3(0.18, 1.34, 0.1) * s, 0.0)
		for side in [-1.0, 1.0]:
			for k in 3:
				var leg := Toon.shape(_model, "box", Vector3(0.5, 0.06, 0.08) * s, dark,
						Vector3(side * 0.55, 0.3, -0.25 + k * 0.25) * s, 0.015)
				leg.rotation.z = side * -0.7
