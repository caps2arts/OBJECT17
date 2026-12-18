extends CanvasLayer

const Inventory = preload("res://scripts/game/inventory.gd")
const Grid = preload("res://scripts/game/grid.gd")
const CCTV = preload("res://scripts/game/surveillance.gd")
const Observer = preload("res://scripts/player/observer.gd")
const MINT := Color("99e4d0")
const PAPER := Color("e5eee7")
const MUTED := Color("95aba8")
const AMBER := Color("ffc485")
var game: Node
var player: Observer
var cctv: CCTV
var grid: Grid
var mode := "game"
var hud := Control.new()
var shade := ColorRect.new()
var pause_panel := Control.new()
var bag := Control.new()
var monitor := Control.new()
var credits := Control.new()
var ending := Control.new()
var result: Label
var summary: Label
var again: Button
var alert: Label
var toast: Label
var prompt: Label
var objective: Label
var meters: Label
var fps: Label
var message_time := 0.0
var delay := 0.0
var screen := TextureRect.new()
var crt := ShaderMaterial.new()
var status: Label
var readout: Label
var routing: Label
var list := VBoxContainer.new()
var description: Label
var heading: Label
var use_button: Button
var selected := ""
var studio := SubViewport.new()
var pivot := Node3D.new()
var preview_camera := Camera3D.new()
var drag := false
var config := ConfigFile.new()
var quality_buttons: Array[Button] = []

