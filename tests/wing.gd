extends "res://tests/scenario.gd"

func go(x: float,z: float) -> void:
	var goal := Vector3(x,0,z)
	p.sprint = true
	for i: int in 240:
		var vec := goal-p.position
		vec.y = 0
		if vec.length()<.29 or paused: break
		p.rotation.y = atan2(-vec.x,-vec.z)
		p.eyes.rotation.x = -.06
		p.drive = Vector2(0,-1)
		await physics_frame
	p.drive = Vector2.ZERO
	await ticks(21)
	print("pos ",p.position,"  hunter ",game.wing.hunter.position, "  ",game.ui.mode)
	check(p.position.distance_to(goal)<.46,"reach "+str(goal))

func run() -> void:
	render = DisplayServer.get_name()!="headless"
	game = load("res://scenes/test_maps/corridor.tscn").instantiate()
	game.persist_preferences = false
	game.save_path = "user://automated-wing.json"
	root.add_child(game)
	p = game.player
	p.test_drive = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.start_demo()
	game.save_path = "user://automated-wing.json"
	await ticks(20)
	var wing := game.wing
	var h := wing.hunter
	check(game.doors.gate.phase==1 and wing.entered and not game.completed,"wing available")
	await shot("junction")
	await go(4,-12)
	var origin := h.position
	await ticks(168)
	check(h.frozen and h.position==origin and h.stun==0,"gaze halts hunt")
	print("paths ",h.graph.get_point_count())
	await aim(Vector3(2,1,-12))
	await ticks(147)
	check(not h.frozen and h.position.x<10,"advance when unseen")
	await aim(h.position+Vector3.UP*1.38)
	await shot("warden")
	await aim(Vector3(1,1,-12))
	await ticks(182)
	check(paused and game.ui.mode=="lost","capture")
	await shot("capture")
	key(KEY_ENTER)
	await ticks(5)
	check(not paused and not h.active and p.stamina==100,"return to checkpoint")
	await go(8.4,-12)
	await shot("crossing")
	await go(8.4,-17.5)
	await aim(Vector3(6.3,1.2,-19))
	await shot("lab")
	await go(8.4,-19.13)
	await act(wing.stations[0],"first relay","line")
	check(wing.relays==1,"first powered")
	check(game.save_game(),"save in wing")
	wing.relays=0
	check(game.load_game() and wing.relays==1,"restore in wing")
	await ticks(5)
	await go(11,-19.92)
	await go(17,-19.92)
	await aim(Vector3(21,1.2,-18))
	await shot("chamber")
	await go(19.6,-19.17)
	await act(wing.stations[1],"second relay","second")
	check(wing.relays==3,"fully powered")
	await go(17,-19.96)
	await go(14,-20)
	await aim(Vector3(14,1.5,-26))
	await shot("egress")
	await go(14,-24)
	await go(14,-27.04)
	await act(wing.stations[2],"lift","lift")
	check(game.completed and paused and game.ui.mode=="won","escape")
	await shot("escape")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	print("WING failures ",failures)
	paused = false
	game.queue_free()
	for i: int in 12: await process_frame
	quit(failures)
