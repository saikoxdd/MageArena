extends CharacterBody3D

#region Export Variables
@export_group("Core Settings")
## Can we move around?
@export var can_move: bool = true
## Are we affected by gravity?
@export var has_gravity: bool = true
## Can we press to jump?
@export var can_jump: bool = true

@export_group("Health")
## Maximum health points
@export var max_health: float = 100.0
## Brief invincibility after taking damage
@export var invincibility_time: float = 0.5

@export_group("Jump")
## Speed of jump.
@export var jump_velocity: float = 4.5

@export_group("Look")
## Look around rotation speed.
@export var look_speed: float = 0.002

@export_group("Input Actions")
## Name of Input Action to Jump.
@export var input_jump: String = "ui_accept"
#endregion

var mouse_captured: bool = false
var look_rotation: Vector2

var current_health: float
var is_invincible: bool = false
var is_dead: bool = false

signal health_changed(current: float, maximum: float)
signal player_died()

@onready var head: Node3D = $Head
@onready var movement_component: MovementComponent = $MovementComponent
@onready var crouch_component: CrouchComponent = $CrouchComponent


func _ready():
	check_input_mappings()
	look_rotation.y = rotation.y
	look_rotation.x = head.rotation.x
	
	current_health = max_health
	add_to_group("player")
	
	movement_component.crouch_component = crouch_component
	crouch_component.movement_component = movement_component
	
	# Emit initial health for UI
	call_deferred("_emit_initial_health")


func _emit_initial_health():
	emit_signal("health_changed", current_health, max_health)


func _unhandled_input(event: InputEvent):
	if is_dead:
		if Input.is_action_just_pressed("ui_accept"):
			restart_game()
		return
	
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		capture_mouse()
	if Input.is_key_pressed(KEY_ESCAPE):
		release_mouse()
	
	if mouse_captured and event is InputEventMouseMotion:
		rotate_look(event.relative)


func _physics_process(delta: float):
	if is_dead:
		return
	
	handle_gravity(delta)
	
	if crouch_component:
		crouch_component.handle_crouch()
		crouch_component.handle_sliding(delta)
	
	handle_jump()
	
	if movement_component and can_move:
		var is_sliding = crouch_component.is_sliding if crouch_component else false
		var is_crouching = crouch_component.is_crouching if crouch_component else false
		movement_component.handle_movement(delta, is_sliding, is_crouching)
	
	move_and_slide()


func handle_gravity(delta: float):
	if has_gravity and not is_on_floor():
		velocity += get_gravity() * delta


func handle_jump():
	if not can_jump:
		return
	
	if Input.is_action_just_pressed(input_jump) and is_on_floor():
		if crouch_component:
			if crouch_component.is_sliding:
				crouch_component.end_slide_with_jump()
				velocity.y = jump_velocity
				return
			if crouch_component.is_crouching:
				crouch_component.end_crouch()
		velocity.y = jump_velocity


func rotate_look(rot_input: Vector2):
	look_rotation.x -= rot_input.y * look_speed
	look_rotation.x = clamp(look_rotation.x, deg_to_rad(-85), deg_to_rad(85))
	look_rotation.y -= rot_input.x * look_speed
	transform.basis = Basis()
	rotate_y(look_rotation.y)
	head.transform.basis = Basis()
	head.rotate_x(look_rotation.x)


func capture_mouse():
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	mouse_captured = true


func release_mouse():
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	mouse_captured = false


func take_damage(damage: float) -> void:
	if is_invincible or is_dead:
		return
	
	current_health = max(0, current_health - damage)
	emit_signal("health_changed", current_health, max_health)
	
	var cam = head.get_node_or_null("Camera3D")
	if cam:
		var shake = cam.get_node_or_null("CameraShake")
		if shake and shake.has_method("add_trauma"):
			shake.add_trauma(clamp(damage / 50.0, 0.2, 0.8))
	
	if current_health <= 0:
		_die()
	else:
		_start_invincibility()


func _start_invincibility() -> void:
	is_invincible = true
	
	var mesh = get_node_or_null("Mesh")
	if mesh:
		var tween = create_tween()
		tween.set_loops(3)
		tween.tween_property(mesh, "visible", false, 0.08)
		tween.tween_property(mesh, "visible", true, 0.08)
	
	await get_tree().create_timer(invincibility_time).timeout
	is_invincible = false


func _die() -> void:
	if is_dead:
		return

	is_dead = true
	can_move = false
	can_jump = false
	velocity = Vector3.ZERO

	# Track death in GameState
	GameState.register_death()

	# Disable weapon system
	var weapon_system = head.get_node_or_null("WeaponSystem")
	if weapon_system and "can_use_weapons" in weapon_system:
		weapon_system.can_use_weapons = false

	emit_signal("player_died")
	print("[PLAYER] Died!")


func restart_game() -> void:
	get_tree().reload_current_scene()


func heal(amount: float) -> void:
	if is_dead:
		return
	current_health = min(max_health, current_health + amount)
	emit_signal("health_changed", current_health, max_health)


func get_health_percent() -> float:
	return current_health / max_health


func check_input_mappings():
	if can_jump and not InputMap.has_action(input_jump):
		push_error("Jumping disabled. No InputAction found for input_jump: " + input_jump)
		can_jump = false
	
	if movement_component:
		movement_component.check_input_mappings()
	
	if crouch_component:
		crouch_component.check_input_mappings()