func style(bg: Color, edge: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = edge
	box.border_width_left = 2
	box.content_margin_left = 12
	box.content_margin_right = 12
	return box

func rect(parent: Node, node: Control, x: float,y: float,w: float,h: float) -> void:
	parent.add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE

func bar(parent: Node,x: float,y: float,w: float,h: float,color: Color) -> void:
	var line := ColorRect.new()
	line.color = color
	rect(parent,line,x,y,w,h)

func label(parent: Node, value: String,x: float,y: float,w: float,h: float,pt: int=16,color: Color=PAPER,align: HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = value
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",pt)
	l.add_theme_color_override("font_color",color)
	l.add_theme_color_override("font_shadow_color",Color("00000099"))
	l.add_theme_constant_override("shadow_offset_y",2)
	rect(parent,l,x,y,w,h)
	return l

func button(parent: Node,title: String,x: float,y: float,w: float,action: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.add_theme_font_size_override("font_size",15)
	b.add_theme_stylebox_override("normal",style(Color("1b2b2c"),Color("43615b")))
	b.add_theme_stylebox_override("hover",style(Color("314844"),MINT))
	b.add_theme_stylebox_override("pressed",style(Color("46655b"),PAPER))
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	rect(parent,b,x,y,w,40)
	b.custom_minimum_size = Vector2(w,40)
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	return b

func panel(node: Control,x: int,y: int,w: int,h: int,title: String) -> void:
	rect(self,node,x,y,w,h)
	bar(node,0,0,w,h,Color("0c1618fd"))
	bar(node,0,0,w,2,MINT)
	label(node,"17",30,19,55,40,30,MINT)
	label(node,title,94,21,w-128,40,18)
	bar(node,30,76,w-60,1,Color("2b423e"))
	node.hide()

func setup(world: Node) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	game = world
	player = game.player
	grid = game.grid
	cctv = game.cctv
	rect(self,hud,0,0,1280,720)
	fps = label(hud,"",33,16,290,34,13,MUTED)
	alert = label(hud,"",380,588,520,36,16,MINT,HORIZONTAL_ALIGNMENT_CENTER)
	alert.add_theme_stylebox_override("normal",style(Color("061312ce"),MINT))
	alert.hide()
	bar(hud,637,357,6,6,Color("14211dcc"))
	bar(hud,638,358,4,4,PAPER)
	prompt = label(hud,"",270,403,740,38,17,PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	prompt.add_theme_stylebox_override("normal",style(Color("071213c9"),MINT))
	objective = label(hud,"",34,647,840,40,16)
	meters = label(hud,"",860,647,386,40,15,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	rect(self,shade,0,0,1280,720)
	shade.color = Color("010606c2")
	shade.hide()
	build_pause()
	build_bag()
	build_monitor()
	panel(ending,312,196,656,328,"ОБЪЕКТ    /    ПРОТОКОЛ НАБЛЮДЕНИЯ")
	result = label(ending,"",32,94,590,58,34)
	summary = label(ending,"",32,157,590,66,17)
	again = button(ending,"",32,252,376,resume_shift)
	button(ending,"Выход",422,252,202,quit_game)
	toast = label(self,"",100,42,1080,34,17,AMBER,HORIZONTAL_ALIGNMENT_CENTER)
	cctv.refreshed.connect(refresh_monitor)

func resume_shift() -> void:
	if mode=="lost":
		game.wing.retry()
	elif mode=="won":
		get_tree().paused = false
		get_tree().reload_current_scene()

func notice(words: String, seconds: float = 3.0) -> void:
	toast.text = words
	message_time = seconds

func setting(key: String, value: float) -> void:
	match key:
		"sensitivity": player.sensitivity = value
		"fov": player.fov = value
		"intensity": player.intensity = value
		"volume":
			AudioServer.set_bus_volume_db(0,linear_to_db(maxf(value*.01,.0001)))
			AudioServer.set_bus_mute(0,value==0)
		"bob": player.bob = value > 0
		"quality":
			game.preset(int(value))
			for i: int in 3: quality_buttons[i].modulate = MINT if i==int(value) else MUTED
	config.set_value("options",key,value)

func slider(words: String,key: String,y: int,low: float,high: float,step: float,initial: float) -> void:
	label(pause_panel,words,32,y,220,32,15)
	var n := label(pause_panel,"",517,y,50,32,15,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = config.get_value("options",key,initial)
	s.focus_mode = Control.FOCUS_NONE
	rect(pause_panel,s,264,y,230,32)
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	var change := func(v: float) -> void:
		n.text = str(snappedf(v,step))
		setting(key,v)
	s.value_changed.connect(change)
	change.call(s.value)

func build_pause() -> void:
	panel(pause_panel,340,86,600,548,"ОБЪЕКТ    /    ПАУЗА")
	if game.persist_preferences and FileAccess.file_exists("user://settings.cfg"): config.load("user://settings.cfg")
	for i: int in 3:
		quality_buttons.append(button(pause_panel,["Low   ·   63%","Medium   ·   81%","High   ·   100%"][i],32+i*182,94,172,setting.bind("quality",float(i))))
	setting("quality",clampf(config.get_value("options","quality",1),0,2))
	slider("Мышь","sensitivity",150,.4,6,.1,2.2)
	slider("Угол обзора","fov",188,60,100,1,76)
	slider("Мощность фонаря","intensity",226,1,7,.1,3.3)
	slider("Громкость, %","volume",264,0,100,1,75)
	var bob := CheckBox.new()
	bob.text = "Покачивание камеры"
	bob.button_pressed = config.get_value("options","bob",1)>0
	setting("bob",float(bob.button_pressed))
	bob.toggled.connect(func(on: bool) -> void: setting("bob",float(on)))
	rect(pause_panel,bob,28,306,300,32)
	bob.mouse_filter = Control.MOUSE_FILTER_STOP
	button(pause_panel,"Авторы звука",385,303,183,show_mode.bind("credits"))
	panel(credits,280,116,720,488,"ОБЪЕКТ    /    ЗАПИСИ И ЗВУК")
	label(credits,"ШАГИ    /    CC BY 3.0",32,95,650,30,15,MINT)
	label(credits,"swuing   ·   footstep-concrete.wav   /   freesound.org/s/38873\nEelke   ·   fboots on aluminum ladder 01   /   freesound.org/s/462598\ncongusbongus   ·   Footsteps on different surfaces, OpenGameArt\nВ OBJECT17 изменены темп, частотный баланс и сведение.\ncreativecommons.org/licenses/by/3.0/",32,132,654,124,15)
	label(credits,"МЕХАНИЗМЫ И ОКРУЖЕНИЕ    /    CC0",32,272,650,30,15,MINT)
	label(credits,"GboxMikeFozzy   ·   Footsteps                    LEGIT Audio   ·   The Shop\nBrian MacIntosh   ·   Mechanical Sounds\nrubberduck   ·   100 CC0 metal and wood SFX, 100 CC0 SFX #2",32,306,656,86,15)
	button(credits,"Esc    Назад",32,415,180,show_mode.bind("pause"))
	label(pause_panel,"WASD   шаг     Shift   бег     C / Ctrl   присесть     E   действие\nF   свет     R   батарея     Tab   инвентарь     Esc   назад",32,346,542,58,15,MUTED)
	button(pause_panel,"F5    Сохранить",32,422,262,game.save_game)
	button(pause_panel,"F9    Загрузить",306,422,262,game.load_game)
	button(pause_panel,"Продолжить",32,474,262,show_mode.bind("game"))
	button(pause_panel,"Выход",306,474,262,quit_game)

func quit_game() -> void:
	if game.persist_preferences: config.save("user://settings.cfg")
	game.leave_game()

func build_bag() -> void:
	panel(bag,150,87,980,546,"СНАРЯЖЕНИЕ    /    ОСМОТР")
	rect(bag,list,30,102,270,370)
	list.add_theme_constant_override("separation",7)
	studio.size = Vector2i(350,350)
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.msaa_3d = Viewport.MSAA_4X
	studio.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(studio)
	studio.add_child(pivot)
	studio.add_child(preview_camera)
	preview_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	preview_camera.position = Vector3(0,.18,1.3)
	preview_camera.look_at(Vector3.ZERO)
	for angle: float in [38,-120]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = Vector3(-35,angle,0)
		lamp.light_energy = 2.1
		studio.add_child(lamp)
	var preview := TextureRect.new()
	preview.texture = studio.get_texture()
	rect(bag,preview,303,103,350,350)
	heading = label(bag,"",661,118,294,60,20,MINT)
	description = label(bag,"",661,178,285,284,14)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label(bag,"ЛКМ   вращать",321,472,313,40,14,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	use_button = button(bag,"Использовать",660,472,288,use_selected)
	button(bag,"Tab    Вернуться",30,472,270,show_mode.bind("game"))

func open_bag(id: String = "") -> void:
	show_mode("bag")
	for b: Node in list.get_children():
		list.remove_child(b)
		b.queue_free()
	var counts := player.inventory.counts
	for key: String in counts:
		var item: Inventory.Item = Inventory.CATALOG[key]
		var b := button(list,item.title+("    × %s"%counts[key] if counts[key]>1 else ""),0,0,270,inspect.bind(key))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.name = key
	inspect(id if counts.has(id) else ("" if counts.is_empty() else counts.keys()[0]))

func inspect(id: String) -> void:
	selected = id
	for child: Node in pivot.get_children(): child.queue_free()
	for b: Button in list.get_children(): b.modulate = MINT if b.name==id else MUTED
	use_button.visible = id!=""
	if id=="":
		heading.text = "Нет предметов"
		description.text = "Наведите прицел на предмет и нажмите E."
		return
	var item: Inventory.Item = Inventory.CATALOG[id]
	heading.text = item.title
	description.text = item.description
	use_button.visible = id!="logbook"
	use_button.text = {"cell":"Заменить батарею","flashlight":"Переключить свет","detector":"Проверить показания"}.get(id,"Использовать у объекта")
	var obj: Node3D = item.model.instantiate()
	pivot.add_child(obj)
	var bounds := AABB()
	for mesh: MeshInstance3D in obj.find_children("*","MeshInstance3D",true,false):
		bounds = bounds.merge((pivot.global_transform.affine_inverse()*mesh.global_transform)*mesh.get_aabb())
	obj.position = -bounds.get_center()
	pivot.rotation = Vector3(.25,-.43,0)
	preview_camera.size = bounds.size.length()*1.18

func use_selected() -> void:
	show_mode("game")
	match selected:
		"flashlight": player.toggle_light()
		"cell": player.replace_cell()
		"logbook": return
		"detector": notice("ДП–17  /  %.1f м" % game.wing.hunter.distance if game.wing.hunter.active else "ДП–17  /  вне зоны приёма")
		_:
			var device := player.target()
			if (selected=="fuse" and device and device.get_parent()==game.fixtures.panel) or (device and device==game.doors.get(selected)):
				device.use()
			else: notice("Наведите прицел на нужную дверь или щит и нажмите E")

func build_monitor() -> void:
	panel(monitor,112,23,1056,674,"КОНТУР – 2     /     ВИДЕОНАБЛЮДЕНИЕ")
	status = label(monitor,"",444,22,580,38,16,MINT,HORIZONTAL_ALIGNMENT_RIGHT)
	screen.texture = cctv.buffer.get_texture()
	crt.shader = preload("res://shaders/monitor.gdshader")
	screen.material = crt
	rect(monitor,screen,32,93,800,450)
	readout = label(monitor,"",844,100,204,210,15,MINT)
	routing = label(monitor,"",844,280,204,94,15,AMBER)
	for i: int in 3:
		button(monitor,["1    Камеры","2    Шлюз","3    Свет"][i],846,397+53*i,180,game.redirect.bind(i))
	button(monitor,"←    Назад",32,568,158,select_camera.bind(-1))
	button(monitor,"Далее    →",201,568,158,select_camera.bind(1))
	button(monitor,"Esc    Отключиться",846,568,180,show_mode.bind("game"))
	label(monitor,"Дождитесь отметки на каждом канале. Затем подайте питание на шлюз.",32,620,940,32,15,MUTED)
	label(monitor,"640 × 360     /     12 Гц",586,568,245,40,15,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)

func select_camera(offset: int) -> void:
	cctv.select(offset)
	crt.set_shader_parameter("interference",.52)
	create_tween().tween_property(crt,"shader_parameter/interference",0.0,.24)

func refresh_monitor() -> void:
	crt.set_shader_parameter("online",cctv.signal_ok)
	status.text = cctv.ids[cctv.index]+"   /   "+cctv.zones[cctv.index]+("    •    ЭФИР" if cctv.signal_ok else "    /    НЕТ СИГНАЛА")
	status.add_theme_color_override("font_color",MINT if cctv.signal_ok else AMBER)
	if grid.inspected.size()==cctv.ids.size(): message_time = 0
	readout.text = "ПРОВЕРКА ЛИНИЙ\n"
	for id: String in cctv.ids:
		readout.text += "\n"+id+("     OK" if id in grid.inspected else "     —")
	routing.text = "НАГРУЗКА\n"+(Grid.NAMES[grid.route] if grid.powered("terminal") else "Нет питания")

func show_mode(next: String) -> void:
	if mode=="pause" and game.persist_preferences: config.save("user://settings.cfg")
	mode = next
	drag = false
	ending.visible = next in ["lost","won"]
	if ending.visible:
		var won := next=="won"
		result.text = "Эвакуация завершена" if won else "Связь потеряна"
		result.modulate = MINT if won else Color("ff7a60")
		summary.text = ("Обе линии под напряжением. Лифт вышел на поверхность.\nВ журнале осталась последняя запись — «Он смотрит вверх»." if won else "Смотритель настиг вас. Держите его в поле зрения.\nПитание включённых линий сохранено.")
		again.text = "Enter    Новая смена" if won else "Enter    Вернуться к шлюзу"
	get_tree().paused = ending.visible or next in ["pause","bag","credits"]
	player.menu_open = next!="game"
	player.velocity = Vector3.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if next=="game" and not player.test_drive else Input.MOUSE_MODE_VISIBLE
	hud.visible = not player.menu_open
	shade.visible = player.menu_open
	pause_panel.visible = next=="pause"
	credits.visible = next=="credits"
	bag.visible = next=="bag"
	monitor.visible = next=="monitor"
	studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS if bag.visible else SubViewport.UPDATE_DISABLED
	cctv.watch(monitor.visible)
	toast.position = Vector2(144,537) if monitor.visible else Vector2(100,42)
	toast.size.x = 800 if monitor.visible else 1080
	toast.add_theme_stylebox_override("normal",style(Color("061312e0") if monitor.visible else Color.TRANSPARENT))
	message_time = 0
	delay = 0

func _input(event: InputEvent) -> void:
	if mode=="bag":
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			drag = event.pressed and event.position.x>450 and event.position.x<810
		if event is InputEventMouseMotion and drag:
			pivot.rotate_y(event.relative.x*.012)
			pivot.rotate_x(event.relative.y*.012)
	if not event is InputEventKey or not event.pressed or event.echo: return
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if ending.visible:
		if key in [KEY_ENTER,KEY_KP_ENTER]: resume_shift()
		elif key==KEY_F9: game.load_game()
		get_viewport().set_input_as_handled()
		return
	match key:
		KEY_ESCAPE: show_mode("pause" if mode in ["game","credits"] else "game")
		KEY_TAB,KEY_I:
			if mode=="game": open_bag()
			elif mode=="bag": show_mode("game")
		KEY_F5:
			if mode in ["game","pause"]: game.save_game()
		KEY_F9:
			if mode in ["game","pause"]: game.load_game()
		_:
			if mode!="monitor": return
			match key:
				KEY_LEFT,KEY_A: select_camera(-1)
				KEY_RIGHT,KEY_D: select_camera(1)
				KEY_1: game.redirect(Grid.Route.SURVEILLANCE)
				KEY_2: game.redirect(Grid.Route.GATE)
				KEY_3: game.redirect(Grid.Route.LIGHTS)
				KEY_E: show_mode("game")
	get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	message_time -= delta
	toast.visible = message_time>0
	delay -= delta
	if delay>0 or mode!="game": return
	delay = .08
	var device := player.target()
	prompt.visible = device!=null
	if device:
		prompt.text = "E     /     "+device.prompt()
		prompt.size.x = prompt.get_minimum_size().x+20
		prompt.position.x = (1280-prompt.size.x)/2
	objective.text = game.objective()
	var hunter: CharacterBody3D = game.wing.hunter
	alert.visible = hunter.active and (hunter.distance<9 or hunter.frozen or hunter.stun>0 or player.inventory.has("detector"))
	if alert.visible:
		alert.modulate = MINT
		if hunter.stun>0: alert.text = "СМОТРИТЕЛЬ    /    ЗАДЕРЖКА   %d с" % ceili(hunter.stun)
		elif hunter.frozen: alert.text = "СМОТРИТЕЛЬ    /    ПОД НАБЛЮДЕНИЕМ"
		else:
			alert.text = "СМОТРИТЕЛЬ    /    ДВИЖЕТСЯ"
			alert.modulate = Color("ff8965")
		if player.inventory.has("detector"): alert.text += "    ·    %.1f м" % hunter.distance
	meters.text = ("БЕГ   %02d     /     "%player.stamina if player.stamina<99 else "")
	if player.inventory.has("flashlight"):
		meters.text += "ФС–17    %03d%%     ·     R  × %d" % [ceili(player.battery),player.inventory.counts.get("cell",0)]
	meters.modulate = AMBER if player.battery<15 else Color.WHITE
	fps.text = "%s   /   %d FPS     ·     Esc" % [["LOW","MED","HIGH"][game.quality],Engine.get_frames_per_second()]
