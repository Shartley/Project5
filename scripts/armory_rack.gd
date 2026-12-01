extends Node3D
## VR Armory shelf: while the Armory page is open, every weapon lies on a System-blue hologram
## shelf at waist height, hilt toward you. Put your right hand on a hilt and squeeze the grip to
## take that weapon. The Armory page buttons do the same with the ray or a poke.
signal hovered_slot(id: String)
const Weapons = preload("res://scripts/weapons.gd")
const Art = preload("res://scripts/world_builder.gd")
const SPACING := 0.22
## The bow is a metre tall, so the shelf shows it lying flat at this scale.
const BOW_SCALE := 0.55
## How close (m) the grip pose must be to a hilt to take it.
const GRAB_RADIUS := 0.12
## Where the hilts sit relative to the head: forward and down.
const FORWARD := 0.42
const DROP := 0.55
const LOCKED_COLOR := Color(0.247, 0.722, 1.0, 0.16)
## Pads under weapons you cannot take yet: slate, not red (red means danger in this game).
const UNAVAILABLE_COLOR := Color(0.33, 0.4, 0.48)
var slots: Array = []  # [{id, root, pad, label, meshes}]
var grip_was_down: bool = true
var hovered: int = -1
var ghost_material: StandardMaterial3D

func _ready() -> void:
	name = "ArmoryRack"
	visible = false
	ghost_material = glow_material(LOCKED_COLOR)
	var width := Weapons.IDS.size() * SPACING + 0.08
	var plate := MeshInstance3D.new()
	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(width, 0.008, 1.05)
	plate.mesh = plate_mesh
	plate.material_override = glow_material(Color(0.043, 0.102, 0.18, 0.55))
	plate.position = Vector3(0, -0.035, -0.42)
	add_child(plate)
	var rim := MeshInstance3D.new()
	var rim_mesh := BoxMesh.new()
	rim_mesh.size = Vector3(width, 0.012, 0.012)
	rim.mesh = rim_mesh
	rim.material_override = glow_material(Color(Art.BLUE, 0.9))
	rim.position = Vector3(0, -0.03, 0.1)
	add_child(rim)
	for i in range(Weapons.IDS.size()):
		var id: String = Weapons.IDS[i]
		var definition := Weapons.find(id)
		var root := Node3D.new()
		root.name = id
		root.position = Vector3((i - (Weapons.IDS.size() - 1) * 0.5) * SPACING, 0.0, 0.0)
		root.rotation.x = deg_to_rad(8.0)  # blades tilt up a little so the tips are easy to see
		add_child(root)
		var model: Node3D = definition.scene.instantiate()
		root.add_child(model)
		if Weapons.is_bow(definition):
			# Upper limb pointing away, string facing up, grip a little further out.
			model.scale = Vector3.ONE * BOW_SCALE
			model.rotation.x = -PI / 2.0
			model.position = Vector3(0, 0, -0.22)
		var pad := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.055
		disc.bottom_radius = 0.055
		disc.height = 0.004
		disc.radial_segments = 24
		pad.mesh = disc
		pad.position = model.position + Vector3(0, -0.028, 0)
		root.add_child(pad)
		var label := Label3D.new()
		label.pixel_size = 0.0008
		label.font_size = 26
		label.width = SPACING * 0.92 / 0.0008
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.outline_size = 8
		label.outline_modulate = Art.NAVY
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = model.position + Vector3(0, 0.07, 0.03)
		label.no_depth_test = true
		root.add_child(label)
		var meshes: Array[MeshInstance3D] = []
		for node in model.find_children("*", "MeshInstance3D", true, false):
			meshes.append(node)
		# Where the hand takes the weapon: its grip (the model origin).
		slots.append({"id": id, "root": root, "grab": model, "pad": pad, "label": label, "meshes": meshes})

static func glow_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material

## Shows the shelf in front of the player. Pass whether the grip is already held, so only a new
## squeeze takes a weapon.
func open(head: Node3D, grip_down: bool) -> void:
	var forward := -head.global_basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.1 else Vector3.FORWARD
	global_transform = Transform3D(Basis.looking_at(forward, Vector3.UP), head.global_position + forward * FORWARD + Vector3.DOWN * DROP)
	grip_was_down = grip_down
	hovered = -1
	visible = true
	refresh()

func close() -> void:
	visible = false
	hovered = -1

## Colours and labels each weapon by state: equipped (gold), ready (blue), too heavy, or locked.
func refresh() -> void:
	for i in range(slots.size()):
		var slot: Dictionary = slots[i]
		var definition := Weapons.find(slot.id)
		var reason: String = PlayerStats.equip_block_reason(slot.id)
		var owned: bool = PlayerStats.owns_weapon(slot.id)
		var equipped: bool = slot.id == PlayerStats.equipped_weapon
		var status := "EQUIPPED" if equipped else ("GRIP TO TAKE" if reason.is_empty() else ("NEEDS STR %d" % definition.strength_required if owned else "LOCKED"))
		slot.label.text = "%s\n%s" % [definition.display_name, status]
		slot.label.modulate = Art.GOLD if equipped else (Color("dadada") if reason.is_empty() else Color("8fa9bd"))
		for mesh: MeshInstance3D in slot.meshes:
			mesh.material_override = null if owned else ghost_material
		var pad_color := Art.GOLD if equipped else (Art.BLUE if reason.is_empty() else UNAVAILABLE_COLOR)
		if i == hovered:
			pad_color = pad_color.lightened(0.45)
		slot.pad.material_override = glow_material(Color(pad_color, 0.95 if i == hovered else 0.5))

## Call every tick while open with the right grip pose position. Returns the id of a weapon the
## player just squeezed, or "".
func update_hand(hand_position: Vector3, grip_down: bool) -> String:
	var nearest := -1
	var best := GRAB_RADIUS
	for i in range(slots.size()):
		var distance: float = hand_position.distance_to(slots[i].grab.global_position)
		if distance < best:
			best = distance
			nearest = i
	if nearest != hovered:
		hovered = nearest
		refresh()
		if nearest >= 0:
			hovered_slot.emit(slots[nearest].id)
	var picked := ""
	if grip_down and not grip_was_down and nearest >= 0:
		picked = slots[nearest].id
	grip_was_down = grip_down
	return picked

## World position of a weapon's hilt on the shelf (for tests and tutorials).
func hilt_position(id: String) -> Vector3:
	for slot: Dictionary in slots:
		if slot.id == id:
			return slot.grab.global_position
	return Vector3.INF
