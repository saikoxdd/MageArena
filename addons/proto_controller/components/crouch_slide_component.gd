# crouch_slide_component.gd
extends Node
class_name CrouchComponent

#region Export Variables
@export_group("Crouch/Slide")
## Can we crouch?
@export var can_crouch: bool = true
## Can we slide?
@export var can_slide: bool = true

@export_group("Crouch")
## Speed while crouched.
@export var crouch_speed: float = 3.5
## How much to reduce height when crouching/sliding.
@export var crouch_height_reduction: float = 0.5

@export_group("Sliding")
## Initial speed boost when starting a slide.
@export var slide_initial_speed: float = 12.0
## How fast the slide decelerates.
@export var slide_friction: float = 8.0
## Minimum speed before slide ends automatically.
@export var slide_min_speed: float = 2.0

@export_group("Slide Jump")
## Multiplier for momentum retained when jumping out of slide (1.0 = full speed).
@export_range(0.0, 1.0) var slide_jump_momentum: float = 0.95
## How long after jumping the momentum is preserved before returning to normal movement.
@export var slide_jump_duration: float = 0.3

@export_group("Input Actions")
## Name of Input Action to Crouch/Slide.
@export var input_crouch: String = "crouch"
#endregion

var is_sliding: bool = false
var is_crouching: bool = false
var slide_direction: Vector3 = Vector3.ZERO
var slide_jump_timer: float = 0.0
var slide_jump_velocity: Vector2 = Vector2.ZERO

var player: CharacterBody3D
var collider: CollisionShape3D
var head: Node3D
var movement_component: MovementComponent

var original_collider_height: float
var original_collider_position: Vector3
var original_head_position: Vector3


func _ready():
    player = get_parent()
    collider = player.get_node("Collider")
    head = player.get_node("Head")
    
    if collider.shape is CapsuleShape3D:
        original_collider_height = collider.shape.height
    original_collider_position = collider.position
    original_head_position = head.position


func _process(delta: float):
    if slide_jump_timer > 0:
        slide_jump_timer -= delta


func handle_crouch():
    if not can_crouch:
        return
    
    if is_sliding:
        return
    
    var wants_crouch := Input.is_action_pressed(input_crouch)
    
    if wants_crouch and not is_crouching:
        start_crouch()
    elif not wants_crouch and is_crouching:
        end_crouch()


func handle_sliding(delta: float):
    if not can_slide:
        return
    
    if not is_sliding:
        if should_start_slide():
            start_slide()
        return
    
    apply_slide_friction(delta)
    
    if should_end_slide():
        end_slide()


func should_start_slide() -> bool:
    if not player.is_on_floor():
        return false
    if not Input.is_action_just_pressed(input_crouch):
        return false
    if not movement_component.can_sprint or not Input.is_action_pressed(movement_component.input_sprint):
        return false
    
    var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
    return horizontal_speed > movement_component.sprint_speed * 0.8


func start_slide():
    is_sliding = true
    is_crouching = false
    
    slide_direction = Vector3(player.velocity.x, 0, player.velocity.z).normalized()
    
    var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
    var boosted_speed := maxf(horizontal_speed, slide_initial_speed)
    player.velocity.x = slide_direction.x * boosted_speed
    player.velocity.z = slide_direction.z * boosted_speed
    
    adjust_height(true)


func apply_slide_friction(delta: float):
    var speed := Vector2(player.velocity.x, player.velocity.z).length()
    var new_speed := move_toward(speed, 0, slide_friction * delta)
    
    if new_speed > 0:
        player.velocity.x = slide_direction.x * new_speed
        player.velocity.z = slide_direction.z * new_speed
    else:
        player.velocity.x = 0
        player.velocity.z = 0


func should_end_slide() -> bool:
    if not Input.is_action_pressed(input_crouch):
        return true
    
    var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
    if horizontal_speed < slide_min_speed:
        return true
    
    if not player.is_on_floor():
        return true
    
    return false


func end_slide():
    is_sliding = false
    movement_component.current_speed = Vector2(player.velocity.x, player.velocity.z).length()
    
    if Input.is_action_pressed(input_crouch):
        is_crouching = true
        movement_component.current_speed = crouch_speed
    else:
        adjust_height(false)


func end_slide_with_jump():
    """Ends slide while preserving momentum for a jump."""
    is_sliding = false
    
    var current_horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
    slide_jump_velocity = Vector2(player.velocity.x, player.velocity.z) * slide_jump_momentum
    slide_jump_timer = slide_jump_duration
    
    movement_component.current_speed = current_horizontal_speed * slide_jump_momentum
    
    adjust_height(false)


func is_slide_jumping() -> bool:
    return slide_jump_timer > 0


func get_slide_jump_velocity() -> Vector2:
    return slide_jump_velocity


func start_crouch():
    is_crouching = true
    movement_component.current_speed = crouch_speed
    adjust_height(true)


func end_crouch():
    is_crouching = false
    movement_component.current_speed = movement_component.base_speed
    adjust_height(false)


func adjust_height(lowered: bool):
    if not collider.shape is CapsuleShape3D:
        return
    
    var capsule := collider.shape as CapsuleShape3D
    
    if lowered:
        capsule.height = original_collider_height - crouch_height_reduction
        collider.position.y = original_collider_position.y - (crouch_height_reduction / 2.0)
        head.position.y = original_head_position.y - crouch_height_reduction
    else:
        capsule.height = original_collider_height
        collider.position.y = original_collider_position.y
        head.position.y = original_head_position.y


func check_input_mappings():
    if (can_slide or can_crouch) and not InputMap.has_action(input_crouch):
        push_error("Crouch/Slide disabled. No InputAction found for input_crouch: " + input_crouch)
        can_slide = false
        can_crouch = false