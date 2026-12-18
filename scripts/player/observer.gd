extends CharacterBody3D

const Action = preload("res://scripts/game/action.gd")
const Sound = preload("res://scripts/game/audio.gd")
const Inventory = preload("res://scripts/game/inventory.gd")
signal message(text: String)
var inventory := Inventory.new()
var body := preload("res://scripts/player/body.gd").new()
var eyes := Camera3D.new()
var torch := SpotLight3D.new()
var aim := RayCast3D.new()
var ground := RayCast3D.new()
var capsule := CapsuleShape3D.new()
var collider := CollisionShape3D.new()
var stride := 0.0
var menu_open := false
var test_drive := false
var drive := Vector2.ZERO
var duck := false
var sprint := false
var sensitivity := 2.2
var fov := 76.0
var bob := true
var intensity := 3.3
var stamina := 100.0
var exhausted := false
var battery := 100.0
var step_left := .42
var step_side := -1.0
var foot_variations: Dictionary = {"concrete":[],"metal":[]}
var last_step := ""
var flicker := 0.0
var surface := "concrete"
var speed := 0.0

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 8
	capsule.radius = .29
	capsule.height = 1.79
	collider.shape = capsule
	collider.position.y = .895
	add_child(collider)
	eyes.current = true
	eyes.near = .035
	eyes.far = 42
	eyes.fov = fov
	eyes.position.y = 1.63
	add_child(eyes)
	add_child(body)
	aim.target_position = Vector3(0,0,-2.25)
	aim.collision_mask = 1 | 2 | 8
	eyes.add_child(aim)
	ground.position.y = .22
	ground.target_position = Vector3.DOWN * .43
	ground.collision_mask = 1 | 16
	add_child(ground)
	add_child(torch)
	torch.top_level = true
	torch.light_color = Color("ffe9c9")
	torch.spot_angle = 26
	torch.spot_angle_attenuation = 1.12
	torch.spot_range = 14
	torch.spot_attenuation = .79
	torch.shadow_enabled = true
	torch.shadow_bias = .035
	torch.shadow_normal_bias = .45
	torch.visible = false
	# Inner hot spot, reflector ring and outer spill.
	var beam := GradientTexture2D.new()
	beam.width = 256
	beam.height = 256
	beam.fill = GradientTexture2D.FILL_RADIAL
	beam.fill_from = Vector2(.5,.5)
	beam.fill_to = Vector2(1,.5)
	beam.gradient = Gradient.new()
	beam.gradient.offsets = PackedFloat32Array([0,.18,.39,.47,.52,.88,1])
	beam.gradient.colors = PackedColorArray([Color.WHITE,Color("fffdf7"),Color("b3b9bc"),Color("c9cccc"),Color("b9c3cb"),Color("8796a8"),Color.BLACK])
	torch.light_projector = beam
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func target() -> Action:
	return aim.get_collider() as Action

func interact() -> void:
	aim.force_raycast_update()
	var device := target()
	if device: device.use()

func toggle_light() -> void:
	if not inventory.has("flashlight"):
		message.emit("Найдите фонарь у поста 17")
	elif battery <= 0:
		message.emit("Нет заряда  ·  R   заменить элемент")
	else:
		torch.visible = not torch.visible
		torch.global_basis = eyes.global_basis
		Sound.play(self,"on" if torch.visible else "off",eyes.position,-21)

func replace_cell() -> void:
	if not inventory.has("flashlight"):
		message.emit("Сначала найдите фонарь")
	elif battery >= 99.9:
		message.emit("Заряд полный")
	elif inventory.take("cell"):
		battery = 100
		Sound.play(self,"cell",eyes.position,-15)
		message.emit("Элемент заменён  ·  100%")
	else:
		message.emit("Нет запасных элементов")

func _unhandled_input(event: InputEvent) -> void:
	if menu_open or test_drive: return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * sensitivity * .001)
		eyes.rotation.x = clampf(eyes.rotation.x - event.relative.y * sensitivity * .001, -1.47, 1.47)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F: toggle_light()
			KEY_R: replace_cell()
			KEY_E: interact()

func _process(delta: float) -> void:
	if not torch.visible: return
	torch.global_position = eyes.to_global(Vector3(.117,-.116,0))
	torch.global_basis = torch.global_basis.slerp(eyes.global_basis,1.0-exp(-18*delta)).orthonormalized()
	battery = maxf(0,battery-delta/3.6)
	if battery == 0:
		torch.hide()
		message.emit("Фонарь разряжен  ·  R   заменить элемент")
	flicker -= delta
	if battery < 15 and flicker < 0:
		flicker = randf_range(.18,1.2)
	torch.light_energy = intensity * (randf_range(.08,.55) if battery < 15 and flicker < .08 else 1.0)

func pressed(key: Key) -> float:
	return float(Input.is_physical_key_pressed(key))

func _physics_process(delta: float) -> void:
	if menu_open: return
	var axis := drive if test_drive else Vector2(pressed(KEY_D)-pressed(KEY_A), pressed(KEY_S)-pressed(KEY_W))
	var low := duck if test_drive else (pressed(KEY_CTRL)>0 or pressed(KEY_C)>0)
	var run := (sprint if test_drive else pressed(KEY_SHIFT)>0) and not low and not exhausted and axis.length_squared()>0
	speed = move_toward(speed, 1.38 if low else (4.35 if run else 2.45),delta*10)
	var dir := transform.basis * Vector3(axis.x,0,axis.y).normalized()
	velocity.x = move_toward(velocity.x, dir.x*speed, 15*delta)
	velocity.z = move_toward(velocity.z, dir.z*speed, 15*delta)
	velocity.y = -.3 if is_on_floor() else velocity.y - 14*delta
	move_and_slide()
	var height := move_toward(capsule.height, 1.19 if low else 1.79, delta*3.4)
	capsule.height = height
	collider.position.y = height/2
	var travel := Vector2(get_real_velocity().x,get_real_velocity().z).length()
	stamina = clampf(stamina + delta * (-16 if run and travel>1 else 10),0,100)
	if stamina == 0: exhausted = true
	elif stamina >= 30: exhausted = false
	var distance := travel*delta
	stride += distance*4.55
	eyes.position.y = height - .16 + (sin(stride)*minf(.016,travel*.006) if bob else 0.0)
	eyes.fov = lerpf(eyes.fov, fov + (3.0 if run and travel>2.5 else 0.0),1-exp(-6*delta))
	if not is_on_floor(): return
	step_left -= distance
	if step_left <= 0:
		step_side *= -1
		step_left = (.58 if low else (1.16 if run else .83)) * randf_range(.96,1.04)
		var floor_body := ground.get_collider()
		surface = floor_body.get_meta("surface","concrete") if floor_body else "concrete"
		var bag: Array = foot_variations[surface]
		if bag.is_empty():
			for i: int in (8 if surface=="metal" else 9):
				bag.append(surface+str(i))
			bag.shuffle()
			if bag.back()==last_step: bag.push_front(bag.pop_back())
		last_step = bag.pop_back()
		Sound.footstep(self,last_step,step_side,low,run)
