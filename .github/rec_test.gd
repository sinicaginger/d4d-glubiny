extends SceneTree
# проверка записи на простой сцене: движется шар, играет тон; снимок экрана рядом
var n := 0
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	await process_frame
	var rec: Node = root.get_node("Rec")
	var sc := Node3D.new(); root.add_child(sc)
	var cam := Camera3D.new(); cam.position.z = 5; sc.add_child(cam)
	var m := MeshInstance3D.new(); m.mesh = SphereMesh.new(); sc.add_child(m)
	var bars := HBoxContainer.new(); root.add_child(bars)
	for c: Color in [Color.RED, Color.GREEN, Color.BLUE, Color.WHITE, Color(0.5,0.5,0.5), Color(0.2,0.6,0.9)]:
		var r := ColorRect.new(); r.color = c; r.custom_minimum_size = Vector2(100, 100); bars.add_child(r)
	var lb := Label.new(); lb.position = Vector2(20, 150); lb.add_theme_font_size_override("font_size", 60); root.add_child(lb)
	var ap := AudioStreamPlayer.new(); var g := AudioStreamGenerator.new(); g.mix_rate = 44100; g.buffer_length = 0.5; ap.stream = g; root.add_child(ap); ap.play()
	var ph := 0.0
	var secs := 6.0
	for i in 5: await process_frame
	print("OK start ", rec.start())
	var t0 := Time.get_ticks_msec(); var worst := 0; var last := Time.get_ticks_usec(); var fr := 0
	var shot := false
	while Time.get_ticks_msec() - t0 < secs * 1000:
		await process_frame
		var pb: AudioStreamGeneratorPlayback = ap.get_stream_playback()
		for i in pb.get_frames_available():
			ph += 440.0 / 44100.0; pb.push_frame(Vector2.ONE * 0.4 * sin(ph * TAU))
		var s := (Time.get_ticks_msec() - t0) / 1000.0
		m.position.x = sin(s * 3) * 2; lb.text = "%.2f" % s; fr += 1
		var now := Time.get_ticks_usec(); worst = maxi(worst, now - last); last = now
		if s > 3 and not shot:
			shot = true
			var o: Array = []
			if OS.get_name() == "Linux":
				OS.execute("sh", ["-c", "ffmpeg -y -loglevel error -f x11grab -i $DISPLAY -frames:v 1 /tmp/h/screen.png"], o, true)
			else:
				OS.execute("sh", ["-c", "screencapture -x /tmp/screen.png"], o, true)
			print(o)
	var j: RefCounted = rec.job
	rec.stop()
	while rec._old.size() > 0: await process_frame
	print("OK frames game=%d rec=%d lost=%d ok=%s worst=%.1f ms size=%s %s" % [fr, j.frames, j.lost, j.ok, worst / 1000.0, j.size, j.path])
	while rec._packs.size() > 0: await process_frame
	print("NOTE ", rec._note)
	for i in 3: await process_frame
	quit()
