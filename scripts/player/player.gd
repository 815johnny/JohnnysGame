class_name Player
extends CharacterBody3D
## The hero: movement, camera, stamina, Ki, combat and lock-on.
##
## The hero's look is a placeholder made of simple shapes, built in
## _build_placeholder_model(). To use a real model later, add it to the
## player scene as a child node named "Model" with a child named
## "WeaponPivot" (where the weapon sits) and the script will use yours instead.

signal health_changed(current: float, maximum: float)
signal stamina_changed(current: float, maximum: float, exhausted: bool)
signal ki_changed(current: float, maximum: float)
signal lock_target_changed(target: Node3D)
signal notify(text: String)
signal died

enum State { MOVE, AIR, GLIDE, DODGE, ATTACK, SLAM, HURT, DEAD }

@export_group("Movement")
@export var run_speed := 7.0
@export var sprint_speed := 11.0
@export var jump_velocity := 9.0
@export var gravity := 24.0
@export var dodge_speed := 15.0
@export var dodge_time := 0.38
@export var glide_speed := 9.0
@export var glide_fall_speed := 2.2

@export_group("Health and stamina")
@export var max_health := 100.0
@export var max_stamina := 100.0
@export var sprint_cost := 16.0 ## per second
@export var dodge_cost := 18.0
@export var glide_cost := 9.0 ## per second
@export var stamina_regen := 28.0 ## per second

@export_group("Ki")
@export var max_ki := 100.0
@export var ki_regen := 12.0 ## per second
@export var ki_blast_cost := 20.0
@export var ki_blast_damage := 12.0

@export_group("Camera")
@export var mouse_sensitivity := 0.0025
@export var stick_sensitivity := 2.8
@export var camera_distance := 4.6

## Every attack the hero can do. Times are in seconds.
## windup = before the hit, active = when it hits, recover = before you can act again.
const ATTACKS := {
	"light_1": {"windup": 0.08, "active": 0.10, "recover": 0.22, "damage": 10.0, "knockback": 3.0,
			"reach": 2.3, "arc": 150.0, "lunge": 5.0, "poise": 10.0,
			"from": Vector3(0.0, 1.6, 0.0), "to": Vector3(0.0, -1.6, 0.0)},
	"light_2": {"windup": 0.08, "active": 0.10, "recover": 0.22, "damage": 10.0, "knockback": 3.0,
			"reach": 2.3, "arc": 150.0, "lunge": 5.0, "poise": 10.0,
			"from": Vector3(0.0, -1.6, 0.0), "to": Vector3(0.0, 1.6, 0.0)},
	"light_3": {"windup": 0.14, "active": 0.12, "recover": 0.35, "damage": 18.0, "knockback": 8.0,
			"reach": 2.6, "arc": 120.0, "lunge": 7.0, "poise": 25.0,
			"from": Vector3(1.4, 0.0, 0.0), "to": Vector3(-1.3, 0.0, 0.0)},
	"heavy": {"windup": 0.34, "active": 0.14, "recover": 0.45, "damage": 28.0, "knockback": 11.0,
			"reach": 2.8, "arc": 220.0, "lunge": 3.0, "poise": 60.0,
			"from": Vector3(0.3, 2.6, 0.0), "to": Vector3(0.0, -3.0, 0.0)},
}
const KI_BLADE_BONUS := 1.5
const KI_COLOR := Color(0.45, 0.9, 1.0)
const SLAM_DAMAGE := 35.0
const SLAM_RADIUS := 4.5
const PERFECT_DODGE_WINDOW := 0.3
const FOCUS_DAMAGE_BONUS := 1.5
const LOCK_RANGE := 22.0
const WEAPON_IDLE := Vector3(-1.1, 0.5, 0.0)

var state: State = State.MOVE
var health := 100.0
var stamina := 100.0
var ki := 100.0
var exhausted := false
var spawn_point := Vector3.ZERO
var lock_target: Node3D = null
var water_level := 0.0

var _model: Node3D
var _rig: Node3D
var _weapon: Node3D
var _glider: Node3D
var _cam_rig: Node3D
var _cam_yaw: Node3D
var _cam_pitch: Node3D
var _spring: SpringArm3D
var _camera: Camera3D
var _lock_marker: MeshInstance3D

