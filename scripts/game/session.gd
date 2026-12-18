extends "res://scripts/core/corridor.gd"

const Action = preload("res://scripts/game/action.gd")
const Door = preload("res://scripts/game/door.gd")
const Grid = preload("res://scripts/game/grid.gd")
const CCTV = preload("res://scripts/game/surveillance.gd")
const Inventory = preload("res://scripts/game/inventory.gd")
const Hud = preload("res://scripts/ui/hud.gd")
const Saves = preload("res://scripts/game/save.gd")
var grid := Grid.new()
var cctv := CCTV.new()
var ui := Hud.new()
var menu: Control
var doors: Dictionary[String, Door] = {}
var pickups: Dictionary[String, Action] = {}
var panel_open := false
var installed: Node3D
var completed := false
var wing := preload("res://scripts/game/wing.gd").new()
var persist_preferences := true
var checked_gate := false
var panel_motion: Tween
var pickup_rim := ShaderMaterial.new()
var save_path := "user://sector-b.json"

func _ready() -> void:
	get_tree().auto_accept_quit = false
	construct()
	atmosphere()
	player = Observer.new()
	player.position = Vector3(.12,.01,8.93)
	add_child(player)
	add_child(cctv)
	cctv.setup(grid)
	cctv.register("КН–01","Пост Б",fixtures.cam1,Vector3(.4,1,7.25))
	cctv.register("КН–02","Силовой узел",fixtures.cam2,Vector3(.08,1.05,-5.0))
	cctv.cameras[1].fov = 43
	cctv.index = 1
	cctv.before_capture.connect(player.body.pose)
	devices()
	items()
	add_child(wing)
	wing.setup(self)
	grid.changed.connect(update_grid)
	update_grid()
	add_child(ui)
	ui.setup(self)
	menu = ui.pause_panel
	player.message.connect(ui.notice)
	ui.notice("Сектор Б   /   Аварийная линия     ·     Esc   управление",4)

	if "--demo" in OS.get_cmdline_user_args():
		start_demo()

func start_demo() -> void:
	save_path = "user://demo-wing.json"
	collect("flashlight","flashlight")
	collect("spare","cell")
	mark_collected("link",true)
	grid.inspected.assign(cctv.ids)
	grid.install()
	grid.select(Grid.Route.GATE,cctv.ids)
	doors.gate.restore(1,true,true)
	player.position = Vector3(0,.01,-12)
	player.rotation.y = -PI/2
	player.torch.global_basis = player.eyes.global_basis

func device(root: Node3D, center: Vector3, size: Vector3, hint: Callable, on_use: Callable) -> Action:
	var action := Action.new()
	action.setup(root,center,size,hint,on_use)
	return action

func devices() -> void:
	for id: String in ["key","gate","card","seal-1","seal1"]:
		var door := Door.new()
		var title: String = {"key":"Кладовая","gate":"Шлюз 17","card":"Аппаратная"}.get(id,"Опечатано")
		door.mount(fixtures[id],title,"sealed" if id.begins_with("seal") else id,player.inventory,grid,ui.notice)
		doors[id] = door
		if id=="gate": door.denied.connect(func() -> void: checked_gate = true)
	device(fixtures.panel,Vector3(0,.41,.12),Vector3(.58,.86,.25),panel_hint,use_panel)
	installed = place("fuse",Vector3(1.187,1.39,-6.8),-PI/2)
	device(fixtures.terminal,Vector3(0,.92,.08),Vector3(.76,1.84,.77),
		func() -> String: return "Терминал  /  " + ("подключиться" if grid.powered("terminal") else "нет питания"),terminal)
	device(fixtures.lever,Vector3(0,0,.058),Vector3(.23,.31,.14),
		func() -> String: return "Рубильник  /  " + ("на камеры" if grid.route == Grid.Route.GATE else "на шлюз"),lever)
	device(fixtures.generator,Vector3(0,.69,0),Vector3(1.89,1.38,.95),
		func() -> String: return "ГС–17  /  " + ("кнопка стоп" if grid.powered("generator") else "кнопка пуска"),generator)
	for cam: String in ["cam1","cam2"]:
		device(fixtures[cam],Vector3(0,.35,.3),Vector3(.32,.46,.6),
			func() -> String: return "Осмотреть камеру",inspect_camera.bind(cam))

