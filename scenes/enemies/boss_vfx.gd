extends Node3D

@export_group("Shaders")
@export var laser_shader: Shader
@export var laser_charge_shader: Shader
@export var tracking_laser_shader: Shader
@export var ground_spell_shader: Shader
@export var explosion_shader: Shader
@export var sweeper_shader: Shader
@export var spell_circle_shader: Shader
@export var boss_aura_shader: Shader
@export var impact_shader: Shader
@export var rotating_sweep_shader: Shader

@export_group("Settings")
@export var tracking_sight_thickness: float = 0.15

var boss: Node3D
var active_effects: Array = []
var persistent_effects: Dictionary = {}
var cleanup_queue: Array = []

var charge_mesh: MeshInstance3D = null
var charge_material: ShaderMaterial = null
var charge_type: String = ""

var tracking_mesh: MeshInstance3D = null
var tracking_material: ShaderMaterial = null
var tracking_locked_direction: Vector3 = Vector3.ZERO

var moving_sweepers: Array = []
var active_explosions: Array = []

var aura_mesh: MeshInstance3D = null
var aura_material: ShaderMaterial = null

# Rotating sweep - now uses a pivot node for proper rotation
var rotating_sweep_pivot: Node3D = null
var rotating_sweep_meshes: Array = []
var rotating_sweep_materials: Array = []
var rotating_sweep_warmup_mesh: MeshInstance3D = null
var rotating_sweep_data: Dictionary = {}

const SWEEPER_SPEED: float = 15.0


func _ready() -> void:
	boss = get_parent()

	if boss:
		boss.attack_started.connect(_on_attack_started)
		boss.attack_charging.connect(_on_attack_charging)
		boss.attack_fired.connect(_on_attack_fired)
		boss.attack_ended.connect(_on_attack_ended)
		boss.phase_changed.connect(_on_phase_changed)

		_create_boss_aura()
		print("[VFX] VFX system initialized")


func _process(delta: float) -> void:
	_update_moving_sweepers(delta)
	_update_explosions(delta)
	_update_ground_spells(delta)
	_process_cleanup_queue(delta)


func _process_cleanup_queue(delta: float) -> void:
	for i in range(cleanup_queue.size() - 1, -1, -1):
		cleanup_queue[i].timer -= delta
		if cleanup_queue[i].timer <= 0:
			var item = cleanup_queue[i]
			if item.mesh and is_instance_valid(item.mesh):
				item.mesh.queue_free()
			cleanup_queue.remove_at(i)


func _update_moving_sweepers(delta: float) -> void:
	for i in range(moving_sweepers.size() - 1, -1, -1):
		var sweeper = moving_sweepers[i]
		if not sweeper.mesh or not is_instance_valid(sweeper.mesh):
			moving_sweepers.remove_at(i)
			continue

		sweeper.elapsed += delta
		
		# FIXED: Calculate absolute position to match AI hitbox exactly
		# AI uses: line_center = start_pos + direction * active_time * SWEEPER_SPEED
		sweeper.mesh.global_position = sweeper.start_pos + sweeper.direction * sweeper.elapsed * sweeper.speed

		if sweeper.elapsed >= sweeper.duration:
			sweeper.mesh.queue_free()
			moving_sweepers.remove_at(i)


func _update_explosions(delta: float) -> void:
	for i in range(active_explosions.size() - 1, -1, -1):
		var explosion = active_explosions[i]
		if not explosion.mesh or not is_instance_valid(explosion.mesh):
			active_explosions.remove_at(i)
			continue

		explosion.progress += delta * explosion.speed

		if explosion.material:
			explosion.material.set_shader_parameter("explosion_progress", explosion.progress)

		if explosion.progress >= 1.0:
			explosion.mesh.queue_free()
			active_explosions.remove_at(i)


func _update_ground_spells(delta: float) -> void:
	var keys_to_remove = []
	for key in persistent_effects.keys():
		if key.begins_with("ground_spell_"):
			var spell = persistent_effects[key]
			if not spell.mesh or not is_instance_valid(spell.mesh):
				keys_to_remove.append(key)
				continue
			if spell.material and spell.has("progress"):
				spell.progress = min(spell.progress + delta / spell.duration, 1.0)
				spell.material.set_shader_parameter("warning_progress", spell.progress)

				if spell.progress >= 1.0:
					spell.cleanup_timer = spell.get("cleanup_timer", 1.0) - delta
					if spell.cleanup_timer <= 0:
						keys_to_remove.append(key)

	for key in keys_to_remove:
		if persistent_effects.has(key):
			var effect = persistent_effects[key]
			if effect.mesh and is_instance_valid(effect.mesh):
				effect.mesh.queue_free()
			persistent_effects.erase(key)


