extends SceneTree
## Audio-only walkthrough of in-engine cues. Use real-time playback, not --fixed-fps.
const Map := preload("res://world/woods.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	Engine.max_fps = 60
	change_scene_to_file("res://world/trail.tscn")
	await scene_changed
	var trail := current_scene
	var player = trail.player
	player.accepts_input = false
	var recorder := AudioEffectRecord.new()
	recorder.format = AudioStreamWAV.FORMAT_16_BITS
	var slot := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,recorder,slot)
	recorder.set_recording_active(true)
	await create_timer(1.2).timeout
	for tick in 156:
		if tick==60 and player.has_method("request_jump"): player.request_jump()
		player.walk(Vector2.UP,false,1.0/60)
		await physics_frame
	await create_timer(0.4).timeout
	trail.toggle_light()
	await create_timer(1.15).timeout
	trail.toggle_light()
	await create_timer(0.8).timeout
	player.reset_at(Map.BELL+Vector3.BACK*2.4)
	await create_timer(0.9).timeout
	trail.ring_bell()
	await create_timer(4.3).timeout
	player.reset_at(Map.FIRE+Vector3.BACK*2.6)
	await create_timer(3.75).timeout
	recorder.set_recording_active(false)
	var recording := recorder.get_recording()
	AudioServer.remove_bus_effect(0,slot)
	var path := "user://listen.wav"
	var error := recording.save_to_wav(path)
	print("Captured ", recording.get_length(), " s at ", ProjectSettings.globalize_path(path))
	trail.exit_walk(1 if error or recording.get_length()<14.0 else 0)