func inspect_camera(id: String) -> void:
	ui.notice("КН–0%s   /   %s" % [id.right(1),"Канал активен" if grid.powered("cameras") else "Линия отключена"])

func items() -> void:
	pickup_rim.shader = preload("res://shaders/pickup.gdshader")
	pickup("flashlight","flashlight",Vector3(.75,.884,7.47),.45,.115)
	pickup("spare","cell",Vector3(.64,.884,7.46),.28,.05)
	pickup("link","fuse",Vector3(-1.04,.88,-5.54),1.32,.048)
	pickup("store","key",Vector3(1.05,.36,2.89),-1.8,0,true)
	pickup("badge","card",Vector3(-1.04,.364,-4.87),1.4,0,true)
	pickup("notes","logbook",Vector3(-1.34,1.47,6.47),PI/2,0)
	pickup("instrument","detector",Vector3(-.8,.885,12.6),2.57,.22)
	pickup("reserve","cell",Vector3(1.15,.01,-7.31),-.4,.05)

func pickup(uid: String, id: String, pos: Vector3, yaw: float, height: float, flat: bool = false) -> void:
	var model := place(id,pos,yaw)
	if flat: model.rotation.x = -PI/2
	var item: Inventory.Item = Inventory.CATALOG[id]
	var body := Action.new()
	var size := Vector3(.25,.22,.21)
	if id == "flashlight": size = Vector3(.19,.32,.18)
	if id == "cell": size = Vector3(.105,.18,.14)
	if id == "logbook": size = Vector3(.25,.33,.085)
	if id == "detector": size.y = .47
	body.setup(model,Vector3.UP*height,size,
		func() -> String: return ("Читать  ·  " if id=="logbook" else "Взять  ·  ")+item.title,
		collect.bind(uid,id),false)
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		mesh.material_overlay = pickup_rim
	body.set_meta("item",id)
	pickups[uid] = body

func mark_collected(uid: String, taken: bool) -> void:
	var body := pickups[uid]
	body.get_parent_node_3d().visible = not taken
	body.collision_layer = 0 if taken else 2

func collect(uid: String, id: String) -> void:
	if not pickups[uid].collision_layer: return
	mark_collected(uid,true)
	player.inventory.add(id)
	Sound.play(player,"key" if id=="key" else "pickup",player.eyes.position,-18)
	ui.notice("+   "+Inventory.CATALOG[id].title+"    /    Tab   инвентарь")
	if id == "flashlight": player.toggle_light()
	if id == "logbook": ui.open_bag(id)

func panel_hint() -> String:
	if not panel_open: return "ЩР–12  /  открыть щит"
	if grid.fused: return "ЩР–12  /  закрыть щит"
	return "Установить ПН–17" if player.inventory.has("fuse") else "ЩР–12  /  нет вставки ПН–17"

func use_panel() -> void:
	if panel_motion and panel_motion.is_running(): return
	if panel_open and not grid.fused:
		if not player.inventory.take("fuse"):
			ui.notice("Вставка на бочке напротив терминала")
			return
		Sound.play(fixtures.panel,"fuse",Vector3.UP*.4,-12)
		grid.install()
		ui.notice("Питание восстановлено  /  проверьте обе камеры")
	else:
		panel_open = not panel_open
		panel_motion = create_tween().set_trans(Tween.TRANS_SINE)
		panel_motion.tween_property(fixtures.panel.find_child("Cover",true,false),"rotation:y",-2.12 if panel_open else 0.0,.39)
		Sound.play(fixtures.panel,"panel" if panel_open else "panel_close",Vector3.UP*.4,-10)

