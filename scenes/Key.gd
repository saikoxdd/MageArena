extends Node3D

@export var interaction_distance: float = 3.0

var player_in_range: bool = false
var player_node: Node3D = null

signal show_hint(hint_type: String)
signal hide_hint()

func _ready() -> void:
	# Create Area3D for detection
	var area = Area3D.new()
	area.name = "InteractionArea"
	add_child(area)

	# Create collision shape
	var collision_shape = CollisionShape3D.new()
	var shape = SphereShape3D.new()
	shape.radius = interaction_distance
	collision_shape.shape = shape
	area.add_child(collision_shape)

	# Connect signals
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)

func _process(_delta: float) -> void:
	if player_in_range and player_node:
		# Check if player is actually looking at the key and is close enough
		var distance = global_position.distance_to(player_node.global_position)
		if distance <= interaction_distance:
			# Get HUD and show hint
			var hud = get_tree().get_first_node_in_group("player_hud")
			if hud:
				hud.show_interaction_hint("key_pickup", "key")

			# Check for interact input
			if Input.is_action_just_pressed("interact"):
				_pickup_key()
		else:
			var hud = get_tree().get_first_node_in_group("player_hud")
			if hud:
				hud.hide_interaction_hint("key")
	else:
		var hud = get_tree().get_first_node_in_group("player_hud")
		if hud:
			hud.hide_interaction_hint("key")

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
			hud.hide_interaction_hint("key")

func _pickup_key() -> void:
	GameState.pickup_key()

	# Update HUD to show key icon
	var hud = get_tree().get_first_node_in_group("player_hud")
	if hud:
		hud.show_key_icon()
		hud.hide_interaction_hint("key")

	# Remove the key from the scene
	queue_free()
