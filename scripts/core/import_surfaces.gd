@tool
extends EditorScenePostImport

# Generated O17 materials resolve to four shared texture sets at import time.
func _post_import(scene: Node) -> Object:
	for obj: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		for i: int in obj.mesh.get_surface_count():
			var mat: Material=obj.mesh.surface_get_material(i)
			if mat==null or not mat.resource_name.begins_with("O17_"):
				continue
			var k: String=mat.resource_name.trim_prefix("O17_")
			if k in ["cast","wet","iron","enamel"]:
				var surface: Material=load("res://assets/materials/"+k+".tres")
				if surface:
					obj.mesh.surface_set_material(i,surface)
	return scene
