extends Node3D

var elapsed_time: float = 0.0
var shader_material: ShaderMaterial = null
var duration: float = 2.0

func _ready() -> void:
	var shader_mesh = get_node("BloodExplosionShader")
	if shader_mesh:
		shader_material = shader_mesh.get_surface_override_material(0)
		if not shader_material:
			shader_material = shader_mesh.mesh.surface_get_material(0)
		
		if shader_material and shader_material is ShaderMaterial:
			duration = shader_material.get_shader_parameter("duration")
	
	get_node("BloodParticles").emitting = true
	get_node("BloodSplatter").emitting = true
	
	var timer = get_node("Timer")
	timer.wait_time = duration + 1.0
	timer.timeout.connect(_on_timer_timeout)
	timer.start()

func _process(delta: float) -> void:
	elapsed_time += delta
	
	if shader_material and shader_material is ShaderMaterial:
		shader_material.set_shader_parameter("explosion_time", elapsed_time)

func _on_timer_timeout() -> void:
	queue_free()