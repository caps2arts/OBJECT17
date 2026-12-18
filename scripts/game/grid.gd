extends RefCounted

signal changed
enum Route { SURVEILLANCE, GATE, LIGHTS }
const NAMES := ["Наблюдение", "Шлюз 17", "Освещение"]
# Transfer panel selects a group of circuits on a common source.
const CIRCUITS := {
	Route.SURVEILLANCE: ["terminal","cameras","lighting"],
	Route.GATE: ["terminal","gate"],
	Route.LIGHTS: ["terminal","lighting","flood"]
}
var generator := true # automatic start permitted
var fused := false
var route: Route = Route.SURVEILLANCE
var inspected: Array[String] = []

func powered(circuit: String) -> bool:
	var main := generator and fused
	if circuit == "generator": return main
	if circuit == "emergency": return not powered("lighting")
	return main and circuit in CIRCUITS[route]

func install() -> void:
	fused = true
	generator = true
	changed.emit()

func toggle_generator() -> void:
	generator = not generator
	changed.emit()

func select(next: Route, required: Array[String]) -> bool:
	if not powered("terminal"):
		return false
	if next == Route.GATE:
		for channel: String in required:
			if channel not in inspected:
				return false
	route = next
	changed.emit()
	return true