var _state_time := 0.0
var _coyote := 0.0
var _stamina_delay := 0.0
var _invulnerable := 0.0
var _dodge_dir := Vector3.ZERO
var _attack_name := ""
var _attack_hit_done := false
var _combo := 0
var _queued_light := false
var _shake := 0.0
var _last_safe := Vector3.ZERO
var _weapon_tween: Tween
var _blade: MeshInstance3D


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(48.0)
	health = max_health
	stamina = max_stamina
	ki = max_ki
	spawn_point = global_position
	_last_safe = global_position

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)

	if has_node("Model"):
		_model = get_node("Model")
		_rig = _model
		_weapon = _model.get_node_or_null("WeaponPivot")
	else:
		_build_placeholder_model()
	if _weapon:
		_weapon.rotation = WEAPON_IDLE
	_build_glider()
	_build_camera()
	_build_lock_marker()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	GameState.ability_unlocked.connect(_on_ability_unlocked)
	_emit_bars()


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_cam_yaw.rotation.y -= event.relative.x * mouse_sensitivity
		_cam_pitch.rotation.x = clampf(_cam_pitch.rotation.x - event.relative.y * mouse_sensitivity, -1.2, 0.6)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _move_input() -> Vector3:
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := _cam_yaw.global_basis * Vector3(v.x, 0.0, v.y)
	dir.y = 0.0
	return dir.limit_length(1.0)


# ---------------------------------------------------------------- main loop

func _physics_process(delta: float) -> void:
	_state_time += delta
	_invulnerable = maxf(0.0, _invulnerable - delta)
	if Input.is_action_just_pressed("lock_on"):
		_toggle_lock()

	match state:
		State.MOVE: _state_move(delta)
		State.AIR: _state_air(delta)
		State.GLIDE: _state_glide(delta)
		State.DODGE: _state_dodge(delta)
		State.ATTACK: _state_attack(delta)
		State.SLAM: _state_slam(delta)
		State.HURT: _state_hurt(delta)
		State.DEAD: _state_dead(delta)

	move_and_slide()
	_update_stamina(delta)
	_update_ki(delta)
	_check_hazards()


func _process(delta: float) -> void:
	_update_camera(delta)
	_update_lock(delta)


func _set_state(s: State) -> void:
	if state == State.GLIDE and s != State.GLIDE:
		_glider.visible = false
	state = s
	_state_time = 0.0


func _apply_gravity(delta: float) -> void:
	velocity.y -= gravity * delta


func _accelerate(dir: Vector3, speed: float, accel: float, delta: float) -> void:
	var target := dir * speed
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	horiz = horiz.move_toward(target, accel * delta)
	velocity.x = horiz.x
	velocity.z = horiz.z


func _face(dir: Vector3, delta: float, turn_speed: float = 14.0) -> void:
	if dir.length_squared() < 0.0001:
		return
	var target_yaw := atan2(-dir.x, -dir.z)
	_model.rotation.y = lerp_angle(_model.rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))


func _forward() -> Vector3:
	return -_model.global_basis.z


func _dir_to(target: Node3D) -> Vector3:
	var d := target.global_position - global_position
	d.y = 0.0
	return d.normalized()


# ---------------------------------------------------------------- states

func _state_move(delta: float) -> void:
	var dir := _move_input()
	var sprinting := Input.is_action_pressed("sprint") and dir.length() > 0.1 \
			and not exhausted and lock_target == null
	if sprinting:
		_use_stamina(sprint_cost * delta)
	_accelerate(dir, sprint_speed if sprinting else run_speed, 45.0, delta)
	if lock_target:
		_face(_dir_to(lock_target), delta)
	else:
		_face(dir, delta)
	_animate_run(delta, Vector3(velocity.x, 0, velocity.z).length())
	_apply_gravity(delta)

	if is_on_floor():
		_coyote = 0.12
		if global_position.y > water_level + 0.4:
			_last_safe = global_position
	else:
		_coyote -= delta
		if _coyote <= 0.0:
			_set_state(State.AIR)
			return

	if Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity
		_coyote = 0.0
		_set_state(State.AIR)
	elif Input.is_action_just_pressed("dodge"):
		_start_dodge()
	elif Input.is_action_just_pressed("attack_light"):
		_start_attack("light_1")
	elif Input.is_action_just_pressed("attack_heavy"):
		_start_attack("heavy")
	elif Input.is_action_just_pressed("ki_blast"):
		_fire_ki_blast()


