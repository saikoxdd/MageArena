extends CharacterBody3D

# AI States
enum AIState {
	PATROL,
	CHASE,
	ATTACK,
	RELOAD,
	TAKE_COVER,
	IN_COVER,
	SEARCH
}

# Константы движения
const SPEED: float = 5.0
const DAMAGE_PER_HIT: int = 2
const ARRIVAL_RADIUS: float = 2.0
const TURN_OFFSET: float = 180.0

# Константы патрулирования
const PATROL_WAIT_TIME: float = 2.0
const PATROL_MOVE_TIME: float = 3.0
const PATROL_RANGE: float = 10.0

# Константы поиска
const SEARCH_TIME: float = 5.0
const SEARCH_RADIUS: float = 3.0

# Константы обнаружения
const VISION_RANGE: float = 50.0
const VISION_ANGLE: float = 90.0
const DETECTION_CHECK_INTERVAL: float = 0.2

# Константы боя
const ATTACK_RANGE: float = 15.0
const MIN_ATTACK_RANGE: float = 5.0
const COVER_SEARCH_RADIUS: float = 20.0
const LOW_HEALTH_THRESHOLD: int = 50
const MAX_BANDAGES: int = 3
const BANDAGE_HEAL_AMOUNT: int = 50
const BANDAGE_HEAL_TIME: float = 5.0

# Экспортируемые параметры
@export var health: float = 100.0
@export var max_health: int = 100
@export var projectile_scene: PackedScene
@export var death_effect_scene: PackedScene

# Состояние AI
var current_state: AIState = AIState.PATROL
var enemy_body: Node3D = null
var can_see_enemy: bool = false
var state_lock_timer: float = 0.0
var last_known_enemy_position: Vector3 = Vector3.ZERO
var has_last_known_position: bool = false

# Патрулирование
var patrol_target: Vector3 = Vector3.ZERO
var patrol_timer: float = 0.0
var is_patrol_waiting: bool = false
var spawn_position: Vector3 = Vector3.ZERO

# Поиск
var search_timer: float = 0.0

# Обнаружение
var detection_timer: float = 0.0

# Оружие и стрельба
var current_ammo: int = 8
var max_ammo: int = 8
var fire_rate: float = 1.0
var can_fire: bool = true
var fire_timer: float = 0.0
var reload_time: float = 2.0
var reload_timer: float = 0.0
var is_reloading: bool = false
var projectile_speed: float = 30.0
var projectile_damage: float = 10.0

# Укрытия
var current_cover: Node3D = null

# Лечение
var bandages_used: int = 0
var heal_timer: float = 0.0
var is_healing: bool = false

# Навигация
var nav_agent: NavigationAgent3D = null

# Анимация
var animation_player: AnimationPlayer = null

# Death
var is_dead: bool = false


func _ready() -> void:
	# Setup animation player
	animation_player = get_node("mage_default/AnimationPlayer2")
	
	# Setup navigation
	nav_agent = NavigationAgent3D.new()
	add_child(nav_agent)
	nav_agent.path_desired_distance = 2.0
	nav_agent.target_desired_distance = 2.0
	nav_agent.avoidance_enabled = false
	nav_agent.radius = 0.5
	nav_agent.height = 2.0
	nav_agent.max_speed = SPEED
	nav_agent.path_max_distance = 5.0

	call_deferred("_setup_navigation")

	spawn_position = global_position
	_generate_patrol_point()


func _find_all_character_bodies(node: Node, result: Array) -> void:
	if node is CharacterBody3D:
		result.append(node)
	for child in node.get_children():
		_find_all_character_bodies(child, result)


func _setup_navigation() -> void:
	pass


func _on_hitbox_entered(body: Node3D) -> void:
	if is_dead:
		return
		
	if body is Projectile:
		if body.shooter == self:
			return

		health = max(health - body.damage, 0)
		get_node("HealthLabel").text = "%d/%s" % [int(health), max_health]

		if body.shooter and body.shooter != self:
			enemy_body = body.shooter
			can_see_enemy = true
			last_known_enemy_position = body.shooter.global_position
			has_last_known_position = true

			if current_state == AIState.PATROL or current_state == AIState.SEARCH:
				_change_state(AIState.CHASE)

		if health <= 0:
			_die()


func _die() -> void:
	is_dead = true
	
	if death_effect_scene:
		var death_effect = death_effect_scene.instantiate()
		get_tree().current_scene.add_child(death_effect)
		death_effect.global_position = global_position
	
	queue_free()