func _on_attack_started(attack_type: String) -> void:
	print("[VFX] Attack started: ", attack_type)

	match attack_type:
		"BIG_LASER":
			_start_laser_charge(Color(1.0, 0.2, 0.3), 3.0)
			charge_type = "BIG_LASER"
		"TRACKING_LASER":
			_start_tracking_sight()
			charge_type = "TRACKING_LASER"
		"ROTATING_SWEEP":
			pass


func _on_attack_charging(attack_type: String, progress: float) -> void:
	if attack_type == "TRACKING_LASER" or attack_type == "TRACKING_LASER_BRIGHTEN":
		_update_tracking_sight(progress, attack_type == "TRACKING_LASER_BRIGHTEN")
	elif attack_type == "ROTATING_SWEEP":
		_update_rotating_sweep_warmup(progress)
	elif charge_material:
		charge_material.set_shader_parameter("charge_progress", progress)

		if charge_type == "BIG_LASER" and boss and boss.player:
			_update_charge_direction()


func _on_attack_fired(attack_type: String, data: Dictionary) -> void:
	print("[VFX] Attack fired: ", attack_type)

	match attack_type:
		"BIG_LASER":
			_create_big_laser_beam(data)
		"TRACKING_LASER":
			_fire_tracking_laser(data)
		"GROUND_SPELL_SPAWN":
			_create_ground_spell(data)
		"GROUND_SPELL_DAMAGE":
			_trigger_ground_explosion(data)
		"SWEEPER_SPAWN":
			_create_sweeper_warning(data)
		"SWEEPER_ACTIVE":
			_activate_sweeper(data)
		"ROTATING_SWEEP_WARMUP":
			_create_rotating_sweep_warmup(data)
		"ROTATING_SWEEP_START":
			_create_rotating_sweep(data)
		"ROTATING_SWEEP_UPDATE":
			_update_rotating_sweep(data)
		"ROTATING_SWEEP_END":
			_cleanup_rotating_sweep()
		"BOSS_HIT":
			_create_boss_impact(data)


func _on_attack_ended(attack_type: String) -> void:
	print("[VFX] Attack ended: ", attack_type)

	_cleanup_charge_indicator()

	match attack_type:
		"GROUND_SPELL":
			_cleanup_ground_spells()
		"SWEEPER_LINES":
			_cleanup_sweepers()
		"ROTATING_SWEEP":
			_cleanup_rotating_sweep()

	_cleanup_temporary_effects()


func _on_phase_changed(new_phase: int) -> void:
	print("[VFX] Phase changed to: ", new_phase)
	_update_boss_aura(new_phase)
	_create_phase_transition_effect(new_phase)


# ===== ROTATING SWEEP VFX (FIXED) =====

func _create_rotating_sweep_warmup(data: Dictionary) -> void:
	_cleanup_rotating_sweep()

	var position = data.get("position", boss.global_position if boss else Vector3.ZERO)
	var laser_count = data.get("laser_count", 3)

	# Ground circle warning
	var mesh = MeshInstance3D.new()
	var cylinder = CylinderMesh.new()
	cylinder.top_radius = 3.0
	cylinder.bottom_radius = 3.0
	cylinder.height = 0.1
	mesh.mesh = cylinder

	var material = StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.0, 0.4, 0.1, 0.5)
	material.emission_enabled = true
	material.emission = Color(0.0, 0.5, 0.15)
	material.emission_energy_multiplier = 2.0

	mesh.material_override = material
	add_child(mesh)

	mesh.global_position = position
	mesh.global_position.y = 0.05

	rotating_sweep_warmup_mesh = mesh

	# Add warning lines showing where lasers will be
	for i in range(laser_count):
		var angle = (float(i) / float(laser_count)) * TAU
		var line_mesh = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(0.3, 0.05, 20.0)  # Z is length, extending outward
		line_mesh.mesh = box

		var line_mat = StandardMaterial3D.new()
		line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		line_mat.albedo_color = Color(0.0, 0.3, 0.1, 0.3)
		line_mat.emission_enabled = true
		line_mat.emission = Color(0.0, 0.4, 0.1)
		line_mat.emission_energy_multiplier = 1.0

		line_mesh.material_override = line_mat
		add_child(line_mesh)

		# Position at boss center, offset along Z by half length so it extends outward
		line_mesh.global_position = position + Vector3(0, 0.1, 0)
		line_mesh.rotation.y = angle
		# Move forward so the laser starts at boss and extends outward
		line_mesh.global_position += Vector3(sin(angle), 0, cos(angle)) * 10.0

		var key = "sweep_warning_" + str(i)
		persistent_effects[key] = {"mesh": line_mesh, "material": line_mat}


