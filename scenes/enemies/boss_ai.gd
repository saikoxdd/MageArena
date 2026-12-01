extends CharacterBody3D

signal attack_started(attack_type: String)
signal attack_charging(attack_type: String, progress: float)
signal attack_fired(attack_type: String, data: Dictionary)
signal attack_ended(attack_type: String)
signal phase_changed(new_phase: int)

enum BossState {
	IDLE,
	CHOOSING_ATTACK,
	ATTACKING,
	VULNERABLE,
	DEFEATED
}

enum AttackType {
	BIG_LASER,
	TRACKING_LASER,
	GROUND_SPELL,
	HATCH_ACTIVATION,
	SWEEPER_LINES,
	ROTATING_SWEEP  # NEW: Rotating laser player must jump over
}

@export_group("Boss Stats")
@export var max_health: int = 1000
@export var phase_2_threshold: float = 0.66
@export var phase_3_threshold: float = 0.33

@export_group("Behavior")
@export var vulnerable_duration: float = 2.0
@export var attack_cooldown: float = 1.5

@export_group("Vision")
@export var detection_range: float = 50.0
@export var always_track_player: bool = true

@export_group("Big Laser Attack")
@export var big_laser_charge_time: float = 0.6
@export var big_laser_fire_duration: float = 0.4
@export var big_laser_damage: float = 50.0
@export var big_laser_width: float = 3.0
@export var big_laser_max_distance: float = 100.0

@export_group("Tracking Laser Attack")
@export var tracking_laser_track_time: float = 1.5
@export var tracking_laser_brighten_time: float = 0.5
@export var tracking_laser_lock_time: float = 0.3
@export var tracking_laser_damage: float = 35.0
@export var tracking_laser_width: float = 1.5

@export_group("Ground Spell Attack")
@export var ground_spell_warning_time: float = 1.2
@export var ground_spell_radius: float = 3.5
@export var ground_spell_damage: float = 40.0
@export var ground_spell_count: int = 3

@export_group("Hatch Activation")
@export var hatch_open_delay: float = 0.5
@export var hatch_open_duration: float = 1.5
@export var hatch_stay_open_time: float = 5.0
@export var hatch_damage_per_second: float = 20.0
@export var hatch_random_activation: bool = true
@export var hatch_activation_min_interval: float = 10.0
@export var hatch_activation_max_interval: float = 20.0

@export_group("Sweeper Lines Attack")
@export var sweeper_warning_time: float = 0.8
@export var sweeper_duration: float = 2.0
@export var sweeper_damage: float = 30.0
@export var sweeper_height: float = 1.0
@export var sweeper_count: int = 3
@export var sweeper_delay_between: float = 0.5

@export_group("Rotating Sweep Attack")
@export var rotating_sweep_warmup: float = 1.0        # Time before laser appears
@export var rotating_sweep_duration: float = 6.0      # Total rotation time
@export var rotating_sweep_rotations: float = 2.0     # Number of full rotations
@export var rotating_sweep_height: float = 0.8        # Height player must jump over
@export var rotating_sweep_length: float = 25.0       # Laser reach
@export var rotating_sweep_damage: float = 35.0
@export var rotating_sweep_thickness: float = 0.6
@export var rotating_sweep_count: int = 3             # Number of laser arms

var current_state: BossState = BossState.IDLE
var current_health: float
var current_phase: int = 1
var player: Node3D = null

var current_attack: AttackType
var attack_timer: float = 0.0
var state_timer: float = 0.0
var available_attacks: Array[AttackType] = []

var attack_data: Dictionary = {}

var hatch_activation_timer: float = 0.0
var hatch_activation_in_progress: bool = false
var hatch_attack_data: Dictionary = {}

const SWEEPER_SPEED: float = 15.0


