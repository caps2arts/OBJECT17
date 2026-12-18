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
	print("BENCH ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method()," ",root.size)
	for q: int in [0,1,2]:
		map.preset(q)
		p.position=Vector3(.12,.01,8.93)
		p.drive=Vector2.ZERO
		p.torch.visible=false
		await create_timer(1.5).timeout
		root.get_texture().get_image()
		var frames: int=Engine.get_frames_drawn()
		var start: int=Time.get_ticks_usec()
		var prev: int=start
		var samples: Array[float]=[]
		p.drive=Vector2(0,-1)
		while Time.get_ticks_usec()-start<7400000:
			var elapsed: float=(Time.get_ticks_usec()-start)*.000001
			p.rotation.y=sin(elapsed*2.0)*.14
			p.torch.visible=elapsed>=3.7
			await process_frame
			var now: int=Time.get_ticks_usec()
			samples.append((now-prev)*.001)
			prev=now
		root.get_texture().get_image()
		var seconds: float=(Time.get_ticks_usec()-start)*.000001
		var n: int=Engine.get_frames_drawn()-frames
		samples.sort()
		print("BENCH ",q," frames ",n," time ",seconds," fps ",n/seconds," p95_ms ",samples[floori(samples.size()*.95)]," end ",p.position)
	map.leave_game()
