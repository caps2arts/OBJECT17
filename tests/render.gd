extends SceneTree
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var map: Node3D=load("res://scenes/test_maps/corridor.tscn").instantiate()
	map.persist_preferences = false
	root.add_child(map)
	var p: CharacterBody3D=map.player
	p.test_drive=true
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	print("GPU ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method()," ",root.size)
	for q: int in [1,0,2]:
		map.preset(q)
		p.position=Vector3(.12,.01,8.93)
		p.rotation.y=0
		p.torch.visible=false
		for i: int in 90:
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://docs/corridor_%d.png"%q)
		var samples: Array[float]=[]
		var start: int=Time.get_ticks_usec()
		var last: int=start
		for i: int in 540:
			p.position.z=8.93-i*15.11/539.
			p.rotation.y=sin(i*TAU/270.)*.21
			p.torch.visible=i>=270
			await RenderingServer.frame_post_draw
			var now: int=Time.get_ticks_usec()
			samples.append((now-last)*.001)
			last=now
		samples.sort()
		print("PROFILE ",q," ",540000000.0/(last-start)," FPS / p95 ",samples[513]," ms / ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," calls")
	root.get_texture().get_image().save_png("res://docs/gate.png")
	map.toggle_menu()
	for i: int in 6: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/menu.png")
	map.toggle_menu()
	map.preset(1)
	map.queue_free()
	for i: int in 20: await process_frame
	quit()
