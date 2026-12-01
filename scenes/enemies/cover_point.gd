extends Node3D

# Cover point script - просто маркер для укрытий
# Враги будут искать эти точки и прятаться в них

@export var cover_radius: float = 1.0

func _ready() -> void:
	add_to_group("cover")