func _update_rotating_sweep_warmup(progress: float) -> void:
	if rotating_sweep_warmup_mesh and is_instance_valid(rotating_sweep_warmup_mesh):
		var scale_val = 1.0 + progress * 2.0
		rotating_sweep_warmup_mesh.scale = Vector3(scale_val, 1.0, scale_val)

		var mat = rotating_sweep_warmup_mesh.material_override as StandardMaterial3D
		if mat:
			mat.emission_energy_multiplier = 2.0 + progress * 6.0
			mat.albedo_color.a = 0.5 + progress * 0.3

	for key in persistent_effects.keys():
		if key.begins_with("sweep_warning_"):
			var effect = persistent_effects[key]
			if effect.material:
				effect.material.emission_energy_multiplier = 1.0 + progress * 4.0
				effect.material.albedo_color.a = 0.3 + progress * 0.5


func _create_rotating_sweep(data: Dictionary) -> void:
	# Cleanup warmup effects
	if rotating_sweep_warmup_mesh and is_instance_valid(rotating_sweep_warmup_mesh):
		rotating_sweep_warmup_mesh.queue_free()
		rotating_sweep_warmup_mesh = null

	var keys_to_remove = []
	for key in persistent_effects.keys():
		if key.begins_with("sweep_warning_"):
			keys_to_remove.append(key)
	for key in keys_to_remove:
		var effect = persistent_effects[key]
		if effect.mesh and is_instance_valid(effect.mesh):
			effect.mesh.queue_free()
		persistent_effects.erase(key)

	var position = data.get("position", boss.global_position if boss else Vector3.ZERO)
	var height = data.get("height", 0.8)
	var length = data.get("length", 25.0)
	var thickness = data.get("thickness", 0.6)
	var laser_count = data.get("laser_count", 3)

	rotating_sweep_meshes.clear()
	rotating_sweep_materials.clear()

	# Create pivot at boss XZ position, at the specified height
	rotating_sweep_pivot = Node3D.new()
	add_child(rotating_sweep_pivot)
	rotating_sweep_pivot.global_position = Vector3(position.x, height, position.z)

	rotating_sweep_data = {
		"center": position,
		"height": height,
		"length": length,
		"laser_count": laser_count
	}

	for i in range(laser_count):
		var mesh = MeshInstance3D.new()
		var box = BoxMesh.new()
		# Box extends along local Z axis
		box.size = Vector3(thickness, thickness, length)
		mesh.mesh = box

		var material: Material
		if rotating_sweep_shader:
			var shader_mat = ShaderMaterial.new()
			shader_mat.shader = rotating_sweep_shader
			shader_mat.set_shader_parameter("sweep_progress", 0.0)
			material = shader_mat
		else:
			material = _create_fallback_rotating_sweep_material()

		mesh.material_override = material
		rotating_sweep_pivot.add_child(mesh)

		# FIXED: Each arm rotated by (i / count) * TAU around Y
		# AI checks: laser_world_angle = pivot_angle + (i / count) * TAU
		var arm_angle = (float(i) / float(laser_count)) * TAU
		mesh.rotation.y = arm_angle
		
		# Offset along the arm's forward direction (local +Z after rotation)
		# so laser extends from pivot outward
		var offset_dir = Vector3(sin(arm_angle), 0, cos(arm_angle))
		mesh.position = offset_dir * (length * 0.5)

		rotating_sweep_meshes.append(mesh)
		rotating_sweep_materials.append(material)


func _update_rotating_sweep(data: Dictionary) -> void:
	var angle = data.get("angle", 0.0)
	var progress = data.get("progress", 0.0)

	# Rotate the pivot - all child lasers rotate with it
	# AI uses: laser_world_angle = pivot_angle + initial_arm_angle
	# So setting pivot.rotation.y = angle makes everything match
	if rotating_sweep_pivot and is_instance_valid(rotating_sweep_pivot):
		rotating_sweep_pivot.rotation.y = angle

	for mat in rotating_sweep_materials:
		if mat is ShaderMaterial:
			mat.set_shader_parameter("sweep_progress", progress)