func _state_air(delta: float) -> void:
	var dir := _move_input()
	_accelerate(dir, run_speed, 14.0, delta)
	_face(dir if lock_target == null else _dir_to(lock_target), delta, 6.0)
	_apply_gravity(delta)
	_rig.rotation.x = lerpf(_rig.rotation.x, 0.0, 10.0 * delta)

	if is_on_floor():
		_set_state(State.MOVE)
		return
	if Input.is_action_just_pressed("jump") and GameState.has_ability("glide") \
			and not exhausted and velocity.y < 2.0:
		_set_state(State.GLIDE)
		_glider.visible = true
	elif Input.is_action_just_pressed("ki_blast"):
		_fire_ki_blast()
	elif Input.is_action_just_pressed("attack_heavy") and GameState.has_ability("ki_burst"):
		_set_state(State.SLAM)
		velocity = Vector3(0.0, 4.0, 0.0)
	elif Input.is_action_just_pressed("attack_light"):
		_start_attack("light_1")


func _state_glide(delta: float) -> void:
	var dir := _move_input()
	if dir.length() < 0.1:
		dir = _forward() * 0.6
	_accelerate(dir, glide_speed, 10.0, delta)
	_face(dir, delta, 4.0)
	velocity.y = move_toward(velocity.y, -glide_fall_speed, 40.0 * delta)
	_use_stamina(glide_cost * delta)
	_glider.rotation.z = lerpf(_glider.rotation.z, -dir.dot(_model.global_basis.x) * 0.3, 5.0 * delta)

	if is_on_floor():
		_set_state(State.MOVE)
	elif Input.is_action_just_pressed("jump") or exhausted:
		_set_state(State.AIR)


func _start_dodge() -> void:
	if exhausted:
		notify.emit("Too tired to dodge!")
		return
	_use_stamina(dodge_cost)
	var dir := _move_input()
	if dir.length() < 0.1:
		dir = -_forward() # no direction held: hop backwards
	_dodge_dir = dir.normalized()
	_invulnerable = dodge_time * 0.8
	_set_state(State.DODGE)
	_combo = 0
	if lock_target == null and _move_input().length() > 0.1:
		_face(_dodge_dir, 1.0, 100.0)


func _state_dodge(delta: float) -> void:
	var t := _state_time / dodge_time
	var speed := dodge_speed * (1.0 - t * t)
	velocity.x = _dodge_dir.x * speed
	velocity.z = _dodge_dir.z * speed
	_apply_gravity(delta)
	# Roll forward when dodging the way you face; otherwise a quick side hop.
	if _dodge_dir.dot(_forward()) > 0.5:
		_rig.rotation.x = -TAU * clampf(t, 0.0, 1.0)
	else:
		_rig.position.y = sin(clampf(t, 0.0, 1.0) * PI) * 0.35
	if _state_time >= dodge_time:
		_rig.rotation.x = 0.0
		_rig.position.y = 0.0
		_set_state(State.MOVE if is_on_floor() else State.AIR)


func _start_attack(attack_name: String) -> void:
	_attack_name = attack_name
	_attack_hit_done = false
	_queued_light = false
	_set_state(State.ATTACK)
	# Soft aim: turn toward the locked enemy, or the closest one in front of you.
	var target := lock_target if lock_target else _nearest_enemy(4.5, 100.0)
	if target:
		_face(_dir_to(target), 1.0, 100.0)
	else:
		var dir := _move_input()
		if dir.length() > 0.1:
			_face(dir, 1.0, 100.0)
	var a: Dictionary = ATTACKS[attack_name]
	if _weapon:
		if _weapon_tween:
			_weapon_tween.kill()
		_weapon_tween = create_tween()
		_weapon_tween.tween_property(_weapon, "rotation", a["from"], a["windup"]) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_weapon_tween.tween_property(_weapon, "rotation", a["to"], a["active"]) \
				.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_weapon_tween.tween_property(_weapon, "rotation", WEAPON_IDLE, a["recover"] + 0.1)


