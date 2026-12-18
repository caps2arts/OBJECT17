extends "res://scripts/game/action.gd"

const Sound = preload("res://scripts/game/audio.gd")
const Inventory = preload("res://scripts/game/inventory.gd")
const Grid = preload("res://scripts/game/grid.gd")
signal denied
var inventory: Inventory
var grid: Grid
var label: String
var lock: String
var unlocked := false
var phase := 0.0
var opening := false
var stalled := false
var wheel: Node3D
var notify: Callable
var query := PhysicsShapeQueryParameters3D.new()
var motor: AudioStreamPlayer3D

func mount(model: Node3D, title: String, requirement: String, bag: Inventory, power: Grid, message: Callable) -> void:
	label = title
	lock = requirement
	grid = power
	inventory = bag
	notify = message
	var leaf: Node3D = model.find_child("Leaf", true, false)
	wheel = model.find_child("Handwheel", true, false)
	transform = leaf.transform
	setup(model, Vector3(.568,1.10,-.034), Vector3(1.21,2.2,.27), caption, activate)
	leaf.reparent(self)
	wheel.reparent(self)
	query.shape = shape
	query.collision_mask = 4 | 8 # characters and movable obstructions
	query.exclude = [get_rid()]
	if DisplayServer.get_name() != "headless":
		motor = Sound.source(self,"hydraulic",bounds.position,-12)
	set_physics_process(false)
	grid.changed.connect(power_changed)

func available() -> bool:
	match lock:
		"sealed": return false
		"gate": return grid.powered("gate")
	return unlocked or inventory.has(lock)

func caption() -> String:
	if stalled:
		return "Отойдите от створки  /  сменить направление"
	if not available():
		match lock:
			"gate": return "Шлюз 17  /  нет питания привода"
			"key": return "Кладовая  /  нужен ключ Б–04"
			"card": return "Аппаратная  /  нужен пропуск В"
		return "Проход опечатан"
	return ("Закрыть  ·  " if opening else "Открыть  ·  ") + label

func activate() -> void:
	if not available():
		denied.emit()
		Sound.play(self,"bolt",bounds.position,-9)
		if lock != "gate":
			notify.call(caption())
		elif grid.powered("terminal"):
			notify.call("Переведите питание на шлюз с терминала")
		else:
			notify.call("Проверьте ЩР–12 справа от шлюза")
		return
	unlocked = true
	opening = not opening
	stalled = false
	Sound.play(self,"latch" if opening else "bolt",bounds.position,-7)
	power_changed()

func power_changed() -> void:
	var move := available() and not is_equal_approx(phase, float(opening))
	set_physics_process(move)
	if motor:
		motor.stop()
		if move:
			motor.play()
	if not move:
		stalled = false

func pose(value: float) -> float:
	return -1.69 * smoothstep(.22, 1.0, value)

func restore(progress: float, towards_open: bool, was_unlocked: bool) -> void:
	phase = progress
	opening = towards_open
	unlocked = was_unlocked
	rotation.y = pose(phase)
	wheel.rotation.z = -3.9 * smoothstep(0,.23,phase)
	stalled = false
	power_changed()

func _physics_process(delta: float) -> void:
	var next := move_toward(phase, float(opening), delta / 1.58)
	var future := global_transform
	future.basis = get_parent_node_3d().global_basis * Basis(Vector3.UP, pose(next))
	query.transform = future * bounds.transform
	if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		if not stalled:
			stalled = true
			if motor: motor.stop()
			Sound.play(self,"bolt",bounds.position,-12)
			notify.call("Привод остановлен  ·  отойдите от створки")
		return
	if stalled and motor: motor.play()
	stalled = false
	phase = next
	rotation.y = pose(phase)
	wheel.rotation.z = -3.9 * smoothstep(0,.23,phase)
	if phase == float(opening):
		set_physics_process(false)
		Sound.play(self,"stop" if opening else "shut",bounds.position,-6)
