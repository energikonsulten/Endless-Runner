extends SceneTree
func _initialize():
	call_deferred("_run")
func _run():
	for p in [
		"res://assets/audio/music_lvl10.wav",
		"res://assets/audio/Grid_Overdrive_lvl10_2026-08-06T190351.wav",
		"res://assets/audio/music_lvl1.wav",
		"res://assets/audio/music_lvl5.wav",
	]:
		var s = load(p)
		if s == null:
			print("[AUD] FAIL ", p)
			continue
		var len = -1.0
		if s is AudioStreamWAV:
			var w = s as AudioStreamWAV
			var frames = w.data.size() / (2 if w.format == AudioStreamWAV.FORMAT_16_BITS else 1)
			if w.stereo:
				frames = frames / 2
			len = float(frames) / float(w.mix_rate) if w.mix_rate > 0 else -1
			print("[AUD] ", p, " rate=", w.mix_rate, " fmt=", w.format, " stereo=", w.stereo, " loop=", w.loop_mode, " dataMB=", "%.2f" % (w.data.size()/1e6), " sec≈", "%.1f" % len)
		else:
			print("[AUD] ", p, " type=", s.get_class())
	quit(0)
