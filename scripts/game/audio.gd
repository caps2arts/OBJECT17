extends RefCounted

const ROOM := "SectorB"
const MACHINES := "Machines"
static var clips: Dictionary[String, AudioStreamWAV] = {}

static func setup() -> void:
	if AudioServer.get_bus_index(ROOM) >= 0: return
	# One shared return for hard walls. Loops retain their recorded room tone.
	AudioServer.add_bus()
	var idx := AudioServer.bus_count-1
	AudioServer.set_bus_name(idx,ROOM)
	var room := AudioEffectReverb.new()
	room.predelay_msec = 18
	room.predelay_feedback = .14
	room.room_size = .63
	room.damping = .61
	room.spread = .88
	room.dry = .95
	room.wet = .185
	AudioServer.add_bus_effect(idx,room)
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count-1,MACHINES)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.2
	AudioServer.add_bus_effect(0,limiter)

static func source(parent: Node3D, clip: String, at: Vector3, db: float, loop: bool = false) -> AudioStreamPlayer3D:
	var speaker := AudioStreamPlayer3D.new()
	if not clips.has(clip):
		clips[clip] = load("res://assets/audio/%s.wav" % clip)
	var wav := clips[clip]
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
	elif clip!="hydraulic":
		speaker.finished.connect(speaker.queue_free)
		speaker.pitch_scale = randf_range(.978, 1.022)
	speaker.bus = MACHINES if loop else ROOM
	speaker.stream = wav
	speaker.position = at
	speaker.volume_db = db
	speaker.max_db = -12.0 if loop else -3.0
	speaker.unit_size = 1.55
	speaker.max_distance = 16
	speaker.attenuation_filter_cutoff_hz = 5100
	speaker.attenuation_filter_db = -16
	parent.add_child(speaker)
	return speaker

static func play(parent: Node3D, clip: String, at: Vector3 = Vector3.ZERO, db: float = -10) -> void:
	if DisplayServer.get_name() != "headless":
		source(parent, clip, at, db).play()

static func footstep(player: CharacterBody3D, clip: String, side: float, low: bool, run: bool) -> void:
	if DisplayServer.get_name() == "headless": return
	var map := player.get_parent_node_3d()
	var at := map.to_local(player.to_global(Vector3(.116*side,.06,-.075)))
	var db := (-22.0 if low else (-8.0 if run else -11.4)) + randf_range(-1.25,.8)
	var speaker := source(map,clip,at,db)
	speaker.pitch_scale *= .91 if low else (1.06 if run else 1.0)
	speaker.play()