func on_detected_enter(_body: Node3D) -> void:
	pass

func on_detected_exit(_body: Node3D) -> void:
	pass


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if not can_fire:
		fire_timer -= delta
		if fire_timer <= 0:
			can_fire = true

	if is_reloading:
		reload_timer -= delta
		if reload_timer <= 0:
			_complete_reload()

	if state_lock_timer > 0:
		state_lock_timer -= delta

	detection_timer += delta
	if detection_timer >= DETECTION_CHECK_INTERVAL:
		detection_timer = 0.0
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
		AIState.TAKE_COVER:
			_state_take_cover(delta)
		AIState.IN_COVER:
			_state_in_cover(delta)
		AIState.SEARCH:
			_state_search(delta)


# ===== ANIMATION FUNCTIONS =====
func _play_animation(anim_name: String, loop: bool = false) -> void:
	if not animation_player:
		return
	
	var current_anim = animation_player.current_animation
	if current_anim == anim_name and animation_player.is_playing():
		return
	
	animation_player.play("mage default/" + anim_name)
	
	if loop:
		animation_player.animation_set_next("mage default/" + anim_name, "mage default/" + anim_name)


func _stop_animation() -> void:
	if animation_player and animation_player.is_playing():
		animation_player.stop()


# ===== DETECTION SYSTEM =====
func _check_for_player() -> void:
	var player = enemy_body

	if not player or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")

	if not player:
		var all_bodies = []
		_find_all_character_bodies(get_tree().root, all_bodies)
		for body in all_bodies:
			if body.name == "ProtoController":
				player = body
				break

	if not player:
		can_see_enemy = false
		enemy_body = null
		return

	var distance_to_player = global_position.distance_to(player.global_position)

	if distance_to_player > VISION_RANGE:
		can_see_enemy = false
		return

	var direction_to_player = (player.global_position - global_position).normalized()
	var forward = global_transform.basis.z
	var angle = rad_to_deg(acos(forward.dot(direction_to_player)))

	if angle > VISION_ANGLE / 2:
		can_see_enemy = false
		return

	var space_state = get_world_3d().direct_space_state
	var ray_start = global_position + Vector3(0, 1.0, 0)
	var ray_end = player.global_position + Vector3(0, 1.0, 0)
	var query = PhysicsRayQueryParameters3D.create(ray_start, ray_end)
	query.exclude = [self]
	var result = space_state.intersect_ray(query)

	if not result or result.collider == player:
		can_see_enemy = true
		enemy_body = player
		last_known_enemy_position = player.global_position
		has_last_known_position = true

		if (current_state == AIState.PATROL or current_state == AIState.SEARCH) and state_lock_timer <= 0:
			_change_state(AIState.CHASE)
	else:
		can_see_enemy = false


# ===== STATE MANAGEMENT =====
func _change_state(new_state: AIState) -> void:
	current_state = new_state


# ===== AI STATE FUNCTIONS =====
func _state_patrol(_delta: float) -> void:
	var needs_heal = health < LOW_HEALTH_THRESHOLD and bandages_used < MAX_BANDAGES
	if needs_heal:
		_change_state(AIState.TAKE_COVER)
		return

	patrol_timer += _delta

	if is_patrol_waiting:
		velocity = Vector3.ZERO
		_stop_animation()
		move_and_slide()

		if patrol_timer >= PATROL_WAIT_TIME:
			is_patrol_waiting = false
			patrol_timer = 0.0
			_generate_patrol_point()
	else:
		var distance_to_target = global_position.distance_to(patrol_target)

		if distance_to_target < ARRIVAL_RADIUS or patrol_timer >= PATROL_MOVE_TIME:
			is_patrol_waiting = true
			patrol_timer = 0.0
			velocity = Vector3.ZERO
		else:
			_play_animation("mage_default_walking", true)
			_set_navigation_target(patrol_target)
			var direction = _get_navigation_direction(patrol_target)
			_look_at_target(patrol_target)
			velocity.x = direction.x * SPEED * 0.5
			velocity.z = direction.z * SPEED * 0.5

		move_and_slide()


