extends SceneTree
const Collider = preload("res://scripts/core/module_collision.gd")
var failures: int = 0
func check(value: bool, msg: String) -> void:
	if not value: failures+=1
	print("PASS " if value else "FAIL ",msg)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var count: int=0
	for folder: String in ["architecture","equipment","props","narrative","characters"]:
		for f: String in DirAccess.get_files_at("res://assets/"+folder):
			if not f.ends_with(".glb"): continue
			var pack: PackedScene=load("res://assets/"+folder+"/"+f)
			if not pack:
				check(false,f)
				continue
			var node: Node3D=pack.instantiate()
			var meshes: Array[Node]=node.find_children("*","MeshInstance3D",true,false)
			var ok: bool=not meshes.is_empty()
			for mesh: MeshInstance3D in meshes:
				for j: int in mesh.mesh.get_surface_count():
					ok=ok and mesh.mesh.surface_get_material(j)!=null and mesh.mesh.surface_get_array_len(j)>0
			var body: StaticBody3D=Collider.attach(node,f.get_basename())
			check(ok and body.get_child_count()>0,f)
			node.free()
			count+=1
	var map: Node3D=load("res://scenes/test_maps/corridor.tscn").instantiate()
	map.persist_preferences = false
	root.add_child(map)
	var player: CharacterBody3D=map.player
	var event := InputEventKey.new()
	event.pressed=true
	event.physical_keycode=KEY_F
	player._unhandled_input(event)
	check(not player.torch.visible,"flashlight unavailable until pickup")
	player.inventory.add("flashlight")
	player._unhandled_input(event)
	check(player.torch.visible,"flashlight after pickup")
	map.toggle_menu()
	check(player.menu_open and map.menu.visible,"menu")
	for q: int in 3:
		map.preset(q)
		check(map.quality==q and absf(root.scaling_3d_scale-[.63,.81,1.][q])<.01,"preset %s"%q)
	map.toggle_menu()
	player.test_drive=true
	player.duck=true
	for j: int in 25: await physics_frame
	check(player.eyes.position.y<1.1,"crouch")
	player.duck=false
	player.drive=Vector2(0,-1)
	for j: int in 510: await physics_frame
	print("END ",player.position)
	check(player.position.z<-9.3 and player.position.z>-9.8 and player.is_on_floor() and player.eyes.position.y>1.6,"traversal + end stop")
	player.drive=Vector2(1,0)
	for j: int in 60: await physics_frame
	check(player.position.x>=.99 and player.position.x<1.14,"side wall")
	player.position=Vector3(-.94,.01,-4)
	player.drive=Vector2(0,-1)
	for j: int in 55: await physics_frame
	check(player.position.z>-4.5 and player.position.z<-4.15,"box collision")
	player.position=Vector3(0,0,7.5)
	player.velocity=Vector3.ZERO
	player.sprint=true
	player.stamina=12
	map.ui.setting("bob",0)
	map.ui.setting("fov",84)
	for j: int in 65: await physics_frame
	check(player.exhausted and player.stamina<8,"sprint exhaustion")
	check(absf(player.eyes.position.y-1.63)<.001 and player.eyes.fov>83,"bob disabled and custom FOV")
	player.drive=Vector2.ZERO
	for j: int in 210: await physics_frame
	check(player.stamina>30 and not player.exhausted,"stamina recovery")
	var before: float=player.battery
	map.toggle_menu()
	for j: int in 30: await physics_frame
	check(before==player.battery,"pause stops battery drain")
	map.toggle_menu()
	print("TOTAL ",count," failures ",failures)
	map.queue_free()
	await process_frame
	quit(failures)