func _ready() -> void:
	current_health = max_health
	_update_available_attacks()
	_find_player()
	_change_state(BossState.IDLE)

	if hatch_random_activation:
		hatch_activation_timer = randf_range(hatch_activation_min_interval, hatch_activation_max_interval)

	print("=== BOSS INITIALIZED ===")
	print("Boss Health: ", current_health, "/", max_health)
	print("Available attacks: ", available_attacks.size())


func _physics_process(delta: float) -> void:
	if current_state == BossState.DEFEATED:
		return

	if not player or not is_instance_valid(player):
		_find_player()

	if always_track_player and player and current_state != BossState.ATTACKING:
		_look_at_player(delta)

	state_timer += delta

	if hatch_random_activation:
		_update_hatch_random_activation(delta)

	match current_state:
		BossState.IDLE:
			_state_idle(delta)
		BossState.CHOOSING_ATTACK:
			_state_choosing_attack(delta)
		BossState.ATTACKING:
			_state_attacking(delta)
		BossState.VULNERABLE:
			_state_vulnerable(delta)


func _change_state(new_state: BossState) -> void:
	current_state = new_state
	state_timer = 0.0


func _state_idle(_delta: float) -> void:
	if state_timer >= attack_cooldown:
		_change_state(BossState.CHOOSING_ATTACK)


func _state_choosing_attack(_delta: float) -> void:
	if available_attacks.is_empty():
		_update_available_attacks()

	current_attack = available_attacks.pick_random()
	print("[BOSS] Chose attack: ", AttackType.keys()[current_attack])

	_change_state(BossState.ATTACKING)
	_start_attack()


func _state_attacking(delta: float) -> void:
	match current_attack:
		AttackType.BIG_LASER:
			_update_big_laser_attack(delta)
		AttackType.TRACKING_LASER:
			_update_tracking_laser_attack(delta)
		AttackType.GROUND_SPELL:
			_update_ground_spell_attack(delta)
		AttackType.HATCH_ACTIVATION:
			_update_hatch_activation_attack(delta)
		AttackType.SWEEPER_LINES:
			_update_sweeper_lines_attack(delta)
		AttackType.ROTATING_SWEEP:
			_update_rotating_sweep_attack(delta)


func _state_vulnerable(_delta: float) -> void:
	if state_timer >= vulnerable_duration:
		_change_state(BossState.IDLE)


func _start_attack() -> void:
	attack_timer = 0.0
	attack_data.clear()

	emit_signal("attack_started", AttackType.keys()[current_attack])

	match current_attack:
		AttackType.BIG_LASER:
			attack_data["charging"] = true
			attack_data["fired"] = false
			attack_data["target_direction"] = _get_direction_to_player()

		AttackType.TRACKING_LASER:
			attack_data["tracking"] = true
			attack_data["locked"] = false
			attack_data["fired"] = false
			attack_data["lock_direction"] = Vector3.ZERO

		AttackType.GROUND_SPELL:
			attack_data["circles"] = []
			attack_data["spawned_count"] = 0
			attack_data["next_spawn_time"] = 0.3

		AttackType.HATCH_ACTIVATION:
			attack_data["phase"] = "waiting"
			attack_data["hatches"] = get_tree().get_nodes_in_group("hatch")

		AttackType.SWEEPER_LINES:
			attack_data["lines"] = []
			attack_data["spawned_count"] = 0
			attack_data["next_spawn_time"] = sweeper_delay_between

		AttackType.ROTATING_SWEEP:
			attack_data["phase"] = "warmup"
			attack_data["current_angle"] = 0.0
			attack_data["hit_cooldown"] = 0.0
			emit_signal("attack_fired", "ROTATING_SWEEP_WARMUP", {
				"position": global_position,
				"duration": rotating_sweep_warmup,
				"laser_count": rotating_sweep_count
			})


