extends Node3D

const Sound = preload("res://scripts/game/audio.gd")
const Warden = preload("res://scripts/game/warden.gd")
const PLAN := [
	"........",
	"##.###.#",
	"#...#...",
	"#...#...",
	"#.......",
	"####.###",
	"##.....#",
	"####.###",
	"####.###"
]
const LAB := Color("7be7ff")
const CELL := Color("ff904b")
const EXIT := Color("97ffd4")
const TITLES := ["В–01   /   ЛАБОРАТОРИЯ","В–02   /   ИЗОЛЯТОР","ЛИФТ   /   НА ПОВЕРХНОСТЬ"]
const Collider = preload("res://scripts/core/module_collision.gd")
var world: Node3D
var hunter := Warden.new()
var relays := 0
var entered := false
var stations: Array[Node3D] = []
var status: Array[Label3D] = []
var indicators: Array[OmniLight3D] = []
var rotor: Node3D

static func inside(pos: Vector3) -> bool:
	var col := roundi(pos.x/2.8)-1
	var row := roundi((-pos.z-12)/2)
	return row>=0 and row<PLAN.size() and col>=0 and col<8 and PLAN[row][col]=="."

func setup(game: Node3D) -> void:
	world = game
	for r: int in PLAN.size():
		for col: int in 8:
			if PLAN[r][col]=="#": continue
			var p := Vector3((col+1)*2.8,0,-12-r*2)
			var steel := r==0 or r>=5
			world.place("floor_02" if steel else "floor_01",p)
			world.block(p-Vector3.UP*.108,Vector3(2.8,.21,2))
			if steel:
				world.block(p,Vector3(1.52,.014,1.18),false,16).set_meta("surface","metal")
			world.place("ceiling_02" if steel else "ceiling_01",p+Vector3.UP*3)
			for dir: Vector3 in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
				var lateral := dir.x!=0
				var offset := dir*(1.4 if lateral else 1.0)
				if inside(p+2*offset) or (col==0 and dir.x<0): continue
				var wall: Node3D = world.place("wall_02" if (r+col)%4==0 else "wall_01",p+offset,atan2(-dir.x,-dir.z))
				if not lateral: wall.scale.x=1.4
				world.block(p+offset+dir*.095+Vector3.UP*1.5,Vector3(.2,3,2) if lateral else Vector3(2.8,3,.2))
			if r==0 or r==6:
				for h: float in [.0,.24]:
					world.place("pipe_01",p+Vector3(0,2.62,.64-h)).scale.x=1.4
			elif r<5 and col in [1,3,5,7]:
				world.place("duct_01",p+Vector3(.84,2.58,0),PI/2)
	for x: float in [2.8,8.4,14.0,19.6]:
		lamp(x,-12,LAB if x<10 else CELL)
	for x: float in [8.4,19.6]:
		lamp(x,-16,LAB if x<10 else CELL)
		lamp(x,-19.5,LAB if x<10 else CELL)
	lamp(14,-20,EXIT)
	lamp(14,-24,EXIT)
	lamp(14,-27.8,EXIT)
	for x: float in [8.4,19.6]:
		lamp(x,-24,Color("ff4020"))
		for side: float in [-1,1]:
			prop("column_01",Vector3(x+side*1.25,0,-14.8))
		world.place("beacon",Vector3(x,2.35,-11.05),PI)
	prop("field",Vector3(5.58,0,-18.2),PI/2)
	rotor = world.find_children("Gimbal_1","Node3D",true,false).back()
	prop("observer",Vector3(11.55,0,-16.53),-.7)
	prop("chamber",Vector3(22.51,0,-18.22),-PI/2)
	prop("chamber",Vector3(16.63,0,-16.45),PI/2)
	prop("generator",Vector3(8.15,0,-24),PI/2)
	prop("metal_office_desk",Vector3(19.75,0,-24))
	for p: Vector3 in [Vector3(5.08,0,-20.55),Vector3(17,0,-20.56),Vector3(22.9,0,-15.56),Vector3(23.26,0,-11.53),Vector3(18.35,0,-24.42)]:
		prop("Barrel_01",p,.71)
		prop("cardboard_box_01",p+Vector3(-.63,0,.11),-.22)
	for x: float in [8.4,19.6,14]:
		var z := -20.46 if x!=14 else -28.48
		station(Vector3(x,0,z))
	var frame: Node3D = world.place("frame_02",Vector3(14,0,-26.22))
	Collider.attach(frame,"frame_02")
	for s: int in [-1,1]:
		world.block(Vector3(14+s*1.2,1.5,-26.22),Vector3(.4,3,.21),true)
	letter("←    В–01",Vector3(10.85,1.61,-12.94),0,.00205,LAB)
	letter("В–02    →",Vector3(16.99,1.61,-12.94),0,.00205,CELL)
	letter("В–01    /    8 м",Vector3(8.4,1.7,-11.06),PI,.0024,LAB)
	letter("В–02    /    8 м",Vector3(19.6,1.7,-11.06),PI,.0024,CELL)
	letter("←   В–02",Vector3(23.74,1.65,-12),-PI/2,.0034,CELL)
	letter("←   В–01         В–02   →",Vector3(14,1.67,-19.06),PI,.00196,EXIT)
	letter("ЛИФТ   ↑",Vector3(14,2.78,-26.025),0,.00185,EXIT)
	for s: int in [-1,1]:
		letter("ЛИФТ   ↑",Vector3(14+s*1.35,1.57,-22),-s*PI/2,.0022,EXIT)
		letter("ЛИФТ   →" if s<0 else "←   ЛИФТ",Vector3(14+s*2.66,1.57,-20.94),0,.0026,EXIT)
	letter("НЕ ОТВОДИ ВЗГЛЯД",Vector3(2.86,1.68,-12.94),0,.00195,Color("ff947c"))
	if DisplayServer.get_name()!="headless":
		Sound.source(self,"ventilation",Vector3(5.5,1.83,-18),-17,true).play()
		Sound.source(self,"plant",Vector3(22,1.5,-18),-16,true).play()
	add_child(hunter)
	refresh()

