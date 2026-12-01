extends Node

# Global game state
var has_key: bool = false

# Statistics tracking for MY STORY page
var total_shots: int = 0
var death_count: int = 0
var boss_killed: bool = false
var easter_egg_found: bool = false

func pickup_key() -> void:
	has_key = true

func use_key() -> void:
	has_key = false

func reset() -> void:
	has_key = false
	total_shots = 0
	death_count = 0
	boss_killed = false
	easter_egg_found = false

# Statistics tracking methods
func register_shot() -> void:
	total_shots += 1

func register_death() -> void:
	death_count += 1

func register_boss_kill() -> void:
	boss_killed = true
	print("[GAME_STATE] Boss killed! Achievement unlocked!")

func register_easter_egg() -> void:
	easter_egg_found = true
	print("[GAME_STATE] Easter egg found! Secret discovered!")

func get_stats() -> Dictionary:
	return {
		"shots": total_shots,
		"deaths": death_count,
		"boss_killed": boss_killed,
		"easter_egg_found": easter_egg_found
	}

func return_to_main_menu_delayed(delay: float = 3.0) -> void:
	await get_tree().create_timer(delay).timeout

	# Release mouse cursor before returning to menu
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	get_tree().change_scene_to_file("res://levels/main_menu/main_menu.tscn")
