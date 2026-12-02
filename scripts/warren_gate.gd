extends Node3D
## Geometry and traversal for one Warren run. Encounter owns all enemy rosters
## and emits the clear events that open these doors.

signal shortcut_requested(destination: Vector3)

const World = preload("res://scripts/world_builder.gd")
const ENTRY := Vector3(0, 0.05, 7.5)
const EXIT := Vector3(0, 0, -33.0)
const THRESHOLDS := [4.0, -6.0, -16.0, -22.0]
const WAVE_DOORS := [0, 1, 3]
const SPAWN_Z := [-4.0, -14.0, -31.0]
const ENTRANCE_SHORTCUT := Vector3(3.7, 0, 7.4)
const CHAMBER_SHORTCUT := Vector3(3.7, 0, -19.0)
const WALL := Color("273442")

var doors: Array[MeshInstance3D] = []
var shortcuts: Array[Node3D] = []
var shortcut_open := false
var entered_wave := -1
var exit_portal: Node3D
var gate_kind := "warren"

func build(gate_id: String = "warren") -> void:
	gate_kind = gate_id
	var floor := World.box(self, Vector3(0, -0.15, -13), Vector3(10.4, 0.3, 46), WALL, true)
	var floor_material: BaseMaterial3D = World.FLOOR_MATERIAL.duplicate()
	floor_material.uv1_scale = Vector3(5, 23, 1)
	floor.material_override = floor_material
	for x in [-5.0, 5.0]:
		_stone(Vector3(x, 1.6, -13), Vector3(0.35, 3.2, 46))
	for z in [10.0, -36.0]:
		_stone(Vector3(0, 1.6, z), Vector3(10.4, 3.2, 0.35))
	var names := ["FIRST BURROW", "SECOND BURROW", "ANTECHAMBER", "CHIEFTAIN'S HALL"]
	if gate_id == "nest":
		names = ["NEST GUARD", "SPITTER DEN", "ANTECHAMBER", "KASAKA'S LAIR"]
		for at in [Vector3(-2.9, 0.7, 0), Vector3(2.9, 0.7, -11)]:
			_stone(at, Vector3(1.5, 1.4, 1.5))
		var tactics := World.label(self, "NEST GUARD\nCover on the left. Open spear lane on the right.", Vector3(0, 2.15, 2.8), 17, World.BLUE)
		tactics.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	elif gate_id == "trial":
		names[0] = "S-RANK TRIAL"
	for index in range(THRESHOLDS.size()):
		var z: float = THRESHOLDS[index]
		for side in [-1.0, 1.0]:
			_stone(Vector3(side * 3.125, 1.6, z), Vector3(3.75, 3.2, 0.45))
		_stone(Vector3(0, 2.9, z), Vector3(2.5, 0.6, 0.45))
		var sign := World.label(self, names[index], Vector3(0, 2.8, z + 0.27), 20, World.BLUE)
		sign.pixel_size = 0.004
		if index == 0:
			doors.append(null)
		else:
			var door := World.box(self, Vector3(0, 1.3, z), Vector3(2.5, 2.6, 0.34), WALL, true)
			door.material_override = World.STONE_MATERIAL
			World.label(door, "SEALED", Vector3(0, 0.35, 0.2), 22, World.GOLD)
			doors.append(door)
	for z in [7.0, 0.0, -10.0, -19.0, -27.0, -33.0]:
		for side in [-1.0, 1.0]:
			var crystal := World.CRYSTAL_SCENE.instantiate() as Node3D
			add_child(crystal)
			crystal.position = Vector3(side * 4.7, 2.0, z)
			crystal.rotation.y = side * PI / 2.0
	if gate_id != "trial":
		_add_shortcut(ENTRANCE_SHORTCUT, Vector3(1.9, 0.05, -19.0), "SHORTCUT TO ANTECHAMBER")
		_add_shortcut(CHAMBER_SHORTCUT, Vector3(1.9, 0.05, 7.4), "SHORTCUT TO ENTRANCE")
	exit_portal = World.PORTAL_SCENE.instantiate()
	add_child(exit_portal)
	exit_portal.position = Vector3(0, 0, -4.7) if gate_id == "trial" else EXIT
	exit_portal.visible = false
	exit_portal.active = false

func _stone(at: Vector3, size: Vector3) -> void:
	World.box(self, at, size, WALL, true).material_override = World.STONE_MATERIAL

func _add_shortcut(at: Vector3, destination: Vector3, title: String) -> void:
	var portal := World.PORTAL_SCENE.instantiate() as Node3D
	add_child(portal)
	portal.position = at
	portal.rotation.y = -PI / 2.0
	portal.scale = Vector3.ONE * 0.72
	portal.hide()
	portal.active = false
	var sign := World.label(portal, title, Vector3(0, 2.55, 0), 21, World.BLUE)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var area: Area3D = portal.get_node("EnterArea")
	area.collision_mask = 4
	area.body_entered.connect(func(_body: Node3D):
		if shortcut_open: shortcut_requested.emit(destination)
	)
	shortcuts.append(portal)

func can_advance(wave: int, player_z: float) -> bool:
	if wave < 0 or wave >= WAVE_DOORS.size():
		return false
	if wave <= entered_wave:
		return true
	var door_index: int = WAVE_DOORS[wave]
	if is_instance_valid(doors[door_index]) or player_z >= float(THRESHOLDS[door_index]) - 0.65:
		return false
	entered_wave = wave
	return true

func room_cleared(wave: int) -> void:
	if wave in [0, 1]:
		_open_door(wave + 1)

func visit(player_z: float) -> bool:
	if shortcut_open or is_instance_valid(doors[2]) or player_z >= THRESHOLDS[2] - 0.65:
		return false
	shortcut_open = true
	_open_door(3)
	for portal in shortcuts:
		portal.show()
		portal.active = true
	return true

func _open_door(index: int) -> void:
	var door := doors[index]
	if is_instance_valid(door):
		door.queue_free()
		doors[index] = null

func spawn_point(wave: int, slot: int, enemy_type: String = "") -> Vector3:
	if gate_kind == "nest" and wave == 0:
		if enemy_type == "spitter":
			return Vector3(-2.9, 0, -4.4)
		return Vector3(2.4 if slot % 2 == 0 else 0.7, 0, -3.7)
	var lanes := [-2.9, 1.6, -1.6, 2.9]
	return Vector3(lanes[slot % lanes.size()], 0, SPAWN_Z[wave])

func waypoint(from: Vector3, to: Vector3) -> Vector3:
	for index in range(THRESHOLDS.size()):
		var door_index := index if to.z < from.z else THRESHOLDS.size() - 1 - index
		var z: float = THRESHOLDS[door_index]
		if not is_instance_valid(doors[door_index]) and (from.z - z) * (to.z - z) < 0.0:
			return Vector3(0, 0, z + (-0.8 if to.z < from.z else 0.8))
	return Vector3.INF
