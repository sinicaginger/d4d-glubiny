extends SceneTree
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var rec: Node = root.get_node("Rec"); var G: Node = root.get_node("Game")
	var sc := Node3D.new(); sc.set_script(load("res://scene.gd")); root.add_child(sc); current_scene = sc
	var cam := Camera3D.new(); cam.position.z = 5; sc.add_child(cam)
	var m := MeshInstance3D.new(); m.mesh = SphereMesh.new(); sc.add_child(m)
	# левая половина окна красная, правая синяя, посередине белое: середина видео обязана быть белой
	for it: Array in [[0.0, 0.5, Color.RED], [0.5, 1.0, Color.BLUE], [0.45, 0.55, Color.WHITE]]:
		var r := ColorRect.new(); r.color = it[2]; r.anchor_left = it[0]; r.anchor_right = it[1]; r.anchor_bottom = 0.3; root.add_child(r)
	var ap := AudioStreamPlayer.new(); var g := AudioStreamGenerator.new(); g.mix_rate = 44100; g.buffer_length = 0.5; ap.stream = g; root.add_child(ap); ap.play()
	var ph := 0.0
	await create_timer(1.6).timeout
	for mode: String in ["wide", "reel", "sharp"]:
		G.sv["rec_mode"] = mode
		print("OK start ", mode, " ", rec.start(), " win ", root.size)
		var t0 := Time.get_ticks_msec(); var us: Array[int] = []; var last := Time.get_ticks_usec()
		var shown := false
		while Time.get_ticks_msec() - t0 < 5000:
			await process_frame
			var pb: AudioStreamGeneratorPlayback = ap.get_stream_playback()
			for i in pb.get_frames_available():
				ph += 440.0 / 44100.0; pb.push_frame(Vector2.ONE * 0.4 * sin(ph * TAU))
			m.position.x = sin(Time.get_ticks_msec() * 0.003)
			var now := Time.get_ticks_usec(); us.append(now - last); last = now
			if not shown and us.size() > 20:
				shown = true; print("OK tex ", root.get_texture().get_size(), " k ", root.scaling_3d_scale, " lines ", rec._lines.size(), " hidden ", sc.ui_hidden)
		var j: RefCounted = rec.job
		rec.stop()
		us.sort()
		while rec._old.size() > 0 or rec._packs.size() > 0: await process_frame
		print("OK %s frames %d lost %d size %s  game %d fps, median %.1f p99 %.1f ms  %s" % [mode, j.frames, j.lost, j.size, us.size() / 5, us[us.size() / 2] / 1000.0, us[us.size() * 99 / 100] / 1000.0, rec._note])
	quit()