# ===== BIG LASER =====
func _update_big_laser_attack(delta: float) -> void:
	attack_timer += delta

	if attack_data["charging"]:
		var charge_progress = attack_timer / big_laser_charge_time
		emit_signal("attack_charging", "BIG_LASER", charge_progress)

		if attack_timer >= big_laser_charge_time:
			attack_data["charging"] = false
			attack_data["fired"] = true
			_fire_big_laser()

	elif attack_data["fired"]:
		if attack_timer >= big_laser_charge_time + big_laser_fire_duration:
			_end_attack()


func _fire_big_laser() -> void:
	var laser_data = {
		"origin": global_position,
		"direction": attack_data["target_direction"],
		"width": big_laser_width,
		"distance": big_laser_max_distance,
		"damage": big_laser_damage
	}

	emit_signal("attack_fired", "BIG_LASER", laser_data)

	if player:
		var to_player = (player.global_position - global_position).normalized()
		var angle = rad_to_deg(acos(attack_data["target_direction"].dot(to_player)))
		if angle < big_laser_width:
			_damage_player(big_laser_damage)


# ===== TRACKING LASER =====
func _update_tracking_laser_attack(delta: float) -> void:
	attack_timer += delta

	if attack_data["tracking"]:
		var total_track_time = tracking_laser_track_time + tracking_laser_brighten_time

		if attack_timer < tracking_laser_track_time:
			if player:
				attack_data["current_direction"] = _get_direction_to_player()
			emit_signal("attack_charging", "TRACKING_LASER", attack_timer / total_track_time)

		elif attack_timer < total_track_time:
			if player:
				attack_data["current_direction"] = _get_direction_to_player()
			var brighten_progress = (attack_timer - tracking_laser_track_time) / tracking_laser_brighten_time
			emit_signal("attack_charging", "TRACKING_LASER_BRIGHTEN", brighten_progress)

		else:
			attack_data["tracking"] = false
			attack_data["locked"] = true
			attack_data["lock_direction"] = attack_data["current_direction"]
			attack_data["lock_time"] = attack_timer

	elif attack_data["locked"] and not attack_data["fired"]:
		var time_since_lock = attack_timer - attack_data["lock_time"]
		if time_since_lock >= tracking_laser_lock_time:
			attack_data["fired"] = true
			_fire_tracking_laser()

	elif attack_data["fired"]:
		if attack_timer - attack_data["lock_time"] >= tracking_laser_lock_time + 0.3:
			_end_attack()


func _fire_tracking_laser() -> void:
	var laser_data = {
		"origin": global_position,
		"direction": attack_data["lock_direction"],
		"width": tracking_laser_width,
		"damage": tracking_laser_damage
	}

	emit_signal("attack_fired", "TRACKING_LASER", laser_data)

	if player:
		var to_player = (player.global_position - global_position).normalized()
		var angle = rad_to_deg(acos(attack_data["lock_direction"].dot(to_player)))
		if angle < tracking_laser_width * 2:
			_damage_player(tracking_laser_damage)


# ===== GROUND SPELL =====
func _update_ground_spell_attack(delta: float) -> void:
	attack_timer += delta

	if attack_data["spawned_count"] < ground_spell_count:
		if attack_timer >= attack_data["next_spawn_time"]:
			_spawn_spell_circle()
			attack_data["spawned_count"] += 1
			attack_data["next_spawn_time"] = attack_timer + 0.5

	for circle in attack_data["circles"]:
		circle["timer"] += delta

		if circle["timer"] < ground_spell_warning_time:
			circle["warning_progress"] = circle["timer"] / ground_spell_warning_time

		elif not circle["damaged"]:
			circle["damaged"] = true
			_trigger_spell_circle_damage(circle)

	if attack_data["spawned_count"] >= ground_spell_count:
		var all_finished = true
		for circle in attack_data["circles"]:
			if circle["timer"] < ground_spell_warning_time + 0.5:
				all_finished = false
				break
		if all_finished:
			_end_attack()


