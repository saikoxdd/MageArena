extends Node3D

@export var duration: float = 1.2
@export var max_light_energy: float = 12.0
@export var light_fade_start: float = 0.4

var elapsed_time: float = 0.0
var mesh_instance: MeshInstance3D = null
var explosion_light: OmniLight3D = null
var shader_material: ShaderMaterial = null


func _ready() -> void:
	mesh_instance = get_node_or_null("ExplosionMesh")
	explosion_light = get_node_or_null("ExplosionLight")
	
	if mesh_instance:
		var material = mesh_instance.get_surface_override_material(0)
		if not material:
			material = mesh_instance.mesh.surface_get_material(0)
		
		if material is ShaderMaterial:
			shader_material = material.duplicate()
			mesh_instance.set_surface_override_material(0, shader_material)
			shader_material.set_shader_parameter("explosion_time", 0.0)
			duration = shader_material.get_shader_parameter("duration")


func _process(delta: float) -> void:
	elapsed_time += delta
	
	if shader_material:
		shader_material.set_shader_parameter("explosion_time", elapsed_time)
	
	if explosion_light:
		var progress = elapsed_time / duration
		
		if progress < light_fade_start:
			var light_progress = progress / light_fade_start
			explosion_light.light_energy = light_progress * max_light_energy
		else:
			var fade_progress = (progress - light_fade_start) / (1.0 - light_fade_start)
			explosion_light.light_energy = max_light_energy * (1.0 - fade_progress)
	
	if elapsed_time >= duration:
		queue_free()