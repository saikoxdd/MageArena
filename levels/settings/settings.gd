extends Control

@onready var master_slider = $Control/FlexContainer/MasterVolume/HSlider
@onready var effects_slider = $Control/FlexContainer/EffectsVolume/HSlider
@onready var music_slider = $Control/FlexContainer/MusicVolume/HSlider

@onready var master_label = $Control/FlexContainer/MasterVolume/Label
@onready var effects_label = $Control/FlexContainer/EffectsVolume/Label
@onready var music_label = $Control/FlexContainer/MusicVolume/Label

func _ready() -> void:
	var cursor_texture = preload("res://assets/images/slider_cursor.png")
	
	_setup_slider(master_slider, cursor_texture)
	_setup_slider(effects_slider, cursor_texture)
	_setup_slider(music_slider, cursor_texture)
	
	master_slider.value = db_to_linear(AudioServer.get_bus_volume_db(0)) * 100
	effects_slider.value = db_to_linear(AudioServer.get_bus_volume_db(2)) * 100
	music_slider.value = db_to_linear(AudioServer.get_bus_volume_db(1)) * 100
	
	_update_labels()
	
	master_slider.connect("value_changed", _on_master_volume_changed)
	effects_slider.connect("value_changed", _on_effects_volume_changed)
	music_slider.connect("value_changed", _on_music_volume_changed)

func _setup_slider(slider: HSlider, texture: Texture2D) -> void:
	slider.add_theme_icon_override("grabber", texture)
	slider.add_theme_icon_override("grabber_highlight", texture)

func _on_master_volume_changed(value: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(value / 100))
	master_label.text = str(int(value)) + "%"

func _on_effects_volume_changed(value: float) -> void:
	AudioServer.set_bus_volume_db(2, linear_to_db(value / 100))
	effects_label.text = str(int(value)) + "%"

func _on_music_volume_changed(value: float) -> void:
	AudioServer.set_bus_volume_db(1, linear_to_db(value / 100))
	music_label.text = str(int(value)) + "%"

func _update_labels() -> void:
	master_label.text = str(int(master_slider.value)) + "%"
	effects_label.text = str(int(effects_slider.value)) + "%"
	music_label.text = str(int(music_slider.value)) + "%"

func _on_character_button_pressed() -> void:
	get_tree().change_scene_to_file("res://levels/main_menu/main_menu.tscn")
