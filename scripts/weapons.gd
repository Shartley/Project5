extends RefCounted
## The player's weapons in Armory order. Each one's numbers live in resources/weapons/<id>.tres.

const IDS := ["rusty_dagger", "iron_shortsword", "mana_bow", "steel_dagger", "knight_longsword"]
## Owned at the start of a session; the first is equipped.
const STARTING := ["rusty_dagger", "iron_shortsword", "mana_bow"]
const DEFAULT := "rusty_dagger"
## Granted on the first Goblin Warren clear (the Chieftain drops the Steel Dagger, GDD 2.3).
const WARREN_REWARDS := ["steel_dagger", "knight_longsword"]

static var _blades := {}


static func find(id: String) -> Resource:
	if id not in IDS:
		return null
	return load("res://resources/weapons/%s.tres" % id)


static func is_bow(definition: Resource) -> bool:
	return definition != null and definition.kind == "bow"


static func all() -> Array:
	var result := []
	for id: String in IDS:
		result.append(find(id))
	return result


## The blade as [base, tip] in the weapon's own space, read from the scene's markers.
static func blade(id: String) -> Array:
	if not _blades.has(id):
		var definition := find(id)
		var base := Vector3(0, 0, -0.06)
		var tip := Vector3(0, 0, -0.26)
		if definition != null and definition.scene != null:
			var model: Node3D = definition.scene.instantiate()
			var base_marker := model.get_node_or_null("BladeBase") as Node3D
			var tip_marker := model.get_node_or_null("Tip") as Node3D
			if base_marker:
				base = base_marker.position
			if tip_marker:
				tip = tip_marker.position
			model.free()
		_blades[id] = [base, tip]
	return _blades[id]


static func blade_length(id: String) -> float:
	var ends := blade(id)
	return (ends[0] as Vector3).distance_to(ends[1])
