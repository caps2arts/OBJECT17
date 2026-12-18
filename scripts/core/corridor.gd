extends Node3D

const Observer = preload("res://scripts/player/observer.gd")
const INDUSTRIAL := preload("res://shaders/industrial.gdshader")
var player: Observer
var shared: Dictionary = {}
var env := Environment.new()
var lights: Array[OmniLight3D] = []
var quality := 1
var labels: Array[Label3D] = []
var lamps: Array[Node3D] = []
var fixtures: Dictionary[String, Node3D] = {}
var working_light := false
var motor: AudioStreamPlayer3D
var spin: Tween
const Sound = preload("res://scripts/game/audio.gd")
const Collider = preload("res://scripts/core/module_collision.gd")

func surface(key: String) -> Material:
	if shared.has(key):
		return shared[key]
	var mat := ShaderMaterial.new()
	mat.shader = INDUSTRIAL
	mat.set_shader_parameter("irradiance",load("res://assets/materials/irradiance.png"))
	mat.set_shader_parameter("direction_map",load("res://assets/materials/direction.png"))
	mat.set_shader_parameter("slab",key=="cast")
	mat.set_shader_parameter("floor_tile",key=="wet")
	for channel: String in ["base","normal","orm"]:
		mat.set_shader_parameter("normals" if channel=="normal" else channel,load("res://assets/textures/%s_%s.jpg"%[key,channel]))
	shared[key]=mat
	return mat

func place(key: String, pos: Vector3, yaw: float=0.0) -> Node3D:
	var folder: String = "architecture"
	if ResourceLoader.exists("res://assets/equipment/%s.glb" % key):
		folder = "equipment"
	elif ResourceLoader.exists("res://assets/props/%s.glb" % key):
		folder = "props"
	elif ResourceLoader.exists("res://assets/narrative/%s.glb" % key):
		folder = "narrative"
	var pack: PackedScene = load("res://assets/%s/%s.glb"%[folder,key])
	var obj: Node3D=pack.instantiate()
	obj.position=pos
	obj.rotation.y=yaw
	add_child(obj)
	for mesh: MeshInstance3D in obj.find_children("*","MeshInstance3D",true,false):
		mesh.lod_bias=0.84
		for j: int in mesh.mesh.get_surface_count():
			var original: Material = mesh.mesh.surface_get_material(j)
			if original==null or not original.resource_name.begins_with("O17_"):
				continue
			var k: String = original.resource_name.trim_prefix("O17_")
			if k in ["wet","cast","iron","enamel"]:
				mesh.set_surface_override_material(j,surface(k))
			elif shared.has(k):
				mesh.set_surface_override_material(j,shared[k])
			else:
				shared[k]=original
	return obj

