extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var map: Node = load("res://scenes/test_maps/corridor.tscn").instantiate()
	map.persist_preferences = false
	root.add_child(map)
	var p: CharacterBody3D = map.player
	p.test_drive = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	p.inventory.add("flashlight")
	p.inventory.add("fuse")
	await create_timer(.5).timeout
	var record := AudioEffectRecord.new()
	var slot := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,record)
	record.set_recording_active(true)
	await create_timer(.68).timeout
	p.toggle_light()
	await create_timer(.45).timeout
	p.drive = Vector2.UP
	var last := ""
	var tracks := {}
	var failures := 0
	var steps := 0
	var side: float = p.step_side
	for i: int in 430:
		await physics_frame
		if side != p.step_side:
			if p.last_step==last: failures+=1
			last = p.last_step
			side = p.step_side
			tracks[p.surface] = true
			steps+=1
		if p.position.z < -6.5: break
	p.drive = Vector2.ZERO
	await create_timer(.47).timeout
	map.use_panel()
	await create_timer(.86).timeout
	map.use_panel()
	await create_timer(2.1).timeout
	map.grid.inspected.assign(map.cctv.ids)
	map.lever()
	await create_timer(.65).timeout
	p.drive = Vector2.UP
	await create_timer(.64).timeout
	p.drive = Vector2.ZERO
	await create_timer(.55).timeout
	map.doors.gate.activate()
	await create_timer(3.15).timeout
	record.set_recording_active(false)
	var clip := record.get_recording()
	AudioServer.remove_bus_effect(0,slot)
	if not clip or clip.get_length()<12 or clip.save_to_wav("res://docs/sector-mix.wav") != OK: failures+=1
	if tracks.size()!=2 or steps<13 or map.doors.gate.phase<1: failures+=1
	print("AUDIO ",AudioServer.get_driver_name()," ",tracks," steps ",steps," failures ",failures)
	map.queue_free()
	for i: int in 15: await process_frame
	quit(failures)