func _state_attack(delta: float) -> void:
	var a: Dictionary = ATTACKS[_attack_name]
	var windup: float = a["windup"]
	var active: float = a["active"]
	var total: float = windup + active + a["recover"]
	_apply_gravity(delta)

	# Step forward into the swing, then stop.
	if _state_time < windup + active:
		var fwd := _forward()
		velocity.x = fwd.x * a["lunge"]
		velocity.z = fwd.z * a["lunge"]
	else:
		_accelerate(Vector3.ZERO, 0.0, 40.0, delta)

	if not _attack_hit_done and _state_time >= windup:
		_attack_hit_done = true
		_deal_damage(a)

	if Input.is_action_just_pressed("attack_light"):
		_queued_light = true
	var in_recovery := _state_time >= windup + active
	if in_recovery and Input.is_action_just_pressed("dodge"):
		_reset_weapon()
		_start_dodge()
		return
	if in_recovery and Input.is_action_just_pressed("ki_blast"):
		_reset_weapon()
		_set_state(State.MOVE if is_on_floor() else State.AIR)
		_fire_ki_blast()
		return
	if in_recovery and _queued_light and _attack_name.begins_with("light"):
		_combo = (_combo + 1) % 3
		_start_attack("light_%d" % (_combo + 1))
		return
	if in_recovery and Input.is_action_just_pressed("attack_heavy"):
		_combo = 0
		_start_attack("heavy")
		return
	if _state_time >= total:
		_combo = 0
		_set_state(State.MOVE if is_on_floor() else State.AIR)


func _deal_damage(a: Dictionary) -> void:
	var hit_any := false
	var fwd := _forward()
	var bonus := FOCUS_DAMAGE_BONUS if GameState.is_focus_active() else 1.0
	if GameState.has_ability("ki_blade"):
		bonus *= KI_BLADE_BONUS
		if _attack_name == "heavy" or _attack_name == "light_3":
			_spawn_ki(_forward(), ki_blast_damage * 1.5, 0.5, true) # free Ki wave
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_alive():
			continue
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		if to.length() > a["reach"] + e.radius:
			continue
		if to.length() > 0.5 and rad_to_deg(fwd.angle_to(to)) > a["arc"] * 0.5:
			continue
		e.take_hit(a["damage"] * bonus, to.normalized() * a["knockback"], a["poise"])
		hit_any = true
	if hit_any:
		_shake = 0.25 if _attack_name == "heavy" else 0.12
		GameState.hit_stop(0.08 if _attack_name == "heavy" else 0.04)


func _state_slam(delta: float) -> void:
	if _state_time < 0.15:
		velocity = Vector3(0.0, 2.0, 0.0) # brief hang in the air
		if _weapon:
			_weapon.rotation = Vector3(1.6, 0.0, 0.0)
		return
	velocity = Vector3(0.0, -32.0, 0.0)
	if is_on_floor():
		_slam_impact()
		_set_state(State.HURT) # reuse HURT as a short recovery
		_invulnerable = 0.3
		velocity = Vector3.ZERO


func _slam_impact() -> void:
	_shake = 0.5
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_alive():
			continue
		var to: Vector3 = e.global_position - global_position
		var dist := Vector2(to.x, to.z).length()
		if dist <= SLAM_RADIUS + e.radius:
			var push := Vector3(to.x, 0.0, to.z).normalized() * 9.0 + Vector3.UP * 7.0
			e.take_hit(SLAM_DAMAGE, push, 100.0)
	GameState.hit_stop(0.1)
	# Shockwave ring effect
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.8
	torus.outer_radius = 1.0
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(KI_COLOR, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = mat
	get_parent().add_child(ring)
	ring.global_position = global_position + Vector3.UP * 0.2
	ring.scale = Vector3(1.0, 0.2, 1.0)
	var tw := ring.create_tween().set_parallel()
	tw.tween_property(ring, "scale", Vector3(SLAM_RADIUS, 0.2, SLAM_RADIUS), 0.3)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.3)
	tw.chain().tween_callback(ring.queue_free)
	_reset_weapon()


func _state_hurt(delta: float) -> void:
	_apply_gravity(delta)
	_accelerate(Vector3.ZERO, 0.0, 20.0, delta)
	if _state_time > 0.35:
		_set_state(State.MOVE if is_on_floor() else State.AIR)


func _state_dead(delta: float) -> void:
	_apply_gravity(delta)
	_accelerate(Vector3.ZERO, 0.0, 20.0, delta)
	_rig.rotation.x = lerpf(_rig.rotation.x, -PI * 0.5, 6.0 * delta)
	if _state_time > 2.5:
		_respawn()


# ---------------------------------------------------------------- damage

