extends CharacterBody3D

enum AIState {
	PATROL,
	CHASE,
	ATTACK,
	RELOAD,
	KAMIKAZE
}

# Movement
const BASE_SPEED: float = 6.0
const KAMIKAZE_SPEED: float = 20.0
const KAMIKAZE_ACCELERATION: float = 25.0
const WOBBLE_FREQUENCY: float = 1.5
const WOBBLE_AMPLITUDE: float = 0.4
const HOVER_WOBBLE_AMPLITUDE: float = 0.2

# Flight heights
const FLIGHT_HEIGHT_MIN: float = 3.0
const FLIGHT_HEIGHT_MAX: float = 7.0
const PREFERRED_HEIGHT: float = 5.0

# Vision
const VISION_RANGE: float = 40.0
const FOV_ANGLE: float = 120.0

# Combat
const ATTACK_RANGE: float = 18.0
const OPTIMAL_ATTACK_DISTANCE: float = 14.0
const FIRE_RATE: float = 0.7
const MAX_AMMO: int = 12
const RELOAD_TIME: float = 2.2

# Kamikaze
const KAMIKAZE_HEALTH_THRESHOLD: float = 1.0
const KAMIKAZE_EXPLOSION_RADIUS: float = 2.0  # Explode when within this distance
const KAMIKAZE_PROJECTILE_COUNT: int = 16
const KAMIKAZE_INVULN_TIME: float = 0.8

# Patrol
const PATROL_RANGE: float = 12.0
const PATROL_WAIT_TIME: float = 1.5

@export var max_health: int = 100
@export var projectile_scene: PackedScene
@export var explosion_effect_scene: PackedScene
@export var projectile_damage: float = 10.0
@export var projectile_speed: float = 30.0

var health: float = 100.0
var current_state: AIState = AIState.PATROL
var enemy_target: Node3D = null
var can_see_enemy: bool = false
var last_known_position: Vector3 = Vector3.ZERO
var has_last_known: bool = false
var alerted: bool = false

# Patrol
var spawn_position: Vector3
var patrol_target: Vector3
var patrol_timer: float = 0.0
var waiting_at_patrol: bool = false

# Combat
var current_ammo: int = MAX_AMMO
var can_fire: bool = true
var fire_timer: float = 0.0
var is_reloading: bool = false
var reload_timer: float = 0.0

# Kamikaze
var kamikaze_mode: bool = false
var kamikaze_target_pos: Vector3
var kamikaze_invuln_timer: float = 0.0
var kamikaze_current_speed: float = 0.0
var kamikaze_started: bool = false
var really_dead: bool = false

# Flight wobble
var wobble_time: float = 0.0
var horizontal_wobble_offset: float = 0.0
var vertical_wobble_offset: float = 0.0

# Strafing
var strafe_direction: float = 0.0
var strafe_timer: float = 0.0
const STRAFE_CHANGE_TIME: float = 1.5

# Visual effects
var muzzle_flash: Node3D = null
var mesh_instance: MeshInstance3D = null
var original_materials: Array = []


func _ready() -> void:
	spawn_position = global_position
	spawn_position.y = PREFERRED_HEIGHT
	global_position.y = PREFERRED_HEIGHT
	
	mesh_instance = _find_mesh_instance(self)
	if mesh_instance:
		_store_original_materials()
	
	muzzle_flash = get_node_or_null("MuzzleFlash")
	if muzzle_flash:
		muzzle_flash.visible = false
	
	_generate_patrol_point()
	health = max_health


func _physics_process(delta: float) -> void:
	if really_dead:
		return
	
	wobble_time += delta
	_update_timers(delta)
	_check_for_player()
	
	match current_state:
		AIState.PATROL:
			_state_patrol(delta)
		AIState.CHASE:
			_state_chase(delta)
		AIState.ATTACK:
			_state_attack(delta)
		AIState.RELOAD:
			_state_reload(delta)
		AIState.KAMIKAZE:
			_state_kamikaze(delta)
	
	_apply_wobble(delta)
	move_and_slide()


func _update_timers(delta: float) -> void:
	if not can_fire:
		fire_timer -= delta
		if fire_timer <= 0:
			can_fire = true
	
	if is_reloading:
		reload_timer -= delta
		if reload_timer <= 0:
			_complete_reload()
	
	if kamikaze_invuln_timer > 0:
		kamikaze_invuln_timer -= delta
		if kamikaze_invuln_timer <= 0:
			kamikaze_started = true
	
	strafe_timer += delta
	if strafe_timer >= STRAFE_CHANGE_TIME:
		strafe_timer = 0.0
		strafe_direction = randf_range(-1.0, 1.0)


