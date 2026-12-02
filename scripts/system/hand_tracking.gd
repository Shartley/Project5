class_name HandTracking
extends RefCounted
## Reads the Meta hand trackers ("/user/hand_tracker/left" and "/right") into HandInput's joint data,
## in the XR origin's space. An untracked hand is {}.

const TRACKERS := {"left": &"/user/hand_tracker/left", "right": &"/user/hand_tracker/right"}


static func read(side: String) -> Dictionary:
	var tracker := XRServer.get_tracker(TRACKERS[side]) as XRHandTracker
	if tracker == null or not tracker.has_tracking_data:
		return {}
	var pos := PackedVector3Array()
	pos.resize(HandInput.JOINT_COUNT)
	for i in range(HandInput.JOINT_COUNT):
		pos[i] = tracker.get_hand_joint_transform(i).origin
	return {"pos": pos, "palm": tracker.get_hand_joint_transform(HandInput.PALM).basis}
