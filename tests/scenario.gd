extends SceneTree

const Session = preload("res://scripts/game/session.gd")
var game: Session
var p: Session.Observer
var failures := 0
var render := false
var surfaces := {}
var captured: Array[Image] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ",what)
	if not ok: failures += 1

func ticks(n: int) -> void:
	for i: int in n: await physics_frame

func shot(key: String) -> void:
	if not render: return
	for i: int in 5: await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("res://docs/play_"+key+".png")
	if key.begins_with("cam"):
		captured.append(game.cctv.buffer.get_texture().get_image())

func walk(z: float) -> void:
	p.rotation.y = 0
	p.eyes.rotation.x = 0
	for i: int in 630:
		var distance := z-p.position.z
		if absf(distance)<.17: break
		p.drive = Vector2(0,signf(distance))
		surfaces[p.surface] = true
		await physics_frame
	p.drive = Vector2.ZERO
	await ticks(14)
	check(absf(p.position.z-z)<.25,"walk %.2f actual %.2f"%[z,p.position.z])

func aim(at: Vector3) -> void:
	var dir := (at-p.eyes.global_position).normalized()
	p.rotation.y = atan2(-dir.x,-dir.z)
	p.eyes.rotation.x = asin(dir.y)
	await ticks(7)
	p.aim.force_raycast_update()

func act(target: Session.Action, title: String, photo: String = "") -> void:
	await aim(target.bounds.global_position)
	var actual := p.target()
	check(actual==target,"ray "+title+" -> "+(actual.prompt() if actual else str(p.aim.get_collider())))
	if not photo.is_empty(): await shot(photo)
	if actual==target:
		p.test_drive = false
		key(KEY_E)
		p.test_drive = true
	await ticks(3)

func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	ev.keycode = code
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func device(id: String) -> Session.Action:
	for child: Node in game.fixtures[id].get_children():
		if child is Session.Action: return child
	return null