func _apply_wobble(delta: float) -> void:
	# Don't apply wobble during kamikaze mode
	if kamikaze_mode:
		return
	
	var wobble_amount = WOBBLE_AMPLITUDE
	if current_state == AIState.ATTACK:
		wobble_amount = HOVER_WOBBLE_AMPLITUDE
	
	horizontal_wobble_offset = sin(wobble_time * WOBBLE_FREQUENCY) * wobble_amount
	vertical_wobble_offset = cos(wobble_time * WOBBLE_FREQUENCY * 0.7) * wobble_amount * 0.3
	
	var right_direction = global_transform.basis.x
	velocity.x += right_direction.x * horizontal_wobble_offset * delta * 8.0
	velocity.z += right_direction.z * horizontal_wobble_offset * delta * 8.0
	velocity.y += vertical_wobble_offset * delta * 2.0
	
	var target_height = PREFERRED_HEIGHT
	var height_diff = target_height - global_position.y
	velocity.y += height_diff * delta * 5.0


func _check_for_player() -> void:
	if kamikaze_mode:
		return
	
	var player = enemy_target
	if not player or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	
	if not player:
		can_see_enemy = false
		enemy_target = null
		return
	
	var distance = global_position.distance_to(player.global_position)
	if distance > VISION_RANGE:
		can_see_enemy = false
		return
	
	var to_player = (player.global_position - global_position).normalized()
	var forward = global_transform.basis.z
	
	var dot_product = to_player.dot(forward)
	var angle = rad_to_deg(acos(clamp(dot_product, -1.0, 1.0)))
	
	if angle > FOV_ANGLE / 2.0:
		can_see_enemy = false
		return
	
	var space_state = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(global_position, player.global_position)
	query.exclude = [self]
	var result = space_state.intersect_ray(query)
	
	if not result or result.collider == player:
		can_see_enemy = true
		enemy_target = player
		last_known_position = player.global_position
		has_last_known = true
		_tint_material(Color.RED, 0.3)
		
		if current_state == AIState.PATROL:
			_change_state(AIState.CHASE)
	else:
		can_see_enemy = false


func _state_patrol(delta: float) -> void:
	patrol_timer += delta
	
	if waiting_at_patrol:
		velocity.x = 0
		velocity.z = 0
		if patrol_timer >= PATROL_WAIT_TIME:
			waiting_at_patrol = false
			patrol_timer = 0.0
			_generate_patrol_point()
	else:
		var distance = global_position.distance_to(patrol_target)
		if distance < 2.0:
			waiting_at_patrol = true
			patrol_timer = 0.0
		else:
			var direction = (patrol_target - global_position).normalized()
			direction.y = 0
			velocity.x = direction.x * BASE_SPEED * 0.5
			velocity.z = direction.z * BASE_SPEED * 0.5
			_look_smooth(patrol_target, delta)


func _state_chase(delta: float) -> void:
	if not enemy_target:
		_return_to_patrol()
		return
	
	if current_ammo == 0:
		_change_state(AIState.RELOAD)
		return
	
	var distance = global_position.distance_to(enemy_target.global_position)
	
	if distance <= ATTACK_RANGE and (can_see_enemy or alerted):
		_change_state(AIState.ATTACK)
		return
	
	var target_pos = enemy_target.global_position if can_see_enemy else last_known_position
	var direction = (target_pos - global_position).normalized()
	direction.y = 0
	
	velocity.x = direction.x * BASE_SPEED
	velocity.z = direction.z * BASE_SPEED
	_look_smooth(target_pos, delta)