## Enemies call this right when their attack would land.
## Returns true if the hero dodged at the last moment (a perfect dodge).
func try_perfect_dodge() -> bool:
	if state == State.DODGE and _state_time <= PERFECT_DODGE_WINDOW:
		GameState.start_focus()
		notify.emit("Perfect dodge! Focus Time")
		Toon.set_flash(_model, 0.6, Color(0.5, 0.9, 1.0))
		get_tree().create_timer(0.15).timeout.connect(func(): Toon.set_flash(_model, 0.0))
		return true
	return false


func take_hit(damage: float, push: Vector3) -> void:
	if state == State.DEAD or _invulnerable > 0.0:
		return
	health = maxf(0.0, health - damage)
	health_changed.emit(health, max_health)
	_shake = 0.3
	Toon.set_flash(_model, 0.8, Color(1.0, 0.3, 0.3))
	get_tree().create_timer(0.12).timeout.connect(func(): Toon.set_flash(_model, 0.0))
	_reset_weapon()
	if health <= 0.0:
		_set_state(State.DEAD)
		died.emit()
		notify.emit("You were defeated...")
		_unlock()
		return
	velocity = push + Vector3.UP * 3.0
	_invulnerable = 0.6
	_set_state(State.HURT)


func _respawn() -> void:
	global_position = spawn_point
	velocity = Vector3.ZERO
	health = max_health
	stamina = max_stamina
	ki = max_ki
	exhausted = false
	_rig.rotation = Vector3.ZERO
	_emit_bars()
	_set_state(State.MOVE)


func _check_hazards() -> void:
	if state == State.DEAD:
		return
	if global_position.y < water_level - 1.0:
		# Fell into deep water: back to the last safe spot.
		global_position = _last_safe + Vector3.UP * 0.5
		velocity = Vector3.ZERO
		_set_state(State.MOVE)
		notify.emit("Too deep to swim (yet)!")
		_invulnerable = 0.0
		take_hit(8.0, Vector3.ZERO)


# ---------------------------------------------------------------- stamina