func _spawn_spell_circle() -> void:
	if not player:
		return

	var circle = {
		"position": player.global_position,
		"radius": ground_spell_radius,
		"timer": 0.0,
		"damaged": false,
		"warning_progress": 0.0
	}

	attack_data["circles"].append(circle)

	emit_signal("attack_fired", "GROUND_SPELL_SPAWN", {
		"position": circle["position"],
		"radius": circle["radius"]
	})


func _trigger_spell_circle_damage(circle: Dictionary) -> void:
	emit_signal("attack_fired", "GROUND_SPELL_DAMAGE", {
		"position": circle["position"],
		"radius": circle["radius"],
		"damage": ground_spell_damage
	})

	if player:
		var distance = player.global_position.distance_to(circle["position"])
		if distance <= circle["radius"]:
			_damage_player(ground_spell_damage)


# ===== HATCH ACTIVATION (SIMPLIFIED) =====
func _update_hatch_activation_attack(delta: float) -> void:
	attack_timer += delta

	match attack_data["phase"]:
		"waiting":
			if attack_timer >= hatch_open_delay:
				attack_data["phase"] = "opening"
				for hatch in attack_data["hatches"]:
					if hatch.has_method("start_opening"):
						hatch.start_opening()
				emit_signal("attack_fired", "HATCHES_OPENING", {})

		"opening":
			if attack_timer >= hatch_open_delay + hatch_open_duration:
				attack_data["phase"] = "open"

		"open":
			# Damage player if standing on open hatch
			if player:
				for hatch in attack_data["hatches"]:
					if hatch.has_method("is_player_in_danger_zone") and hatch.is_player_in_danger_zone(player):
						_damage_player(hatch_damage_per_second * delta)

			if attack_timer >= hatch_open_delay + hatch_open_duration + hatch_stay_open_time:
				attack_data["phase"] = "closing"
				for hatch in attack_data["hatches"]:
					if hatch.has_method("start_closing"):
						hatch.start_closing()
				emit_signal("attack_fired", "HATCHES_CLOSING", {})
				_end_attack()


# ===== SWEEPER LINES =====
func _update_sweeper_lines_attack(delta: float) -> void:
	attack_timer += delta

	if attack_data["spawned_count"] < sweeper_count:
		if attack_timer >= attack_data["next_spawn_time"]:
			_spawn_sweeper_line()
			attack_data["spawned_count"] += 1
			attack_data["next_spawn_time"] = attack_timer + sweeper_delay_between

	for line in attack_data["lines"]:
		line["timer"] += delta

		if line["timer"] < sweeper_warning_time:
			line["warning_progress"] = line["timer"] / sweeper_warning_time

		elif line["timer"] < sweeper_warning_time + sweeper_duration:
			if not line["active"]:
				line["active"] = true
				# FIXED: Store activation time for accurate position tracking
				line["activation_time"] = line["timer"]
				line["active_start_pos"] = line["position"]
				emit_signal("attack_fired", "SWEEPER_ACTIVE", {
					"position": line["position"],
					"direction": line["direction"],
					"height": sweeper_height
				})

			if player and not line.get("hit_player", false):
				if _check_sweeper_hit(line, player):
					line["hit_player"] = true
					_damage_player(sweeper_damage)

	if attack_data["spawned_count"] >= sweeper_count:
		var all_finished = true
		for line in attack_data["lines"]:
			if line["timer"] < sweeper_warning_time + sweeper_duration:
				all_finished = false
				break
		if all_finished:
			_end_attack()


func _spawn_sweeper_line() -> void:
	if not player:
		return

	var to_player = (player.global_position - global_position).normalized()
	var right = to_player.cross(Vector3.UP).normalized()

	if randf() > 0.5:
		right = -right

	var start_pos = global_position + right * 20.0

	var line = {
		"position": start_pos,
		"direction": -right,
		"height": sweeper_height,
		"timer": 0.0,
		"active": false,
		"warning_progress": 0.0
	}

	attack_data["lines"].append(line)

	emit_signal("attack_fired", "SWEEPER_SPAWN", {
		"position": line["position"],
		"direction": line["direction"],
		"height": line["height"]
	})


