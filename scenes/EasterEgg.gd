extends Node3D

@export var interaction_distance: float = 3.0
@export var rotation_speed: float = 1.0
@export var hover_height: float = 0.3
@export var hover_speed: float = 2.0

var player_in_range: bool = false
var player_node: Node3D = null
var time_elapsed: float = 0.0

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

func _process(delta: float) -> void:
	time_elapsed += delta

	# Rotate the easter egg
	rotate_y(rotation_speed * delta)

	# Hover animation (bobbing up and down)
	var hover_offset = sin(time_elapsed * hover_speed) * hover_height
	position.y += hover_offset * delta

	if player_in_range and player_node:
		var distance = global_position.distance_to(player_node.global_position)
		if distance <= interaction_distance:
			# Get HUD and show custom hint for easter egg
			var hud = get_tree().get_first_node_in_group("player_hud")
			if hud and hud.has_node("InteractionHint"):
				var hint = hud.get_node("InteractionHint")
				hint.visible = true

				# Show custom text for easter egg
				if hud.has_node("InteractionHint/HintLabel"):
					var label = hud.get_node("InteractionHint/HintLabel")
					label.visible = true
					label.text = "[E] Pick up ???"

				# Hide texture if visible
				if hud.has_node("InteractionHint/HintTexture"):
					hud.get_node("InteractionHint/HintTexture").visible = false

			# Check for interact input
			if Input.is_action_just_pressed("interact"):
				_pickup_easter_egg()
		else:
			var hud = get_tree().get_first_node_in_group("player_hud")
			if hud:
				hud.hide_interaction_hint("easter_egg")
	else:
		var hud = get_tree().get_first_node_in_group("player_hud")
		if hud:
			hud.hide_interaction_hint("easter_egg")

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
			hud.hide_interaction_hint("easter_egg")

func _pickup_easter_egg() -> void:
	# Register in GameState
	GameState.register_easter_egg()

	# Hide interaction hint
	var hud = get_tree().get_first_node_in_group("player_hud")
	if hud:
		hud.hide_interaction_hint("easter_egg")

	# Play pickup animation/effect
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector3.ZERO, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tween.tween_property(self, "position:y", position.y + 2.0, 0.5).set_ease(Tween.EASE_OUT)

	tween.finished.connect(queue_free)
