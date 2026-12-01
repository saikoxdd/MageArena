# weapon.gd
extends RigidBody3D
class_name Weapon

#region Export Variables
@export_group("Weapon Info")
@export var weapon_name: String = "Pistol"

@export_group("Shooting")
@export var can_shoot: bool = true
@export var damage: float = 10.0
@export var fire_rate: float = 0.5
@export var projectile_speed: float = 50.0
@export var projectile_scene: PackedScene
@export var muzzle_flash: GPUParticles3D

@export_group("Ammo")
@export var magazine_size: int = 8
@export var max_ammo: int = 32
@export var reload_time: float = 2.0

@export_group("Reload Indicator")
@export var indicator_position: Vector3 = Vector3(0.1, 0.35, -0.3)
@export var indicator_rotation: Vector3 = Vector3(100, 100, 0)
@export var indicator_scale: float = 0.8
@export_enum("Shrink", "Explode") var finish_effect: int = 0

@export_group("Shotgun Specific")
@export var is_shotgun: bool = false
@export var pellet_count: int = 8
@export var spread_angle: float = 15.0

@export_group("Visual Effects")
@export var screen_shake_amount: float = 0.3
@export var has_weapon_aura: bool = false
@export var aura_color: Color = Color(1.0, 0.1, 0.2, 1.0)

@export_group("Audio")
@export var shoot_sound: AudioStream
@export var reload_sound: AudioStream

@export_group("Physics")
@export var drop_impulse: float = 2.0
#endregion

var is_held: bool = false
var original_parent: Node = null
var can_fire: bool = true
var fire_timer: float = 0.0

var current_ammo: int = 0
var reserve_ammo: int = 0
var is_reloading: bool = false
var reload_timer: float = 0.0
var is_finishing: bool = false
var finish_timer: float = 0.0
var finish_duration: float = 0.3

var camera_shake: Node = null
var weapon_aura: GPUParticles3D = null

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var muzzle_point: Node3D = $MuzzlePoint
@onready var audio_player: AudioStreamPlayer3D = $AudioStreamPlayer3D
@onready var reload_indicator: MeshInstance3D = null


func _ready():
	add_to_group("weapon")
	original_parent = get_parent()
	
	current_ammo = magazine_size
	reserve_ammo = max_ammo
	
	if not muzzle_point:
		muzzle_point = Node3D.new()
		muzzle_point.name = "MuzzlePoint"
		add_child(muzzle_point)
		muzzle_point.position = Vector3(0, 0, -0.8)
	
	if not muzzle_flash:
		var flash_node = get_node_or_null("MuzzleFlash")
		if flash_node and flash_node is GPUParticles3D:
			muzzle_flash = flash_node
	
	if muzzle_flash:
		setup_muzzle_shader()
	
	if has_weapon_aura:
		setup_weapon_aura()
	
	setup_reload_indicator()


func _process(delta: float):
	if not can_fire:
		fire_timer -= delta
		if fire_timer <= 0:
			can_fire = true
	
	if is_reloading:
		reload_timer -= delta
		update_reload_shader(1.0 - (reload_timer / reload_time))
		
		if reload_timer <= 0:
			start_finish_effect()
	
	if is_finishing:
		finish_timer += delta
		var finish_progress = finish_timer / finish_duration
		
		if finish_progress >= 1.0:
			complete_reload()
		else:
			update_finish_effect(finish_progress)
	
	if reload_indicator and reload_indicator.visible and is_held:
		reload_indicator.rotation_degrees = indicator_rotation


func shoot(camera: Camera3D):
	if not can_shoot or not can_fire or not is_held or is_reloading:
		return
	
	if current_ammo <= 0:
		return
	
	current_ammo -= 1
	can_fire = false
	fire_timer = fire_rate

	# Track shot in GameState
	GameState.register_shot()

	if muzzle_flash:
		align_muzzle_flash_to_camera(camera)
		muzzle_flash.emitting = true
	
	if audio_player and shoot_sound:
		audio_player.stream = shoot_sound
		audio_player.play()
	
	if camera_shake and screen_shake_amount > 0:
		camera_shake.add_trauma(screen_shake_amount)
	
	if is_shotgun:
		shoot_pellets(camera)
	else:
		shoot_single(camera)


func set_camera_shake(shake_node: Node):
	camera_shake = shake_node


