# projectile.gd
extends Area3D
class_name Projectile

var velocity: Vector3 = Vector3.ZERO
var damage: float = 10.0
var lifetime: float = 5.0
var speed: float = 50.0
var shooter: Node3D = null

@onready var mesh: MeshInstance3D = $MeshInstance3D
@onready var trail: GPUParticles3D = $Trail

@export var auto_setup_mesh: bool = true
@export var auto_setup_trail: bool = true


func _ready():
	body_entered.connect(_on_body_entered)
	
	if auto_setup_mesh:
		if not mesh:
			mesh = MeshInstance3D.new()
			mesh.name = "MeshInstance3D"
			add_child(mesh)
		
		if not mesh.mesh:
			setup_default_mesh()
	
	if trail and auto_setup_trail:
		if not trail.draw_pass_1:
			setup_trail()


func setup_default_mesh():
	var cylinder = CylinderMesh.new()
	cylinder.top_radius = 0.08
	cylinder.bottom_radius = 0.08
	cylinder.height = 0.4
	mesh.mesh = cylinder
	
	mesh.rotation_degrees.x = 90
	
	var laser_shader = load("res://shaders/projectiles/laser_projectile.gdshader")
	if laser_shader:
		var mat = ShaderMaterial.new()
		mat.shader = laser_shader
		mat.set_shader_parameter("core_color", Color(0.8, 0.1, 0.1, 1.0))
		mat.set_shader_parameter("edge_color", Color(0.4, 0.0, 0.0, 1.0))
		mat.set_shader_parameter("pulse_speed", 15.0)
		mat.set_shader_parameter("glow_intensity", 10.0)
		mat.set_shader_parameter("lightning_scale", 2.5)
		mat.set_shader_parameter("lightning_speed", 12.0)
		mesh.material_override = mat


func setup_trail():
	trail.amount = 30
	trail.lifetime = 0.4
	
	var trail_mat = ParticleProcessMaterial.new()
	trail_mat.direction = Vector3(0, 0, 1)
	trail_mat.spread = 2.0
	trail_mat.initial_velocity_min = 0.5
	trail_mat.initial_velocity_max = 1.0
	trail_mat.gravity = Vector3.ZERO
	trail_mat.scale_min = 0.08
	trail_mat.scale_max = 0.15
	trail.process_material = trail_mat
	
	var shader_mat = ShaderMaterial.new()
	shader_mat.shader = load("res://shaders/projectiles/particle_shader.gdshader")
	shader_mat.set_shader_parameter("start_color", Color(0.6, 0.1, 0.1, 1.0))
	shader_mat.set_shader_parameter("end_color", Color(0.3, 0.0, 0.0, 0.0))
	shader_mat.set_shader_parameter("glow_intensity", 8.0)
	shader_mat.set_shader_parameter("scale_curve", 0.1)
	
	var quad = QuadMesh.new()
	quad.size = Vector2(0.15, 0.15)
	quad.material = shader_mat
	trail.draw_pass_1 = quad


func _physics_process(delta: float):
	position += velocity * delta
	
	lifetime -= delta
	if lifetime <= 0:
		queue_free()


func launch(direction: Vector3, launch_speed: float, projectile_damage: float):
	velocity = direction * launch_speed
	speed = launch_speed
	damage = projectile_damage
	look_at(global_position + direction)


func _on_body_entered(body: Node3D):
	if body.has_method("take_damage"):
		body.take_damage(damage)
	
	queue_free()