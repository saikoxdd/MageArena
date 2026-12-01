extends Control
### Скрипт управления кнопками в главном меню
	
func _ready() -> void:
	# Бинд ивентов на каждую кнопку
	
	var buttons = get_node('FlexContainer').get_children() if has_node("FlexContainer") else []
	if buttons: for button in buttons:
		button.connect("mouse_entered", Callable(self, "_on_mouse_enter").bind(button))
		button.connect("mouse_exited", Callable(self, "_on_mouse_exit").bind(button))

func _on_mouse_enter(node) -> void:
	# Создаётся плеер, чтобы не делать ноду в сцене
	var player := AudioStreamPlayer.new()
	add_child(player)
	player.stream = preload("res://assets/sounds/button.wav")
	# потише
	player.set_volume_db(-30)
	player.play()
	# Optional: free the player after it finishes - хз пусть будет
	player.connect("finished", player.queue_free)

	# Написанная клауди логика fade-in-out анимации
	var child = node.get_child(0)

	if child.has_meta("fade_tween"):
		var old_tween = child.get_meta("fade_tween")
		if old_tween and old_tween.is_valid():
			old_tween.kill()

	child.visible = true
	var tween = create_tween()
	child.set_meta("fade_tween", tween)
	tween.tween_property(child, "modulate:a", 1.0, 0.15)

func _on_mouse_exit(node) -> void:
	# Написанная клауди логика fade-in-out анимации
	var child = node.get_child(0)

	if child.has_meta("fade_tween"):
		var old_tween = child.get_meta("fade_tween")
		if old_tween and old_tween.is_valid():
			old_tween.kill()

	var tween = create_tween()
	child.set_meta("fade_tween", tween)
	tween.tween_property(child, "modulate:a", 0.0, 0.15)
	tween.tween_callback(func(): child.visible = false)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass
