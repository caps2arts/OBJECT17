extends SceneTree
func _initialize() -> void:
	for m: Dictionary in ClassDB.class_get_method_list("LightmapGI"):
		if m.name=="bake": print(m)
	for f: String in DirAccess.get_files_at("res://assets/props"):
		if f.ends_with(".glb"):
			var root3:Node3D=load("res://assets/props/"+f).instantiate()
			var a:AABB
			var first:bool=true
			for mesh:MeshInstance3D in root3.find_children("*","MeshInstance3D",true,false):
				var t:Transform3D=mesh.transform
				var n:Node3D=mesh.get_parent()
				while n!=root3:
					t=n.transform*t
					n=n.get_parent()
				var b:AABB=t*mesh.get_aabb()
				a=b if first else a.merge(b)
				first=false
			print(f," ",a)
			root3.free()
	quit()
