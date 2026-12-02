extends Node3D
## Primitive art for Rocky's independent slice; replace the content node for real gates.
const NAVY := Color("0b1a2e")
const BLUE := Color("3fb8ff")
const GOLD := Color("ffc94a")
const PORTAL_SCENE = preload("res://assets/props/portal/portal.tscn")
const PILLAR_SCENE = preload("res://assets/props/pillar.tscn")
const CRYSTAL_SCENE = preload("res://assets/props/crystal_light.tscn")
const FLOOR_MATERIAL = preload("res://assets/materials/warren_floor.tres")
const STONE_MATERIAL = preload("res://assets/materials/warren_pillar.tres")
const BLOCKS_MATERIAL = preload("res://assets/materials/temple_blocks.tres")
const DAGGER_SCENE = preload("res://assets/models/weapons/dagger/dagger.tscn")
var portal_material: StandardMaterial3D
var portal: Node3D
var exit_portal: Node3D
var pad: MeshInstance3D
var punch_targets: Array[Node3D] = []
## The temple (see build_temple): the statue's eyes, the figures' places and the dagger on the floor.
var eye_material: StandardMaterial3D
var eye_light: OmniLight3D
var eyes_on := false
var figure_spots: Array[Vector3] = []
var dagger_pickup: Node3D
var dagger_stand: MeshInstance3D
## The tutorial dagger rests on a stand this high (m), within reach of a seated player.
const DAGGER_STAND_HEIGHT := 1.0
var tablet: Label3D
## The tablet's first law, drawn again on top and shown while the player is almost kneeling.
var tablet_cue: Label3D

static func material(color: Color, glow: bool = false) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.9
	if glow:
		result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return result

static func box(parent: Node3D, location: Vector3, size: Vector3, color: Color, solid: bool = false) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = material(color)
	parent.add_child(mesh)
	mesh.position = location
	if solid:
		var body := StaticBody3D.new()
		mesh.add_child(body)
		var collider := CollisionShape3D.new()
		var collision := BoxShape3D.new()
		collision.size = size
		collider.shape = collision
		body.add_child(collider)
	return mesh

static func label(parent: Node3D, text: String, location: Vector3, size: int = 40, color: Color = Color("dadada")) -> Label3D:
	var result := Label3D.new()
	result.text = text
	result.font_size = size
	result.pixel_size = 0.005
	result.modulate = color
	result.outline_size = 6
	result.outline_modulate = NAVY
	parent.add_child(result)
	result.position = location
	return result

## Marks a hub node as part of the virtual room (see ArMode).
static func shell(node: Node3D) -> Node3D:
	node.add_to_group("room_shell")
	return node

func build(kind: String) -> void:
	var extent := 3.0 if kind == "hub" else (5.0 if kind == "training" else (PRACTICE_EXTENT if kind == "practice" else 10.0))
	if kind == "tutorial":
		build_tutorial()
		return
	if kind == "practice":
		build_practice()
		return
	if kind == "warren":
		build_warren(extent)
		return
	if kind == "trial":
		build_warren(extent)
		build_trial_marks()
		return
	if kind == "temple":
		build_temple()
		return
	if kind != "hub":
		build_stone_room(kind, extent)
		return
	# Everything tagged "room_shell" is the virtual room; ArMode hides it when the hub is passthrough.
	var ground := shell(box(self, Vector3(0, -0.15, 0), Vector3(extent * 2, 0.3, extent * 2), Color("1c2e41"), true))
	ground.set_meta("keep_collision", true)  # hidden in AR, but the player still stands on it
	for x in range(-int(extent), int(extent) + 1):
		shell(box(self, Vector3(x, 0.006, 0), Vector3(0.014, 0.01, extent * 2), Color("2c455a")))
		shell(box(self, Vector3(0, 0.006, x), Vector3(extent * 2, 0.01, 0.014), Color("2c455a")))
	for side in [-1, 1]:
		shell(box(self, Vector3(side * extent, 1.5, 0), Vector3(0.2, 3.0, extent * 2), NAVY, true))
		shell(box(self, Vector3(0, 1.5, side * extent), Vector3(extent * 2, 3.0, 0.2), NAVY, true))
		shell(box(self, Vector3(side * (extent - 0.12), 0.12, 0), Vector3(0.035, 0.06, extent * 2), BLUE))
		shell(box(self, Vector3(0, 0.12, side * (extent - 0.12)), Vector3(extent * 2, 0.06, 0.035), BLUE))
	for x in [-extent + 0.3, extent - 0.3]:
		for z in [-extent + 0.3, extent - 0.3]:
			shell(box(self, Vector3(x, 1.4, z), Vector3(0.3, 2.8, 0.3), Color("344658")))
	build_hub()

