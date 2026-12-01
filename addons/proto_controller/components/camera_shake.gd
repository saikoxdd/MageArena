extends Node

@export var decay: float = 5.0
@export var max_offset: Vector2 = Vector2(0.1, 0.1)
@export var max_rotation: float = 0.05

var trauma: float = 0.0
var trauma_power: int = 2

@onready var camera: Camera3D = get_parent()
var initial_rotation: Vector3 = Vector3.ZERO


func _ready():
    if camera and camera is Camera3D:
        initial_rotation = camera.rotation
    else:
        push_error("CameraShake must be child of Camera3D")


func _process(delta: float):
    if trauma > 0:
        trauma = max(trauma - decay * delta, 0)
        shake()


func add_trauma(amount: float):
    trauma = min(trauma + amount, 1.0)


func shake():
    if not camera:
        return
        
    var amount = pow(trauma, trauma_power)
    
    var offset_x = max_offset.x * amount * randf_range(-1, 1)
    var offset_y = max_offset.y * amount * randf_range(-1, 1)
    
    camera.h_offset = offset_x
    camera.v_offset = offset_y
    
    var rotation_offset = max_rotation * amount * randf_range(-1, 1)
    camera.rotation.z = initial_rotation.z + rotation_offset