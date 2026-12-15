extends Node
## Global game state (loaded automatically as "GameState", see Project Settings > Autoload).
##
## Keeps track of which special moves the hero has unlocked by collecting items,
## and of "Focus Time" (the slow motion you get from a perfect dodge).

signal ability_unlocked(id: String)
signal focus_started
signal focus_ended

## Every move that an item can unlock. To add a new one, add an entry here,
## place an AbilityPickup in the world with the same id, and check
## GameState.has_ability("your_id") in the player script.
const ABILITIES := {
	"glide": {
		"item": "Salvaged Glider Wing",
		"move": "Glide",
		"how": "Press Jump again while in the air to glide. Uses stamina.",
		"color": Color(0.80, 0.85, 0.90),
	},
	"ki_blade": {
		"item": "Blade Sigil",
		"move": "Ki Blade",
		"how": "Your katana is charged with Ki: +50% damage, and heavy attacks and combo finishers send out a Ki wave.",
		"color": Color(0.45, 0.90, 1.0),
	},
	"ki_burst": {
		"item": "Burst Sigil",
		"move": "Ki Burst",
		"how": "Ki blasts now explode and hit everything nearby. Press Heavy Attack in midair to slam down with a Ki shockwave.",
		"color": Color(0.70, 0.55, 1.0),
	},
}

## Moves the hero owns right now.
var unlocked: Dictionary = {}

## Enemies multiply their delta time by this. It drops during Focus Time.
var world_time_scale := 1.0
var _focus_left := 0.0

const FOCUS_DURATION := 3.0
const FOCUS_SLOWDOWN := 0.2


func has_ability(id: String) -> bool:
	return unlocked.has(id)


func unlock(id: String) -> void:
	if unlocked.has(id):
		return
	unlocked[id] = true
	ability_unlocked.emit(id)


func is_focus_active() -> bool:
	return _focus_left > 0.0


func start_focus() -> void:
	var was_active := is_focus_active()
	_focus_left = FOCUS_DURATION
	world_time_scale = FOCUS_SLOWDOWN
	if not was_active:
		focus_started.emit()


func _process(delta: float) -> void:
	if _focus_left > 0.0:
		_focus_left -= delta
		if _focus_left <= 0.0:
			world_time_scale = 1.0
			focus_ended.emit()


## Small freeze on a strong hit to make combat feel weighty.
func hit_stop(duration: float = 0.06) -> void:
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
