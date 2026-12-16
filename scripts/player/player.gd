class_name Player
extends CharacterBody3D
## The hero: movement, camera, stamina, Ki, combat and lock-on.
##
## The hero's body is a rigged 3D model with motion-captured animations
## (see hero_model.gd). If that model file is missing, a simple placeholder
## body made of shapes is built instead (_build_placeholder_model()).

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
const ARMOR_DAMAGE_TAKEN := 0.65 ## damage multiplier while wearing the Shadow Clan Armor
const KI_COLOR := Color(0.45, 0.9, 1.0)
const SLAM_DAMAGE := 35.0
const SLAM_RADIUS := 4.5
const PERFECT_DODGE_WINDOW := 0.3
const FOCUS_DAMAGE_BONUS := 1.5
const LOCK_RANGE := 22.0
const WEAPON_IDLE := Vector3(-1.0, 0.35, 0.0)
const ARM_UPPER := 0.29
const ARM_LOWER := 0.27
const GRIP_Z := -0.4 ## how far the sword grip is from the shoulder pivot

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
var _joints := {} ## placeholder body joints, by name
var _run_phase := 0.0
var _rig_base := 0.0 ## resting height of the body pivot above the feet
var _hero: HeroModel ## the real 3D body, when its model file is present
var _cast_time := 0.0 ## time left on the Ki blast throwing animation

## How each attack plays on the real body: which animation, where in it to
## start (seconds), and when in it the blow lands (seconds). Its speed is set
## so the blow lands exactly when the attack hits.
const HERO_ATTACKS := {
	"light_1": {"anim": "Sword_Attack", "from": 0.2, "impact": 0.4},
	"light_2": {"anim": "Punch_Cross", "from": 0.02, "impact": 0.2},
	"light_3": {"anim": "Sword_Attack", "from": 0.08, "impact": 0.4},
	"heavy": {"anim": "Sword_Attack", "from": 0.0, "impact": 0.4},
}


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
		_hero = HeroModel.new()
		_hero.name = "Model"
		add_child(_hero)
		if _hero.setup():
			_model = _hero
			# The code-driven body tilts and bobs go to this unseen node: the
			# real body moves with its own animations instead.
			_rig = Node3D.new()
			_rig.name = "UnusedRig"
			_hero.add_child(_rig)
			_blade = _hero.blade
			_hero.wear_armor(GameState.has_ability("shadow_armor"))
		else:
			_hero.free()
			_hero = null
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
	if _hero:
		_animate_hero(delta)
	else:
		_animate_body(delta)
	_update_camera(delta)
	_update_lock(delta)


func _set_state(s: State) -> void:
	if state == State.GLIDE and s != State.GLIDE:
		_glider.visible = false
	state = s
	_state_time = 0.0
	if _hero:
		_hero_state_started(s)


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
		_rig.position.y = _rig_base + sin(clampf(t, 0.0, 1.0) * PI) * 0.35
	if _state_time >= dodge_time:
		_rig.rotation.x = 0.0
		_rig.position.y = _rig_base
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
	if GameState.has_ability("shadow_armor"):
		damage *= ARMOR_DAMAGE_TAKEN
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
	if _hero and state == State.MOVE:
		_hero.restart("Spell_Simple_Shoot", 0.06, 1.4)
		_cast_time = 0.35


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
	# The body itself is animated in _animate_body(); this just settles the roll pivot.
	_rig.rotation.x = lerpf(_rig.rotation.x, 0.0, 10.0 * delta)
	if _joints.is_empty():
		var t := Time.get_ticks_msec() * 0.001
		_rig.position.y = _rig_base + absf(sin(t * 12.0)) * 0.12 * clampf(speed / sprint_speed, 0.0, 1.0)


func _reset_weapon() -> void:
	if _weapon_tween:
		_weapon_tween.kill()
	if _weapon:
		_weapon.rotation = WEAPON_IDLE