func _state_chase(_delta: float) -> void:
	if not enemy_body or not can_see_enemy:
		if has_last_known_position:
			_change_state(AIState.SEARCH)
			search_timer = 0.0
		else:
			_change_state(AIState.PATROL)
		return

	var distance_to_enemy: float = global_position.distance_to(enemy_body.global_position)

	var needs_reload = current_ammo == 0
	var needs_heal = health < LOW_HEALTH_THRESHOLD and bandages_used < MAX_BANDAGES

	if needs_reload or needs_heal:
		_change_state(AIState.TAKE_COVER)
		return

	if distance_to_enemy <= ATTACK_RANGE:
		_change_state(AIState.ATTACK)
		return

	_play_animation("mage_default_walking", true)
	
	var target_pos: Vector3 = enemy_body.global_position
	_set_navigation_target(target_pos)
	var direction: Vector3 = _get_navigation_direction(target_pos)

	_look_at_target(target_pos)

	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED
	move_and_slide()


func _state_attack(_delta: float) -> void:
	if not enemy_body or not can_see_enemy:
		if has_last_known_position:
			_change_state(AIState.SEARCH)
			search_timer = 0.0
		else:
			_change_state(AIState.PATROL)
		return

	var distance_to_enemy: float = global_position.distance_to(enemy_body.global_position)

	var needs_reload = current_ammo == 0
	var needs_heal = health < LOW_HEALTH_THRESHOLD and bandages_used < MAX_BANDAGES

	if needs_reload or needs_heal:
		_change_state(AIState.TAKE_COVER)
		return

	if distance_to_enemy > ATTACK_RANGE:
		_change_state(AIState.CHASE)
		return

	if distance_to_enemy < MIN_ATTACK_RANGE:
		_play_animation("mage_default_walking", true)
		var target_pos: Vector3 = enemy_body.global_position
		var direction: Vector3 = (global_position - target_pos).normalized()
		velocity.x = direction.x * SPEED * 0.5
		velocity.z = direction.z * SPEED * 0.5
	else:
		velocity = Vector3.ZERO

	_look_at_target(enemy_body.global_position)

	if can_fire and current_ammo > 0:
		_shoot()
	elif current_ammo <= 0:
		_change_state(AIState.RELOAD)

	move_and_slide()


func _state_reload(_delta: float) -> void:
	velocity = Vector3.ZERO
	_stop_animation()
	move_and_slide()

	if not is_reloading:
		_start_reload()


func _state_take_cover(_delta: float) -> void:
	if current_cover == null:
		current_cover = _find_best_cover()

		if current_cover == null:
			_change_state(AIState.RELOAD)
			return

	var distance_to_cover: float = global_position.distance_to(current_cover.global_position)

	if distance_to_cover < ARRIVAL_RADIUS:
		_change_state(AIState.IN_COVER)
		return

	_play_animation("mage_default_walking", true)
	
	_set_navigation_target(current_cover.global_position)
	var direction: Vector3 = _get_navigation_direction(current_cover.global_position)

	_look_at_target(current_cover.global_position)

	velocity.x = direction.x * SPEED * 1.2
	velocity.z = direction.z * SPEED * 1.2
	move_and_slide()


func _state_in_cover(delta: float) -> void:
	velocity = Vector3.ZERO
	_stop_animation()

	if enemy_body and can_see_enemy:
		_look_at_target(enemy_body.global_position)

	move_and_slide()

	if not is_reloading and current_ammo < max_ammo:
		_start_reload()

	if not is_healing and health < LOW_HEALTH_THRESHOLD and bandages_used < MAX_BANDAGES:
		is_healing = true
		heal_timer = BANDAGE_HEAL_TIME

	if is_healing:
		heal_timer -= delta

		if heal_timer <= 0:
			is_healing = false
			health = min(health + BANDAGE_HEAL_AMOUNT, max_health)
			bandages_used += 1
			get_node("HealthLabel").text = "%d/%s" % [int(health), max_health]

	if can_see_enemy and enemy_body and not is_healing and not is_reloading:
		if can_fire and current_ammo > 0:
			_shoot()

	var healing_done = not is_healing and (bandages_used >= MAX_BANDAGES or health >= LOW_HEALTH_THRESHOLD)
	var reload_done = not is_reloading

	if healing_done and reload_done:
		current_cover = null

		if can_see_enemy and enemy_body:
			_change_state(AIState.CHASE)
		elif has_last_known_position:
			_change_state(AIState.SEARCH)
			search_timer = 0.0
		else:
			_change_state(AIState.PATROL)