## Training and the Penalty Zone in the Black Hall look: stone floor and walls, pillars in the
## corners with blue crystal lights, and the dark fog set by main.gd. Same size and collision as
## the stand-in rooms.
func build_stone_room(kind: String, extent: float) -> void:
	var ground := box(self, Vector3(0, -0.15, 0), Vector3(extent * 2, 0.3, extent * 2), Color("1c2e41"), true)
	ground.visible = false  # collision only; the textured plane below is what you see
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(extent * 2, extent * 2)
	floor_mesh.mesh = plane
	var floor_material: BaseMaterial3D = FLOOR_MATERIAL.duplicate()
	floor_material.uv1_scale = Vector3(extent, extent, 1)  # one 2 m stone tile per 2 m
	floor_mesh.material_override = floor_material
	add_child(floor_mesh)
	for side in [-1, 1]:
		box(self, Vector3(side * extent, 1.5, 0), Vector3(0.2, 3.0, extent * 2), NAVY, true).material_override = STONE_MATERIAL
		box(self, Vector3(0, 1.5, side * extent), Vector3(extent * 2, 3.0, 0.2), NAVY, true).material_override = STONE_MATERIAL
		box(self, Vector3(side * (extent - 0.12), 0.12, 0), Vector3(0.035, 0.06, extent * 2), BLUE)
		box(self, Vector3(0, 0.12, side * (extent - 0.12)), Vector3(extent * 2, 0.06, 0.035), BLUE)
	var inset := extent - 1.0
	for x in [-inset, inset]:
		for z in [-inset, inset]:
			var pillar: Node3D = PILLAR_SCENE.instantiate()
			pillar.position = Vector3(x, 0, z)
			add_child(pillar)
			var to_centre := Vector3(-x, 0, -z).normalized()
			var crystal: Node3D = CRYSTAL_SCENE.instantiate()
			add_child(crystal)
			crystal.position = Vector3(x, 2.1, z) + to_centre * 0.85
			crystal.look_at(crystal.position - to_centre, Vector3.UP)
	# One more crystal halfway along the side and far walls (not behind the spawn point). With the
	# corners and the player's light that is 8 lights, the per-object limit on Quest.
	for facing in [Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var crystal: Node3D = CRYSTAL_SCENE.instantiate()
		add_child(crystal)
		crystal.position = -facing * (extent - 0.15) + Vector3(0, 2.1, 0)
		crystal.look_at(crystal.position - facing, Vector3.UP)
	var probe := ReflectionProbe.new()  # gives the steel something to reflect
	probe.size = Vector3(extent * 2, 4.0, extent * 2)
	probe.position = Vector3(0, 1.8, 0)
	probe.interior = true
	add_child(probe)
	var titles := {"training": "PRACTICE CHAMBER", "practice": "PRACTICE DUNGEON"}
	var subtitles := {"training": "READ THE WIND-UP. FIND YOUR MOMENT.", "practice": "THREE SLOW GOBLINS. CLEAR THEM."}
	label(self, titles.get(kind, "PENALTY ZONE"), Vector3(0, 2.3, -extent + 0.14), 58, BLUE if kind != "penalty" else GOLD)
	label(self, subtitles.get(kind, "SURVIVE 180 SECONDS"), Vector3(0, 1.9, -extent + 0.13), 24)

## The Goblin Warren as one Black Hall arena (Rickey's combat test until gate.gd builds the real
## rooms): open stone floor inside invisible walls, rings of pillars fading into the fog, crystals
## along the sides and none at the far end, so enemies walk out of the dark.
func build_warren(extent: float) -> void:
	var ground := box(self, Vector3(0, -0.15, 0), Vector3(extent * 2, 0.3, extent * 2), Color("1c2e41"), true)
	ground.visible = false
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	floor_mesh.mesh = plane
	var floor_material: BaseMaterial3D = FLOOR_MATERIAL.duplicate()
	floor_material.uv1_scale = Vector3(30, 30, 1)
	floor_mesh.material_override = floor_material
	add_child(floor_mesh)
	for side in [-1, 1]:  # invisible edges keep the fight inside the lit area
		box(self, Vector3(side * extent, 1.5, 0), Vector3(0.2, 3.0, extent * 2), NAVY, true).visible = false
		box(self, Vector3(0, 1.5, side * extent), Vector3(extent * 2, 3.0, 0.2), NAVY, true).visible = false
	var rows := [-17.0, -11.5, -5.75, 0.0, 5.75, 11.5, 17.0]
	for x in rows:
		for z in rows:
			if maxf(absf(x), absf(z)) < 11.5:
				continue
			var pillar: Node3D = PILLAR_SCENE.instantiate()
			pillar.position = Vector3(x, 0, z)
			add_child(pillar)
	for x in [-11.5, 11.5]:  # crystals on the side pillars only: the far end stays dark
		for z in [-5.75, 0.0, 5.75]:
			var facing := Vector3(-signf(x), 0, 0)
			var crystal: Node3D = CRYSTAL_SCENE.instantiate()
			add_child(crystal)
			crystal.position = Vector3(x, 2.1, z) + facing * 0.65
			crystal.look_at(crystal.position - facing, Vector3.UP)
	var probe := ReflectionProbe.new()
	probe.size = Vector3(24, 6, 24)
	probe.position = Vector3(0, 2.5, 0)
	probe.interior = true
	add_child(probe)
	exit_portal = PORTAL_SCENE.instantiate()
	add_child(exit_portal)
	exit_portal.position = Vector3(0, 0, -9.2)
	exit_portal.visible = false
	exit_portal.active = false

## The job-change trial arena: the warren's hall with a gold square on the floor around where you
## stand and the trial's name on the far wall, so it reads as a different place from a gate.
const TRIAL_GOLD := Color("FFC94A")
func build_trial_marks() -> void:
	var gold := material(TRIAL_GOLD, true)
	var half := 3.2
	var centre := Vector3(0, 0.012, 7.0)
	for side in [-1, 1]:
		var along_z := box(self, centre + Vector3(side * half, 0, 0), Vector3(0.06, 0.01, half * 2 + 0.06), TRIAL_GOLD)
		var along_x := box(self, centre + Vector3(0, 0, side * half), Vector3(half * 2 + 0.06, 0.01, 0.06), TRIAL_GOLD)
		along_z.material_override = gold
		along_x.material_override = gold
	var banner := label(self, "JOB CHANGE TRIAL", Vector3(0, 3.1, -9.7), 110, TRIAL_GOLD)
	banner.name = "TrialBanner"
	label(self, "SURVIVE 90 SECONDS", Vector3(0, 2.6, -9.69), 44)

## The tutorial hall: a lit 8 m wide training hall. Six floor rings, 1.0 m radius, 2.5 m apart in a
## line down the hall (the first one under the spawn point); the E gate opens past the last.
const PRACTICE_EXTENT := 6.0
const HALL_HALF_WIDTH := 4.0
const HALL_FRONT := 4.2
const HALL_END := -16.4
const HALL_HEIGHT := 4.2
const RING_COUNT := 6
const RING_RADIUS := 1.0
const RING_SPACING := 2.5
const RING_FIRST_Z := 1.0
const RING_CURRENT := Color("FFC94A")
const RING_DONE := Color("3FE07F")
const RING_TODO := Color("2FB6FF")
const GATE_Z := -15.2
var ring_centers: Array[Vector3] = []
var _ring_materials: Array = []
var _disc_materials: Array = []

static func ring_center(index: int) -> Vector3:
	return Vector3(0.0, 0.0, RING_FIRST_Z - RING_SPACING * index)

const TEMPLE_EXTENT := 10.0
const TEMPLE_HEIGHT := 9.0

## A stone block in the temple with a real texture.
func _stone(location: Vector3, size: Vector3, mat: Material, solid := false) -> MeshInstance3D:
	var block := box(self, location, size, Color.WHITE, solid)
	block.material_override = mat
	return block

## The double dungeon: a dim stone temple 20 m square. A colossal seated statue on a throne at the
## far end with red eyes, a ring of six figure places, the tablet of laws, a sealed entrance behind
## the spawn point and a dagger on the floor. One shadowed key light (main.gd's sun), fog from
## temple.tres, a reflection probe, and 6 omni lights (4 braziers, the eyes, plus the carried light
## makes 6; the per-mesh limit on Quest is 8).
func build_temple() -> void:
	var extent := TEMPLE_EXTENT
	var ground := box(self, Vector3(0, -0.15, 0), Vector3(extent * 2, 0.3, extent * 2), Color("1c2e41"), true)
	ground.visible = false  # collision only
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "TempleFloor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(extent * 2, extent * 2)
	floor_mesh.mesh = plane
	var floor_material: BaseMaterial3D = FLOOR_MATERIAL.duplicate()
	floor_material.uv1_scale = Vector3(extent * 0.5, extent * 0.5, 1)
	floor_mesh.material_override = floor_material
	add_child(floor_mesh)
	for side in [-1, 1]:
		_stone(Vector3(side * (extent + 0.2), TEMPLE_HEIGHT * 0.5, 0), Vector3(0.4, TEMPLE_HEIGHT, extent * 2 + 0.8), BLOCKS_MATERIAL, true)
		_stone(Vector3(0, TEMPLE_HEIGHT * 0.5, side * (extent + 0.2)), Vector3(extent * 2 + 0.8, TEMPLE_HEIGHT, 0.4), BLOCKS_MATERIAL, true)
		for z in [-6.0, -2.0, 2.0, 6.0]:
			_stone(Vector3(side * (extent - 0.7), TEMPLE_HEIGHT * 0.5, z), Vector3(1.0, TEMPLE_HEIGHT, 1.0), BLOCKS_MATERIAL, true)
	_stone(Vector3(0, TEMPLE_HEIGHT + 0.2, 0), Vector3(extent * 2 + 0.8, 0.4, extent * 2 + 0.8), STONE_MATERIAL).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # the key light shines through the roof
	_build_colossus()
	_build_tablet()
	_build_sealed_entrance()
	for side in [-1, 1]:
		for z in [-2.0, 5.5]:
			var flame := box(self, Vector3(side * 7.9, 2.3, z), Vector3(0.18, 0.28, 0.18), Color("ffb060"), true)
			flame.material_override = material(Color("ff9a3c"), true)
			var fire := OmniLight3D.new()
			fire.name = "Brazier"
			fire.light_color = Color(1.0, 0.62, 0.32)
			fire.light_energy = 2.6
			fire.omni_range = QuestBudget.omni_range(12.0)
			fire.omni_attenuation = 1.6
			fire.position = Vector3(side * 7.5, 2.6, z)
			add_child(fire)
	var probe := ReflectionProbe.new()
	probe.size = Vector3(extent * 2, TEMPLE_HEIGHT, extent * 2)
	probe.position = Vector3(0, TEMPLE_HEIGHT * 0.5, 0)
	probe.interior = true
	add_child(probe)
	for i in range(6):  # a ring around the spawn, all facing the middle
		var a := deg_to_rad(30.0 + 60.0 * i)
		figure_spots.append(Vector3(sin(a) * 4.8, 0.0, 0.5 - cos(a) * 4.8))
	dagger_pickup = Node3D.new()
	dagger_pickup.name = "DaggerPickup"
	add_child(dagger_pickup)
	dagger_pickup.position = Vector3(-0.9, 0.05, -2.2)
	dagger_pickup.rotation.y = 0.6
	var blade: Node3D = DAGGER_SCENE.instantiate()
	blade.scale = Vector3.ONE * 1.6  # big enough to spot on a dim floor
	dagger_pickup.add_child(blade)
	var ring := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.42
	disc.bottom_radius = 0.42
	disc.height = 0.01
	ring.mesh = disc
	var ring_material := material(Color(BLUE, 0.35), true)
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = ring_material
	ring.position.y = -0.04
	dagger_pickup.add_child(ring)
	set_eyes(false)

## The lit training hall for the tutorial lessons. Never dark: warm key light from main.gd's sun,
## ambient from the tutorial environment, four wall lamps and the carried light (6 lights).
func build_tutorial() -> void:
	var length := HALL_FRONT - HALL_END
	var mid_z := (HALL_FRONT + HALL_END) * 0.5
	var ground := box(self, Vector3(0, -0.15, mid_z), Vector3(HALL_HALF_WIDTH * 2, 0.3, length), Color("1c2e41"), true)
	ground.visible = false
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "HallFloor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(HALL_HALF_WIDTH * 2, length)
	floor_mesh.mesh = plane
	var floor_material: BaseMaterial3D = FLOOR_MATERIAL.duplicate()
	floor_material.uv1_scale = Vector3(HALL_HALF_WIDTH, length * 0.5, 1)
	floor_mesh.material_override = floor_material
	floor_mesh.position.z = mid_z
	add_child(floor_mesh)
	for side in [-1, 1]:
		_stone(Vector3(side * (HALL_HALF_WIDTH + 0.2), HALL_HEIGHT * 0.5, mid_z), Vector3(0.4, HALL_HEIGHT, length + 0.8), BLOCKS_MATERIAL, true)
	_stone(Vector3(0, HALL_HEIGHT * 0.5, HALL_FRONT + 0.2), Vector3(HALL_HALF_WIDTH * 2 + 0.8, HALL_HEIGHT, 0.4), BLOCKS_MATERIAL, true)
	_stone(Vector3(0, HALL_HEIGHT * 0.5, HALL_END - 0.2), Vector3(HALL_HALF_WIDTH * 2 + 0.8, HALL_HEIGHT, 0.4), BLOCKS_MATERIAL, true)
	_stone(Vector3(0, HALL_HEIGHT + 0.2, mid_z), Vector3(HALL_HALF_WIDTH * 2 + 0.8, 0.4, length + 0.8), STONE_MATERIAL).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1, 1]:
		for z in [3.0, -3.0, -9.0, -15.0]:
			_stone(Vector3(side * (HALL_HALF_WIDTH - 0.45), HALL_HEIGHT * 0.5, z), Vector3(0.9, HALL_HEIGHT, 0.9), STONE_MATERIAL, true)
	for side in [-1, 1]:
		for z in [-1.5, -9.0]:
			var flame := box(self, Vector3(side * (HALL_HALF_WIDTH - 0.95), 2.4, z), Vector3(0.16, 0.26, 0.16), Color("ffb060"), false)
			flame.material_override = material(Color("ff9a3c"), true)
			var lamp := OmniLight3D.new()
			lamp.name = "Lamp"
			lamp.light_color = Color(1.0, 0.72, 0.42)
			lamp.light_energy = 2.2
			lamp.omni_range = QuestBudget.omni_range(11.0)
			lamp.omni_attenuation = 1.5
			lamp.position = Vector3(side * (HALL_HALF_WIDTH - 1.2), 2.6, z)
			add_child(lamp)
	label(self, "HUNTER TRAINING HALL", Vector3(0, 3.5, HALL_END + 0.14), 52, GOLD).rotation.y = 0.0
	label(self, "FOLLOW THE RINGS", Vector3(0, 3.05, HALL_END + 0.13), 24)
	ring_centers.clear()
	_ring_materials.clear()
	_disc_materials.clear()
	for i in range(RING_COUNT):
		var center := ring_center(i)
		ring_centers.append(center)
		var torus := MeshInstance3D.new()
		torus.name = "Ring%d" % (i + 1)
		var mesh := TorusMesh.new()
		mesh.inner_radius = RING_RADIUS - 0.08
		mesh.outer_radius = RING_RADIUS
		mesh.rings = 48
		mesh.ring_segments = 6
		torus.mesh = mesh
		var ring_mat := material(RING_TODO, true)
		torus.material_override = ring_mat
		torus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		torus.position = center + Vector3(0, 0.03, 0)
		torus.scale.y = 0.35
		add_child(torus)
		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = RING_RADIUS - 0.08
		cyl.bottom_radius = RING_RADIUS - 0.08
		cyl.height = 0.004
		disc.mesh = cyl
		var disc_mat := material(Color(RING_TODO, 0.14), true)
		disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		disc.material_override = disc_mat
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		disc.position = center + Vector3(0, 0.012, 0)
		add_child(disc)
		_ring_materials.append(ring_mat)
		_disc_materials.append(disc_mat)
	# A waist-high stand next to ring 3, in reach of a seated player.
	var stand_at := ring_center(2) + Vector3(-0.5, 0, -0.3)
	var stand := box(self, stand_at + Vector3(0, DAGGER_STAND_HEIGHT * 0.5, 0), Vector3(0.45, DAGGER_STAND_HEIGHT, 0.45), Color("3a4658"))
	stand.name = "DaggerStand"
	dagger_stand = stand
	build_pickup(stand_at + Vector3(0, DAGGER_STAND_HEIGHT + 0.05, 0), 0.2)
	set_dagger_visible(false)
	set_ring_states(0)