func _cleanup_rotating_sweep() -> void:
	if rotating_sweep_warmup_mesh and is_instance_valid(rotating_sweep_warmup_mesh):
		rotating_sweep_warmup_mesh.queue_free()
		rotating_sweep_warmup_mesh = null

	# Cleanup pivot (this also cleans up all child laser meshes)
	if rotating_sweep_pivot and is_instance_valid(rotating_sweep_pivot):
		rotating_sweep_pivot.queue_free()
		rotating_sweep_pivot = null

	rotating_sweep_meshes.clear()
	rotating_sweep_materials.clear()
	rotating_sweep_data.clear()

	var keys_to_remove = []
	for key in persistent_effects.keys():
		if key.begins_with("sweep_warning_"):
			keys_to_remove.append(key)
	for key in keys_to_remove:
		var effect = persistent_effects[key]
		if effect.mesh and is_instance_valid(effect.mesh):
			effect.mesh.queue_free()
		persistent_effects.erase(key)


func _create_fallback_rotating_sweep_material() -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.1, 0.6, 0.2, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(0.0, 0.8, 0.2)
	mat.emission_energy_multiplier = 8.0
	return mat


# ===== BIG LASER (FIXED - More visible) =====

func _create_big_laser_beam(data: Dictionary) -> void:
	_cleanup_charge_indicator()

	var beam_width = data.get("width", 3.0)
	var beam_distance = data.get("distance", 100.0)

	var origin = data.get("origin", boss.global_position if boss else Vector3.ZERO) + Vector3(0, 3, 0)
	var direction = data.get("direction", Vector3.FORWARD)

	# Create multiple layered meshes for better visibility
	# Layer 1: Outer glow (largest, most transparent)
	var outer_mesh = _create_laser_layer(beam_width * 2.0, beam_distance, 
		Color(1.0, 0.2, 0.1, 0.3), 8.0)
	_position_laser_mesh(outer_mesh, origin, direction, beam_distance)
	
	# Layer 2: Mid glow
	var mid_mesh = _create_laser_layer(beam_width * 1.3, beam_distance,
		Color(1.0, 0.4, 0.2, 0.6), 15.0)
	_position_laser_mesh(mid_mesh, origin, direction, beam_distance)
	
	# Layer 3: Core (brightest, smallest)
	var core_mesh = _create_laser_layer(beam_width * 0.6, beam_distance,
		Color(1.0, 0.9, 0.8, 1.0), 25.0)
	_position_laser_mesh(core_mesh, origin, direction, beam_distance)
	
	# Layer 4: Inner white-hot core
	var inner_mesh = _create_laser_layer(beam_width * 0.3, beam_distance,
		Color(1.0, 1.0, 0.95, 1.0), 35.0)
	_position_laser_mesh(inner_mesh, origin, direction, beam_distance)

	active_effects.append(outer_mesh)
	active_effects.append(mid_mesh)
	active_effects.append(core_mesh)
	active_effects.append(inner_mesh)

	# Animate fade out
	var duration = 0.6
	var tween = create_tween()
	tween.tween_interval(duration * 0.7)
	tween.tween_callback(func():
		for mesh in [outer_mesh, mid_mesh, core_mesh, inner_mesh]:
			if is_instance_valid(mesh):
				var mat = mesh.material_override as StandardMaterial3D
				if mat:
					var fade_tween = create_tween()
					fade_tween.tween_property(mat, "albedo_color:a", 0.0, duration * 0.3)
					fade_tween.tween_callback(mesh.queue_free)
	)


func _create_laser_layer(radius: float, length: float, color: Color, emission_strength: float) -> MeshInstance3D:
	var mesh = MeshInstance3D.new()
	var cylinder = CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = length
	cylinder.radial_segments = 16
	mesh.mesh = cylinder

	var material = StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = Color(color.r, color.g, color.b)
	material.emission_energy_multiplier = emission_strength
	# Additive blending for glow effect
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD

	mesh.material_override = material
	add_child(mesh)
	
	return mesh


func _position_laser_mesh(mesh: MeshInstance3D, origin: Vector3, direction: Vector3, distance: float) -> void:
	mesh.global_position = origin + direction * distance * 0.5
	mesh.look_at(origin + direction * distance, Vector3.UP)
	mesh.rotate_object_local(Vector3.RIGHT, PI / 2)


# ===== BOSS IMPACT VFX =====