func _check_sweeper_hit(line: Dictionary, target: Node3D) -> bool:
	var player_pos = target.global_position
	
	# VERTICAL CHECK: Player must be below sweeper top to be hit
	if player_pos.y > sweeper_height:
		return false
	
	# Calculate time since activation (not since spawn)
	var active_time = line["timer"] - line.get("activation_time", sweeper_warning_time)
	if active_time < 0:
		return false
	
	# Current center position of the sweeper
	var start_pos = line.get("active_start_pos", line["position"])
	var line_center = start_pos + line["direction"] * active_time * SWEEPER_SPEED
	
	# Movement direction
	var move_dir = line["direction"].normalized()
	
	# FIXED: Match VFX box orientation
	# VFX box has size Vector3(50.0, height, 0.5) with rotation.y = atan2(dir.x, dir.z)
	# After rotation:
	# - Local X (50 wide) -> perpendicular to movement
	# - Local Z (0.5 thick) -> along movement direction
	# 
	# The width direction is perpendicular: (dir.z, 0, -dir.x)
	var width_dir = Vector3(move_dir.z, 0, -move_dir.x)
	
	# Vector from sweeper center to player (XZ plane)
	var to_player = Vector3(player_pos.x - line_center.x, 0, player_pos.z - line_center.z)
	
	# Distance along movement (through 0.5 thickness)
	var dist_along_movement = abs(to_player.dot(move_dir))
	
	# Distance along width (through 50.0 width)
	var dist_along_width = abs(to_player.dot(width_dir))
	
	var half_thickness = 0.25  # Half of 0.5
	var half_width = 25.0      # Half of 50.0
	var player_radius = 0.5
	
	var hit_thickness = dist_along_movement < (half_thickness + player_radius)
	var hit_width = dist_along_width < (half_width + player_radius)
	
	return hit_thickness and hit_width



# ===== ROTATING SWEEP (NEW ATTACK) =====
func _update_rotating_sweep_attack(delta: float) -> void:
	attack_timer += delta

	match attack_data["phase"]:
		"warmup":
			var progress = attack_timer / rotating_sweep_warmup
			emit_signal("attack_charging", "ROTATING_SWEEP", progress)

			if attack_timer >= rotating_sweep_warmup:
				attack_data["phase"] = "active"
				attack_data["rotation_start_time"] = attack_timer
				emit_signal("attack_fired", "ROTATING_SWEEP_START", {
					"position": global_position,
					"height": rotating_sweep_height,
					"length": rotating_sweep_length,
					"thickness": rotating_sweep_thickness,
					"duration": rotating_sweep_duration,
					"rotations": rotating_sweep_rotations,
					"laser_count": rotating_sweep_count
				})

		"active":
			var rotation_time = attack_timer - attack_data["rotation_start_time"]
			var rotation_progress = rotation_time / rotating_sweep_duration

			# Calculate current angle
			var total_rotation = rotating_sweep_rotations * TAU
			attack_data["current_angle"] = rotation_progress * total_rotation

			# Send update for VFX
			emit_signal("attack_fired", "ROTATING_SWEEP_UPDATE", {
				"angle": attack_data["current_angle"],
				"progress": rotation_progress,
				"laser_count": rotating_sweep_count
			})

			# Damage cooldown
			attack_data["hit_cooldown"] = max(0.0, attack_data["hit_cooldown"] - delta)

			# Check player collision with any laser arm
			if player and attack_data["hit_cooldown"] <= 0.0:
				if _check_rotating_sweep_hit():
					_damage_player(rotating_sweep_damage)
					attack_data["hit_cooldown"] = 0.5  # Brief invulnerability

			if rotation_time >= rotating_sweep_duration:
				attack_data["phase"] = "ending"
				emit_signal("attack_fired", "ROTATING_SWEEP_END", {})

		"ending":
			_end_attack()


