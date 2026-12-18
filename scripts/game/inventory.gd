extends RefCounted

const Item = preload("res://scripts/game/item.gd")
const CATALOG := {
	"flashlight": preload("res://assets/items/flashlight.tres"),
	"cell": preload("res://assets/items/cell.tres"),
	"key": preload("res://assets/items/key.tres"),
	"fuse": preload("res://assets/items/fuse.tres"),
	"card": preload("res://assets/items/card.tres"),
	"logbook": preload("res://assets/items/logbook.tres"),
	"detector": preload("res://assets/items/detector.tres"),
}
var counts: Dictionary[String, int] = {}

func has(id: String) -> bool:
	return counts.get(id, 0) > 0

func add(id: String) -> void:
	counts[id] = counts.get(id, 0) + 1

func take(id: String) -> bool:
	if not has(id):
		return false
	counts[id] -= 1
	if counts[id] == 0:
		counts.erase(id)
	return true