func _create_boss_impact(data: Dictionary) -> void:
	var position = data.get("position", boss.global_position + Vector3(0, 2.5, 0) if boss else Vector3.ZERO)
	var damage = data.get("damage", 10.0)

	var scale_mult = clamp(damage / 20.0, 0.5, 2.0)

	var flash_mesh = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 1.5 * scale_mult
	sphere.height = 3.0 * scale_mult
	flash_mesh.mesh = sphere

	var flash_mat: Material
	if impact_shader:
		var shader_mat = ShaderMaterial.new()
		shader_mat.shader = impact_shader
		shader_mat.set_shader_parameter("impact_progress", 0.0)
		shader_mat.set_shader_parameter("impact_color", Color(1.0, 0.3, 0.1, 1.0))
		shader_mat.set_shader_parameter("glow_intensity", 15.0)
		flash_mat = shader_mat
	else:
		flash_mat = _create_fallback_impact_material()

	flash_mesh.material_override = flash_mat
	add_child(flash_mesh)
	flash_mesh.global_position = position

	var ring_mesh = MeshInstance3D.new()
	var torus = TorusMesh.new()
	torus.inner_radius = 0.8
	torus.outer_radius = 1.2
	ring_mesh.mesh = torus

	var ring_mat = StandardMaterial3D.new()
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.0, 0.5, 0.2, 0.9)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.4, 0.1)
	ring_mat.emission_energy_multiplier = 10.0

	ring_mesh.material_override = ring_mat
	add_child(ring_mesh)
	ring_mesh.global_position = position
	ring_mesh.rotation.x = PI / 2

	for i in range(6):
		var spark_mesh = MeshInstance3D.new()
		var spark_box = BoxMesh.new()
		spark_box.size = Vector3(0.1, 0.1, 0.4)
		spark_mesh.mesh = spark_box

		var spark_mat = StandardMaterial3D.new()
		spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		spark_mat.albedo_color = Color(1.0, 0.8, 0.3, 1.0)
		spark_mat.emission_enabled = true
		spark_mat.emission = Color(1.0, 0.6, 0.2)
		spark_mat.emission_energy_multiplier = 12.0

		spark_mesh.material_override = spark_mat
		add_child(spark_mesh)
		spark_mesh.global_position = position

		var angle = (float(i) / 6.0) * TAU + randf() * 0.5
		var spark_dir = Vector3(sin(angle), randf() * 0.5 + 0.2, cos(angle))

		var spark_tween = create_tween()
		spark_tween.set_parallel(true)
		spark_tween.tween_property(spark_mesh, "global_position", position + spark_dir * 3.0, 0.3)
		spark_tween.tween_property(spark_mat, "albedo_color:a", 0.0, 0.3)
		spark_tween.set_parallel(false)
		spark_tween.tween_callback(spark_mesh.queue_free)

	var flash_tween = create_tween()
	flash_tween.tween_property(flash_mesh, "scale", Vector3.ONE * 2.0 * scale_mult, 0.15)
	if flash_mat is StandardMaterial3D:
		flash_tween.parallel().tween_property(flash_mat, "albedo_color:a", 0.0, 0.15)
	flash_tween.tween_callback(flash_mesh.queue_free)

	var ring_tween = create_tween()
	ring_tween.set_parallel(true)
	ring_tween.tween_property(ring_mesh, "scale", Vector3.ONE * 4.0 * scale_mult, 0.25)
	ring_tween.tween_property(ring_mat, "albedo_color:a", 0.0, 0.25)
	ring_tween.set_parallel(false)
	ring_tween.tween_callback(ring_mesh.queue_free)

	if aura_material:
		var aura_tween = create_tween()
		aura_tween.tween_method(
			func(v): aura_material.set_shader_parameter("phase_transition", v),
			0.0, 0.8, 0.1
		)
		aura_tween.tween_method(
			func(v): aura_material.set_shader_parameter("phase_transition", v),
			0.8, 0.0, 0.2
		)


func _create_fallback_impact_material() -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.4, 0.1, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.5, 0.2)
	mat.emission_energy_multiplier = 15.0
	return mat


# ===== TRACKING SIGHT =====