func _build_placeholder_model() -> void:
	# Placeholder hero with joints (hips, knees, spine, head, shoulders, elbows)
	# so he can be animated in code. Lean and athletic, layered dark tunic,
	# belt, leggings and boots, black hair with side-swept bangs and a small
	# ponytail, and a katana held in both hands.
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)
	var pivot := Node3D.new()
	pivot.name = "RollPivot"
	pivot.position.y = 0.95
	_model.add_child(pivot)
	_rig = pivot
	_rig_base = pivot.position.y

	var tunic := Color(0.19, 0.22, 0.25)
	var mantle := Color(0.10, 0.10, 0.12)
	var legs := Color(0.26, 0.24, 0.22)
	var leather := Color(0.28, 0.19, 0.12)
	var skin := Color(0.84, 0.68, 0.58)
	var hair := Color(0.03, 0.03, 0.035)
	var trim := Color(0.55, 0.47, 0.30)

	# Hips and legs
	var hips := _joint("hips", _rig, Vector3.ZERO)
	_part("cylinder", Vector3(0.34, 0.36, 0.5), tunic.darkened(0.08), Vector3(0, -0.12, 0), hips).scale = Vector3(1, 1, 0.8)
	_part("cylinder", Vector3(0.355, 0.06, 0.355), leather, Vector3(0, 0.03, 0), hips).scale = Vector3(1, 1, 0.75)
	_part("box", Vector3(0.07, 0.06, 0.02), trim, Vector3(0, 0.03, -0.135), hips)
	_part("box", Vector3(0.1, 0.12, 0.05), leather, Vector3(-0.14, -0.03, -0.08), hips)
	var scab := _part("box", Vector3(0.035, 0.05, 0.85), mantle, Vector3(-0.2, -0.03, 0.15), hips)
	scab.rotation.x = -0.6
	for side in ["l", "r"]:
		var sx := -0.1 if side == "l" else 0.1
		var thigh := _joint("thigh_" + side, hips, Vector3(sx, -0.02, 0))
		_part("capsule", Vector3(0.15, 0.48, 0), legs, Vector3(0, -0.22, 0), thigh)
		var knee := _joint("knee_" + side, thigh, Vector3(0, -0.44, 0))
		_part("capsule", Vector3(0.13, 0.46, 0), legs, Vector3(0, -0.2, 0), knee)
		_part("capsule", Vector3(0.155, 0.3, 0), leather, Vector3(0, -0.3, -0.005), knee)
		_part("box", Vector3(0.11, 0.07, 0.24), leather, Vector3(0, -0.445, -0.05), knee)

	# Torso, mantle and back cloth
	var spine := _joint("spine", _rig, Vector3(0, 0.05, 0))
	_part("cylinder", Vector3(0.38, 0.5, 0.32), tunic, Vector3(0, 0.22, 0), spine).scale = Vector3(1, 1, 0.7)
	_part("cylinder", Vector3(0.25, 0.16, 0.52), mantle, Vector3(0, 0.44, 0), spine).scale = Vector3(1, 1, 0.8)
	var back := _part("box", Vector3(0.38, 0.75, 0.025), mantle, Vector3(0, 0.1, 0.15), spine)
	back.rotation.x = 0.08

	# Head, face and hair
	var head := _joint("head", spine, Vector3(0, 0.5, 0))
	_part("cylinder", Vector3(0.1, 0.1, 0.11), skin, Vector3(0, 0.0, 0), head)
	_part("sphere", Vector3(0.205, 0.255, 0), skin, Vector3(0, 0.13, -0.005), head).scale = Vector3(1, 1, 1.08)
	_part("box", Vector3(0.035, 0.012, 0.01), hair, Vector3(-0.045, 0.14, -0.108), head)
	_part("box", Vector3(0.035, 0.012, 0.01), hair, Vector3(0.045, 0.14, -0.108), head)
	_part("box", Vector3(0.05, 0.008, 0.01), Color(0.55, 0.38, 0.34), Vector3(0, 0.06, -0.105), head)
	var cap := _part("sphere", Vector3(0.235, 0.245, 0), hair, Vector3(0, 0.165, 0.014), head)
	cap.scale = Vector3(1.0, 0.85, 1.08)
	var bang := _part("box", Vector3(0.17, 0.055, 0.03), hair, Vector3(0.025, 0.2, -0.105), head)
	bang.rotation = Vector3(0.25, 0, -0.38) # swept to one side
	var bang2 := _part("box", Vector3(0.09, 0.05, 0.025), hair, Vector3(-0.07, 0.205, -0.1), head)
	bang2.rotation = Vector3(0.25, 0, -0.15)
	for sx in [-0.113, 0.113]:
		_part("box", Vector3(0.03, 0.15, 0.13), hair, Vector3(sx, 0.105, 0.0), head)
	_part("box", Vector3(0.2, 0.13, 0.05), hair, Vector3(0, 0.1, 0.095), head)
	var tail := _joint("ponytail", head, Vector3(0, 0.15, 0.12))
	_part("cylinder", Vector3(0.05, 0.03, 0.05), leather, Vector3.ZERO, tail).rotation.x = 1.2
	_part("capsule", Vector3(0.06, 0.24, 0), hair, Vector3(0, -0.1, 0.02), tail)

	# Arms (posed every frame by _animate_body; they reach for the sword grip)
	for side in ["l", "r"]:
		var sx := -0.235 if side == "l" else 0.235
		var shoulder := _joint("shoulder_" + side, spine, Vector3(sx, 0.43, 0))
		_part("capsule", Vector3(0.11, 0.34, 0), tunic, Vector3(0, -0.14, 0), shoulder)
		var elbow := _joint("elbow_" + side, shoulder, Vector3(0, -ARM_UPPER, 0))
		_part("capsule", Vector3(0.095, 0.3, 0), leather, Vector3(0, -0.13, 0), elbow)
		_part("sphere", Vector3(0.085, 0.1, 0), skin, Vector3(0, -ARM_LOWER, 0), elbow)

	# Katana. The pivot sits at the right shoulder: its rotation is the swing.
	# The grip is an arm's length out, and the hands are placed on it.
	_weapon = Node3D.new()
	_weapon.name = "WeaponPivot"
	_weapon.position = Vector3(0.18, 0.4, -0.05)
	spine.add_child(_weapon)
	_part("box", Vector3(0.035, 0.04, 0.26), Color(0.10, 0.09, 0.10), Vector3(0, 0, GRIP_Z), _weapon)
	var guard := _part("cylinder", Vector3(0.1, 0.015, 0.1), Color(0.55, 0.45, 0.25), Vector3(0, 0, GRIP_Z - 0.14), _weapon)
	guard.rotation.x = PI * 0.5
	_blade = _part("box", Vector3(0.008, 0.032, 0.72), Color(0.82, 0.85, 0.88), Vector3(0, 0.004, GRIP_Z - 0.5), _weapon)
	var blade_mat: ShaderMaterial = _blade.material_override
	blade_mat.set_shader_parameter("roughness", 0.18)
	blade_mat.set_shader_parameter("metallic", 1.0)
	var tip := _part("prism", Vector3(0.032, 0.07, 0.008), Color(0.82, 0.85, 0.88), Vector3(0, 0.004, GRIP_Z - 0.89), _weapon)
	tip.rotation = Vector3(-PI * 0.5, 0, PI * 0.5)

	_set_matte(_rig, hair)
	Toon.set_param(_rig, "sheen", 0.25) # soft cloth / skin sheen
	blade_mat.set_shader_parameter("sheen", 0.0)


