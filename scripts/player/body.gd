extends Node3D

# Local +Z faces the workbench. Only the CCTV cameras render this layer.
const LAYER := 10
var rig: Node3D = preload("res://assets/characters/technician.glb").instantiate()
var lamp: Node3D = preload("res://assets/equipment/flashlight.glb").instantiate()
var pelvis: Node3D
var spine: Node3D
var head: Node3D
var bones: Dictionary[String, Node3D] = {}
var observer: CharacterBody3D

func _ready() -> void:
	observer = get_parent()
	observer.eyes.set_cull_mask_value(LAYER,false)
	rotation.y = PI
	add_child(rig)
	for mesh: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		bones[mesh.name] = mesh
	pelvis = bones.Housing
	spine = bones.Spine
	head = bones.Head
	spine.reparent(pelvis)
	head.reparent(spine)
	for side: String in ["L","R"]:
		bones["Arm"+side].reparent(spine)
		bones["Forearm"+side].reparent(bones["Arm"+side])
		bones["Thigh"+side].reparent(pelvis)
		bones["Shin"+side].reparent(bones["Thigh"+side])
		bones["Foot"+side].reparent(bones["Shin"+side])
	bones.ForearmR.add_child(lamp)
	lamp.position = Vector3(.036,-.28,-.063)
	lamp.rotation.x = .85
	for mesh: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		mesh.layers = 1 << (LAYER-1)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Called immediately before a feed refresh, never on the main render loop.
func pose() -> void:
	var crouch := clampf((1.79-observer.capsule.height)/.6,0,1)
	var motion: Vector3 = global_basis.inverse()*observer.get_real_velocity()
	var pace := clampf(Vector2(motion.x,motion.z).length()/2.4,0,1.35)
	var phase: float = observer.stride
	var breath := sin(Time.get_ticks_msec()*.0029)
	var reach := 1.0 if observer.menu_open else .0
	var hit: RayCast3D = observer.aim
	if hit.is_colliding():
		var distance := hit.global_position.distance_to(hit.get_collision_point())
		reach *= smoothstep(.3,.7,distance)
	reach *= 1.0-crouch
	var lean := .08+.54*crouch+.1*reach+.012*breath
	pelvis.position = Vector3(0,-.013-.49*crouch-.036*pace+.004*breath,-.15*crouch)
	spine.rotation = Vector3(lean,.08*sin(phase)*pace,.01*breath)
	head.rotation.x = clampf(-observer.eyes.rotation.x-lean,-.6,.55)
	lamp.visible = observer.inventory.has("flashlight")
	for side: String in ["L","R"]:
		var s := 1.0 if side=="L" else -1.0
		var swing := s*sin(phase)*pace
		var lift := .092*maxf(0,s*cos(phase))*pace
		var z := .16*swing*signf(motion.z)+.16*crouch
		var h := .837+pelvis.position.y-lift
		# Two-link solution for a planted boot, with a forward-bending knee.
		var d := clampf(sqrt(h*h+z*z),.08,.8369)
		var thigh := -atan2(z,h)-acos(clampf((d*d+.415*.415-.422*.422)/(.83*d),-1,1))
		var shin := PI-acos(clampf((.415*.415+.422*.422-d*d)/(.83*.422),-1,1))
		bones["Thigh"+side].rotation = Vector3(thigh,0,.15*swing*signf(motion.x)+.09*crouch*s)
		bones["Shin"+side].rotation.x = shin
		bones["Foot"+side].rotation.x = -thigh-shin
		var raised := side=="R" and lamp.visible
		var upper := -.22+.37*swing-.55*reach
		var lower := -.24-.51*reach-.035*breath
		if raised:
			upper = -.39+.13*swing
			lower = -1.04-clampf(observer.eyes.rotation.x,-.5,.6)
		bones["Arm"+side].rotation = Vector3(upper-lean,0,s*.083)
		bones["Forearm"+side].rotation = Vector3(lower,-s*.21,-s*.11)