func setup_weapon_aura():
	weapon_aura = GPUParticles3D.new()
	weapon_aura.name = "WeaponAura"
	weapon_aura.position = Vector3(-0.1, 0.2, 0.2)
	add_child(weapon_aura)
	
	weapon_aura.local_coords = true
	
	weapon_aura.amount = 18
	weapon_aura.lifetime = 5.0
	weapon_aura.preprocess = 2.5
	weapon_aura.explosiveness = 0.0
	weapon_aura.randomness = 0.8
	weapon_aura.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	weapon_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	
	var process_mat = ParticleProcessMaterial.new()
	process_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process_mat.emission_sphere_radius = 0.45
	process_mat.flatness = 0.2
	process_mat.direction = Vector3(0, 0, 0)
	process_mat.spread = 180.0
	process_mat.initial_velocity_min = 0.1
	process_mat.initial_velocity_max = 0.4
	process_mat.gravity = Vector3.ZERO
	process_mat.damping_min = 1.5
	process_mat.damping_max = 2.0
	
	process_mat.angular_velocity_min = -120.0
	process_mat.angular_velocity_max = 120.0
	process_mat.orbit_velocity_min = 0.05
	process_mat.orbit_velocity_max = 0.4
	
	process_mat.turbulence_enabled = true
	process_mat.turbulence_noise_strength = 2.5
	process_mat.turbulence_noise_scale = 2.0
	process_mat.turbulence_influence_min = 0.1
	process_mat.turbulence_influence_max = 0.25
	
	process_mat.scale_min = 0.3
	process_mat.scale_max = 0.45
	
	weapon_aura.process_material = process_mat
	
	var shader = load("res://shaders/weapon_aura_runes.gdshader")
	if shader:
		var shader_mat = ShaderMaterial.new()
		shader_mat.shader = shader
		shader_mat.set_shader_parameter("rune_color", aura_color)
		shader_mat.set_shader_parameter("glow_color", aura_color.darkened(0.4))
		shader_mat.set_shader_parameter("base_color", aura_color.darkened(0.7))
		shader_mat.set_shader_parameter("glow_intensity", 15.0)
		shader_mat.set_shader_parameter("rotation_speed", 1.5)
		
		var quad = QuadMesh.new()
		quad.size = Vector2(0.35, 0.35)
		quad.material = shader_mat
		weapon_aura.draw_pass_1 = quad
		
		weapon_aura.emitting = false
		print("Weapon aura with magical sigils setup for ", weapon_name)
	else:
		push_error("Failed to load weapon_aura_runes.gdshader - check file path: res://shaders/weapon_aura_runes.gdshader")


func start_reload():
	if is_reloading or is_finishing or reserve_ammo <= 0 or current_ammo >= magazine_size:
		return
	
	is_reloading = true
	reload_timer = reload_time
	
	print("Reloading %s - Ammo: %d/%d" % [weapon_name, current_ammo, reserve_ammo])
	
	if reload_indicator:
		reload_indicator.visible = true
		reload_indicator.scale = Vector3.ONE * indicator_scale
		if reload_indicator.material_override:
			reload_indicator.material_override.set_shader_parameter("fade_alpha", 1.0)
			reload_indicator.material_override.set_shader_parameter("glow_intensity", 20.0)
			reload_indicator.material_override.set_shader_parameter("rotation_speed", 1.2)
	else:
		push_error("Reload indicator not found!")
	
	if audio_player and reload_sound:
		audio_player.stream = reload_sound
		audio_player.play()


func start_finish_effect():
	is_reloading = false
	is_finishing = true
	finish_timer = 0.0


func update_finish_effect(progress: float):
	if not reload_indicator or not reload_indicator.material_override:
		return
	
	if finish_effect == 0:
		var finish_scale = 1.0 - progress
		reload_indicator.scale = Vector3.ONE * finish_scale * indicator_scale
		reload_indicator.material_override.set_shader_parameter("fade_alpha", 1.0 - progress)
	else:
		var explode_scale = 1.0 + progress * 2.0
		var fade = 1.0 - progress
		reload_indicator.scale = Vector3.ONE * explode_scale * indicator_scale
		reload_indicator.material_override.set_shader_parameter("fade_alpha", fade)
		reload_indicator.material_override.set_shader_parameter("glow_intensity", 20.0 * (1.0 + progress * 3.0))
		
		var rotation_speed = 1.2 + progress * 5.0
		reload_indicator.material_override.set_shader_parameter("rotation_speed", rotation_speed)


func complete_reload():
	is_finishing = false
	
	var ammo_needed = magazine_size - current_ammo
	var ammo_to_reload = min(ammo_needed, reserve_ammo)
	
	current_ammo += ammo_to_reload
	reserve_ammo -= ammo_to_reload
	
	if reload_indicator:
		reload_indicator.visible = false
		reload_indicator.scale = Vector3.ONE * indicator_scale


func finish_reload():
	start_finish_effect()


