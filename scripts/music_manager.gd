extends Node

var current_music: AudioStreamPlayer
var current_track: String = ""

func play_music(music_path: String, fade_duration: float = 1.0, loop: bool = true):
    if current_track == music_path:
        return
    
    # Capture old music player before reassigning
    var old_music = current_music
    
    # Stop current music (but don't set current_music to null yet)
    if old_music:
        _fade_out_and_free(old_music, fade_duration)
    
    # Create new player
    current_music = AudioStreamPlayer.new()
    var stream = load(music_path)
    
    # Enable looping if the stream supports it (OGG Vorbis)
    if stream is AudioStreamOggVorbis:
        stream.loop = loop
    
    current_music.stream = stream
    current_music.bus = &"Music"
    current_music.volume_db = -80.0
    add_child(current_music)
    
    # For MP3 files, manually loop by connecting to finished signal
    if loop and not (stream is AudioStreamOggVorbis):
        current_music.finished.connect(_on_music_finished.bind(music_path, fade_duration))
    
    current_music.play()
    
    # Fade in
    var tween = create_tween()
    tween.tween_property(current_music, "volume_db", -10.0, fade_duration)
    
    current_track = music_path

func _fade_out_and_free(music_player: AudioStreamPlayer, fade_duration: float):
    var tween = create_tween()
    tween.tween_property(music_player, "volume_db", -80.0, fade_duration)
    tween.tween_callback(func(): 
        if music_player:
            music_player.queue_free()
    )

func _on_music_finished(music_path: String, _fade_duration: float):
    # Restart the music without fade for seamless loop
    if current_music and current_track == music_path:
        current_music.play()

func stop_music(fade_duration: float = 1.0):
    if not current_music:
        return
    
    _fade_out_and_free(current_music, fade_duration)
    current_music = null
    current_track = ""