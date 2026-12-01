extends Node3D
## A mana arrow from the Mana Bow: a bolt of System-blue light. main.gd moves it every gameplay
## tick and checks what it hits, so arrows pause with the game. Its origin is the tip; the shaft
## trails behind along +Z. Mana arrows fly straight (no drop).
const BLUE := Color("3fb8ff")
const LENGTH := 0.7
var velocity := Vector3.ZERO
## Takes the place of "swing" in the damage formula (see combat_rules.gd bow_draw).
var multiplier: float = 1.0
var base_damage: float = 9.0
var age: float = 0.0

func _ready() -> void:
	build_visual(self)

## Builds the arrow's look under `parent` (also used for the arrow nocked on the bow).
static func build_visual(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "ManaArrowMesh"
	parent.add_child(root)
	var core := StandardMaterial3D.new()
	core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core.albedo_color = BLUE.lightened(0.35)
	var aura := StandardMaterial3D.new()
	aura.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	aura.cull_mode = BaseMaterial3D.CULL_DISABLED
	aura.albedo_color = Color(BLUE, 0.35)
	var shaft := LENGTH - 0.08
	part(root, cylinder(0.005, 0.005, shaft), Vector3(0, 0, 0.08 + shaft * 0.5), core)
	part(root, cylinder(0.013, 0.013, shaft), Vector3(0, 0, 0.08 + shaft * 0.5), aura)
	part(root, cylinder(0.0, 0.015, 0.08), Vector3(0, 0, 0.04), core)  # the head; its point is the origin
	part(root, cylinder(0.0, 0.026, 0.1), Vector3(0, 0, 0.05), aura)
	for side in [-1.0, 1.0]:  # two glowing vanes at the back
		var vane := MeshInstance3D.new()
		var quad := BoxMesh.new()
		quad.size = Vector3(0.035, 0.002, 0.09)
		vane.mesh = quad
		vane.material_override = aura
		vane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vane.position = Vector3(side * 0.02, 0, LENGTH - 0.06)
		root.add_child(vane)
	return root

static func cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 1
	return mesh

## Adds a cylinder lying along Z (its top end toward -Z, the tip).
static func part(root: Node3D, mesh: Mesh, at: Vector3, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = at
	instance.rotation.x = -PI / 2.0
	root.add_child(instance)

## Sets the arrow flying from `from` (where its tip starts). Call after adding it to the tree.
func launch(from: Vector3, direction: Vector3, speed: float, draw_multiplier: float, base: float) -> void:
	velocity = direction.normalized() * speed
	multiplier = draw_multiplier
	base_damage = base
	global_position = from
	var up := Vector3.UP if absf(velocity.normalized().y) < 0.99 else Vector3.FORWARD
	global_basis = Basis.looking_at(velocity.normalized(), up)

func advance_to(point: Vector3, delta: float) -> void:
	global_position = point
	age += delta
