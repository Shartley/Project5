class_name HandRender
extends Node3D
## Draws a tracked hand for VR: a glowing System Blue sphere on each of the 26 joints and a capsule-like
## bone between joints. Unshaded, two MultiMeshes per hand. Fed HandInput joint positions (origin space).

const BONES := [[1, 2], [2, 3], [3, 4], [4, 5], [1, 6], [6, 7], [7, 8], [8, 9], [9, 10], [1, 11], [11, 12], [12, 13], [13, 14], [14, 15],
	[1, 16], [16, 17], [17, 18], [18, 19], [19, 20], [1, 21], [21, 22], [22, 23], [23, 24], [24, 25]]
const JOINT_RADIUS := 0.007
const BONE_RADIUS := 0.0045
const BLUE := Color("2FB6FF")

var joints: MultiMeshInstance3D
var bones: MultiMeshInstance3D


func _init() -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = BLUE
	var sphere := SphereMesh.new()
	sphere.radius = JOINT_RADIUS
	sphere.height = JOINT_RADIUS * 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	sphere.material = material
	joints = _instances(sphere, HandInput.JOINT_COUNT)
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = BONE_RADIUS
	cylinder.bottom_radius = BONE_RADIUS
	cylinder.height = 1.0
	cylinder.radial_segments = 6
	cylinder.rings = 1
	cylinder.material = material
	bones = _instances(cylinder, BONES.size())
	visible = false


func _instances(mesh: Mesh, count: int) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	add_child(node)
	return node


## Places every joint sphere and bone. The node itself must be at the origin of the XR origin's space.
func show_hand(pos: PackedVector3Array) -> void:
	visible = true
	for i in range(HandInput.JOINT_COUNT):
		joints.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos[i]))
	for b in range(BONES.size()):
		var a: Vector3 = pos[BONES[b][0]]
		var c: Vector3 = pos[BONES[b][1]]
		var length := a.distance_to(c)
		var up := (c - a) / maxf(length, 0.0001)
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
		var basis := Basis(up.cross(side), up, side).scaled_local(Vector3(1, length, 1))
		bones.multimesh.set_instance_transform(b, Transform3D(basis, (a + c) * 0.5))


func hide_hand() -> void:
	visible = false