func prop(id: String, p: Vector3, yaw: float=0) -> void:
	var model: Node3D = world.place(id,p,yaw)
	Collider.attach(model,id)

func lamp(x: float,z: float,tint: Color) -> void:
	world.place("lamp_02",Vector3(x,3,z))
	world.pool(Vector3(x,2.43,z),tint,1.87,4.5)
	var light: OmniLight3D = world.lights.back()
	light.distance_fade_enabled = true
	light.distance_fade_begin = 12
	light.distance_fade_length = 4

func letter(words: String, p: Vector3, yaw: float, pixels: float, tint: Color) -> Label3D:
	world.sign_text(words,p,yaw,pixels)
	var l: Label3D = world.labels.back()
	l.shaded = false
	l.modulate = tint
	l.outline_size = 6
	return l

func station(p: Vector3) -> void:
	var index := stations.size()
	var model: Node3D = world.place("console",p)
	stations.append(world.device(model,Vector3(0,.7,0),Vector3(1.6,1.4,.88),caption.bind(index),activate.bind(index)))
	letter(TITLES[index],p+Vector3(0,2.14,-.45),0,.00215,[LAB,CELL,EXIT][index])
	status.append(letter("",p+Vector3(0,1.78,-.45),0,.00174,EXIT))
	world.pool(p+Vector3(0,1.5,.47),CELL,1.05,2.47)
	indicators.append(world.lights.back())

func powered(i: int) -> bool:
	return relays==3 if i==2 else (relays & (1<<i))!=0

func caption(i: int) -> String:
	if i==2: return "Вызвать лифт" if powered(i) else "Лифт  /  нужны обе линии"
	return "Линия подключена" if powered(i) else "Подать питание на лифт"

func refresh() -> void:
	for i: int in 3:
		status[i].text = ("ГОТОВ" if i==2 else "В СЕТИ") if powered(i) else ("НЕТ ПИТАНИЯ" if i==2 else "ПУЛЬТ   ↓")
		status[i].modulate = EXIT if powered(i) else CELL
		indicators[i].light_color = status[i].modulate

func activate(i: int) -> void:
	if i==2:
		if relays!=3:
			world.ui.notice("Подключите пульты в лаборатории и изоляторе")
			return
		Sound.play(self,"startup",stations[i].global_position,-9)
		world.completed = true
		hunter.hide()
		world.ui.show_mode("won")
		return
	if powered(i): return
	relays |= 1<<i
	refresh()
	hunter.stun = 4.5
	Sound.play(self,"lever",stations[i].global_position,-6)
	world.ui.notice("Линия подключена    /    Смотритель замер на 4 секунды",3.5)

func objective() -> String:
	if world.player.position.x<1.45: return "Сектор В    /    поверните направо за шлюзом"
	match relays:
		0: return "Питание лифта   0/2     ·     Пульты В–01 и В–02 в конце боковых залов"
		1: return "Питание лифта   1/2     ·     Найдите оранжевый зал В–02"
		2: return "Питание лифта   1/2     ·     Найдите голубой зал В–01"
	return "Питание лифта   2/2     ·     Между залами сверните к зелёному свету"

func reset_hunt() -> void:
	hunter.reset()
	refresh()

func retry() -> void:
	var p: CharacterBody3D = world.player
	p.position = Vector3(.05,.012,-12)
	p.rotation.y = -PI/2
	p.eyes.rotation.x = 0
	p.torch.global_basis = p.eyes.global_basis
	p.stamina = 100
	p.exhausted = false
	reset_hunt()
	world.ui.show_mode("game")
	world.ui.notice("Шлюз 17     /     Включённые линии сохранены",3)

func update(delta: float) -> void:
	if world.completed: return
	var p: CharacterBody3D = world.player
	if not entered and p.position.z < -10.55:
		entered = true
		world.ui.notice("СЕКТОР В     /     Пока вы смотрите на него, он не двигается",6)
	if not entered: return
	if relays & 1: rotor.rotate_z(delta*.82)
	if p.position.x<1.41:
		if hunter.active: hunter.reset()
		return
	if not hunter.active:
		hunter.wake(p.position)
		world.ui.notice("Смотритель замирает под взглядом    ·    Shift   бег",5)
	if hunter.hunt(delta,p,world.cctv,relays):
		world.ui.show_mode("lost")

