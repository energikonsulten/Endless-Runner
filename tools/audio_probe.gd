extends SceneTree
## Headless probe: load music streams + attempt playback diagnostics.
## Run: Godot --path . -s res://tools/audio_probe.gd


func _init() -> void:
	print("=== AUDIO PROBE ===")
	print("OS=", OS.get_name(), " audio_driver=", AudioServer.get_driver_name())
	print("bus_count=", AudioServer.bus_count)
	for i in AudioServer.bus_count:
		print("  bus[", i, "]=", AudioServer.get_bus_name(i),
			" mute=", AudioServer.is_bus_mute(i),
			" vol_db=", AudioServer.get_bus_volume_db(i))

	var paths: PackedStringArray = [
		"res://assets/audio/music_menu.wav",
		"res://assets/audio/music_lvl1.wav",
		"res://assets/audio/music_lvl5.wav",
		"res://assets/audio/music_lvl10.wav",
		"res://assets/audio/music_underground.wav",
		"res://assets/audio/jump.wav",
		"res://assets/audio/coin.wav",
	]
	for path in paths:
		var exists: bool = ResourceLoader.exists(path)
		var res: Resource = load(path) if exists else null
		if res is AudioStreamWAV:
			var w := res as AudioStreamWAV
			print("OK  ", path.get_file(),
				" mix=", w.mix_rate,
				" fmt=", w.format,
				" loop=", w.loop_mode,
				" data_bytes=", w.data.size(),
				" stereo=", w.stereo)
		elif res is AudioStream:
			print("OK  ", path.get_file(), " type=", res.get_class())
		else:
			print("FAIL ", path, " exists=", exists, " res=", res)

	# Play menu music for a moment so we can confirm the player starts
	var player := AudioStreamPlayer.new()
	root.add_child(player)
	var stream: AudioStream = load("res://assets/audio/music_menu.wav") as AudioStream
	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	player.stream = stream
	player.volume_db = -3.0
	player.bus = "Master"
	player.play()
	print("play_started=", player.playing, " pos=", player.get_playback_position())
	# Tick a few frames
	await process_frame
	await process_frame
	print("after_frames playing=", player.playing, " pos=", player.get_playback_position())
	print("=== AUDIO PROBE DONE ===")
	quit(0)
