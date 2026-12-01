extends Node3D

## Люк для босс-арены
## Управляется боссом через методы start_opening/start_closing

signal opened
signal closed
signal player_entered_danger_zone
signal player_exited_danger_zone

enum HatchState {
	CLOSED,
	OPENING,
	OPEN,
	CLOSING
}

@export var open_duration: float = 1.5      # Время открытия
@export var close_duration: float = 1.0     # Время закрытия
@export var danger_zone_radius: float = 3.0 # Радиус опасной зоны

var current_state: HatchState = HatchState.CLOSED
var animation_timer: float = 0.0

# Визуальные элементы (заполняются в _ready)
var hatch_lid: Node3D = null
var danger_area: Area3D = null

# Позиции для анимации
var closed_position: Vector3 = Vector3.ZERO
var open_position: Vector3 = Vector3(0, -2, 0)  # Открытый люк уходит вниз


func _ready() -> void:
	add_to_group("hatch")

	hatch_lid = get_node_or_null("HatchLid")
	danger_area = get_node_or_null("DangerZone")

	if hatch_lid:
		closed_position = hatch_lid.position

	if danger_area:
		danger_area.body_entered.connect(_on_danger_zone_entered)
		danger_area.body_exited.connect(_on_danger_zone_exited)


func _process(delta: float) -> void:
	match current_state:
		HatchState.OPENING:
			_process_opening(delta)
		HatchState.CLOSING:
			_process_closing(delta)


func _process_opening(delta: float) -> void:
	animation_timer += delta
	var progress = clamp(animation_timer / open_duration, 0.0, 1.0)

	if hatch_lid:
		# Плавное открытие
		hatch_lid.position = closed_position.lerp(open_position, progress)

	if progress >= 1.0:
		current_state = HatchState.OPEN
		emit_signal("opened")


func _process_closing(delta: float) -> void:
	animation_timer += delta
	var progress = clamp(animation_timer / close_duration, 0.0, 1.0)

	if hatch_lid:
		# Плавное закрытие
		hatch_lid.position = open_position.lerp(closed_position, progress)

	if progress >= 1.0:
		current_state = HatchState.CLOSED
		emit_signal("closed")


# ===== ПУБЛИЧНЫЕ МЕТОДЫ ДЛЯ БОССА =====
func start_opening() -> void:
	if current_state == HatchState.CLOSED:
		current_state = HatchState.OPENING
		animation_timer = 0.0


func start_closing() -> void:
	if current_state == HatchState.OPEN:
		current_state = HatchState.CLOSING
		animation_timer = 0.0


func get_center_position() -> Vector3:
	return global_position


func is_player_in_danger_zone(player: Node3D) -> bool:
	if current_state != HatchState.OPEN:
		return false

	var distance = global_position.distance_to(player.global_position)
	return distance <= danger_zone_radius


# ===== CALLBACKS =====
func _on_danger_zone_entered(body: Node3D) -> void:
	if current_state == HatchState.OPEN:
		emit_signal("player_entered_danger_zone")


func _on_danger_zone_exited(body: Node3D) -> void:
	emit_signal("player_exited_danger_zone")