func _use_stamina(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	_stamina_delay = 0.7
	if stamina <= 0.0:
		exhausted = true
	stamina_changed.emit(stamina, max_stamina, exhausted)


func _update_stamina(delta: float) -> void:
	if _stamina_delay > 0.0:
		_stamina_delay -= delta
		return
	if stamina < max_stamina and state != State.GLIDE:
		stamina = minf(max_stamina, stamina + stamina_regen * delta)
		if stamina >= max_stamina:
			exhausted = false
		stamina_changed.emit(stamina, max_stamina, exhausted)


func _emit_bars() -> void:
	health_changed.emit(health, max_health)
	stamina_changed.emit(stamina, max_stamina, exhausted)
	ki_changed.emit(ki, max_ki)


# ---------------------------------------------------------------- Ki

func _update_ki(delta: float) -> void:
	if ki < max_ki:
		ki = minf(max_ki, ki + ki_regen * delta)
		ki_changed.emit(ki, max_ki)


func _fire_ki_blast() -> void:
	if ki < ki_blast_cost:
		notify.emit("Not enough Ki")
		return
	ki -= ki_blast_cost
	ki_changed.emit(ki, max_ki)
	var dir: Vector3
	if lock_target:
		dir = (lock_target.global_position + Vector3.UP * lock_target.lock_height * 0.5
				- (global_position + Vector3.UP * 1.2)).normalized()
	else:
		var soft := _nearest_enemy(18.0, 25.0)
		if soft:
			dir = (soft.global_position + Vector3.UP * soft.lock_height * 0.5
					- (global_position + Vector3.UP * 1.2)).normalized()
		else:
			dir = -_camera.global_basis.z
			dir.y = clampf(dir.y + 0.1, -0.3, 0.3)
			dir = dir.normalized()
	_face(Vector3(dir.x, 0, dir.z), 1.0, 100.0)
	_spawn_ki(dir, ki_blast_damage, 0.35, false)


func _spawn_ki(dir: Vector3, damage: float, blast_size: float, pierce: bool) -> void:
	var b := KiBlast.new()
	b.direction = dir
	b.damage = damage * (FOCUS_DAMAGE_BONUS if GameState.is_focus_active() else 1.0)
	b.size = blast_size
	b.pierce = pierce
	b.color = KI_COLOR
	if pierce:
		b.speed = 24.0
		b.life = 0.5
	if GameState.has_ability("ki_burst") and not pierce:
		b.splash_radius = 3.5
	get_parent().add_child(b)
	b.global_position = global_position + Vector3.UP * 1.2 + dir * 0.8


# ---------------------------------------------------------------- lock-on

func _nearest_enemy(max_dist: float, max_angle_deg: float) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	var look := -_cam_yaw.global_basis.z
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_alive():
			continue
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		var dist := to.length()
		if dist > max_dist:
			continue
		var ang := rad_to_deg(look.angle_to(to)) if dist > 0.1 else 0.0
		if ang > max_angle_deg:
			continue
		var score := dist + ang * 0.15
		if score < best_score:
			best_score = score
			best = e
	return best


func _toggle_lock() -> void:
	if lock_target:
		_unlock()
		return
	lock_target = _nearest_enemy(LOCK_RANGE, 70.0)
	if lock_target == null:
		lock_target = _nearest_enemy(LOCK_RANGE * 0.5, 180.0)
	lock_target_changed.emit(lock_target)


func _unlock() -> void:
	lock_target = null
	lock_target_changed.emit(null)


func _update_lock(delta: float) -> void:
	if lock_target and (not is_instance_valid(lock_target) or not lock_target.is_alive()
			or global_position.distance_to(lock_target.global_position) > LOCK_RANGE * 1.3):
		_unlock()
	_lock_marker.visible = lock_target != null
	if lock_target:
		var bob := sin(Time.get_ticks_msec() * 0.006) * 0.15
		_lock_marker.global_position = lock_target.global_position + Vector3.UP * (lock_target.lock_height + 0.6 + bob)
		_lock_marker.rotation.y += 3.0 * delta


# ---------------------------------------------------------------- camera

func _update_camera(delta: float) -> void:
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	_cam_yaw.rotation.y -= look.x * stick_sensitivity * delta
	_cam_pitch.rotation.x = clampf(_cam_pitch.rotation.x - look.y * stick_sensitivity * delta, -1.2, 0.6)

	var target_pos := global_position + Vector3.UP * 1.6
	_cam_rig.global_position = _cam_rig.global_position.lerp(target_pos, clampf(12.0 * delta, 0.0, 1.0))

	if lock_target:
		var d := lock_target.global_position - global_position
		var want_yaw := atan2(-d.x, -d.z)
		_cam_yaw.rotation.y = lerp_angle(_cam_yaw.rotation.y, want_yaw, clampf(6.0 * delta, 0.0, 1.0))
		_cam_pitch.rotation.x = lerpf(_cam_pitch.rotation.x, -0.3, clampf(4.0 * delta, 0.0, 1.0))

	var fov := 70.0
	if state == State.MOVE and Input.is_action_pressed("sprint") and not exhausted and lock_target == null:
		fov = 76.0
	_camera.fov = lerpf(_camera.fov, fov, clampf(5.0 * delta, 0.0, 1.0))

	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		_camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.4
		_camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.4
	else:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0


# ---------------------------------------------------------------- visuals

func _animate_run(delta: float, speed: float) -> void:
	# Bob and lean a little while running: a stand-in until real animations exist.
	var t := Time.get_ticks_msec() * 0.001
	var amount := clampf(speed / sprint_speed, 0.0, 1.0)
	_rig.position.y = absf(sin(t * 12.0)) * 0.12 * amount
	_rig.rotation.x = lerpf(_rig.rotation.x, -0.15 * amount, 10.0 * delta)


func _reset_weapon() -> void:
	if _weapon_tween:
		_weapon_tween.kill()
	if _weapon:
		_weapon.rotation = WEAPON_IDLE


func _build_placeholder_model() -> void:
	# Placeholder hero with realistic proportions: lean and athletic, layered
	# dark tunic, belt, leggings and boots, long black middle-parted hair, katana.
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)
	# The rig pivots around the hero's middle so rolls look right.
	var pivot := Node3D.new()
	pivot.name = "RollPivot"
	pivot.position.y = 0.95
	_model.add_child(pivot)
	_rig = pivot
	var g := -0.95 # add to a height above the ground to get the rig position

	var tunic := Color(0.20, 0.23, 0.27)
	var mantle := Color(0.12, 0.12, 0.15)
	var legs := Color(0.28, 0.26, 0.24)
	var leather := Color(0.30, 0.21, 0.14)
	var skin := Color(0.86, 0.70, 0.60)
	var hair := Color(0.04, 0.04, 0.05)
	var trim := Color(0.55, 0.47, 0.30)

	for side in [-1.0, 1.0]:
		var x: float = side * 0.1
		_part("capsule", Vector3(0.15, 0.62, 0), legs, Vector3(x, 0.58 + g, 0))
		_part("capsule", Vector3(0.17, 0.34, 0), leather, Vector3(x, 0.17 + g, -0.01))
		_part("box", Vector3(0.12, 0.07, 0.22), leather, Vector3(x, 0.035 + g, -0.05))
	# Tunic: fitted chest, flared skirt to mid-thigh
	_part("cylinder", Vector3(0.36, 0.5, 0.32), tunic, Vector3(0, 1.2 + g, 0)).scale = Vector3(1, 1, 0.72)
	_part("cylinder", Vector3(0.34, 0.36, 0.5), tunic.darkened(0.08), Vector3(0, 0.84 + g, 0)).scale = Vector3(1, 1, 0.8)
	_part("cylinder", Vector3(0.355, 0.06, 0.355), leather, Vector3(0, 0.98 + g, 0)).scale = Vector3(1, 1, 0.75)
	_part("box", Vector3(0.07, 0.06, 0.02), trim, Vector3(0, 0.98 + g, -0.135))
	_part("box", Vector3(0.1, 0.12, 0.05), leather, Vector3(-0.14, 0.92 + g, -0.08)) # pouch
	# Short mantle over the shoulders, and a cloth hanging down the back
	_part("cylinder", Vector3(0.24, 0.16, 0.5), mantle, Vector3(0, 1.42 + g, 0)).scale = Vector3(1, 1, 0.8)
	var back := _part("box", Vector3(0.38, 0.75, 0.025), mantle, Vector3(0, 1.08 + g, 0.15))
	back.rotation.x = 0.08
	# Arms: dark sleeves, leather bracers, hands
	for side in [-1.0, 1.0]:
		var x: float = side * 0.25
		var upper := _part("capsule", Vector3(0.11, 0.34, 0), tunic, Vector3(x, 1.28 + g, 0))
		upper.rotation.z = side * 0.08
		_part("capsule", Vector3(0.1, 0.3, 0), leather, Vector3(x + side * 0.02, 1.0 + g, 0))
		_part("sphere", Vector3(0.09, 0.1, 0), skin, Vector3(x + side * 0.025, 0.82 + g, 0))
	# Neck and head
	_part("cylinder", Vector3(0.1, 0.1, 0.11), skin, Vector3(0, 1.52 + g, 0))
	_part("sphere", Vector3(0.21, 0.26, 0), skin, Vector3(0, 1.66 + g, -0.005)).scale = Vector3(1, 1, 1.05)
	_part("box", Vector3(0.04, 0.012, 0.01), hair, Vector3(-0.045, 1.675 + g, -0.105))
	_part("box", Vector3(0.04, 0.012, 0.01), hair, Vector3(0.045, 1.675 + g, -0.105))
	# Long black hair, parted in the middle, falling past the ears to the jaw
	for side in [-1.0, 1.0]:
		var half := _part("sphere", Vector3(0.13, 0.15, 0), hair, Vector3(side * 0.052, 1.745 + g, 0.03))
		half.scale = Vector3(1.0, 1.0, 1.55)
		half.rotation.z = side * 0.35
		var lock := _part("box", Vector3(0.035, 0.24, 0.13), hair, Vector3(side * 0.105, 1.6 + g, -0.02))
		lock.rotation.z = side * 0.06
		var bang := _part("box", Vector3(0.07, 0.06, 0.02), hair, Vector3(side * 0.06, 1.745 + g, -0.1))
		bang.rotation.z = side * -0.5
	_part("box", Vector3(0.2, 0.24, 0.06), hair, Vector3(0, 1.6 + g, 0.09)).rotation.x = -0.12
	_set_matte(_rig, hair)

	# Scabbard on the left hip
	var scab := _part("box", Vector3(0.035, 0.05, 0.85), mantle, Vector3(-0.2, 0.92 + g, 0.15))
	scab.rotation.x = -0.6

	# Katana in the right hand: wrapped grip, round guard, long slim blade.
	_weapon = Node3D.new()
	_weapon.name = "WeaponPivot"
	_weapon.position = Vector3(0.275, 0.82 + g, -0.02)
	_rig.add_child(_weapon)
	_part("box", Vector3(0.035, 0.04, 0.26), Color(0.10, 0.09, 0.10), Vector3(0, 0, 0.04), _weapon)
	var guard := _part("cylinder", Vector3(0.1, 0.015, 0.1), Color(0.55, 0.45, 0.25), Vector3(0, 0, -0.1), _weapon)
	guard.rotation.x = PI * 0.5
	_blade = _part("box", Vector3(0.008, 0.032, 0.72), Color(0.82, 0.85, 0.88), Vector3(0, 0.004, -0.46), _weapon)
	var blade_mat: ShaderMaterial = _blade.material_override
	blade_mat.set_shader_parameter("roughness", 0.2)
	blade_mat.set_shader_parameter("specular_strength", 0.9)
	var tip := _part("prism", Vector3(0.032, 0.07, 0.008), Color(0.82, 0.85, 0.88), Vector3(0, 0.004, -0.85), _weapon)
	tip.rotation = Vector3(-PI * 0.5, 0, PI * 0.5)