func run() -> void:
	render = DisplayServer.get_name()!="headless"
	game = load("res://scenes/test_maps/corridor.tscn").instantiate()
	game.persist_preferences = false
	root.add_child(game)
	game.save_path = "user://automated-02.json"
	p = game.player
	p.test_drive = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await ticks(24)
	print("DEVICE ",RenderingServer.get_video_adapter_name()," ",root.size)
	check(not p.torch.visible and not game.grid.powered("lighting"),"blackout")
	await shot("start")
	await act(game.pickups.flashlight,"torch","torch")
	check(p.torch.visible and p.inventory.has("flashlight"),"collected")
	await act(game.pickups.spare,"spare")
	p.battery = .01
	await ticks(8)
	check(not p.torch.visible,"empty cell")
	p.replace_cell()
	p.toggle_light()
	check(p.battery>99 and p.torch.visible and not p.inventory.has("cell"),"replacement")
	await walk(6.4)
	await act(game.pickups.notes,"journal")
	check(game.ui.mode=="bag" and paused,"document")
	await shot("inventory")
	game.ui.show_mode("game")
	await walk(3.12)
	await act(game.pickups.store,"key")
	await walk(8.13)
	await act(game.doors.key,"storeroom")
	await ticks(105)
	await walk(11.85)
	await act(game.pickups.instrument,"story item")
	check(p.inventory.has("detector"),"key opens store")
	await walk(8.12)
	await act(game.doors.key,"close store")
	await ticks(102)
	check(game.doors.key.phase==0,"door closes")
	await walk(-8.26)
	check(surfaces.has("concrete") and surfaces.has("metal"),"surface transitions")
	await act(game.doors.gate,"locked gate","locked")
	check(not game.doors.gate.opening,"interlock")
	await walk(-5.43)
	await act(game.pickups.link,"fuse","fuse")
	await act(game.pickups.badge,"badge")
	await walk(-6.78)
	await act(device("panel"),"open panel")
	await ticks(30)
	await act(device("panel"),"install fuse","panel")
	check(game.grid.powered("lighting") and game.installed.visible and not p.inventory.has("fuse"),"generator online")
	await walk(-5.04)
	await act(device("terminal"),"terminal","terminal")
	await ticks(52)
	check("КН–02" in game.cctv.observers(Vector3(.08,1.05,-5.0),p.eyes,true),"selected camera observation")
	check("КН–01" not in game.cctv.observers(Vector3(.4,1,7.25),p.eyes,true),"inactive channel excluded")
	check(game.cctv.signal_ok and game.grid.inspected.size()==1,"first feed")
	await shot("cam%d"%(game.cctv.index+1))
	key(KEY_2)
	check(not game.grid.powered("gate"),"cannot skip second camera")
	key(KEY_RIGHT)
	await ticks(58)
	await shot("cam%d"%(game.cctv.index+1))
	check(game.cctv.frames>10 and game.cctv.frames<29,"CCTV frame cap")
	if captured.size()==2:
		check(not captured[0].is_empty() and captured[0].get_data()!=captured[1].get_data(),"GPU distinct feed pixels")
	check(game.grid.inspected.size()==2,"second feed")
	key(KEY_3)
	var frames := game.cctv.frames
	await ticks(20)
	check(not game.cctv.signal_ok and game.grid.powered("lighting") and frames==game.cctv.frames,"light circuit / render suspended")
	await shot("static")
	key(KEY_2)
	check(game.grid.powered("gate") and game.grid.powered("emergency"),"door circuit")
	key(KEY_ESCAPE)
	await walk(-5.82)
	await act(device("lever"),"lever back")
	check(game.grid.powered("cameras"),"lever reset")
	await act(device("lever"),"lever forward")
	await walk(-3.25)
	await act(device("generator"),"stop")
	check(not game.grid.powered("gate"),"loss of power")
	await act(device("generator"),"restart")
	check(game.grid.powered("gate"),"power restored")
	await walk(-9.04)
	await act(game.doors.gate,"open gate")
	await ticks(91)
	check(game.doors.gate.stalled and game.doors.gate.phase<1,"obstruction stops leaf")
	await walk(-8.10)
	await ticks(100)
	check(game.doors.gate.phase==1,"gate resumes")
	await aim(Vector3(0,1.36,-12))
	await ticks(17)
	await shot("passage")
	key(KEY_F5)
	check(FileAccess.file_exists(game.save_path),"save open gate")
	await walk(-11.68)
	check(game.wing.entered,"sector V reached")
	game.grid.toggle_generator()
	p.inventory.counts.clear()
	game.doors.gate.restore(0,false,false)
	game.mark_collected("link",false)
	key(KEY_F9)
	check(not game.wing.entered and p.position.z>-9 and p.inventory.has("card") and game.grid.powered("gate") and game.doors.gate.phase==1 and not game.pickups.link.collision_layer and game.grid.inspected.size()==2,"load all systems")
	await walk(-12.23)
	await act(game.doors.card,"card door")
	await ticks(100)
	await walk(-15.65)
	await shot("control")
	check(game.wing.entered and game.doors.card.phase==1,"optional room")
	check(game.save_game() and game.load_game() and game.wing.entered,"overwrite + reload sector V")
	if not render:
		var slot := game.save_path
		game.queue_free()
		await ticks(3)
		game = load("res://scenes/test_maps/corridor.tscn").instantiate()
		game.persist_preferences = false
		game.save_path = slot
		root.add_child(game)
		p = game.player
		p.test_drive = true
		check(game.load_game() and game.wing.entered and game.panel_open and game.grid.fused and p.inventory.has("detector") and p.position.z < -15,"fresh scene restore")
		await ticks(3)
		check(game.doors.card.phase == 1 and not game.pickups.flashlight.collision_layer,"fresh scene door and pickups")
	var file := FileAccess.open(game.save_path,FileAccess.WRITE)
	file.store_string('{"version":999}')
	file.close()
	check(not game.load_game() and game.wing.entered,"reject incompatible save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	key(KEY_ESCAPE)
	await shot("settings")
	check(paused and game.menu.visible,"pause input")
	key(KEY_ESCAPE)
	print("SCENARIO failures ",failures)
	game.queue_free()
	for i: int in 12: await process_frame
	quit(failures)