func _check_rotating_sweep_hit() -> bool:
	if not player:
		return false

	var player_pos = player.global_position
	var boss_pos = global_position

	# VERTICAL CHECK
	# Laser spans: Y = height - thickness/2 to Y = height + thickness/2
	var laser_top = rotating_sweep_height + (rotating_sweep_thickness * 0.5)
	
	# Player clears if feet are above laser top
	if player_pos.y > laser_top:
		return false

	# HORIZONTAL CHECK
	var dx = player_pos.x - boss_pos.x
	var dz = player_pos.z - boss_pos.z
	var horizontal_dist = sqrt(dx * dx + dz * dz)
	
	# Inner safe zone
	var inner_safe_radius = 1.5
	if horizontal_dist < inner_safe_radius:
		return false

	# Out of range
	if horizontal_dist > rotating_sweep_length:
		return false

	# Angle from boss to player using atan2(x, z) to match Godot's rotation.y:
	# rotation.y = 0 -> facing +Z, rotation.y = PI/2 -> facing +X
	var angle_to_player = atan2(dx, dz)
	if angle_to_player < 0:
		angle_to_player += TAU

	var pivot_angle = attack_data["current_angle"]
	var player_radius = 0.5
	var half_thickness = rotating_sweep_thickness * 0.5

	for i in range(rotating_sweep_count):
		# VFX arm i has initial rotation = (i / count) * TAU
		# Plus pivot rotation
		var initial_arm_angle = (float(i) / float(rotating_sweep_count)) * TAU
		var laser_world_angle = pivot_angle + initial_arm_angle
		
		laser_world_angle = fmod(laser_world_angle, TAU)
		if laser_world_angle < 0:
			laser_world_angle += TAU
		
		var angle_diff = abs(angle_to_player - laser_world_angle)
		if angle_diff > PI:
			angle_diff = TAU - angle_diff
		
		# Angular hit threshold at this distance
		var effective_half_width = half_thickness + player_radius
		var hit_angle = atan2(effective_half_width, horizontal_dist)
		
		if angle_diff < hit_angle:
			return true

	return false


# ===== RANDOM HATCH ACTIVATION =====
func _update_hatch_random_activation(delta: float) -> void:
	if hatch_activation_in_progress:
		_update_hatch_activation_independent(delta)
		return

	hatch_activation_timer -= delta

	if hatch_activation_timer <= 0:
		_start_hatch_random_activation()
		hatch_activation_timer = randf_range(hatch_activation_min_interval, hatch_activation_max_interval)


func _start_hatch_random_activation() -> void:
	print("[BOSS] === RANDOM HATCH ACTIVATION ===")
	hatch_activation_in_progress = true
	hatch_attack_data.clear()
	hatch_attack_data["timer"] = 0.0
	hatch_attack_data["phase"] = "opening"
	hatch_attack_data["hatches"] = get_tree().get_nodes_in_group("hatch")

	emit_signal("attack_started", "HATCH_ACTIVATION")

	for hatch in hatch_attack_data["hatches"]:
		if hatch.has_method("start_opening"):
			hatch.start_opening()

	emit_signal("attack_fired", "HATCHES_OPENING", {})


func _update_hatch_activation_independent(delta: float) -> void:
	hatch_attack_data["timer"] += delta
	var timer = hatch_attack_data["timer"]

	match hatch_attack_data["phase"]:
		"opening":
			if timer >= hatch_open_duration:
				hatch_attack_data["phase"] = "open"

		"open":
			if player:
				for hatch in hatch_attack_data["hatches"]:
					if hatch.has_method("is_player_in_danger_zone") and hatch.is_player_in_danger_zone(player):
						_damage_player(hatch_damage_per_second * delta)

			if timer >= hatch_open_duration + hatch_stay_open_time:
				hatch_attack_data["phase"] = "closing"
				for hatch in hatch_attack_data["hatches"]:
					if hatch.has_method("start_closing"):
						hatch.start_closing()
				emit_signal("attack_fired", "HATCHES_CLOSING", {})
				emit_signal("attack_ended", "HATCH_ACTIVATION")
				hatch_activation_in_progress = false
				hatch_attack_data.clear()


