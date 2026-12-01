extends Node3D

## Ловушка-люк с шипами
## Используется боссом для атаки HATCH_ACTIVATION

signal trap_opened
signal trap_closed

enum TrapState {
	CLOSED,
	OPENING,
	OPEN,
	CLOSING
}

@export var opening_duration: float = 1.5
@export var closing_duration: float = 1.5
@export var danger_zone_radius: float = 2.5  # Радиус опасной зоны

var current_state: TrapState = TrapState.CLOSED
var animation_timer: float = 0.0

# Ссылки на узлы
var gate_group: Node3D
var spikes_group: Node3D

# Начальные и целевые позиции решетки (сдвиг в сторону)
var gate_closed_pos: Vector3
var gate_open_offset: Vector3 = Vector3(-5.0, 0, 0)  # Смещение в сторону при открытии

# Центр ловушки (для лучей босса)
var center_position: Vector3


func _ready() -> void:
	# Получаем ссылки на группы
	gate_group = get_node("TrapGateGroup")
	spikes_group = get_node("TrapSpikesGroup")

	# Сохраняем начальную позицию решетки
	if gate_group:
		gate_closed_pos = gate_group.position

	# Вычисляем центр ловушки
	_calculate_center_position()

	# Добавляем в группу для поиска боссом
	add_to_group("hatch")

	print("[TRAP] Initialized at position: ", global_position)
	print("[TRAP] Center position: ", center_position)


func _calculate_center_position() -> void:
	# Центр ловушки - это позиция решетки в мировых координатах
	if gate_group:
		center_position = gate_group.global_position
		center_position.y = 0.1  # Немного над землей для визуальных эффектов
	else:
		center_position = global_position
		center_position.y = 0.1


func _physics_process(delta: float) -> void:
	match current_state:
		TrapState.OPENING:
			_update_opening(delta)
		TrapState.CLOSING:
			_update_closing(delta)


# ===== МЕТОДЫ ДЛЯ BOSS AI =====

func get_center_position() -> Vector3:
	return center_position


func start_opening() -> void:
	if current_state == TrapState.CLOSED:
		print("[TRAP] Starting to open at ", global_position)
		current_state = TrapState.OPENING
		animation_timer = 0.0


func start_closing() -> void:
	if current_state == TrapState.OPEN:
		print("[TRAP] Starting to close at ", global_position)
		current_state = TrapState.CLOSING
		animation_timer = 0.0


func is_player_in_danger_zone(player: Node3D) -> bool:
	# Опасная зона активна только когда люк открыт
	if current_state != TrapState.OPEN:
		return false

	if not player:
		return false

	# Проверяем расстояние от центра ловушки до игрока (в 2D, игнорируя Y)
	var player_pos_2d = Vector2(player.global_position.x, player.global_position.z)
	var trap_pos_2d = Vector2(center_position.x, center_position.z)

	var distance = player_pos_2d.distance_to(trap_pos_2d)

	return distance <= danger_zone_radius


# ===== АНИМАЦИЯ =====

func _update_opening(delta: float) -> void:
	animation_timer += delta
	var progress = clamp(animation_timer / opening_duration, 0.0, 1.0)

	# Используем ease-out для плавности
	var eased_progress = ease(progress, -2.0)

	# Анимируем решетку (уезжает в сторону)
	if gate_group:
		var target_pos = gate_closed_pos + gate_open_offset
		gate_group.position = gate_closed_pos.lerp(target_pos, eased_progress)

	# Завершение анимации
	if progress >= 1.0:
		current_state = TrapState.OPEN
		emit_signal("trap_opened")
		print("[TRAP] Fully opened at ", global_position)


func _update_closing(delta: float) -> void:
	animation_timer += delta
	var progress = clamp(animation_timer / closing_duration, 0.0, 1.0)

	# Используем ease-in для плавности
	var eased_progress = ease(progress, 2.0)

	# Анимируем решетку (возвращается на место)
	if gate_group:
		var open_pos = gate_closed_pos + gate_open_offset
		gate_group.position = open_pos.lerp(gate_closed_pos, eased_progress)

	# Завершение анимации
	if progress >= 1.0:
		current_state = TrapState.CLOSED
		emit_signal("trap_closed")
		print("[TRAP] Fully closed at ", global_position)


# ===== ДЕБАГ =====

func _get_configuration_warnings() -> PackedStringArray:
	var warnings = PackedStringArray()

	if not has_node("TrapGateGroup"):
		warnings.append("Missing TrapGateGroup node")

	if not has_node("TrapSpikesGroup"):
		warnings.append("Missing TrapSpikesGroup node")

	return warnings
