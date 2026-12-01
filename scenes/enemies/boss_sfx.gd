extends Node3D

@export_group("Sound Files")
@export var aura_hit_sound: AudioStream
@export var laser_beam_sound: AudioStream
@export var circle_spawn_sounds: Array[AudioStream] = []
@export var circle_explosion_sound: AudioStream
@export var rotating_sweep_sound: AudioStream
@export var sweep_sound: AudioStream
@export var phase_change_sound: AudioStream

@export_group("Optional Sounds")
@export var laser_charge_sound: AudioStream
@export var tracking_lock_sound: AudioStream
@export var hatch_open_sound: AudioStream
@export var hatch_close_sound: AudioStream

@export_group("Volume Settings (dB)")
@export var master_volume: float = 0.0
@export var aura_hit_volume: float = 0.0
@export var laser_beam_volume: float = 0.0
@export var laser_charge_volume: float = -3.0
@export var circle_spawn_volume: float = -3.0
@export var circle_explosion_volume: float = 0.0
@export var rotating_sweep_volume: float = -2.0
@export var sweep_line_volume: float = -2.0
@export var phase_change_volume: float = 3.0
@export var hatch_volume: float = 0.0

var boss: Node3D
var circle_spawn_index: int = 0

var rotating_sweep_player: AudioStreamPlayer3D = null
var active_sweep_players: Array[AudioStreamPlayer3D] = []
var charge_player: AudioStreamPlayer3D = null


func _ready() -> void:
	boss = get_parent()
	
	if boss:
		boss.attack_started.connect(_on_attack_started)
		boss.attack_fired.connect(_on_attack_fired)
		boss.attack_ended.connect(_on_attack_ended)
		boss.phase_changed.connect(_on_phase_changed)
		print("[SFX] Sound system initialized")


func _on_attack_started(attack_type: String) -> void:
	match attack_type:
		"BIG_LASER":
			_play_charge_sound()
		"TRACKING_LASER":
			_play_charge_sound()


func _on_attack_fired(attack_type: String, data: Dictionary) -> void:
	match attack_type:
		"BIG_LASER":
			_stop_charge_sound()
			_play_sound_at_position(laser_beam_sound, _get_attack_origin(), laser_beam_volume)
		
		"TRACKING_LASER":
			_stop_charge_sound()
			_play_sound_at_position(laser_beam_sound, _get_attack_origin(), laser_beam_volume)
		
		"GROUND_SPELL_SPAWN":
			var pos = data.get("position", boss.global_position)
			_play_circle_spawn_sound(pos)
		
		"GROUND_SPELL_DAMAGE":
			var pos = data.get("position", boss.global_position)
			_play_sound_at_position(circle_explosion_sound, pos, circle_explosion_volume)
		
		"ROTATING_SWEEP_START":
			_start_rotating_sweep_sound()
		
		"ROTATING_SWEEP_END":
			_stop_rotating_sweep_sound()
		
		"SWEEPER_ACTIVE":
			var pos = data.get("position", boss.global_position)
			_start_sweep_line_sound(pos)
		
		"BOSS_HIT":
			var pos = data.get("position", boss.global_position + Vector3(0, 2.5, 0))
			_play_sound_at_position(aura_hit_sound, pos, aura_hit_volume)
		
		"HATCHES_OPENING":
			if hatch_open_sound:
				_play_sound_at_position(hatch_open_sound, boss.global_position, hatch_volume)
		
		"HATCHES_CLOSING":
			if hatch_close_sound:
				_play_sound_at_position(hatch_close_sound, boss.global_position, hatch_volume)


func _on_attack_ended(attack_type: String) -> void:
	match attack_type:
		"ROTATING_SWEEP":
			_stop_rotating_sweep_sound()
		"SWEEPER_LINES":
			_stop_all_sweep_sounds()
		"BIG_LASER", "TRACKING_LASER":
			_stop_charge_sound()


func _on_phase_changed(_new_phase: int) -> void:
	_play_sound_at_position(phase_change_sound, boss.global_position + Vector3(0, 2.5, 0), phase_change_volume)


func _get_attack_origin() -> Vector3:
	if boss:
		var attack_origin = boss.get_node_or_null("AttackOrigin")
		if attack_origin:
			return attack_origin.global_position
		return boss.global_position + Vector3(0, 3, 0)
	return Vector3.ZERO


