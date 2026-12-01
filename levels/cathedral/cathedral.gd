extends Node3D

func _ready():
    MusicManager.play_music("res://assets/music/cathedral_theme.mp3")
    print("Cathedral level loaded, playing cathedral theme music.")