func _start_tracking_sight() -> void:
	_cleanup_charge_indicator()

	var mesh = MeshInstance3D.new()
	var cylinder = CylinderMesh.new()
	cylinder.top_radius = tracking_sight_thickness
	cylinder.bottom_radius = tracking_sight_thickness
	cylinder.height = 100.0
	mesh.mesh = cylinder

	var material = ShaderMaterial.new()
	if tracking_laser_shader:
		material.shader = tracking_laser_shader
	else:
		material = _create_fallback_tracking_sight_material()

	material.set_shader_parameter("tracking_intensity", 0.0)
	material.set_shader_parameter("lock_flash", 0.0)
	material.set_shader_parameter("beam_thickness", 0.03)
	material.set_shader_parameter("sight_color", Color(1.0, 0.5, 0.0, 0.6))
	material.set_shader_parameter("lock_color", Color(1.0, 0.0, 0.0, 1.0))

	mesh.material_override = material
	add_child(mesh)

	_position_tracking_sight(mesh)

	tracking_mesh = mesh
	tracking_material = material


func _update_tracking_sight(progress: float, is_brightening: bool) -> void:
	if not tracking_mesh or not tracking_material:
		return

	if boss and boss.player:
		var direction = (boss.player.global_position - boss.global_position).normalized()
		tracking_locked_direction = direction
		_position_tracking_sight(tracking_mesh)

	tracking_material.set_shader_parameter("tracking_intensity", progress)

	if is_brightening:
		tracking_material.set_shader_parameter("lock_flash", progress)
		tracking_material.set_shader_parameter("glow_intensity", 5.0 + progress * 8.0)


func _position_tracking_sight(mesh: MeshInstance3D) -> void:
	if not boss:
		return

	var direction = boss.global_transform.basis.z
	if boss.player:
		direction = (boss.player.global_position - boss.global_position).normalized()

	var origin = boss.global_position + Vector3(0, 3, 0)
	mesh.global_position = origin + direction * 50.0
	mesh.look_at(origin + direction * 100.0, Vector3.UP)
	mesh.rotate_object_local(Vector3.RIGHT, PI / 2)


func _fire_tracking_laser(data: Dictionary) -> void:
	_cleanup_charge_indicator()

	var direction = data.get("direction", tracking_locked_direction)
	if direction == Vector3.ZERO:
		direction = Vector3.FORWARD

	var laser_data = {
		"origin": data.get("origin", boss.global_position if boss else Vector3.ZERO),
		"direction": direction,
		"width": data.get("width", 2.5),
		"distance": 100.0,
		"damage": data.get("damage", 35.0)
	}

	_create_big_laser_beam(laser_data)


# ===== CHARGE INDICATOR =====

func _start_laser_charge(color: Color, width: float) -> void:
	_cleanup_charge_indicator()

	var mesh = MeshInstance3D.new()
	var cylinder = CylinderMesh.new()
	cylinder.top_radius = width * 0.4
	cylinder.bottom_radius = width * 0.4
	cylinder.height = 100.0
	mesh.mesh = cylinder

	var material = ShaderMaterial.new()
	if laser_charge_shader:
		material.shader = laser_charge_shader
	else:
		material = _create_fallback_charge_material(color)

	material.set_shader_parameter("charge_progress", 0.0)
	material.set_shader_parameter("inner_color", Color(1.0, 0.95, 0.9, 1.0))
	material.set_shader_parameter("mid_color", color)
	material.set_shader_parameter("outer_color", Color(color.r * 0.5, color.g * 0.1, color.b * 0.2, 0.5))

	mesh.material_override = material
	add_child(mesh)

	_position_charge_indicator(mesh)

	charge_mesh = mesh
	charge_material = material


func _update_charge_direction() -> void:
	if not charge_mesh or not boss or not boss.player:
		return

	var direction = (boss.player.global_position - boss.global_position).normalized()
	var origin = boss.global_position + Vector3(0, 3, 0)

	charge_mesh.global_position = origin + direction * 50.0
	charge_mesh.look_at(origin + direction * 100.0, Vector3.UP)
	charge_mesh.rotate_object_local(Vector3.RIGHT, PI / 2)


func _position_charge_indicator(mesh: MeshInstance3D) -> void:
	if not boss:
		return

	var direction = boss.global_transform.basis.z
	if boss.player:
		direction = (boss.player.global_position - boss.global_position).normalized()

	var origin = boss.global_position + Vector3(0, 3, 0)
	mesh.global_position = origin + direction * 50.0
	mesh.look_at(origin + direction * 100.0, Vector3.UP)
	mesh.rotate_object_local(Vector3.RIGHT, PI / 2)


# ===== GROUND SPELL =====