## Makes every part of the given color matte (so hair doesn't look plastic).
func _set_matte(root: Node, color: Color) -> void:
	for c in root.get_children():
		if c is MeshInstance3D and c.material_override is ShaderMaterial:
			var m: ShaderMaterial = c.material_override
			if m.get_shader_parameter("albedo") == color:
				m.set_shader_parameter("roughness", 1.0)
				m.set_shader_parameter("specular_strength", 0.03)


## Adds one placeholder body part to the hero (or to `parent`).
func _part(kind: String, size: Vector3, color: Color, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	return Toon.shape(parent if parent else _rig, kind, size, color, pos, 0.0)


func _build_glider() -> void:
	_glider = Node3D.new()
	_glider.name = "Glider"
	_glider.position = Vector3(0, 2.3, 0)
	_glider.visible = false
	_model.add_child(_glider)
	var wing := Toon.shape(_glider, "prism", Vector3(2.6, 0.5, 1.2), Color(0.72, 0.76, 0.80), Vector3.ZERO, 0.03)
	wing.rotation.x = -PI * 0.5
	wing.scale = Vector3(1.0, 1.0, 0.15)
	Toon.shape(_glider, "cylinder", Vector3(0.05, 1.0, 0.05), Color(0.5, 0.35, 0.25), Vector3(0, -0.5, 0), 0.0)


func _build_camera() -> void:
	_cam_rig = Node3D.new()
	_cam_rig.name = "CameraRig"
	_cam_rig.top_level = true
	add_child(_cam_rig)
	_cam_rig.global_position = global_position + Vector3.UP * 1.6
	_cam_yaw = Node3D.new()
	_cam_rig.add_child(_cam_yaw)
	_cam_pitch = Node3D.new()
	_cam_pitch.rotation.x = -0.25
	_cam_yaw.add_child(_cam_pitch)
	_spring = SpringArm3D.new()
	_spring.spring_length = camera_distance
	_spring.collision_mask = 1
	_spring.margin = 0.3
	_spring.add_excluded_object(get_rid())
	_spring.position.x = 0.4 # over-the-shoulder offset
	_cam_pitch.add_child(_spring)
	_camera = Camera3D.new()
	_camera.fov = 70.0
	_camera.far = 900.0
	_camera.current = true
	_spring.add_child(_camera)


func _build_lock_marker() -> void:
	_lock_marker = MeshInstance3D.new()
	_lock_marker.top_level = true
	var p := PrismMesh.new()
	p.size = Vector3(0.4, 0.4, 0.1)
	_lock_marker.mesh = p
	_lock_marker.rotation.z = PI # point down at the target
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.3)
	mat.no_depth_test = true
	_lock_marker.material_override = mat
	_lock_marker.visible = false
	add_child(_lock_marker)


func _on_ability_unlocked(id: String) -> void:
	if id == "ki_blade" and _blade:
		var mat: ShaderMaterial = _blade.material_override
		mat.set_shader_parameter("glow_color", KI_COLOR * 0.8)
	Toon.set_flash(_model, 0.7, Color(1.0, 0.95, 0.6))
	get_tree().create_timer(0.3).timeout.connect(func(): Toon.set_flash(_model, 0.0))