## The practice dungeon: a small warren-style room (12 m square, stone, pillars with crystals) and
## where its three goblins come out of the dark.
func build_practice() -> void:
	build_stone_room("practice", PRACTICE_EXTENT)
	goblin_spots = [Vector3(-3.0, 0, -4.8), Vector3(0.0, 0, -5.3), Vector3(3.0, 0, -4.8)]

var goblin_spots: Array[Vector3] = []

## Ring colours for the current lesson (0-based; RING_COUNT means all done): green before it, gold on it, blue after.
func set_ring_states(current: int) -> void:
	for i in range(_ring_materials.size()):
		var color := RING_DONE if i < current else (RING_CURRENT if i == current else RING_TODO)
		var m: StandardMaterial3D = _ring_materials[i]
		m.albedo_color = color
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 1.6
		_disc_materials[i].albedo_color = Color(color, 0.14)

func ring_color(index: int) -> Color:
	return _ring_materials[index].albedo_color

## The dagger lying on the floor with a blue ring under it.
func build_pickup(at: Vector3, ring_radius: float = 0.42) -> void:
	dagger_pickup = Node3D.new()
	dagger_pickup.name = "DaggerPickup"
	add_child(dagger_pickup)
	dagger_pickup.position = at
	dagger_pickup.rotation.y = 0.6
	var blade: Node3D = DAGGER_SCENE.instantiate()
	blade.scale = Vector3.ONE * 1.6
	dagger_pickup.add_child(blade)
	var ring := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = ring_radius
	disc.bottom_radius = ring_radius
	disc.height = 0.01
	ring.mesh = disc
	var ring_material := material(Color(BLUE, 0.35), true)
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = ring_material
	ring.position.y = -0.04
	dagger_pickup.add_child(ring)

