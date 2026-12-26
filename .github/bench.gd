extends SceneTree
var us: Array[int] = []
func _initialize() -> void: go.call_deferred()
func frames(n: int) -> float:
	var a: Array[int] = []
	var l := Time.get_ticks_usec()
	for i in n:
		await process_frame
		a.append(Time.get_ticks_usec() - l); l = Time.get_ticks_usec()
	a.sort(); return a[n / 2] / 1000.0
func go() -> void:
	var rec := root.get_node("Rec")
	Engine.max_fps = 30
	var l := Label.new(); root.add_child(l)
	await frames(10)
	rec.start()
	RenderingServer.frame_post_draw.disconnect(rec._shot)
	RenderingServer.frame_post_draw.connect(func() -> void:
		var t := Time.get_ticks_usec(); rec._shot(); us.append(Time.get_ticks_usec() - t))
	var f := await frames(200)
	var j: RefCounted = rec.job
	rec.stop()
	while rec._old.size() > 0: await process_frame
	us.sort()
	print("OK shot+grab median %d us, max %d us; frame %.1f ms; frames %d lost %d size %s" % [us[us.size()/2], us[-1], f, j.frames, j.lost, j.size])
	quit()