func generator() -> void:
	Sound.play(fixtures.generator,"relay")
	if grid.fused:
		grid.toggle_generator()
		ui.notice("ГС–17   /   "+("Пуск" if grid.generator else "Остановлен"))
	else:
		ui.notice("Нет вставки в ЩР–12  /  автоматический пуск заблокирован")

func terminal() -> void:
	Sound.play(fixtures.terminal,"terminal",Vector3.UP*1.4,-12)
	if grid.powered("terminal"):
		ui.show_mode("monitor")
	else:
		ui.notice("Проверьте ГС–17" if grid.fused else "Проверьте ЩР–12 у шлюза")

func lever() -> void:
	redirect(Grid.Route.SURVEILLANCE if grid.route==Grid.Route.GATE else Grid.Route.GATE)

func redirect(next: Grid.Route) -> void:
	if cctv.watching:
		Sound.play(fixtures.terminal,"terminal",Vector3.UP*1.38,-12)
	else:
		Sound.play(fixtures.lever,"lever",Vector3.ZERO,-9)
	if grid.select(next,cctv.ids):
		ui.notice("Питание   /   "+Grid.NAMES[next])
	else:
		ui.notice("Проверьте оба канала на терминале" if grid.powered("terminal") else "Нет питания")

func update_grid() -> void:
	installed.visible = grid.fused
	switch_lights(grid.powered("lighting"))
	var full := grid.powered("flood")
	emissive(fixtures.flood,["lamp"],full)
	lights[3].light_color = Color("ceffef") if full else Color("ff2814")
	if full: lights[3].light_energy = 1.58
	emissive(fixtures.terminal,["led","amber","teal"],grid.powered("terminal"))
	for id: String in ["cam1","cam2"]:
		emissive(fixtures[id],["red","teal"],grid.powered("cameras"))
	emissive(fixtures.generator,["led","amber"],grid.powered("generator"))
	generator_sound(grid.powered("generator"))
	var handle: Node3D = fixtures.lever.find_child("Switch",true,false)
	handle.rotation.x = [.66,-.66,0.0][grid.route]
	var selector: Node3D = fixtures.terminal.find_child("Selector",true,false)
	selector.rotation.z = [0.0,1.2,-1.2][grid.route]

func objective() -> String:
	if completed: return "Эвакуация завершена"
	if wing.entered and player.position.z < -10.5: return wing.objective()
	if not grid.fused and not player.inventory.has("flashlight"): return "Найдите фонарь справа у поста 17"
	if not grid.fused:
		if player.inventory.has("fuse"): return "Установите вставку в ЩР–12 справа у шлюза"
		if checked_gate or panel_open: return "ПН–17   /   на бочке напротив терминала"
		return "Осмотрите шлюз 17 в конце коридора"
	if not grid.generator: return "Кнопка пуска   /   ГС–17"
	if grid.inspected.size() < cctv.ids.size(): return "Проверьте оба канала на терминале"
	if not grid.powered("gate"): return "Переведите питание на шлюз"
	return "Откройте шлюз 17 и войдите в сектор В"

func _physics_process(delta: float) -> void:
	wing.update(delta)

func toggle_menu() -> void:
	ui.show_mode("pause" if not menu.visible else "game")

func save_game() -> bool:
	var ok := Saves.write_slot(self, save_path)
	ui.notice("Смена сохранена" if ok else "Ошибка записи")
	return ok

func load_game() -> bool:
	var ok := Saves.read_slot(self, save_path)
	if ok: ui.show_mode("game")
	ui.notice("Состояние восстановлено" if ok else "Сохранение отсутствует или несовместимо")
	return ok

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: leave_game()

func leave_game() -> void:
	get_tree().paused = false
	for source: AudioStreamPlayer3D in find_children("*","AudioStreamPlayer3D",true,false):
		source.stop()
		source.stream = null
	await get_tree().create_timer(.12).timeout
	get_tree().quit()
