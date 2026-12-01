extends CanvasLayer

const SHOTGUN_COLOR := Color("#73e9ff")
const KEY_COLOR := Color("#ffda83")
const EXIT_COLOR := Color("#98f0b2")
const LOCKED_COLOR := Color("#ff9e86")
const BOSS_COLOR := Color("#ff9aa7")

@onready var player = get_parent()
@onready var camera: Camera3D = $"../Head/Camera3D"
@onready var weapon_system = $"../Head/WeaponSystem"

var objective: Label
var marker: Label
var arrow: Polygon2D
var shotgun_light: OmniLight3D
var key_light: OmniLight3D
var exit_light: OmniLight3D


func _ready() -> void:
	objective = _create_label(21)
	marker = _create_label(16)

	arrow = Polygon2D.new()
	arrow.polygon = PackedVector2Array([Vector2(9, 0), Vector2(-7, -7), Vector2(-3, 0), Vector2(-7, 7)])
	add_child(arrow)

	shotgun_light = _create_light(SHOTGUN_COLOR)
	key_light = _create_light(KEY_COLOR)
	exit_light = _create_light(LOCKED_COLOR)


func _process(_delta: float) -> void:
	var shotgun := get_tree().get_first_node_in_group("guide_shotgun") as Weapon
	var key := get_tree().get_first_node_in_group("guide_key") as Node3D
	var exit := get_tree().get_first_node_in_group("guide_exit") as Node3D
	var boss := get_tree().get_first_node_in_group("guide_boss") as Node3D
	var weapon_available := is_instance_valid(shotgun) and not shotgun.is_held
	var guidance_active: bool = not player.is_dead and (boss == null or float(boss.get("current_health")) > 0.0)

	_place_light(shotgun_light, shotgun if guidance_active and weapon_available else null, 0.55)
	_place_light(key_light, key if guidance_active and not GameState.has_key else null, 0.35)
	_place_light(exit_light, exit if guidance_active else null, 1.0)
	exit_light.light_color = EXIT_COLOR if GameState.has_key else LOCKED_COLOR

	objective.hide()
	marker.hide()
	arrow.hide()
	if not guidance_active:
		return

	if weapon_available:
		var action := "Pick up the shotgun"
		if camera.global_position.distance_to(shotgun.global_position) <= float(weapon_system.pickup_range):
			action = "Aim at the shotgun and press [F]"
		_show_goal(shotgun, 0.58, "Shotgun", action, SHOTGUN_COLOR)
	elif key and not GameState.has_key:
		_show_goal(key, 0.6, "Key", "Find the key  [E]", KEY_COLOR)
	elif exit:
		_show_goal(exit, 0.8, "Exit", "Open the exit  [E]", EXIT_COLOR)
	elif boss:
		_show_goal(boss, 3.5, "Boss", "Defeat the boss", BOSS_COLOR)


func _show_goal(target: Node3D, height: float, title: String, action: String, color: Color) -> void:
	var point := target.global_position + Vector3.UP * height
	var viewport := get_viewport().get_visible_rect().size
	var center := viewport * 0.5
	var distance: float = player.global_position.distance_to(target.global_position)
	var margin := Vector2(minf(80.0, viewport.x * 0.24), minf(90.0, viewport.y * 0.25))
	var safe_area := Rect2(margin, viewport - margin * 2.0)
	var screen_point := camera.unproject_position(point)
	var is_behind := camera.is_position_behind(point)

	objective.text = action
	objective.modulate = color
	objective.size = objective.get_minimum_size()
	objective.position = Vector2(center.x - objective.size.x * 0.5, 24.0)
	objective.show()

	marker.text = "%s  %.0f m" % [title, distance]
	marker.modulate = color
	marker.size = marker.get_minimum_size()
	if is_behind or not safe_area.has_point(screen_point):
		var direction := screen_point - center
		if is_behind:
			var local := camera.to_local(point)
			direction = Vector2(local.x, -local.y)
		if direction.length_squared() < 0.001:
			direction = Vector2.RIGHT
		direction = direction.normalized()
		var limits := safe_area.size * 0.5
		var edge_distance := minf(limits.x / maxf(absf(direction.x), 0.001),
			limits.y / maxf(absf(direction.y), 0.001))
		arrow.position = center + direction * edge_distance
		arrow.rotation = direction.angle()
		arrow.color = color
		arrow.show()
		screen_point = arrow.position - direction * 24.0

	marker.position = screen_point - marker.size * 0.5
	marker.show()


func _create_label(font_size: int) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color("#161019"))
	label.add_theme_constant_override("outline_size", 7)
	add_child(label)
	return label


func _create_light(color: Color) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.6
	light.omni_range = 3.0
	light.hide()
	player.add_child.call_deferred(light)
	light.top_level = true
	return light


func _place_light(light: OmniLight3D, target: Node3D, height: float) -> void:
	if not light.is_inside_tree():
		return
	light.visible = is_instance_valid(target)
	if light.visible:
		light.global_position = target.global_position + Vector3.UP * height
