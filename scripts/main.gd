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
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# Flat, slightly blue ambient light gives the toon "shadow color".
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.60, 0.66, 0.86)
	env.ambient_light_energy = 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.04
	# Distant hills fade into a soft blue haze.
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.84, 0.96)
	env.fog_density = 0.004
	env.fog_aerial_perspective = 0.4
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	sun.shadow_blur = 0.6
	add_child(sun)
