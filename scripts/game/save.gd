extends RefCounted

const VERSION := 2
const Wing = preload("res://scripts/game/wing.gd")
const Grid = preload("res://scripts/game/grid.gd")
const Observer = preload("res://scripts/player/observer.gd")

static func snapshot(game: Node) -> Dictionary:
	var player: Observer = game.player
	var grid: Grid = game.grid
	var taken: Array[String] = []
	for uid: String in game.pickups:
		if not game.pickups[uid].collision_layer: taken.append(uid)
	var doors := {}
	for id: String in game.doors:
		var door: Node3D = game.doors[id]
		doors[id] = [door.phase,door.opening,door.unlocked]
	var p := player.position
	return {
		"version": VERSION, "position":[p.x,p.y,p.z,player.rotation.y,player.eyes.rotation.x],
		"battery":player.battery,"light":player.torch.visible,"stamina":player.stamina,
		"inventory":player.inventory.counts, "taken":taken,"doors":doors,
		"checked_gate":game.checked_gate,"panel":game.panel_open,"fuse":grid.fused,"generator":grid.generator,"route":grid.route,
		"inspected":grid.inspected,"camera":game.cctv.index,"entered":game.wing.entered,"relays":game.wing.relays
	}

static func write_slot(game: Node, path: String) -> bool:
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not file: return false
	file.store_string(JSON.stringify(snapshot(game)))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok: return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path)) == OK

static func number(v: Variant, low: float, high: float) -> bool:
	return (v is float or v is int) and is_finite(v) and v>=low and v<=high

static func valid(game: Node, d: Dictionary) -> bool:
	if d.get("version")==1 and d.get("completed") is bool:
		d.entered = d.completed
		d.relays = 0
	elif d.get("version") != VERSION: return false
	if not number(d.get("relays"),0,3) or int(d.relays)!=d.relays: return false
	for k: String in ["checked_gate","panel","fuse","generator","light","entered"]:
		if not d.get(k) is bool: return false
	for k: String in ["battery","stamina"]:
		if not number(d.get(k),0,100): return false
	if not number(d.get("route"),0,2) or int(d.route)!=d.route: return false
	if not number(d.get("camera"),0,game.cctv.ids.size()-1) or int(d.camera)!=d.camera: return false
	for k: String in ["position","taken","inspected"]:
		if not d.get(k) is Array: return false
	if d.position.size()!=5: return false
	for i: int in 5:
		if not number(d.position[i],[-1.2,-.1,-28.85,-1e7,-1.48][i],[23.65,.15,13.7,1e7,1.48][i]): return false
	var pos := Vector3(d.position[0],0,d.position[2])
	if pos.x>1.2 or pos.z < -17.7:
		if not d.entered or not (Wing.inside(pos) or (pos.x<=1.41 and absf(pos.z+12)<1)): return false
	if not d.get("doors") is Dictionary or not d.get("inventory") is Dictionary: return false
	for id: String in game.doors:
		var state: Variant = d.doors.get(id)
		if not state is Array or state.size()!=3 or not number(state[0],0,1): return false
		if not state[1] is bool or not state[2] is bool: return false
	var seen := {}
	for id: Variant in d.inspected:
		if not id is String or id not in game.cctv.ids or seen.has(id): return false
		seen[id] = true
	if d.route==Grid.Route.GATE and seen.size()!=game.cctv.ids.size(): return false
	seen.clear()
	var stock := {}
	for uid: Variant in d.taken:
		if not uid is String or uid not in game.pickups or seen.has(uid): return false
		seen[uid] = true
		var key: String = game.pickups[uid].get_meta("item")
		stock[key] = stock.get(key,0)+1
	if d.fuse and not stock.erase("fuse"): return false
	if d.light and not stock.has("flashlight"): return false
	for key: String in d.inventory:
		if not number(d.inventory[key],1,stock.get(key,0)) or int(d.inventory[key])!=d.inventory[key]: return false
	for key: String in stock:
		if key!="cell" and d.inventory.get(key)!=stock[key]: return false
	return true

static func read_slot(game: Node, path: String) -> bool:
	if not FileAccess.file_exists(path): return false
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path))!=OK or not json.data is Dictionary: return false
	var d: Dictionary = json.data
	if not valid(game,d): return false
	var p: Observer = game.player
	p.position = Vector3(d.position[0],d.position[1],d.position[2])
	p.velocity = Vector3.ZERO
	p.rotation.y = d.position[3]
	p.eyes.rotation.x = d.position[4]
	p.torch.global_basis = p.eyes.global_basis
	p.battery = d.battery
	p.stamina = d.stamina
	p.exhausted = p.stamina==0
	p.torch.visible = d.light
	p.inventory.counts.clear()
	for id: String in d.inventory: p.inventory.counts[id] = int(d.inventory[id])
	for uid: String in game.pickups: game.mark_collected(uid,uid in d.taken)
	var grid: Grid = game.grid
	grid.fused = d.fuse
	grid.generator = d.generator
	grid.route = int(d.route) as Grid.Route
	grid.inspected.assign(d.inspected)
	game.cctv.index = int(d.camera)
	game.completed = false
	game.wing.entered = d.entered
	game.wing.relays = int(d.relays)
	game.wing.reset_hunt()
	game.checked_gate = d.checked_gate
	game.panel_open = d.panel
	if game.panel_motion: game.panel_motion.kill()
	game.fixtures.panel.find_child("Cover",true,false).rotation.y = -2.12 if d.panel else 0.0
	grid.changed.emit()
	for id: String in game.doors:
		game.doors[id].restore.callv(d.doors[id])
	return true