func _state_search(delta: float) -> void:
	if can_see_enemy and enemy_body:
		_change_state(AIState.CHASE)
		return

	var needs_reload = current_ammo == 0
	var needs_heal = health < LOW_HEALTH_THRESHOLD and bandages_used < MAX_BANDAGES

	if needs_reload or needs_heal:
		_change_state(AIState.TAKE_COVER)
		return

	if not has_last_known_position:
		_change_state(AIState.PATROL)
		return

	var distance_to_target = global_position.distance_to(last_known_enemy_position)

	if distance_to_target < SEARCH_RADIUS or search_timer >= SEARCH_TIME:
		has_last_known_position = false
		_change_state(AIState.PATROL)
		return

	_play_animation("mage_default_walking", true)
	
	search_timer += delta
	_set_navigation_target(last_known_enemy_position)
	var direction = _get_navigation_direction(last_known_enemy_position)
	_look_at_target(last_known_enemy_position)

	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED
	move_and_slide()


# ===== COMBAT FUNCTIONS =====
func _shoot() -> void:
	if not projectile_scene:
		print("No projectile scene assigned!")
		return

	_play_animation("mage_default_attack", false)
	
	current_ammo -= 1
	can_fire = false
	fire_timer = fire_rate

	var projectile = projectile_scene.instantiate()
	get_tree().current_scene.add_child(projectile)

	projectile.global_position = global_position + Vector3(0, 1.0, 0)
	projectile.shooter = self

	var direction: Vector3 = (enemy_body.global_position - projectile.global_position).normalized()

	if projectile.has_method("launch"):
		projectile.launch(direction, projectile_speed, projectile_damage)


func _start_reload() -> void:
	is_reloading = true
	reload_timer = reload_time

func _complete_reload() -> void:
	is_reloading = false
	current_ammo = max_ammo

	if current_state == AIState.RELOAD:
		if can_see_enemy and enemy_body:
			_change_state(AIState.CHASE)
		elif has_last_known_position:
			_change_state(AIState.SEARCH)
			search_timer = 0.0
		else:
			_change_state(AIState.PATROL)


# ===== COVER SYSTEM =====
func _find_best_cover() -> Node3D:
	if not enemy_body:
		return null

	var covers = get_tree().get_nodes_in_group("cover")
	if covers.is_empty():
		return null

	var valid_covers = []
	var player_head_pos = enemy_body.global_position + Vector3(0, 1.5, 0)

	for cover in covers:
		var distance = global_position.distance_to(cover.global_position)

		if distance > COVER_SEARCH_RADIUS:
			continue

		var space_state = get_world_3d().direct_space_state
		var query = PhysicsRayQueryParameters3D.create(player_head_pos, cover.global_position)
		query.exclude = [self, enemy_body]
		var result = space_state.intersect_ray(query)

		if result and result.collider != cover:
			valid_covers.append({"cover": cover, "distance": distance})
		elif not result:
			continue

	if valid_covers.is_empty():
		return null

	valid_covers.sort_custom(func(a, b): return a.distance < b.distance)
	return valid_covers[0].cover


# ===== PATROL FUNCTIONS =====
func _generate_patrol_point() -> void:
	var random_offset = Vector3(
		randf_range(-PATROL_RANGE, PATROL_RANGE),
		0,
		randf_range(-PATROL_RANGE, PATROL_RANGE)
	)
	patrol_target = spawn_position + random_offset
	patrol_target.y = spawn_position.y


# ===== UTILITY FUNCTIONS =====
func _get_navigation_direction(target_pos: Vector3) -> Vector3:
	var direction: Vector3

	if not nav_agent:
		direction = target_pos - global_position
		direction.y = 0
		return direction.normalized() if direction.length() > 0.01 else Vector3.ZERO

	var is_finished = nav_agent.is_navigation_finished()
	var is_reachable = nav_agent.is_target_reachable()

	if not is_finished and is_reachable:
		var next_pos = nav_agent.get_next_path_position()
		direction = next_pos - global_position
		direction.y = 0

		if direction.length() > 0.01:
			return direction.normalized()

	direction = target_pos - global_position
	direction.y = 0
	return direction.normalized() if direction.length() > 0.01 else Vector3.ZERO

func _set_navigation_target(target_pos: Vector3) -> void:
	if nav_agent and is_inside_tree():
		nav_agent.target_position = target_pos

func _look_at_target(target_pos: Vector3) -> void:
	var look_target := target_pos
	look_target.y = global_position.y
	look_at(look_target)
	rotate_y(deg_to_rad(TURN_OFFSET))
