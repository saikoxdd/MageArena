extends Control

# UI elements - set these in the scene editor
@onready var shots_value: Label = $Control/FlexContainer/MasterVolume/ShotsValue
@onready var deaths_value: Label = $Control/FlexContainer/EffectsVolume/DeathsValue
@onready var boss_value: Label = $Control/FlexContainer/MusicVolume2/BossValue
@onready var easter_egg_value: Label = $Control/FlexContainer/MusicVolume/EasterEggValue
@onready var legend_label: Label = $Control/FlexContainer/MusicVolume3/LegendLabel
@onready var back_button: TextureButton = $Control/FlexContainer/CharacterButton

func _ready() -> void:
	_load_statistics()

func _load_statistics() -> void:
	var stats = GameState.get_stats()

	# Update shots
	if shots_value:
		shots_value.text = str(stats["shots"])

	# Update deaths
	if deaths_value:
		deaths_value.text = str(stats["deaths"])

	# Update boss status
	if boss_value:
		boss_value.text = "YES" if stats["boss_killed"] else "NO"
		boss_value.add_theme_color_override("font_color",
			Color(0.2, 0.9, 0.2) if stats["boss_killed"] else Color(0.6, 0.6, 0.6))

	# Update easter egg status
	if easter_egg_value:
		easter_egg_value.text = "FOUND" if stats["easter_egg_found"] else "NOT FOUND"
		easter_egg_value.add_theme_color_override("font_color",
			Color(0.9, 0.8, 0.2) if stats["easter_egg_found"] else Color(0.6, 0.6, 0.6))

	# Show legend completed message
	if legend_label:
		legend_label.visible = stats["boss_killed"] and stats["easter_egg_found"]

func _on_character_button_pressed() -> void:
	get_tree().change_scene_to_file("res://levels/main_menu/main_menu.tscn")
