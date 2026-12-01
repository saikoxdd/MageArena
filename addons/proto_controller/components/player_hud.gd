extends CanvasLayer

@export_group("Health Bar")
@export var bar_width: float = 300.0
@export var bar_height: float = 25.0
@export var bar_margin: Vector2 = Vector2(20, 20)
@export var background_color: Color = Color(0.2, 0.2, 0.2, 0.8)
@export var health_color: Color = Color(0.8, 0.2, 0.2, 1.0)
@export var health_low_color: Color = Color(1.0, 0.3, 0.1, 1.0)
@export var border_color: Color = Color(0.9, 0.9, 0.9, 1.0)
@export var low_health_threshold: float = 0.3

@export_group("Animation")
@export var damage_flash_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var smooth_speed: float = 8.0

var player: CharacterBody3D = null
var displayed_health: float = 1.0
var target_health: float = 1.0
var is_flashing: bool = false

var health_bar_bg: ColorRect
var health_bar_fill: ColorRect
var health_bar_border: ReferenceRect
var health_label: Label
var death_screen: Control
var win_screen: Control

# Interaction hints
var interaction_hint: Control
var hint_label: Label
var hint_texture: TextureRect
var current_hint_source: String = ""

# Key icon
var key_icon: Control


func _ready():
	_create_health_bar()
	_create_death_screen()
	_create_win_screen()
	_create_interaction_hint()
	_create_key_icon()
	call_deferred("_find_player")
	add_to_group("player_hud")


func _process(delta: float):
	if not player:
		_find_player()
		return
	
	displayed_health = lerpf(displayed_health, target_health, smooth_speed * delta)
	_update_health_bar()


func _find_player() -> void:
	player = get_tree().get_first_node_in_group("player")
	if player:
		if player.has_signal("health_changed"):
			if not player.health_changed.is_connected(_on_health_changed):
				player.health_changed.connect(_on_health_changed)
		if player.has_signal("player_died"):
			if not player.player_died.is_connected(_on_player_died):
				player.player_died.connect(_on_player_died)
		
		if "current_health" in player and "max_health" in player:
			target_health = player.current_health / player.max_health
			displayed_health = target_health
		
		_update_health_bar()


func _create_health_bar() -> void:
	health_bar_bg = ColorRect.new()
	health_bar_bg.color = background_color
	health_bar_bg.size = Vector2(bar_width, bar_height)
	health_bar_bg.position = bar_margin
	add_child(health_bar_bg)
	
	health_bar_fill = ColorRect.new()
	health_bar_fill.color = health_color
	health_bar_fill.size = Vector2(bar_width - 4, bar_height - 4)
	health_bar_fill.position = bar_margin + Vector2(2, 2)
	add_child(health_bar_fill)
	
	health_bar_border = ReferenceRect.new()
	health_bar_border.size = Vector2(bar_width, bar_height)
	health_bar_border.position = bar_margin
	health_bar_border.border_color = border_color
	health_bar_border.border_width = 2.0
	health_bar_border.editor_only = false
	add_child(health_bar_border)
	
	health_label = Label.new()
	health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	health_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	health_label.size = Vector2(bar_width, bar_height)
	health_label.position = bar_margin
	health_label.add_theme_font_size_override("font_size", 14)
	health_label.add_theme_color_override("font_color", Color.WHITE)
	health_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	health_label.add_theme_constant_override("shadow_offset_x", 1)
	health_label.add_theme_constant_override("shadow_offset_y", 1)
	add_child(health_label)
	
	# Set initial state
	health_bar_fill.color = health_color
	_update_health_bar()


func _create_death_screen() -> void:
	death_screen = Control.new()
	death_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	death_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death_screen.visible = false
	add_child(death_screen)

	var overlay = ColorRect.new()
	overlay.color = Color(0.1, 0, 0, 0.7)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death_screen.add_child(overlay)

	var vbox = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.anchor_left = 0.5
	vbox.anchor_right = 0.5
	vbox.anchor_top = 0.5
	vbox.anchor_bottom = 0.5
	vbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	death_screen.add_child(vbox)

	var death_label = Label.new()
	death_label.text = "YOU DIED"
	death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_label.add_theme_font_size_override("font_size", 64)
	death_label.add_theme_color_override("font_color", Color(0.8, 0.1, 0.1))
	vbox.add_child(death_label)

	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	vbox.add_child(spacer)

	var restart_label = Label.new()
	restart_label.text = "Press JUMP to restart"
	restart_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	restart_label.add_theme_font_size_override("font_size", 24)
	restart_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	vbox.add_child(restart_label)


func _create_win_screen() -> void:
	win_screen = Control.new()
	win_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	win_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win_screen.visible = false
	add_child(win_screen)

	var overlay = ColorRect.new()
	overlay.color = Color(0, 0.1, 0, 0.7)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win_screen.add_child(overlay)

	var vbox = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.anchor_left = 0.5
	vbox.anchor_right = 0.5
	vbox.anchor_top = 0.5
	vbox.anchor_bottom = 0.5
	vbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	win_screen.add_child(vbox)

	var win_label = Label.new()
	win_label.text = "YOU WIN"
	win_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_label.add_theme_font_size_override("font_size", 64)
	win_label.add_theme_color_override("font_color", Color(0.1, 0.8, 0.1))
	vbox.add_child(win_label)

	var spacer = Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	vbox.add_child(spacer)

	var continue_label = Label.new()
	continue_label.text = "Returning to main menu..."
	continue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	continue_label.add_theme_font_size_override("font_size", 24)
	continue_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	vbox.add_child(continue_label)


