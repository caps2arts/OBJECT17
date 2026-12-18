class_name ModuleCollision
extends RefCounted

# Attach once to a freshly instantiated, stationary module.
static func attach(module: Node3D, key: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name="ModuleCollision"
	module.add_child(body)
	if key.begins_with("frame_"):
		for sign_x: int in [-1,1]:
			box(body,Vector3(sign_x*.825,1.5,-.12),Vector3(.35,3,.24))
		box(body,Vector3(0,2.64,-.12),Vector3(1.3,.72,.24))
	elif key=="stairs":
		var ramp := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for x: float in [-.69,.69]:
			for y: float in [-.16,.075]:
				points.append(Vector3(x,y,0))
				points.append(Vector3(x,y+1.5,-2.5))
		ramp.points=points
		var collider := CollisionShape3D.new()
		collider.shape=ramp
		body.add_child(collider)
	elif key.begins_with("wall_"):
		box(body,Vector3(0,1.5,-.105),Vector3(2,3,.27))
	elif key.begins_with("floor_"):
		box(body,Vector3(0,-.1,0),Vector3(2.8,.2,2))
	else:
		var bounds := AABB()
		var first: bool=true
		for mesh: MeshInstance3D in module.find_children("*","MeshInstance3D",true,false):
			var local: Transform3D=mesh.transform
			var n: Node3D=mesh.get_parent()
			while n!=module:
				local=n.transform*local
				n=n.get_parent()
			var part: AABB=local*mesh.get_aabb()
			bounds=part if first else bounds.merge(part)
			first=false
		if not first:
			box(body,bounds.get_center(),bounds.size.max(Vector3.ONE*.01))
	return body

static func box(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size=size
	collider.position=center
	collider.shape=shape
	body.add_child(collider)