func block(pos: Vector3, size: Vector3, visible_box: bool=false, layer: int=1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position=pos
	body.collision_layer=layer
	add_child(body)
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size=size
	collider.shape=box
	body.add_child(collider)
	if visible_box:
		var m := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size=size
		m.mesh=cube
		m.material_override=surface("cast")
		body.add_child(m)
	return body

func sign_text(words: String, pos: Vector3, yaw: float, pixels: float) -> void:
	var s := Label3D.new()
	s.text=words
	s.font_size=100
	s.pixel_size=pixels
	s.outline_size=0
	s.modulate=Color("d4bd86")
	s.position=pos
	s.rotation.y=yaw
	s.double_sided=false
	s.shaded=true
	add_child(s)
	labels.append(s)

func construct() -> void:
	block(Vector3(0,-.108,-2),Vector3(3.2,.21,32.5))
	block(Vector3(0,3.1,-2),Vector3(3.2,.2,32.5))
	for side: int in [-1,1]:
		if side == 1:
			# Cross passage to the containment wing at Z = -12.
			block(Vector3(1.45,1.5,-15.5),Vector3(.2,3,5))
			block(Vector3(1.45,1.5,1.5),Vector3(.2,3,25))
		else:
			block(Vector3(-1.45,1.5,-2),Vector3(.2,3,32))
		var end: float = 14 if side==1 else -18
		block(Vector3(0,1.5,end),Vector3(3,3,.18))
		place("wall_03",Vector3(0,0,end),PI if side==1 else 0.0).scale.x=1.4
	for z: int in [-14,-10,10]:
		var yaw: float = PI if z==10 else 0.0
		for edge: int in [-1,1]:
			block(Vector3(edge*1.2,1.5,z),Vector3(.4,3,.24),true)
		var frame := place("frame_02" if z==-14 else "frame_01",Vector3(0,0,z),yaw)
		Collider.attach(frame,"frame_01")
		var id: String = {-10:"gate",10:"key",-14:"card"}[z]
		fixtures[id] = place("gate_17" if z==-10 else ("door_01" if z==10 else "door_02"),Vector3(0,0,z),yaw)
	for i: int in range(-4,12):
		var z: float = i*2-9
		var metal := i in [-3,-1,1,4,8,10]
		place("floor_02" if metal else "floor_01",Vector3(0,0,z))
		if metal:
			block(Vector3(0,0,z), Vector3(1.52,.014,1.18), false, 16).set_meta("surface","metal")
		place("ceiling_01",Vector3(0,3,z))
		for side: int in [-1,1]:
			var yaw: float = -side*PI/2
			if side == 1 and z in [-13.0,-11.0]:
				place("wall_01",Vector3(1.4,0,z+signf(z+12)*.5),yaw).scale.x=.5
				continue
			var inlet: bool = (side==-1 and i==4) or (side==1 and i==7)
			var wall: String = "wall_02" if side==-1 and i<4 else "wall_01"
			place("frame_01" if inlet else wall,Vector3(1.4*side,0,z),yaw)
			if inlet:
				fixtures["seal%d"%side] = place("door_01",Vector3(1.4*side,0,z),yaw)
		place("duct_01",Vector3(.92,2.58,z),PI/2)
		for j: int in 2:
			place("pipe_01",Vector3(-1.17+.272*j,2.59,z),PI/2)
	for z: float in [-7.5,-3.5,.5,4.5,8.5]:
		for yoke: float in [-.44,.44]:
			block(Vector3(0,2.899,z+yoke),Vector3(.11,.202,.067),true)
		var lamp: Node3D = place("lamp_01",Vector3(0,2.81,z))
		if z!=-3.5:
			lamps.append(lamp)
		else:
			fixtures.flood = lamp
	fixtures.panel = place("panel_01",Vector3(1.397,1.04,-6.8),-PI/2)
	fixtures.terminal = place("terminal_02",Vector3(1.09,0,-5),-PI/2)
	fixtures.lever = place("breaker",Vector3(1.368,1.39,-5.84),-PI/2)
	fixtures.generator = place("generator",Vector3(-.916,0,-3.12),PI/2)
	fixtures.cam1 = place("camera_01",Vector3(-1.39,1.98,3.49),PI/2)
	fixtures.cam2 = place("camera_01",Vector3(-.92,1.96,-9.99))
	place("beacon",Vector3(1.394,2.04,-3.7),-PI/2)
	place("beacon",Vector3(-1.394,2.04,5.65),PI/2)
	place("beacon",Vector3(0,2.706,-9.96))
	sign_text("17   →",Vector3(-1.392,1.58,1.02),PI/2,.0051)
	sign_text("СЕКТОР   Б",Vector3(-1.39,1.247,1.02),PI/2,.00182)
	sign_text("Б – 02",Vector3(1.392,1.72,-2.9),-PI/2,.0035)
	sign_text("17",Vector3(1.392,1.56,7.21),-PI/2,.0077)
	place("Barrel_01",Vector3(-1.045,.004,-5.56),.63)
	block(Vector3(-1.045,.439,-5.56),Vector3(.56,.88,.56))
	place("cardboard_box_01",Vector3(-1.04,.005,-4.88),.14)
	block(Vector3(-1.04,.168,-4.88),Vector3(.41,.35,.53))
	place("metal_toolbox",Vector3(1.08,.004,2.89),-.32)
	block(Vector3(1.08,.17,2.89),Vector3(.49,.35,.39))
	place("metal_jerrycan_green",Vector3(1.16,.002,2.3),1.19)
	block(Vector3(1.16,.25,2.3),Vector3(.26,.5,.43))
	for pos: Vector3 in [Vector3(.75,0,7.47),Vector3(-.8,0,12.6)]:
		place("metal_stool_01",pos)
		block(pos+Vector3.UP*.44,Vector3(.36,.88,.36))
	for z: int in [12,-12,-16]:
		place("lamp_02",Vector3(0,3,z))
	place("console",Vector3(0,0,-17.53))
	block(Vector3(0,.7,-17.53),Vector3(1.55,1.4,.84))
	sign_text("СЕКТОР   В   →",Vector3(-1.38,1.58,-11.94),PI/2,.00265)
	sign_text("В    →",Vector3(0,2.55,-13.96),0,.0031)
	sign_text("РЕЗЕРВ",Vector3(1.38,2.01,-6.8),-PI/2,.0021)
	sign_text("ПЕРЕВОД",Vector3(1.38,1.61,-5.84),-PI/2,.00105)
	sign_text("ГС – 17",Vector3(-1.385,1.78,-3.02),PI/2,.0029)

func pool(pos: Vector3, color: Color, power: float, radius: float) -> void:
	var l := OmniLight3D.new()
	l.position=pos
	l.light_color=color
	l.light_energy=power
	l.omni_range=radius
	l.omni_attenuation=1.22
	l.light_size=.19
	l.shadow_bias=.05
	lights.append(l)
	add_child(l)

func atmosphere() -> void:
	var world := WorldEnvironment.new()
	world.environment=env
	add_child(world)
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("05090b")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("93b4c2")
	env.ambient_light_energy=.074
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=1.12
	env.glow_enabled=true
	env.glow_intensity=.63
	env.fog_enabled=true
	env.fog_density=.013
	env.fog_light_color=Color("60767b")
	env.fog_light_energy=.33
	env.volumetric_fog_density=.016
	env.volumetric_fog_length=19
	env.volumetric_fog_albedo=Color("99b0ac")
	env.sdfgi_enabled=false
	env.ssao_radius=.52
	env.ssao_intensity=1.75
	pool(Vector3(0,2.51,.5),Color("bdffea"),1.15,4.1)
	pool(Vector3(0,2.53,8.5),Color("c1e6ff"),1.18,4.2)
	pool(Vector3(0,2.49,-7.5),Color("d2fff1"),1.04,3.8)
	pool(Vector3(.93,2.14,-3.7),Color("ff2814"),1.44,3.55)
	pool(Vector3(0,2.55,-9.44),Color("ff3715"),1.76,2.92)
	pool(Vector3(0,2.46,-12),Color("9be7dd"),1.33,3.0)
	pool(Vector3(0,2.46,-16),Color("c1e6ff"),1.85,3.0)
	pool(Vector3(0,2.46,12),Color("ffbf86"),1.42,2.9)
	if DisplayServer.get_name()=="headless": return
	Sound.setup()
	Sound.source(self,"plant",Vector3(-1.85,2.61,.4),-14,true).play()
	for z: int in [6,-8]:
		var vent := Sound.source(self,"ventilation",Vector3(.9,2.65,z),-18.5,true)
		vent.pitch_scale = .94 if z<0 else 1.03
		vent.play(4.2 if z<0 else 0.0)
	motor = Sound.source(self,"motor",Vector3(-.8,.7,-3.1),-17,true)

func generator_sound(start: bool) -> void:
	if not motor or motor.get_meta("active",false)==start: return
	motor.set_meta("active",start)
	if spin: spin.kill()
	spin = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	if start:
		Sound.play(self,"startup",motor.position,-13)
		if not motor.playing:
			motor.volume_db = -50
			motor.pitch_scale = .64
			motor.play()
		spin.tween_property(motor,"volume_db",-15.5,.82)
		spin.tween_property(motor,"pitch_scale",1.0,1.18)
	else:
		spin.tween_property(motor,"pitch_scale",.54,1.0)
		spin.tween_property(motor,"volume_db",-56.0,1.1)
		spin.chain().tween_callback(motor.stop)

func emissive(model: Node3D, keys: Array, active: bool) -> void:
	for obj: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for j: int in obj.mesh.get_surface_count():
			var k: String = obj.mesh.surface_get_material(j).resource_name.trim_prefix("O17_")
			if k in keys:
				obj.set_surface_override_material(j,shared[k] if active else shared.steel)

func switch_lights(active: bool) -> void:
	working_light = active
	for lamp: Node3D in lamps:
		emissive(lamp,["lamp"],active)
	for key: String in ["wet","cast","iron","enamel"]:
		if shared.has(key):
			shared[key].set_shader_parameter("powered",active)
	env.ambient_light_energy = .074 if active else .055
	lights[1].light_color = Color("c1e6ff") if active else Color("ff7752")
	lights[1].light_energy = 1.18 if active else .86
	lights[3].light_energy = .48 if active else 1.44
	lights[4].light_energy = .55 if active else 1.76
	preset(quality)

func preset(q: int) -> void:
	quality=q
	get_viewport().scaling_3d_scale=[.63,.81,1.0][q]
	env.ssao_enabled=q>0
	env.ssr_enabled=q>0
	env.volumetric_fog_enabled=q==2
	env.glow_enabled=q>0
	player.torch.shadow_enabled=q>0
	for i: int in lights.size():
		lights[i].shadow_enabled=q==2 and i==0
		lights[i].visible = (working_light or i not in [0,2]) and (q>0 or i!=2)
		if i>=5:
			lights[i].distance_fade_enabled = true
			lights[i].distance_fade_begin = 5.0 if i<8 else 13.0
			lights[i].distance_fade_length = 2.0