func _state_attack(delta: float) -> void:
	if not enemy_target:
		_return_to_patrol()
		return
	
	if current_ammo == 0:
		_change_state(AIState.RELOAD)
		return
	
	var distance = global_position.distance_to(enemy_target.global_position)
	
	if distance > ATTACK_RANGE and not (can_see_enemy or alerted):
		_change_state(AIState.CHASE)
		return
	
	_look_smooth(enemy_target.global_position, delta)
	
	var to_enemy = enemy_target.global_position - global_position
	to_enemy.y = 0
	var distance_2d = to_enemy.length()
	
	var move_direction = Vector3.ZERO
	
	if distance_2d > OPTIMAL_ATTACK_DISTANCE + 2.0:
		move_direction = to_enemy.normalized()
	elif distance_2d < OPTIMAL_ATTACK_DISTANCE - 2.0:
		move_direction = -to_enemy.normalized()
	
	var right_vector = to_enemy.normalized().cross(Vector3.UP)
	move_direction += right_vector * strafe_direction * 0.7
	
	if move_direction.length() > 0:
		move_direction = move_direction.normalized()
		velocity.x = move_direction.x * BASE_SPEED * 0.6
		velocity.z = move_direction.z * BASE_SPEED * 0.6
	else:
		velocity.x = 0
		velocity.z = 0
	
	if can_fire and (can_see_enemy or alerted):
		_shoot()


func _state_reload(delta: float) -> void:
	if enemy_target and (can_see_enemy or alerted):
		var distance = global_position.distance_to(enemy_target.global_position)
		
		if distance < OPTIMAL_ATTACK_DISTANCE * 0.7:
			var away_dir = (global_position - enemy_target.global_position).normalized()
			away_dir.y = 0
			velocity.x = away_dir.x * BASE_SPEED * 0.5
			velocity.z = away_dir.z * BASE_SPEED * 0.5
		else:
			velocity.x = 0
			velocity.z = 0
		
		_look_smooth(enemy_target.global_position, delta)
	else:
		velocity.x = 0
		velocity.z = 0
	
	if not is_reloading:
		is_reloading = true
		reload_timer = RELOAD_TIME


func _state_kamikaze(delta: float) -> void:
	if kamikaze_invuln_timer > 0:
		velocity = Vector3.ZERO
		return
	
	# Gradually accelerate to max speed
	kamikaze_current_speed = min(kamikaze_current_speed + KAMIKAZE_ACCELERATION * delta, KAMIKAZE_SPEED)
	
	# Check if reached target position (horizontal and vertical proximity)
	var distance_to_target = global_position.distance_to(kamikaze_target_pos)
	if distance_to_target <= KAMIKAZE_EXPLOSION_RADIUS:
		print("=== REACHED TARGET - EXPLODING ===")
		print("Distance to target: ", distance_to_target)
		print("Height: ", global_position.y)
		_explode()
		queue_free()
		return
	
	var direction = (kamikaze_target_pos - global_position).normalized()
	velocity = direction * kamikaze_current_speed
	_look_smooth(kamikaze_target_pos, delta * 3.0)


func _shoot() -> void:
	if not projectile_scene:
		return
	
	current_ammo -= 1
	can_fire = false
	fire_timer = FIRE_RATE
	
	_show_muzzle_flash()
	
	var projectile = projectile_scene.instantiate()
	get_tree().current_scene.add_child(projectile)
	
	var shoot_offset = global_transform.basis.z * 1.5
	projectile.global_position = global_position + shoot_offset
	projectile.shooter = self
	
	var target_pos = enemy_target.global_position + Vector3(0, 1, 0)
	var direction = (target_pos - projectile.global_position).normalized()
	
	if projectile.has_method("launch"):
		projectile.launch(direction, projectile_speed, projectile_damage)


func _show_muzzle_flash() -> void:
	if muzzle_flash:
		muzzle_flash.visible = true
		await get_tree().create_timer(0.08).timeout
		if muzzle_flash:
			muzzle_flash.visible = false


func _complete_reload() -> void:
	is_reloading = false
	current_ammo = MAX_AMMO
	
	if (can_see_enemy or alerted) and enemy_target:
		_change_state(AIState.ATTACK)
	else:
		_change_state(AIState.CHASE)


func _activate_kamikaze() -> void:
	kamikaze_mode = true
	kamikaze_invuln_timer = KAMIKAZE_INVULN_TIME
	kamikaze_current_speed = 0.0
	kamikaze_started = false
	_change_state(AIState.KAMIKAZE)
	_tint_material(Color.DARK_RED, 0.8)
	
	if has_last_known:
		kamikaze_target_pos = last_known_position
		# Set target to ground level, not a specific height
		kamikaze_target_pos.y = 0.0
	else:
		kamikaze_target_pos = global_position
		kamikaze_target_pos.y = 0.0


