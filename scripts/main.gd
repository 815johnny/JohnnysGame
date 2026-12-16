extends Node3D
## Sets up the world when the game starts: sky, sunlight, the map,
## the hero, the enemies and the items that unlock new moves.
##
## Want to move things around? Change the positions in the lists below.
## Positions are (x, z) on the map; the height is found automatically.

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const ENEMY_SCENE := preload("res://scenes/enemy.tscn")
const PICKUP_SCENE := preload("res://scenes/ability_pickup.tscn")
const SKY_SHADER := preload("res://shaders/sky.gdshader")

const PLAYER_START := Vector2(0, 5)

## [kind, x, z]  ("crawler" = small droid, "junker" = big droid)
const ENEMIES := [
	["crawler", 26, -8],
	["crawler", 30, -14],
	["crawler", 22, -16],
	["crawler", -8, -46],
	["crawler", -14, -52],
	["junker", 40, 40],
]

## [ability id, x, z]
## The glider wing sits on top of the tall hill: climb up, grab it, glide down.
## The Blade Sigil is guarded by the Junker droid. The Burst Sigil is by the south lake.
const PICKUPS := [
	["glide", 55, -55],
	["ki_blade", 46, 47],
	["ki_burst", -8, -42],
	["shadow_armor", -60, 0],
]

@onready var terrain: Terrain = $Terrain
@onready var hud: HUD = $HUD


func _ready() -> void:
	_setup_sky_and_light()

	var player: Player = PLAYER_SCENE.instantiate()
	player.water_level = terrain.water_level
	player.position = terrain.ground_point(PLAYER_START.x, PLAYER_START.y, 0.2)
	add_child(player)
	hud.connect_player(player)
	var inventory := Inventory.new()
	inventory.name = "Inventory"
	inventory.player = player
	add_child(inventory)

	for e in ENEMIES:
		var enemy: Enemy = ENEMY_SCENE.instantiate()
		enemy.kind = e[0]
		enemy.position = terrain.ground_point(e[1], e[2], 0.5)
		add_child(enemy)

	for p in PICKUPS:
		var pickup: AbilityPickup = PICKUP_SCENE.instantiate()
		pickup.ability_id = p[0]
		pickup.position = terrain.ground_point(p[1], p[2])
		add_child(pickup)

	hud.show_banner("Year 10333. Crash site.",
			"Your ship is wrecked on the droid dump world. Explore, survive, and look for beams of light: they mark relics that awaken new Ki powers.",
			Color(1.0, 0.92, 0.7))


func _setup_sky_and_light() -> void:
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	sky_mat.set_shader_parameter("panorama", load("res://assets/sky/qwantani_late_afternoon_puresky_2k.hdr"))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Soft light from the whole sky fills in the shadows.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	# Darker creases where objects meet the ground.
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.ssao_intensity = 1.6
	# Light bouncing off nearby surfaces.
	env.ssil_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.03
	# Haze over distant hills.
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.56, 0.48) # dusty, smoky air
	env.fog_sun_scatter = 0.25
	env.fog_density = 0.0042
	env.fog_aerial_perspective = 0.6
	env.fog_sky_affect = 0.15
	# Light shafts in the air (turn off on slow computers).
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(0.85, 0.75, 0.62)
	env.volumetric_fog_anisotropy = 0.6
	env.volumetric_fog_length = 80.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.92
	env.adjustment_contrast = 1.05

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-30, -40, 0) # low, late-afternoon sun
	sun.light_color = Color(1.0, 0.90, 0.78)
	sun.light_energy = 2.4
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	sun.shadow_blur = 1.5
	sun.light_angular_distance = 1.0 # softer shadow edges
	add_child(sun)

	# The second sun: smaller, colder and lower in the sky. It casts its own
	# faint second shadow.
	var sun2 := DirectionalLight3D.new()
	sun2.name = "SecondSun"
	sun2.rotation_degrees = Vector3(-16, 65, 0)
	sun2.light_color = Color(0.75, 0.85, 1.0)
	sun2.light_energy = 0.7
	sun2.shadow_enabled = true
	sun2.shadow_opacity = 0.6
	sun2.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun2.directional_shadow_max_distance = 60.0
	sun2.shadow_blur = 2.0
	sun2.light_angular_distance = 1.5
	add_child(sun2)
