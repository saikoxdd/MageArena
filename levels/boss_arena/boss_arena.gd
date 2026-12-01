extends Node3D

func _ready():
	MusicManager.play_music("res://assets/music/boss_theme.mp3")
	print("Boss Arena level loaded, playing boss theme music.")