func _play_sound_at_position(sound: AudioStream, pos: Vector3, volume_db: float = 0.0) -> AudioStreamPlayer3D:
	if not sound:
		return null
	
	var player = AudioStreamPlayer3D.new()
	player.stream = sound
	player.bus = "Effects"
	player.volume_db = master_volume + volume_db
	player.max_distance = 100.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(player)
	player.global_position = pos
	player.play()
	
	player.finished.connect(player.queue_free)
	
	return player


func _play_circle_spawn_sound(pos: Vector3) -> void:
	if circle_spawn_sounds.is_empty():
		return
	
	var sound = circle_spawn_sounds[circle_spawn_index]
	circle_spawn_index = (circle_spawn_index + 1) % circle_spawn_sounds.size()
	
	_play_sound_at_position(sound, pos, circle_spawn_volume)


func _play_charge_sound() -> void:
	if not laser_charge_sound:
		return
	
	_stop_charge_sound()
	
	charge_player = AudioStreamPlayer3D.new()
	charge_player.stream = laser_charge_sound
	charge_player.bus = "Effects"
	charge_player.volume_db = master_volume + laser_charge_volume
	charge_player.max_distance = 100.0
	add_child(charge_player)
	charge_player.global_position = _get_attack_origin()
	charge_player.play()


func _stop_charge_sound() -> void:
	if charge_player and is_instance_valid(charge_player):
		charge_player.stop()
		charge_player.queue_free()
		charge_player = null


func _start_rotating_sweep_sound() -> void:
	if not rotating_sweep_sound:
		return
	
	_stop_rotating_sweep_sound()
	
	rotating_sweep_player = AudioStreamPlayer3D.new()
	rotating_sweep_player.stream = _make_looping(rotating_sweep_sound)
	rotating_sweep_player.bus = "Effects"
	rotating_sweep_player.volume_db = master_volume + rotating_sweep_volume
	rotating_sweep_player.max_distance = 100.0
	
	add_child(rotating_sweep_player)
	rotating_sweep_player.global_position = boss.global_position if boss else Vector3.ZERO
	rotating_sweep_player.play()


func _stop_rotating_sweep_sound() -> void:
	if rotating_sweep_player and is_instance_valid(rotating_sweep_player):
		var tween = create_tween()
		tween.tween_property(rotating_sweep_player, "volume_db", -40.0, 0.3)
		tween.tween_callback(func():
			if rotating_sweep_player and is_instance_valid(rotating_sweep_player):
				rotating_sweep_player.stop()
				rotating_sweep_player.queue_free()
				rotating_sweep_player = null
		)


func _start_sweep_line_sound(pos: Vector3) -> void:
	if not sweep_sound:
		return
	
	var player = AudioStreamPlayer3D.new()
	player.stream = _make_looping(sweep_sound)
	player.bus = "Effects"
	player.volume_db = master_volume + sweep_line_volume
	player.max_distance = 80.0
	
	add_child(player)
	player.global_position = pos
	player.play()
	
	active_sweep_players.append(player)
	
	var sweep_duration = boss.sweeper_duration if boss else 2.0
	var timer = get_tree().create_timer(sweep_duration)
	timer.timeout.connect(func():
		_fade_out_and_free(player)
		active_sweep_players.erase(player)
	)


func _stop_all_sweep_sounds() -> void:
	for player in active_sweep_players:
		if player and is_instance_valid(player):
			_fade_out_and_free(player)
	active_sweep_players.clear()


func _fade_out_and_free(player: AudioStreamPlayer3D) -> void:
	if not player or not is_instance_valid(player):
		return
	
	var tween = create_tween()
	tween.tween_property(player, "volume_db", -40.0, 0.2)
	tween.tween_callback(func():
		if player and is_instance_valid(player):
			player.stop()
			player.queue_free()
	)


func force_stop_all() -> void:
	_stop_charge_sound()
	_stop_rotating_sweep_sound()
	_stop_all_sweep_sounds()
	
	for child in get_children():
		if child is AudioStreamPlayer3D:
			child.queue_free()
	
	print("[SFX] Force stopped all sounds")


func _make_looping(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var looped = stream.duplicate()
		looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
		looped.loop_begin = 0
		looped.loop_end = -1
		return looped
	elif stream is AudioStreamOggVorbis:
		var looped = stream.duplicate()
		looped.loop = true
		return looped
	elif stream is AudioStreamMP3:
		var looped = stream.duplicate()
		looped.loop = true
		return looped
	return stream