func _end_attack() -> void:
	print("[BOSS] Attack ended: ", AttackType.keys()[current_attack])
	emit_signal("attack_ended", AttackType.keys()[current_attack])
	_change_state(BossState.VULNERABLE)


func _update_available_attacks() -> void:
	available_attacks.clear()

	available_attacks.append(AttackType.BIG_LASER)
	available_attacks.append(AttackType.GROUND_SPELL)

	if current_phase >= 2:
		available_attacks.append(AttackType.TRACKING_LASER)
		available_attacks.append(AttackType.SWEEPER_LINES)
		available_attacks.append(AttackType.ROTATING_SWEEP)

	if current_phase >= 3 and not hatch_random_activation:
		available_attacks.append(AttackType.HATCH_ACTIVATION)


func _find_player() -> void:
	player = get_tree().get_first_node_in_group("player")
	if not player:
		var all_bodies = []
		_find_all_character_bodies(get_tree().root, all_bodies)
		for body in all_bodies:
			if body.name == "ProtoController":
				player = body
				break


func _find_all_character_bodies(node: Node, result: Array) -> void:
	if node is CharacterBody3D and node != self:
		result.append(node)
	for child in node.get_children():
		_find_all_character_bodies(child, result)


func _get_direction_to_player() -> Vector3:
	if player:
		return (player.global_position - global_position).normalized()
	return global_transform.basis.z


func _look_at_player(delta: float) -> void:
	if not player:
		return

	var target_pos = player.global_position
	target_pos.y = global_position.y

	var direction = (target_pos - global_position).normalized()
	if direction.length() > 0.01:
		var angle_to_target = atan2(direction.x, direction.z)
		var current_rotation = rotation.y
		var angle_diff = angle_to_target - current_rotation

		while angle_diff > PI:
			angle_diff -= TAU
		while angle_diff < -PI:
			angle_diff += TAU

		rotation.y += angle_diff * delta * 3.0


func _damage_player(damage: float) -> void:
	if player and player.has_method("take_damage"):
		player.take_damage(damage)


func take_damage(damage: float) -> void:
	current_health = max(0, current_health - damage)

	var health_label = get_node_or_null("HealthLabel")
	if health_label:
		health_label.text = "%d/%d" % [int(current_health), max_health]

	# Emit impact signal for VFX
	emit_signal("attack_fired", "BOSS_HIT", {
		"damage": damage,
		"position": global_position + Vector3(0, 2.5, 0)
	})

	var health_percentage = current_health / max_health

	if health_percentage <= phase_3_threshold and current_phase < 3:
		_change_phase(3)
	elif health_percentage <= phase_2_threshold and current_phase < 2:
		_change_phase(2)

	if current_health <= 0:
		_defeated()


func _change_phase(new_phase: int) -> void:
	current_phase = new_phase
	_update_available_attacks()
	emit_signal("phase_changed", new_phase)
	print("Boss entered Phase ", new_phase)


func _defeated() -> void:
	current_state = BossState.DEFEATED
	print("Boss defeated!")

	# Register boss kill in game state
	GameState.register_boss_kill()

	# Show win screen
	var hud = get_tree().get_first_node_in_group("player_hud")
	if hud and hud.has_method("show_win_screen"):
		hud.show_win_screen()


func _on_hitbox_entered(body: Node3D) -> void:
	if body.get_class() == "Projectile" or body.is_in_group("projectile"):
		if body.has_method("get") and body.get("damage") != null:
			take_damage(body.damage)
		return

	if body.has_method("get_damage"):
		take_damage(body.get_damage())
	elif body.has_method("get") and body.get("damage") != null:
		take_damage(body.damage)