func _create_ground_spell(data: Dictionary) -> void:
	var position = data.get("position", Vector3.ZERO)
	var radius = data.get("radius", 3.5)

	var mesh = MeshInstance3D.new()
	var cylinder = CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = 0.1
	mesh.mesh = cylinder

	var material = ShaderMaterial.new()
	if ground_spell_shader:
		material.shader = ground_spell_shader
	else:
		material = _create_fallback_spell_material()

	material.set_shader_parameter("warning_progress", 0.0)
	material.set_shader_parameter("warning_color", Color(1.0, 0.5, 0.0, 1.0))
	material.set_shader_parameter("danger_color", Color(1.0, 0.0, 0.1, 1.0))

	mesh.material_override = material
	add_child(mesh)

	mesh.global_position = position
	mesh.global_position.y = 0.1

	var key = "ground_spell_" + str(randi())
	persistent_effects[key] = {
		"mesh": mesh,
		"material": material,
		"progress": 0.0,
		"duration": boss.ground_spell_warning_time if boss else 1.2,
		"position": position,
		"cleanup_timer": 1.0
	}


func _trigger_ground_explosion(data: Dictionary) -> void:
	var position = data.get("position", Vector3.ZERO)
	var radius = data.get("radius", 3.5)

	var mesh = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = radius * 1.5
	sphere.height = radius * 3.0
	mesh.mesh = sphere

	var material = ShaderMaterial.new()
	if explosion_shader:
		material.shader = explosion_shader
	else:
		material = _create_fallback_explosion_material()

	material.set_shader_parameter("explosion_progress", 0.0)

	mesh.material_override = material
	add_child(mesh)

	mesh.global_position = position
	mesh.global_position.y = radius * 0.5

	active_explosions.append({
		"mesh": mesh,
		"material": material,
		"progress": 0.0,
		"speed": 2.0
	})


func _cleanup_ground_spells() -> void:
	var keys_to_remove = []
	for key in persistent_effects.keys():
		if key.begins_with("ground_spell_"):
			keys_to_remove.append(key)

	for key in keys_to_remove:
		var effect = persistent_effects[key]
		if effect.mesh and is_instance_valid(effect.mesh):
			effect.mesh.queue_free()
		persistent_effects.erase(key)


# ===== SWEEPER =====

func _create_sweeper_warning(data: Dictionary) -> void:
	var position = data.get("position", Vector3.ZERO)
	var direction = data.get("direction", Vector3.RIGHT)
	var height = data.get("height", 1.0)

	var mesh = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = Vector3(50.0, height, 0.5)
	mesh.mesh = box

	var material = ShaderMaterial.new()
	if sweeper_shader:
		material.shader = sweeper_shader
	else:
		material = _create_fallback_sweeper_material()

	material.set_shader_parameter("is_active", 0.0)
	material.set_shader_parameter("warning_progress", 0.0)

	mesh.material_override = material
	add_child(mesh)

	position.y = height * 0.5
	mesh.global_position = position
	mesh.rotation.y = atan2(direction.x, direction.z)

	var key = "sweeper_" + str(randi())
	persistent_effects[key] = {
		"mesh": mesh,
		"material": material,
		"direction": direction,
		"position": position,
		"key": key
	}

	var warning_time = boss.sweeper_warning_time if boss else 0.8
	var tween = create_tween()
	tween.tween_method(
		func(v):
			if material:
				material.set_shader_parameter("warning_progress", v),
		0.0, 1.0, warning_time
	)


func _activate_sweeper(data: Dictionary) -> void:
	var position = data.get("position", Vector3.ZERO)
	var direction = data.get("direction", Vector3.RIGHT)

	for key in persistent_effects.keys():
		if not key.begins_with("sweeper_"):
			continue

		var sweeper = persistent_effects[key]
		var dist = sweeper.position.distance_to(Vector3(position.x, sweeper.position.y, position.z))

		if dist < 5.0:
			if sweeper.material:
				sweeper.material.set_shader_parameter("is_active", 1.0)

			var sweeper_duration = boss.sweeper_duration if boss else 2.0
			
			# FIXED: Store start position and elapsed time for absolute positioning
			moving_sweepers.append({
				"mesh": sweeper.mesh,
				"material": sweeper.material,
				"direction": direction,
				"speed": SWEEPER_SPEED,
				"start_pos": sweeper.mesh.global_position,  # Store initial position
				"elapsed": 0.0,                              # Track elapsed time
				"duration": sweeper_duration
			})

			persistent_effects.erase(key)
			break