func _build_colossus() -> void:
	var throne := Node3D.new()
	throne.name = "Throne"
	add_child(throne)
	var colossus := Node3D.new()
	colossus.name = "Colossus"
	add_child(colossus)
	var parts := [
		[throne, Vector3(0, 0.5, -7.6), Vector3(7.4, 1.0, 4.6), BLOCKS_MATERIAL],
		[throne, Vector3(0, 5.0, -9.5), Vector3(6.4, 10.0, 1.0), BLOCKS_MATERIAL],
		[throne, Vector3(-3.5, 2.1, -7.9), Vector3(1.0, 2.2, 3.2), BLOCKS_MATERIAL],
		[throne, Vector3(3.5, 2.1, -7.9), Vector3(1.0, 2.2, 3.2), BLOCKS_MATERIAL],
		[colossus, Vector3(0, 3.8, -8.3), Vector3(2.8, 3.4, 1.7), STONE_MATERIAL],
		[colossus, Vector3(0, 5.35, -8.3), Vector3(3.8, 0.9, 1.6), STONE_MATERIAL],
		[colossus, Vector3(0, 1.5, -6.6), Vector3(2.6, 1.0, 2.6), STONE_MATERIAL],
		[colossus, Vector3(0, 5.95, -8.2), Vector3(0.7, 0.5, 0.7), STONE_MATERIAL],
	]
	for side in [-1, 1]:
		parts.append([colossus, Vector3(side * 2.2, 4.0, -8.2), Vector3(0.8, 2.6, 0.9), STONE_MATERIAL])
		parts.append([colossus, Vector3(side * 1.6, 2.6, -7.3), Vector3(0.75, 0.75, 2.2), STONE_MATERIAL])
		parts.append([colossus, Vector3(side * 0.8, 1.0, -5.3), Vector3(0.85, 2.0, 0.85), STONE_MATERIAL])
		parts.append([colossus, Vector3(side * 0.8, 0.15, -4.8), Vector3(0.9, 0.3, 1.4), STONE_MATERIAL])
	for p in parts:
		var block := _stone(p[1], p[2], p[3], true)
		block.reparent(p[0], true)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.95
	sphere.height = 2.1
	head.mesh = sphere
	head.material_override = STONE_MATERIAL
	colossus.add_child(head)
	head.position = Vector3(0, 6.65, -8.1)
	eye_material = StandardMaterial3D.new()
	eye_material.albedo_color = Color(0.25, 0.02, 0.02)
	eye_material.emission_enabled = true
	eye_material.emission = Color(1.0, 0.12, 0.1)
	for side in [-1, 1]:
		var eye := MeshInstance3D.new()
		eye.name = "Eye"
		var slit := BoxMesh.new()
		slit.size = Vector3(0.34, 0.09, 0.12)
		eye.mesh = slit
		eye.material_override = eye_material
		colossus.add_child(eye)
		eye.position = Vector3(side * 0.38, 6.75, -7.2)
		eye.rotation.z = -side * 0.12
	eye_light = OmniLight3D.new()
	eye_light.name = "EyeLight"
	eye_light.light_color = Color(1.0, 0.16, 0.12)
	eye_light.light_energy = 3.0
	eye_light.omni_range = QuestBudget.omni_range(14.0)
	eye_light.omni_attenuation = 1.3
	eye_light.position = Vector3(0, 6.7, -6.4)
	add_child(eye_light)

