extends CharacterBody3D

const Sound = preload("res://scripts/game/audio.gd")
const CCTV = preload("res://scripts/game/surveillance.gd")
const Player = preload("res://scripts/player/observer.gd")
const STEP := .4
var rig: Node3D = preload("res://assets/characters/warden.glb").instantiate()
var bones: Dictionary[String, Node3D] = {}
var graph := AStar3D.new()
var active := false
var frozen := false
var stun := 0.0
var stride := 0.0
var cooldown := 0.0
var next_step := .4
var waypoint := Vector3.ZERO
var distance := INF
var eye := OmniLight3D.new()

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	motion_mode = MOTION_MODE_FLOATING
	var body := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .26
	shape.height = 2.08
	body.shape = shape
	body.position.y = 1.09
	add_child(body)
	add_child(rig)
	for mesh: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		bones[mesh.name] = mesh
	bones.Spine.reparent(bones.Housing)
	bones.Head.reparent(bones.Spine)
	for s: String in ["L","R"]:
		bones["Arm"+s].reparent(bones.Spine)
		bones["Forearm"+s].reparent(bones["Arm"+s])
		bones["Thigh"+s].reparent(bones.Housing)
		bones["Shin"+s].reparent(bones["Thigh"+s])
	bones.Head.add_child(eye)
	eye.position = Vector3(0,.04,.33)
	eye.light_color = Color("ff3816")
	eye.light_energy = 1.18
	eye.omni_range = 1.63
	reset()

func reset() -> void:
	active = false
	frozen = false
	distance = INF
	position = Vector3(14,0,-12)
	rotation.y = -PI/2
	stride = 0
	pose(0)
	show()

func wake(target: Vector3) -> void:
	if graph.get_point_count()==0: build_paths()
	if position.distance_to(target)<5: position = Vector3(5.6,0,-12)
	active = true
	stun = 2.4
	cooldown = 0
	next_step = .45
	face(target)
	Sound.play(self,"bolt",Vector3.UP,-4)

# Sample the physical level once, including furniture and the lift frame.
func build_paths() -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .32
	shape.height = 2.1
	query.shape = shape
	query.collision_mask = 1
	var space := get_world_3d().direct_space_state
	for row: int in 45:
		for col: int in 55:
			var p := Vector3(2+col*STEP,0,-11.4-row*STEP)
			if not get_parent().inside(p): continue
			query.transform = Transform3D(Basis.IDENTITY,p+Vector3.UP*1.1)
			if not space.intersect_shape(query,1).is_empty(): continue
			var id := row*100+col
			graph.add_point(id,p)
			for neighbor: int in [id-1,id-100]:
				if neighbor>=0 and graph.has_point(neighbor): graph.connect_points(id,neighbor)

func clear_line(target: Vector3, offset: Vector3 = Vector3.ZERO) -> bool:
	var origin := position+Vector3.UP+offset
	var ray := PhysicsRayQueryParameters3D.create(origin,target+Vector3.UP+offset,1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func can_walk(target: Vector3) -> bool:
	var side := position.direction_to(target).cross(Vector3.UP)*.29
	return clear_line(target) and clear_line(target,side) and clear_line(target,-side)

func route(target: Vector3) -> Vector3:
	if can_walk(target): return target
	var path := graph.get_point_path(graph.get_closest_point(position),graph.get_closest_point(target))
	for i: int in range(mini(10,path.size()-1),0,-1):
		if can_walk(path[i]): return path[i]
	return position if path.is_empty() else path[0]

func face(p: Vector3) -> void:
	var dir := p-position
	rotation.y = atan2(dir.x,dir.z)

func hunt(dt: float, player: Player, cameras: CCTV, relays: int) -> bool:
	var target := player.position*Vector3(1,0,1)
	distance = position.distance_to(target)
	stun = maxf(stun-dt,0)
	frozen = false
	for height: float in [1.82,1.23,.65]:
		if cameras.sees(player.eyes,position+Vector3.UP*height):
			frozen = true
			break
	if frozen or stun>0:
		cooldown = 0
		return false
	if distance<.89 and clear_line(target):
		face(target)
		pose(1)
		return true
	cooldown -= dt
	if cooldown<=0 or position.distance_to(waypoint)<.12:
		waypoint = route(target)
		cooldown = .15
	var dir := position.direction_to(waypoint)
	velocity = dir*(2.1 if relays==0 else (2.91 if relays==3 else 2.48))
	if dir.length_squared()>.01:
		rotation.y = lerp_angle(rotation.y,atan2(dir.x,dir.z),minf(dt*13,1))
	var old := position
	move_and_slide()
	position.y = 0
	var travel := position.distance_to(old)
	stride += travel*3.85
	pose(1-smoothstep(1,3,distance))
	next_step -= travel
	if next_step<=0:
		next_step += PI/3.85
		if DisplayServer.get_name()!="headless":
			var speaker := Sound.source(get_parent_node_3d(),"metal"+str(randi()%8),position+Vector3.UP*.19,-5)
			speaker.pitch_scale = randf_range(.49,.61)
			speaker.unit_size = 3.4
			speaker.play()
	return false

func pose(reach: float) -> void:
	var wave := sin(stride)
	bones.Housing.position.y = -.064-.05*absf(wave)
	bones.Spine.rotation = Vector3(.19+.17*reach,.18*wave,.074*cos(stride))
	bones.Head.rotation = Vector3(-.21,-.15*wave,-.23+.14*wave)
	for s: String in ["L","R"]:
		var sign_side := 1.0 if s=="L" else -1.0
		var phase := wave*sign_side
		var lift := maxf(0,cos(stride)*sign_side)
		var h: float = .94+bones.Housing.position.y-.14*lift
		var z := .393*phase
		var d := clampf(sqrt(h*h+z*z),.08,.939)
		var angle := -atan2(z,h)-acos(clampf((d*d+.433*.433-.507*.507)/(.866*d),-1,1))
		bones["Thigh"+s].rotation.x = angle
		bones["Shin"+s].rotation.x = PI-acos(clampf((.433*.433+.507*.507-d*d)/(.866*.507),-1,1))
		bones["Arm"+s].rotation = Vector3(-.12+.44*phase-reach,.13*sign_side,.19*sign_side)
		bones["Forearm"+s].rotation = Vector3(-.36-.2*reach,-.19*sign_side,-.25*sign_side)