func _explode() -> void:
	# Spawn ground explosion effect
	if explosion_effect_scene:
		var explosion = explosion_effect_scene.instantiate()
		get_tree().current_scene.add_child(explosion)
		explosion.global_position = global_position
		explosion.global_position.y = 0.05
	
	if not projectile_scene:
		return
	
	var angle_step = 360.0 / KAMIKAZE_PROJECTILE_COUNT
	
	for i in range(KAMIKAZE_PROJECTILE_COUNT):
		var angle = deg_to_rad(i * angle_step)
		var horizontal_dir = Vector3(cos(angle), 0, sin(angle))
		var vertical_offset = randf_range(-0.2, 0.4)
		var direction = (horizontal_dir + Vector3(0, vertical_offset, 0)).normalized()
		
		var projectile = projectile_scene.instantiate()
		get_tree().current_scene.add_child(projectile)
		projectile.global_position = global_position
		projectile.shooter = self
		
		if projectile.has_method("launch"):
			projectile.launch(direction, projectile_speed * 0.9, projectile_damage * 1.5)


func _generate_patrol_point() -> void:
	var offset = Vector3(
		randf_range(-PATROL_RANGE, PATROL_RANGE),
		0,
		randf_range(-PATROL_RANGE, PATROL_RANGE)
	)
	patrol_target = spawn_position + offset
	patrol_target.y = PREFERRED_HEIGHT


func _return_to_patrol() -> void:
	_change_state(AIState.PATROL)
	_restore_original_materials()
	alerted = false
	_generate_patrol_point()


func _change_state(new_state: AIState) -> void:
	current_state = new_state


func _look_smooth(target_pos: Vector3, delta: float) -> void:
	var look_pos = target_pos
	look_pos.y = global_position.y
	var direction = (look_pos - global_position).normalized()
	
	if direction.length() > 0.01:
		var angle_to_target = atan2(direction.x, direction.z)
		var current_rotation = rotation.y
		var angle_diff = angle_to_target - current_rotation
		
		while angle_diff > PI:
			angle_diff -= TAU
		while angle_diff < -PI:
			angle_diff += TAU
		
		rotation.y += angle_diff * delta * 6.0


func _store_original_materials() -> void:
	if not mesh_instance:
		return
	
	original_materials.clear()
	
	for i in range(mesh_instance.get_surface_override_material_count()):
		var mat = mesh_instance.get_surface_override_material(i)
		if mat:
			original_materials.append(mat.duplicate())
		else:
			original_materials.append(null)
	
	if original_materials.is_empty():
		var mesh = mesh_instance.mesh
		if mesh:
			for i in range(mesh.get_surface_count()):
				var mat = mesh.surface_get_material(i)
				if mat:
					original_materials.append(mat.duplicate())
				else:
					original_materials.append(null)


func _tint_material(tint_color: Color, intensity: float) -> void:
	if not mesh_instance:
		return
	
	for i in range(original_materials.size()):
		var original_mat = original_materials[i]
		if original_mat is StandardMaterial3D:
			var tinted_mat = original_mat.duplicate()
			var base_color = original_mat.albedo_color
			tinted_mat.albedo_color = base_color.lerp(tint_color, intensity)
			mesh_instance.set_surface_override_material(i, tinted_mat)


func _restore_original_materials() -> void:
	if not mesh_instance or original_materials.is_empty():
		return
	
	for i in range(original_materials.size()):
		mesh_instance.set_surface_override_material(i, original_materials[i])


func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node
	for child in node.get_children():
		var result = _find_mesh_instance(child)
		if result:
			return result
	return null


func _on_hitbox_entered(body: Node3D) -> void:
	if body is Projectile:
		if body.shooter == self:
			return
		
		# During kamikaze mode
		if kamikaze_mode:
			if kamikaze_invuln_timer > 0:
				return
			
			really_dead = true
			_explode()
			queue_free()
			return
		
		# Normal damage
		health -= body.damage
		if health <= KAMIKAZE_HEALTH_THRESHOLD:
			health = KAMIKAZE_HEALTH_THRESHOLD
			_activate_kamikaze()
		
		var health_label = get_node_or_null("HealthLabel")
		if health_label:
			health_label.text = "%d/%d" % [int(health), max_health]
		
		# ADDED CHECK: Only target if shooter is in "player" group
		if body.shooter and body.shooter != self and body.shooter.is_in_group("player"):
			enemy_target = body.shooter
			alerted = true
			last_known_position = body.shooter.global_position
			has_last_known = true
			
			if current_state == AIState.PATROL:
				_change_state(AIState.CHASE)