func _build_tablet() -> void:
	var root := Node3D.new()
	root.name = "TabletStone"
	add_child(root)
	root.position = Vector3(2.4, 0.0, -0.2)
	root.rotation.y = atan2(-2.4, 2.7)  # faces the spawn point
	var slab := _stone(Vector3(0, 1.3, 0), Vector3(2.9, 2.7, 0.24), BLOCKS_MATERIAL, true)
	slab.reparent(root, false)
	slab.position = Vector3(0, 1.3, 0)
	tablet = Label3D.new()
	tablet.name = "Tablet"
	tablet.text = "LAWS OF THE TEMPLE\nI. Kneel before the throne.\nII. Give praise to the one above.\nIII. Prove your faith.\n…the rest is worn away"
	tablet.font = SystemStyle.font(SystemStyle.OXANIUM, 600)
	tablet.font_size = 44
	tablet.pixel_size = 0.0028
	tablet.line_spacing = 14.0
	tablet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tablet.modulate = Color("f0e2c2")
	tablet.outline_size = 0
	tablet.width = 900.0
	root.add_child(tablet)
	tablet.position = Vector3(0, 1.45, 0.13)
	# Same text with only line I kept (blank lines keep the spacing), so it lies exactly over line I.
	tablet_cue = Label3D.new()
	tablet_cue.name = "TabletCue"
	var lines := tablet.text.split("\n")
	for i in range(lines.size()):
		if not lines[i].begins_with("I. "):
			lines[i] = " "
	tablet_cue.text = "\n".join(lines)
	tablet_cue.font = tablet.font
	tablet_cue.font_size = tablet.font_size
	tablet_cue.pixel_size = tablet.pixel_size
	tablet_cue.line_spacing = tablet.line_spacing
	tablet_cue.horizontal_alignment = tablet.horizontal_alignment
	tablet_cue.width = tablet.width
	tablet_cue.modulate = Color(1.0, 0.8, 0.35, 0.0)
	tablet_cue.outline_modulate = Color(1.0, 0.7, 0.2, 0.0)
	tablet_cue.outline_size = 10
	tablet_cue.shaded = false
	tablet_cue.visible = false
	root.add_child(tablet_cue)
	tablet_cue.position = tablet.position + Vector3(0, 0, 0.004)