func _joint(joint_name: String, parent: Node3D, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.name = joint_name
	j.position = pos
	parent.add_child(j)
	_joints[joint_name] = j
	return j


# ---------------------------------------------------------------- body animation

## Poses the placeholder hero every frame: run cycle, idle breathing, jump,
## roll, glide, combat stances, hit reactions. Arms reach for the sword grip
## (two-handed) using simple two-bone IK.
func _animate_body(delta: float) -> void:
	if _joints.is_empty():
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	var t := Time.get_ticks_msec() * 0.001
	var pose := {}
	var two_handed := true
	var arms_free := false
	var blend := 14.0
	if state != State.DODGE:
		_rig.position.y = lerpf(_rig.position.y, _rig_base, clampf(10.0 * delta, 0.0, 1.0))

	match state:
		State.MOVE:
			if speed > 0.4:
				var amt := clampf(speed / sprint_speed, 0.0, 1.0)
				_run_phase += delta * (5.0 + speed * 0.9)
				var p := _run_phase
				var swing := lerpf(0.45, 0.95, amt)
				pose["thigh_l"] = Vector3(sin(p) * swing, 0, 0)
				pose["thigh_r"] = Vector3(sin(p + PI) * swing, 0, 0)
				pose["knee_l"] = Vector3(-(0.2 + maxf(0.0, -cos(p)) * 1.3 * swing), 0, 0)
				pose["knee_r"] = Vector3(-(0.2 + maxf(0.0, -cos(p + PI)) * 1.3 * swing), 0, 0)
				pose["spine"] = Vector3(-0.08 - 0.22 * amt, sin(p) * 0.18, 0)
				pose["hips"] = Vector3(0, -sin(p) * 0.12, 0)
				pose["head"] = Vector3(0.08 + 0.15 * amt, -sin(p) * 0.1, 0)
				pose["ponytail"] = Vector3(0.4 + amt * 0.6 + sin(p * 2.0) * 0.1, 0, sin(p) * 0.15)
				if amt > 0.55:
					# Sprinting: sword held low to the side, left arm pumps.
					two_handed = false
					pose["shoulder_l"] = Vector3(-sin(p) * 0.9, 0, -0.15)
					pose["elbow_l"] = Vector3(1.3, 0, 0)
				_rig.position.y = _rig_base + absf(sin(p)) * 0.06 * (0.5 + amt)
			else:
				# Idle: relaxed guard, slow breathing.
				var b := sin(t * 1.7)
				pose["spine"] = Vector3(b * 0.025, 0.15, 0)
				pose["head"] = Vector3(-b * 0.02, -0.12, 0)
				pose["thigh_l"] = Vector3(0.15, 0, -0.06)
				pose["thigh_r"] = Vector3(-0.12, 0, 0.06)
				pose["knee_l"] = Vector3(-0.22, 0, 0)
				pose["knee_r"] = Vector3(-0.12, 0, 0)
				pose["ponytail"] = Vector3(0.15 + b * 0.03, 0, 0)
				_rig.position.y = lerpf(_rig.position.y, _rig_base - 0.02 + b * 0.004, 8.0 * delta)
		State.AIR:
			var rising := velocity.y > 0.0
			pose["thigh_l"] = Vector3(0.9 if rising else 0.4, 0, -0.05)
			pose["thigh_r"] = Vector3(0.1 if rising else -0.2, 0, 0.05)
			pose["knee_l"] = Vector3(-1.3 if rising else -0.6, 0, 0)
			pose["knee_r"] = Vector3(-0.5 if rising else -0.3, 0, 0)
			pose["spine"] = Vector3(-0.15, 0, 0)
			pose["ponytail"] = Vector3(1.4 if not rising else 0.2, 0, 0)
		State.GLIDE:
			arms_free = true
			pose["shoulder_l"] = Vector3(2.85, 0, 0.12)
			pose["shoulder_r"] = Vector3(2.85, 0, -0.12)
			pose["elbow_l"] = Vector3(0.35, 0, 0)
			pose["elbow_r"] = Vector3(0.35, 0, 0)
			pose["thigh_l"] = Vector3(0.25 + sin(t * 2.0) * 0.1, 0, 0)
			pose["thigh_r"] = Vector3(-0.1 - sin(t * 2.0) * 0.1, 0, 0)
			pose["knee_l"] = Vector3(-0.4, 0, 0)
			pose["knee_r"] = Vector3(-0.2, 0, 0)
			pose["spine"] = Vector3(-0.1, 0, 0)
			pose["ponytail"] = Vector3(1.3, 0, sin(t * 4.0) * 0.2)
		State.DODGE:
			blend = 30.0
			if _dodge_dir.dot(_forward()) > 0.5:
				pose["thigh_l"] = Vector3(1.7, 0, 0)
				pose["thigh_r"] = Vector3(1.5, 0, 0)
				pose["knee_l"] = Vector3(-2.3, 0, 0)
				pose["knee_r"] = Vector3(-2.2, 0, 0)
				pose["spine"] = Vector3(-0.7, 0, 0)
				pose["head"] = Vector3(-0.4, 0, 0)
			else:
				pose["thigh_l"] = Vector3(0.5, 0, -0.2)
				pose["thigh_r"] = Vector3(0.3, 0, 0.2)
				pose["knee_l"] = Vector3(-0.9, 0, 0)
				pose["knee_r"] = Vector3(-0.8, 0, 0)
				pose["spine"] = Vector3(-0.25, 0, 0)
		State.ATTACK:
			blend = 25.0
			var heavy := _attack_name == "heavy"
			two_handed = heavy or _attack_name == "light_3"
			# Lunging stance: left foot forward, weight low; body turns with the swing.
			pose["thigh_l"] = Vector3(0.65, 0, -0.08)
			pose["thigh_r"] = Vector3(-0.45, 0, 0.08)
			pose["knee_l"] = Vector3(-0.55, 0, 0)
			pose["knee_r"] = Vector3(-0.35, 0, 0)
			pose["spine"] = Vector3(-0.2 - _weapon.rotation.x * 0.12, -_weapon.rotation.y * 0.4, 0)
			pose["hips"] = Vector3(0, -_weapon.rotation.y * 0.15, 0)
			pose["head"] = Vector3(0.1, _weapon.rotation.y * 0.3, 0)
			if not two_handed:
				pose["shoulder_l"] = Vector3(0.5, 0, -0.5)
				pose["elbow_l"] = Vector3(1.0, 0, 0)
			_rig.position.y = lerpf(_rig.position.y, _rig_base - 0.08, 12.0 * delta)
		State.SLAM:
			pose["thigh_l"] = Vector3(1.4, 0, 0)
			pose["thigh_r"] = Vector3(1.2, 0, 0)
			pose["knee_l"] = Vector3(-1.8, 0, 0)
			pose["knee_r"] = Vector3(-1.7, 0, 0)
			pose["spine"] = Vector3(-0.3, 0, 0)
			pose["ponytail"] = Vector3(2.4, 0, 0)
		State.HURT:
			pose["spine"] = Vector3(0.35, 0, 0.1)
			pose["head"] = Vector3(0.35, 0, 0)
			pose["thigh_l"] = Vector3(0.3, 0, 0)
			pose["knee_l"] = Vector3(-0.5, 0, 0)
		State.DEAD:
			arms_free = true
			pose["spine"] = Vector3(0.2, 0, 0)
			pose["head"] = Vector3(0.3, 0.4, 0)
			pose["shoulder_l"] = Vector3(-0.3, 0, -1.2)
			pose["shoulder_r"] = Vector3(-0.3, 0, 1.2)
			pose["knee_l"] = Vector3(-0.4, 0, 0)

	var k := clampf(blend * delta, 0.0, 1.0)
	for joint_name in _joints:
		var j: Node3D = _joints[joint_name]
		if joint_name.begins_with("shoulder") or joint_name.begins_with("elbow"):
			continue
		j.rotation = j.rotation.lerp(pose.get(joint_name, Vector3.ZERO), k)

	_weapon.visible = state != State.GLIDE
	var basis := _model.global_basis
	if arms_free or not _weapon.visible:
		for side in ["l", "r"]:
			for part in ["shoulder_", "elbow_"]:
				var j: Node3D = _joints[part + side]
				j.rotation = j.rotation.lerp(pose.get(part + side, Vector3(0.1, 0, 0) if part == "shoulder_" else Vector3(0.2, 0, 0)), k)
		return
	# Right hand on the grip; left hand just below it, or swinging free.
	var grip := _weapon.to_global(Vector3(0, 0, GRIP_Z + 0.04))
	_solve_arm(_joints["shoulder_r"], _joints["elbow_r"], grip, basis * Vector3(1.0, -0.6, 0.5))
	if two_handed:
		var grip2 := _weapon.to_global(Vector3(0, 0, GRIP_Z + 0.13))
		_solve_arm(_joints["shoulder_l"], _joints["elbow_l"], grip2, basis * Vector3(-1.0, -0.6, 0.5))
	else:
		for part in ["shoulder_l", "elbow_l"]:
			var j: Node3D = _joints[part]
			j.rotation = j.rotation.lerp(pose.get(part, Vector3(0.15, 0, -0.1) if part == "shoulder_l" else Vector3(0.4, 0, 0)), k)


## Two-bone IK: bends the arm so the hand reaches `target`.
## `pole` is the direction the elbow should point to.
func _solve_arm(shoulder: Node3D, elbow: Node3D, target: Vector3, pole: Vector3) -> void:
	var s := shoulder.global_position
	var d := target - s
	var dist := clampf(d.length(), 0.05, ARM_UPPER + ARM_LOWER - 0.001)
	var dn := d.normalized()
	var a := acos(clampf((ARM_UPPER * ARM_UPPER + dist * dist - ARM_LOWER * ARM_LOWER) / (2.0 * ARM_UPPER * dist), -1.0, 1.0))
	var pp := (pole - dn * pole.dot(dn)).normalized()
	var upper_dir := (dn * cos(a) + pp * sin(a)).normalized()
	var y := -upper_dir
	var z := (pp - y * pp.dot(y)).normalized()
	var x := y.cross(z)
	shoulder.global_basis = Basis(x, y, z)
	var inner := acos(clampf((ARM_UPPER * ARM_UPPER + ARM_LOWER * ARM_LOWER - dist * dist) / (2.0 * ARM_UPPER * ARM_LOWER), -1.0, 1.0))
	elbow.rotation = Vector3(PI - inner, 0.0, 0.0)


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
	if id == "shadow_armor" and _hero:
		_hero.wear_armor(true)
	if id == "ki_blade" and _blade:
		var mat: ShaderMaterial = _blade.material_override
		mat.set_shader_parameter("glow_color", KI_COLOR * 0.8)
	Toon.set_flash(_model, 0.7, Color(1.0, 0.95, 0.6))
	get_tree().create_timer(0.3).timeout.connect(func(): Toon.set_flash(_model, 0.0))


# ---------------------------------------------------------------- real body animation
## Picks the right animation for a state the moment the hero enters it.
func _hero_state_started(s: State) -> void:
	_cast_time = 0.0
	match s:
		State.DODGE:
			_hero.restart("Roll", 0.05, 1.15 / dodge_time, 0.05)
		State.ATTACK:
			var a: Dictionary = ATTACKS[_attack_name]
			var h: Dictionary = HERO_ATTACKS[_attack_name]
			var speed: float = (h["impact"] - h["from"]) / maxf(a["windup"], 0.05)
			_hero.restart(h["anim"], 0.06, clampf(speed, 0.6, 3.5), h["from"])
		State.SLAM:
			_hero.restart("Sword_Attack", 0.08, 0.9, 0.1)
		State.HURT:
			_hero.restart("Hit_Chest", 0.05, 1.0)
		State.DEAD:
			_hero.restart("Death01", 0.1, 1.2)
		State.AIR:
			_hero.play("Jump", 0.2, 1.0)
		State.GLIDE:
			_hero.play("Jump", 0.3, 0.3)


## Keeps the movement animations in step with how fast the hero is going.
func _animate_hero(delta: float) -> void:
	_hero.katana.visible = state != State.GLIDE
	if state != State.MOVE:
		return
	if _cast_time > 0.0:
		_cast_time -= delta
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed < 0.5:
		_hero.play("Sword_Idle" if lock_target else "Idle", 0.25)
	elif speed < 2.5:
		_hero.play("Walk", 0.2, clampf(speed / 1.5, 0.6, 1.6))
	elif speed < run_speed + 0.5:
		_hero.play("Jog_Fwd", 0.2, clampf(speed / 4.5, 0.7, 1.6))
	else:
		_hero.play("Sprint", 0.2, clampf(speed / 7.5, 0.8, 1.5))
