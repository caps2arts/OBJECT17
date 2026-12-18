extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game: Node = load("res://scenes/test_maps/corridor.tscn").instantiate()
	game.persist_preferences = false
	root.add_child(game)
	var p: CharacterBody3D = game.player
	p.test_drive = true
	p.position = Vector3(.12,.01,-5.0)
	p.rotation.y = -PI/2
	p.eyes.rotation.x = -.42
	p.inventory.add("flashlight")
	game.grid.install()
	game.terminal()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.local"))
	var bad := 0
	for i: int in 3:
		p.body.visible = i != 1
		if i==2:
			p.capsule.height = 1.19
			p.collider.position.y = .595
		for frame: int in 26: await RenderingServer.frame_post_draw
		var img: Image = game.cctv.buffer.get_texture().get_image()
		img.save_png("res://.local/actor%d.png"%i)
		if i!=1: root.get_texture().get_image().save_png("res://.local/feed%d.png"%i)
		var probe: Vector3 = p.global_position+Vector3.UP*(1.31 if i!=2 else .76)
		var cam: Camera3D = game.cctv.cameras[1]
		var center := Vector2i(cam.unproject_position(probe))
		print("actor ",i," center ",center)
		if not cam.is_position_in_frustum(probe) or p.eyes.get_cull_mask_value(p.body.LAYER): bad+=1
	for i: int in [0,2]:
		var a := Image.load_from_file("res://.local/actor%d.png"%i)
		var b := Image.load_from_file("res://.local/actor1.png")
		var pixels := 0
		for x: int in range(240,400):
			for y: int in range(90,315):
				var delta := a.get_pixel(x,y)-b.get_pixel(x,y)
				if maxf(absf(delta.r),absf(delta.g))>.08: pixels+=1
		print("pose ",i," changed pixels ",pixels)
		if pixels<900: bad+=1
	game.ui.show_mode("credits")
	for frame: int in 4: await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.local/credits.png")
	game.ui.show_mode("game")
	print("CCTV failures ",bad)
	game.queue_free()
	for i: int in 12: await process_frame
	quit(bad)