func _build_sealed_entrance() -> void:
	var gate := Node3D.new()
	gate.name = "SealedEntrance"
	add_child(gate)
	gate.position = Vector3(0, 0, TEMPLE_EXTENT - 0.1)
	var door := _stone(Vector3.ZERO, Vector3(3.2, 4.6, 0.3), STONE_MATERIAL, true)
	door.reparent(gate, false)
	door.position = Vector3(0, 2.3, 0)
	for x in [-1.2, -0.4, 0.4, 1.2]:
		box(gate, Vector3(x, 2.3, -0.2), Vector3(0.1, 4.4, 0.1), Color("2a2f38"))
	var sealed := label(gate, "ENTRANCE SEALED", Vector3(0, 5.0, -0.2), 40, Color("8ea3b8"))
	sealed.rotation.y = PI

## Lights or darkens the statue's eyes (the emission and the red light).
## The "almost kneeling" cue: the tablet's first line glows faintly.
func set_law_cue(on: bool) -> void:
	if tablet_cue:
		tablet_cue.visible = on
		tablet_cue.modulate.a = 0.55 if on else 0.0
		tablet_cue.outline_modulate.a = 0.3 if on else 0.0


func set_eyes(on: bool) -> void:
	eyes_on = on
	if eye_material:
		eye_material.emission_energy_multiplier = 6.0 if on else 0.0
	if eye_light:
		eye_light.visible = on

