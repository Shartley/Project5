class_name RoomWalls
extends Node
## The walls of the player's real room, from Meta's scene data (Space Setup) through the OpenXR
## vendors plugin. Used only when the plugin's OpenXRFbSceneManager class exists and the session
## is XR; otherwise (and with no scanned walls) the gate falls back to 2 m ahead. Every call into
## the plugin goes through ClassDB / has_method / has_signal, so nothing here breaks where it is
## absent. Anchors arrive asynchronously, so walls() is simply empty until they do.

const MANAGER_CLASS := "OpenXRFbSceneManager"
const WALL_LABEL := "WALL_FACE"

var _manager: Node
var _anchors: Array = []  # [{node: Node3D, entity: Object}]


static func available() -> bool:
	var xr := XRServer.primary_interface
	if xr == null or not xr.is_initialized() or xr.get_name() != "OpenXR":
		return false  # no running OpenXR session: the scene extension cannot be in use
	return ClassDB.class_exists(MANAGER_CLASS) and ClassDB.can_instantiate(MANAGER_CLASS)


## Adds the scene manager under the XR origin and asks for the anchors already captured.
## Returns false when it could not start.
func start(origin: Node3D) -> bool:
	if _manager != null or not available() or not is_instance_valid(origin):
		return _manager != null
	_manager = ClassDB.instantiate(MANAGER_CLASS) as Node
	if _manager == null:
		return false
	# Each anchor is a bare Node3D; the plugin positions it on the entity.
	var scene := PackedScene.new()
	var root := Node3D.new()
	root.name = "SceneAnchor"
	scene.pack(root)
	root.free()
	if "default_scene" in _manager:
		_manager.set("default_scene", scene)
	if "auto_create" in _manager:
		_manager.set("auto_create", false)
	if _manager.has_signal("openxr_fb_scene_anchor_created"):
		_manager.connect("openxr_fb_scene_anchor_created", _on_anchor)
	if _manager.has_signal("openxr_fb_scene_anchor_removed"):
		_manager.connect("openxr_fb_scene_anchor_removed", _on_removed)
	origin.add_child(_manager)
	if _manager.has_method("create_scene_anchors"):
		_manager.call("create_scene_anchors")
	return true


func _on_anchor(node: Node3D, entity: Object) -> void:
	if not (node is Node3D) or entity == null or not entity.has_method("get_semantic_labels"):
		return
	if WALL_LABEL in entity.call("get_semantic_labels"):
		_anchors.append({"node": node, "entity": entity})


func _on_removed(node: Node3D, _entity: Object) -> void:
	for i in range(_anchors.size() - 1, -1, -1):
		if _anchors[i]["node"] == node:
			_anchors.remove_at(i)


## The walls as GatePlacer wants them, in world space.
func walls() -> Array:
	var out: Array = []
	for a in _anchors:
		var node: Node3D = a["node"]
		if not is_instance_valid(node) or not node.is_inside_tree():
			continue
		var xf := node.global_transform
		var centre := Vector3.ZERO
		var half := 0.0
		var entity: Object = a["entity"]
		if entity != null and entity.has_method("get_bounding_box_2d"):
			var box: Rect2 = entity.call("get_bounding_box_2d")
			var c := box.get_center()
			centre = Vector3(c.x, c.y, 0.0)
			half = box.size.x / 2.0
		var wall := {"position": xf * centre, "normal": xf.basis.z}
		if half > 0.0:
			wall["half_width"] = half
		out.append(wall)
	return out