func setup_reload_indicator():
	reload_indicator = MeshInstance3D.new()
	reload_indicator.name = "ReloadIndicator"
	add_child(reload_indicator)
	
	var quad = QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	reload_indicator.mesh = quad
	
	reload_indicator.position = indicator_position
	reload_indicator.rotation_degrees = indicator_rotation
	reload_indicator.scale = Vector3.ONE * indicator_scale
	reload_indicator.visible = false
	reload_indicator.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reload_indicator.layers = 1
	
	var shader = load("res://shaders/reload_indicator.gdshader")
	if shader:
		var shader_mat = ShaderMaterial.new()
		shader_mat.shader = shader
		shader_mat.set_shader_parameter("progress", 0.0)
		shader_mat.set_shader_parameter("fade_alpha", 1.0)
		shader_mat.set_shader_parameter("energy_color", Color(1.0, 0.1, 0.2, 1.0))
		shader_mat.set_shader_parameter("rune_color", Color(0.9, 0.05, 0.15, 1.0))
		shader_mat.set_shader_parameter("glow_intensity", 20.0)
		shader_mat.set_shader_parameter("rotation_speed", 1.2)
		reload_indicator.material_override = shader_mat
		print("Crystal sigil reload indicator loaded successfully")
	else:
		push_error("Failed to load reload_indicator.gdshader - using fallback material")
		var fallback_mat = StandardMaterial3D.new()
		fallback_mat.albedo_color = Color(0.9, 0.1, 0.1, 1.0)
		fallback_mat.emission_enabled = true
		fallback_mat.emission = Color(0.9, 0.1, 0.1, 1.0)
		fallback_mat.emission_energy_multiplier = 3.0
		fallback_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		reload_indicator.material_override = fallback_mat


func update_reload_shader(progress: float):
	if reload_indicator and reload_indicator.material_override:
		reload_indicator.material_override.set_shader_parameter("progress", progress)


func align_muzzle_flash_to_camera(camera: Camera3D):
	var shoot_direction = -camera.global_transform.basis.z
	var process_mat = muzzle_flash.process_material as ParticleProcessMaterial
	if process_mat:
		var local_dir = global_transform.basis.inverse() * shoot_direction
		process_mat.direction = local_dir
		process_mat.gravity = Vector3.ZERO
	
	muzzle_flash.restart()
	await get_tree().process_frame


func setup_muzzle_shader():
	muzzle_flash.amount = 120
	muzzle_flash.lifetime = 0.15
	muzzle_flash.one_shot = true
	muzzle_flash.explosiveness = 1.0
	muzzle_flash.emitting = false
	
	var process_mat = ParticleProcessMaterial.new()
	process_mat.direction = Vector3(0, 0, -1)
	process_mat.spread = 40.0
	process_mat.initial_velocity_min = 30.0
	process_mat.initial_velocity_max = 60.0
	process_mat.gravity = Vector3.ZERO
	process_mat.scale_min = 0.3
	process_mat.scale_max = 0.8
	
	muzzle_flash.process_material = process_mat
	
	var shader_material = ShaderMaterial.new()
	shader_material.shader = load("res://shaders/projectiles/particle_shader.gdshader")
	
	shader_material.set_shader_parameter("start_color", Color(1.0, 0.6, 0.2, 1.0))
	shader_material.set_shader_parameter("end_color", Color(1.0, 0.2, 0.0, 0.0))
	shader_material.set_shader_parameter("glow_intensity", 12.0)
	shader_material.set_shader_parameter("scale_curve", 0.1)
	
	var quad = QuadMesh.new()
	quad.size = Vector2(0.4, 0.4)
	quad.material = shader_material
	muzzle_flash.draw_pass_1 = quad


func shoot_single(camera: Camera3D):
	if not projectile_scene:
		return

	var projectile = projectile_scene.instantiate()
	get_tree().current_scene.add_child(projectile)

	projectile.global_position = muzzle_point.global_position
	projectile.shooter = get_parent()
	var direction = -camera.global_transform.basis.z

	if projectile.has_method("launch"):
		projectile.launch(direction, projectile_speed, damage)


func shoot_pellets(camera: Camera3D):
	if not projectile_scene:
		return

	for i in range(pellet_count):
		var projectile = projectile_scene.instantiate()
		get_tree().current_scene.add_child(projectile)

		projectile.global_position = muzzle_point.global_position
		projectile.shooter = get_parent()

		var forward = -camera.global_transform.basis.z
		var right = camera.global_transform.basis.x
		var up = camera.global_transform.basis.y
		
		var spread_rad = deg_to_rad(spread_angle)
		var random_right = randf_range(-spread_rad, spread_rad)
		var random_up = randf_range(-spread_rad, spread_rad)
		
		var final_direction = (forward + right * random_right + up * random_up).normalized()

		if projectile.has_method("launch"):
			projectile.launch(final_direction, projectile_speed, damage)


func pickup():
	is_held = true
	freeze = true
	collision_layer = 0
	collision_mask = 0
	
	if weapon_aura:
		weapon_aura.emitting = true


func drop(drop_position: Vector3, drop_rotation: Vector3):
	is_held = false
	freeze = false
	collision_layer = 1
	collision_mask = 1
	
	global_position = drop_position
	global_rotation = drop_rotation
	
	apply_impulse(Vector3.FORWARD * drop_impulse)
	
	if weapon_aura:
		weapon_aura.emitting = false
	
	if is_reloading or is_finishing:
		is_reloading = false
		is_finishing = false
		reload_timer = 0.0
		finish_timer = 0.0
		if reload_indicator:
			reload_indicator.visible = false
			reload_indicator.scale = Vector3.ONE * indicator_scale


func get_ammo_info() -> Dictionary:
	return {
		"current": current_ammo,
		"reserve": reserve_ammo,
		"magazine_size": magazine_size,
		"is_reloading": is_reloading or is_finishing
	}