## Shows or hides the dagger on the floor.
func set_dagger_visible(value: bool) -> void:
	if dagger_pickup:
		dagger_pickup.visible = value
	if dagger_stand:
		dagger_stand.visible = value  # no empty pedestal: the stand shows only with the dagger on it

## Shows the exit portal after the boss and returns its entry area so main.gd can listen to it.
func open_exit() -> Area3D:
	if exit_portal == null:
		return null  # not a gate room (e.g. a clear forced from the test panel at home)
	exit_portal.visible = true
	exit_portal.active = true
	return exit_portal.get_node("EnterArea")

func build_hub() -> void:
	portal = PORTAL_SCENE.instantiate()
	portal.scale = Vector3.ONE * 0.85  # fits the 6 m hub's back wall
	add_child(portal)
	portal.position = Vector3(0, 0, -2.62)
	portal.active = false
	portal.visible = false  # the gate you open appears in front of you; this old frame would be a second, empty one
	shell(label(self, "AWAKENING", Vector3(0, 2.65, -2.8), 55, BLUE))
	shell(label(self, "THE SYSTEM / PERSONAL CHAMBER", Vector3(0, 2.42, -2.8), 18))
	pad = box(self, Vector3(0, 0.04, 0), Vector3(1.6, 0.08, 1.6), Color("224e64"))
	pad.visible = false  # the old workout pad: a block on your real floor in AR, and no workout uses it now
	for side in [-1, 1]:
		var target := box(self, Vector3(side * 0.35, 1.25, -0.55), Vector3(0.22, 0.22, 0.12), BLUE)
		target.visible = false
		punch_targets.append(target)

func set_portal_open(value: bool) -> void:
	if portal:
		portal.active = value
	if portal_material:
		portal_material.albedo_color = BLUE if value else Color("183e58")
