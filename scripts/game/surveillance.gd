extends Node

const Grid = preload("res://scripts/game/grid.gd")
signal refreshed
signal before_capture
var grid: Grid
var buffer := SubViewport.new()
var cameras: Array[Camera3D] = []
var ids: Array[String] = []
var zones: Array[String] = []
var index := 0
var watching := false
var delay := 0.0
var dwell := 0.0
var frames := 0
var signal_ok := false

func setup(power: Grid) -> void:
	grid = power
	grid.changed.connect(refresh)
	buffer.size = Vector2i(640,360)
	buffer.render_target_update_mode = SubViewport.UPDATE_DISABLED
	buffer.world_3d = get_viewport().world_3d
	buffer.positional_shadow_atlas_size = 0
	add_child(buffer)
	set_process(false)

func register(id: String, zone: String, mount: Node3D, aim_at: Vector3) -> void:
	var head: Node3D = mount.find_child("Pan",true,false)
	var delta := aim_at - head.global_position
	head.global_basis = Basis.looking_at(delta, Vector3.UP, true)
	var camera := Camera3D.new()
	buffer.add_child(camera)
	camera.global_position = head.to_global(Vector3(0,.13,.35))
	camera.look_at(aim_at)
	camera.fov = 68
	camera.far = 32
	ids.append(id)
	zones.append(zone)
	cameras.append(camera)

func select(offset: int) -> void:
	index = wrapi(index+offset,0,ids.size())
	refresh()

func watch(active: bool) -> void:
	watching = active
	refresh()

func refresh() -> void:
	signal_ok = watching and grid.powered("cameras")
	delay = 0
	dwell = 0
	buffer.render_target_update_mode = SubViewport.UPDATE_DISABLED
	set_process(signal_ok)
	if signal_ok:
		cameras[index].make_current()
	refreshed.emit()

func _process(delta: float) -> void:
	delay -= delta
	dwell += delta
	if delay <= .00001:
		before_capture.emit()
		delay = maxf(0.0,delay+1.0/12)
		buffer.render_target_update_mode = SubViewport.UPDATE_ONCE
		frames += 1
	if dwell >= .6 and ids[index] not in grid.inspected:
		grid.inspected.append(ids[index])
		refreshed.emit()

# Query on demand from a physics tick. Active feeds can be considered even off terminal.
func observers(point: Vector3, eyes: Camera3D, displayed_only: bool = false) -> Array[String]:
	var result: Array[String] = []
	if not watching and sees(eyes,point): result.append("player")
	if grid.powered("cameras"):
		for i: int in cameras.size():
			if displayed_only and (not watching or i != index): continue
			if sees(cameras[i],point): result.append(ids[i])
	return result

func sees(camera: Camera3D, point: Vector3) -> bool:
	if not camera.is_position_in_frustum(point): return false
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position,point,1 | 8)
	return camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
