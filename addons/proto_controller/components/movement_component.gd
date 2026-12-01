# movement_component.gd
extends Node
class_name MovementComponent

#region Export Variables
@export_group("Movement")
## Can we hold to run?
@export var can_sprint: bool = true
## Normal walking speed.
@export var base_speed: float = 7.0
## How fast do we run?
@export var sprint_speed: float = 10.0

@export_group("Sprint")
## Time in seconds to reach full sprint speed.
@export var sprint_acceleration_time: float = 0.5

@export_group("Air Control")
## Multiplier for movement control while in air (0.0 = no control, 1.0 = full control).
@export_range(0.0, 1.0) var air_control: float = 0.3
## How fast we can change direction in air (higher = more responsive).
@export var air_acceleration: float = 20.0
## Time after landing before full control is restored.
@export var landing_recovery_time: float = 0.2

@export_group("Input Actions")
## Name of Input Action to move Left.
@export var input_left: String = "left"
## Name of Input Action to move Right.
@export var input_right: String = "right"
## Name of Input Action to move Forward.
@export var input_forward: String = "forward"
## Name of Input Action to move Backward.
@export var input_back: String = "back"
## Name of Input Action to Sprint.
@export var input_sprint: String = "sprint"
#endregion

var current_speed: float = 0.0
var landing_recovery_timer: float = 0.0
var was_in_air: bool = false

var player: CharacterBody3D
var crouch_component: CrouchComponent


func _ready():
    player = get_parent()
    current_speed = base_speed


func handle_movement(delta: float, is_sliding: bool, is_crouching: bool) -> void:
    if is_sliding:
        return
    
    var input_dir := Input.get_vector(input_left, input_right, input_forward, input_back)
    var move_dir := (player.transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
    var target_speed := get_target_speed(delta, is_crouching)
    
    var on_floor := player.is_on_floor()
    if on_floor and was_in_air:
        landing_recovery_timer = landing_recovery_time
    was_in_air = not on_floor
    
    if landing_recovery_timer > 0:
        landing_recovery_timer -= delta
    
    if on_floor:
        if crouch_component and crouch_component.is_slide_jumping():
            handle_slide_jump_ground(move_dir, delta)
        elif landing_recovery_timer > 0:
            var recovery_factor := landing_recovery_timer / landing_recovery_time
            handle_landing_movement(move_dir, target_speed, recovery_factor, delta)
        else:
            handle_ground_movement(move_dir, target_speed)
    else:
        if crouch_component and crouch_component.is_slide_jumping():
            handle_slide_jump_air(move_dir, delta)
        else:
            handle_air_movement(move_dir, delta)


func get_target_speed(delta: float, is_crouching: bool) -> float:
    if is_crouching:
        current_speed = crouch_component.crouch_speed if crouch_component else 3.5
        return current_speed
    
    var wants_sprint := can_sprint and Input.is_action_pressed(input_sprint)
    
    if wants_sprint:
        var sprint_accel := (sprint_speed - base_speed) / sprint_acceleration_time
        current_speed = move_toward(current_speed, sprint_speed, sprint_accel * delta)
        return current_speed
    else:
        current_speed = base_speed
        return base_speed


func handle_ground_movement(move_dir: Vector3, target_speed: float) -> void:
    if move_dir:
        player.velocity.x = move_dir.x * target_speed
        player.velocity.z = move_dir.z * target_speed
    else:
        player.velocity.x = 0
        player.velocity.z = 0
        current_speed = base_speed


func handle_air_movement(move_dir: Vector3, delta: float) -> void:
    if not move_dir:
        return
    
    var target_vel := move_dir * current_speed
    var effective_accel := air_acceleration * air_control * delta
    
    player.velocity.x = move_toward(player.velocity.x, target_vel.x, effective_accel)
    player.velocity.z = move_toward(player.velocity.z, target_vel.z, effective_accel)


func handle_slide_jump_air(move_dir: Vector3, delta: float) -> void:
    """Handle air movement during a slide jump - preserve momentum with limited directional control."""
    var slide_vel := crouch_component.get_slide_jump_velocity()
    var current_horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
    
    if move_dir:
        var current_vel_2d := Vector2(player.velocity.x, player.velocity.z).normalized()
        var target_dir := Vector2(move_dir.x, move_dir.z).normalized()
        
        var reduced_control := air_control * 0.5
        var turn_speed := air_acceleration * reduced_control * delta
        var new_dir := current_vel_2d.lerp(target_dir, turn_speed / current_horizontal_speed)
        
        player.velocity.x = new_dir.x * current_horizontal_speed
        player.velocity.z = new_dir.y * current_horizontal_speed
    else:
        player.velocity.x = slide_vel.x
        player.velocity.z = slide_vel.y


func handle_slide_jump_ground(move_dir: Vector3, delta: float) -> void:
    """Handle ground movement after landing from a slide jump."""
    if not move_dir:
        var decel_rate := 15.0
        player.velocity.x = move_toward(player.velocity.x, 0, decel_rate * delta)
        player.velocity.z = move_toward(player.velocity.z, 0, decel_rate * delta)
        return
    
    var target_speed := get_target_speed(delta, false)
    var target_vel := move_dir * target_speed
    var blend_speed := 30.0
    
    player.velocity.x = move_toward(player.velocity.x, target_vel.x, blend_speed * delta)
    player.velocity.z = move_toward(player.velocity.z, target_vel.z, blend_speed * delta)


func handle_landing_movement(move_dir: Vector3, target_speed: float, recovery_factor: float, delta: float) -> void:
    if not move_dir:
        player.velocity.x = 0
        player.velocity.z = 0
        return
    
    var target_vel := move_dir * target_speed
    var blend_speed := lerpf(50.0, 5.0, recovery_factor)
    
    player.velocity.x = move_toward(player.velocity.x, target_vel.x, blend_speed * delta)
    player.velocity.z = move_toward(player.velocity.z, target_vel.z, blend_speed * delta)


func check_input_mappings():
    if not InputMap.has_action(input_left):
        push_error("No InputAction found for input_left: " + input_left)
    if not InputMap.has_action(input_right):
        push_error("No InputAction found for input_right: " + input_right)
    if not InputMap.has_action(input_forward):
        push_error("No InputAction found for input_forward: " + input_forward)
    if not InputMap.has_action(input_back):
        push_error("No InputAction found for input_back: " + input_back)
    if can_sprint and not InputMap.has_action(input_sprint):
        push_error("Sprinting disabled. No InputAction found for input_sprint: " + input_sprint)
        can_sprint = false