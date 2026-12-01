extends Node3D

@export var interaction_distance: float = 3.0
@export var next_level_scene: String = "res://levels/boss_arena/boss_arena.tscn"

var player_in_range: bool = false
var player_node: Node3D = null

func _ready() -> void:
	# Create Area3D for detection
	var area = Area3D.new()
	area.name = "InteractionArea"
	add_child(area)

	# Create collision shape
	var collision_shape = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(interaction_distance * 2, 3, interaction_distance * 2)
	collision_shape.shape = shape
	area.add_child(collision_shape)

	# Connect signals
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)

func _process(_delta: float) -> void:
	if player_in_range and player_node:
		var distance = global_position.distance_to(player_node.global_position)
		if distance <= interaction_distance:
			var hud = get_tree().get_first_node_in_group("player_hud")
			if hud:
				if GameState.has_key:
					# Player has the key - show unlock hint
					hud.show_interaction_hint("door_unlock", "door")

					# Check for interact input
					if Input.is_action_just_pressed("interact"):
						_open_door()
				else:
					# Player doesn't have the key - show locked hint
					hud.show_interaction_hint("door_locked", "door")
		else:
			var hud = get_tree().get_first_node_in_group("player_hud")
			if hud:
				hud.hide_interaction_hint("door")
	else:
		var hud = get_tree().get_first_node_in_group("player_hud")
		if hud:
			hud.hide_interaction_hint("door")

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		player_node = body

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		player_in_range = false
		player_node = null
		var hud = get_tree().get_first_node_in_group("player_hud")
		if hud:
			hud.hide_interaction_hint("door")

func _open_door() -> void:
	# Use the key
	GameState.use_key()

	# Hide key icon from HUD
	var hud = get_tree().get_first_node_in_group("player_hud")
	if hud:
		hud.hide_key_icon()
		hud.hide_interaction_hint("door")

	# Load next level
	get_tree().change_scene_to_file(next_level_scene)