func _update_health_bar() -> void:
	if not health_bar_fill:
		return
	
	var fill_width = (bar_width - 4) * displayed_health
	health_bar_fill.size.x = max(0, fill_width)
	
	if displayed_health <= low_health_threshold and displayed_health > 0:
		var pulse = (sin(Time.get_ticks_msec() * 0.008) + 1.0) * 0.5
		health_bar_fill.color = health_low_color.lerp(health_color, pulse * 0.3)
	elif not is_flashing:
		health_bar_fill.color = health_color
	
	if player and "current_health" in player and "max_health" in player:
		health_label.text = "%d / %d" % [int(player.current_health), int(player.max_health)]
	else:
		health_label.text = "%d%%" % [int(displayed_health * 100)]


func _on_health_changed(current: float, maximum: float) -> void:
	var new_percent = current / maximum if maximum > 0 else 0
	
	if new_percent < target_health:
		_flash_damage()
	
	target_health = new_percent


func _flash_damage() -> void:
	if is_flashing:
		return
	
	is_flashing = true
	
	var tween = create_tween()
	tween.tween_property(health_bar_fill, "color", damage_flash_color, 0.05)
	tween.tween_property(health_bar_fill, "color", health_color, 0.15)
	tween.tween_callback(func(): is_flashing = false)


func _on_player_died() -> void:
	health_bar_fill.color = Color(0.3, 0.3, 0.3, 1.0)
	health_label.text = "DEAD"

	# Hide all interaction hints
	hide_interaction_hint()

	death_screen.visible = true
	death_screen.modulate.a = 0

	var tween = create_tween()
	tween.tween_property(death_screen, "modulate:a", 1.0, 0.5)


func show_win_screen() -> void:
	# Hide all interaction hints
	hide_interaction_hint()

	win_screen.visible = true
	win_screen.modulate.a = 0

	var tween = create_tween()
	tween.tween_property(win_screen, "modulate:a", 1.0, 0.5)

	# Use GameState to handle delayed return to menu (it's an autoload so it's always available)
	if GameState.has_method("return_to_main_menu_delayed"):
		GameState.return_to_main_menu_delayed(3.0)


func _create_interaction_hint() -> void:
	interaction_hint = Control.new()
	interaction_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	interaction_hint.anchor_top = 0.7
	interaction_hint.anchor_bottom = 0.7
	interaction_hint.visible = false
	add_child(interaction_hint)

	# Background panel - increased size
	var panel = Panel.new()
	panel.custom_minimum_size = Vector2(250, 100)
	panel.position = Vector2(-125, -50)
	interaction_hint.add_child(panel)

	# Text hint (for E key prompts)
	hint_label = Label.new()
	hint_label.text = "[E]"
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.size = Vector2(250, 100)
	hint_label.position = Vector2(-125, -50)
	hint_label.add_theme_font_size_override("font_size", 32)
	hint_label.add_theme_color_override("font_color", Color.WHITE)
	interaction_hint.add_child(hint_label)

	# Texture hint (for key_red.png)
	hint_texture = TextureRect.new()
	hint_texture.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	hint_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hint_texture.size = Vector2(250, 100)
	hint_texture.position = Vector2(-125, -50)
	hint_texture.visible = false
	interaction_hint.add_child(hint_texture)


func _create_key_icon() -> void:
	key_icon = Control.new()
	key_icon.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	key_icon.position = Vector2(-100, 20)
	key_icon.size = Vector2(80, 80)
	key_icon.visible = false
	add_child(key_icon)

	# Background
	var bg = ColorRect.new()
	bg.color = Color(0.2, 0.2, 0.2, 0.8)
	bg.size = Vector2(80, 80)
	key_icon.add_child(bg)

	# Border
	var border = ReferenceRect.new()
	border.size = Vector2(80, 80)
	border.border_color = Color(0.9, 0.8, 0.2, 1.0)
	border.border_width = 2.0
	border.editor_only = false
	key_icon.add_child(border)

	# Key image - centered
	var key_texture = TextureRect.new()
	var texture = load("res://assets/images/key.png")
	if texture:
		key_texture.texture = texture
		key_texture.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		key_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		key_texture.position = Vector2(8, 8)
		key_texture.size = Vector2(64, 64)
		key_icon.add_child(key_texture)


func show_interaction_hint(hint_type: String, source: String = "") -> void:
	if not interaction_hint:
		return

	current_hint_source = source

	match hint_type:
		"key_pickup":
			hint_label.visible = true
			hint_texture.visible = false
			hint_label.text = "[E] Pick up key"
			hint_label.add_theme_color_override("font_color", Color.WHITE)
		"door_locked":
			# Show red key image instead of text
			hint_label.visible = false
			hint_texture.visible = true
			var red_key_texture = load("res://assets/images/key_red.png")
			if red_key_texture:
				hint_texture.texture = red_key_texture
		"door_unlock":
			hint_label.visible = true
			hint_texture.visible = false
			hint_label.text = "[E] Open door"
			hint_label.add_theme_color_override("font_color", Color.WHITE)

	interaction_hint.visible = true


func hide_interaction_hint(source: String = "") -> void:
	if interaction_hint:
		# Only hide if the source matches or if no source is specified
		if source == "" or source == current_hint_source:
			interaction_hint.visible = false
			current_hint_source = ""


func show_key_icon() -> void:
	if key_icon:
		key_icon.visible = true


func hide_key_icon() -> void:
	if key_icon:
		key_icon.visible = false
