extends AnimatableBody3D

# A ray only needs the prompt and use contract. Layer 2 is selectable but passable.
var hint: Callable
var perform: Callable
var shape := BoxShape3D.new()
var bounds := CollisionShape3D.new()

func setup(parent: Node3D, center: Vector3, size: Vector3, caption: Callable, action: Callable, solid: bool = true) -> void:
	sync_to_physics = false
	collision_layer = 1 if solid else 2
	collision_mask = 0
	hint = caption
	perform = action
	shape.size = size
	bounds.shape = shape
	bounds.position = center
	add_child(bounds)
	parent.add_child(self)

func prompt() -> String:
	return hint.call()

func use() -> void:
	perform.call()
