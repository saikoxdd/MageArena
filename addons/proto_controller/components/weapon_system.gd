# weapon_system.gd
extends Node3D

#region Export Variables
@export_group("Weapon System")
@export var can_use_weapons: bool = true

@export_group("Pickup")
@export var pickup_range: float = 2.5

@export_group("Weapon Position")
@export var weapon_offset: Vector3 = Vector3(0.3, -0.5, -0.8)
@export var weapon_rotation: Vector3 = Vector3(0, 180, 0)

@export_group("Input Actions")
@export var input_pickup: String = "pickup_weapon"
@export var input_shoot: String = "shoot"
@export var input_reload: String = "reload"
#endregion

var held_weapon: Weapon = null
var player: CharacterBody3D = null

@onready var camera: Camera3D = $"../Camera3D"
@onready var camera_shake: Node = null


func _ready():
	player = get_parent().get_parent()
	check_input_mappings()
	setup_camera_shake()


func setup_camera_shake():
	camera_shake = camera.get_node_or_null("CameraShake")
	
	if not camera_shake:
		var shake_script = load("res://addons/proto_controller/components/camera_shake.gd")
		if shake_script:
			camera_shake = Node.new()
			camera_shake.name = "CameraShake"
			camera_shake.set_script(shake_script)
			camera.add_child(camera_shake)
			print("Camera shake created automatically")
		else:
			push_warning("Could not load camera_shake.gd script")


func _physics_process(_delta):
	if not can_use_weapons:
		return
	
	if Input.is_action_just_pressed(input_pickup):
		if held_weapon:
			drop_weapon()
		else:
			try_pickup_weapon()
	
	if held_weapon:
		update_weapon_position()
		
		if Input.is_action_pressed(input_shoot):
			held_weapon.shoot(camera)
		
		if Input.is_action_just_pressed(input_reload):
			held_weapon.start_reload()


func try_pickup_weapon():
	var space_state = get_world_3d().direct_space_state
	var origin = camera.global_position
	var end = origin + (-camera.global_transform.basis.z * pickup_range)
	
	var query = PhysicsRayQueryParameters3D.create(origin, end)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	
	var result = space_state.intersect_ray(query)
	
	if result and result.collider is Weapon:
		pickup_weapon(result.collider)


func pickup_weapon(weapon: Weapon):
	held_weapon = weapon
	
	var original_parent = weapon.get_parent()
	original_parent.remove_child(weapon)
	add_child(weapon)
	
	weapon.pickup()
	weapon.position = weapon_offset
	weapon.rotation_degrees = weapon_rotation
	
	if camera_shake:
		weapon.set_camera_shake(camera_shake)


func drop_weapon():
	if not held_weapon:
		return
	
	var drop_pos = camera.global_position + (-camera.global_transform.basis.z * 1.5)
	var drop_rot = player.global_rotation
	
	remove_child(held_weapon)
	get_tree().current_scene.add_child(held_weapon)
	
	held_weapon.drop(drop_pos, drop_rot)
	held_weapon = null


func update_weapon_position():
	if not held_weapon:
		return
	
	held_weapon.position = weapon_offset
	held_weapon.rotation_degrees = weapon_rotation


func get_ammo_display() -> String:
	if not held_weapon:
		return ""
	
	var ammo_info = held_weapon.get_ammo_info()
	if ammo_info.is_reloading:
		return "RELOADING..."
	else:
		return "%d / %d" % [ammo_info.current, ammo_info.reserve]


func check_input_mappings():
	if can_use_weapons and not InputMap.has_action(input_pickup):
		push_error("Weapons disabled. No InputAction found for input_pickup: " + input_pickup)
		can_use_weapons = false
	
	if can_use_weapons and not InputMap.has_action(input_shoot):
		push_error("Shooting disabled. No InputAction found for input_shoot: " + input_shoot)
	
	if can_use_weapons and not InputMap.has_action(input_reload):
		push_error("Reload disabled. No InputAction found for input_reload: " + input_reload)