func _cleanup_sweepers() -> void:
	var keys_to_remove = []
	for key in persistent_effects.keys():
		if key.begins_with("sweeper_"):
			keys_to_remove.append(key)

	for key in keys_to_remove:
		var effect = persistent_effects[key]
		if effect.mesh and is_instance_valid(effect.mesh):
			effect.mesh.queue_free()
		persistent_effects.erase(key)

	for sweeper in moving_sweepers:
		if sweeper.mesh and is_instance_valid(sweeper.mesh):
			sweeper.mesh.queue_free()
	moving_sweepers.clear()


# ===== BOSS AURA =====

func _create_boss_aura() -> void:
	var mesh = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 3.0
	sphere.height = 6.0
	mesh.mesh = sphere

	var material = ShaderMaterial.new()
	if boss_aura_shader:
		material.shader = boss_aura_shader
	else:
		material = _create_fallback_aura_material()

	material.set_shader_parameter("boss_phase", 1)
	material.set_shader_parameter("phase_transition", 0.0)

	mesh.material_override = material
	add_child(mesh)

	mesh.position = Vector3(0, 2.5, 0)

	aura_mesh = mesh
	aura_material = material


func _update_boss_aura(phase: int) -> void:
	if not aura_material:
		return

	var tween = create_tween()
	tween.tween_method(
		func(v): aura_material.set_shader_parameter("phase_transition", v),
		0.0, 1.0, 0.3
	)
	tween.tween_callback(func(): aura_material.set_shader_parameter("boss_phase", phase))
	tween.tween_method(
		func(v): aura_material.set_shader_parameter("phase_transition", v),
		1.0, 0.0, 0.5
	)


func _create_phase_transition_effect(phase: int) -> void:
	var mesh = MeshInstance3D.new()
	var torus = TorusMesh.new()
	torus.inner_radius = 0.1
	torus.outer_radius = 1.0
	mesh.mesh = torus

	var material = StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.3, 0.4, 0.8)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.2, 0.3)
	material.emission_energy_multiplier = 5.0 * phase

	mesh.material_override = material
	add_child(mesh)

	mesh.position = Vector3(0, 2, 0)
	mesh.rotation.x = PI / 2

	var tween = create_tween()
	tween.tween_property(mesh, "scale", Vector3.ONE * 15.0, 0.5).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(material, "albedo_color:a", 0.0, 0.5)
	tween.tween_callback(mesh.queue_free)


# ===== CLEANUP =====

func _cleanup_charge_indicator() -> void:
	if charge_mesh and is_instance_valid(charge_mesh):
		charge_mesh.queue_free()
	charge_mesh = null
	charge_material = null

	if tracking_mesh and is_instance_valid(tracking_mesh):
		tracking_mesh.queue_free()
	tracking_mesh = null
	tracking_material = null

	charge_type = ""


func _cleanup_temporary_effects() -> void:
	for effect in active_effects:
		if effect and is_instance_valid(effect):
			effect.queue_free()
	active_effects.clear()


func force_cleanup_all() -> void:
	_cleanup_charge_indicator()
	_cleanup_temporary_effects()
	_cleanup_ground_spells()
	_cleanup_sweepers()
	_cleanup_rotating_sweep()

	for explosion in active_explosions:
		if explosion.mesh and is_instance_valid(explosion.mesh):
			explosion.mesh.queue_free()
	active_explosions.clear()

	cleanup_queue.clear()

	print("[VFX] Force cleanup completed")


# ===== FALLBACK MATERIALS =====

func _create_fallback_tracking_sight_material() -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.5, 0.0, 0.4)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.4, 0.0)
	mat.emission_energy_multiplier = 2.0
	return mat


func _create_fallback_charge_material(color: Color) -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r, color.g, color.b, 0.4)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 3.0
	return mat


func _create_fallback_spell_material() -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.3, 0.0, 0.6)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.5, 0.0)
	mat.emission_energy_multiplier = 4.0
	return mat


func _create_fallback_explosion_material() -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.8, 0.2, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.5, 0.1)
	mat.emission_energy_multiplier = 12.0
	return mat


func _create_fallback_sweeper_material() -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.5, 0.0, 0.5)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.3, 0.0)
	mat.emission_energy_multiplier = 4.0
	return mat


func _create_fallback_aura_material() -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.5, 0.0, 0.1, 0.3)
	mat.emission_enabled = true
	mat.emission = Color(0.8, 0.1, 0.2)
	mat.emission_energy_multiplier = 2.0
	return mat
