extends Node2D

func _ready() -> void:
	# Always ensure cursor is visible in main menu
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _process(_delta: float) -> void:
	pass

func _on_start_pressed() -> void:
	get_tree().change_scene_to_file("res://levels/cathedral/cathedral.tscn")

func _on_character_pressed() -> void:
	get_tree().change_scene_to_file("res://levels/my_story/my_story.tscn")

func _on_options_pressed() -> void:
	get_tree().change_scene_to_file("res://levels/settings/settings.tscn")

func _on_quit_pressed() -> void:
	get_tree().quit()
