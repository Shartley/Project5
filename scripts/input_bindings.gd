extends RefCounted

static func install() -> void:
	var keys := {"move_forward": KEY_W, "move_back": KEY_S, "move_left": KEY_A, "move_right": KEY_D, "sprint": KEY_SHIFT, "dash": KEY_SPACE, "interact": KEY_E, "extract_shadow": KEY_F, "shadow_select": KEY_Q, "shadow_summon": KEY_G, "shadow_attack": KEY_Z, "shadow_regroup": KEY_X, "shadow_hold": KEY_C, "stats": KEY_TAB, "pause_game": KEY_ESCAPE, "test_panel": KEY_F1, "squat": KEY_SPACE, "punch_left": KEY_J, "punch_right": KEY_K, "health_potion": KEY_1, "mana_potion": KEY_2, "tonic_potion": KEY_3}
	for action: String in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var event := InputEventKey.new()
			event.physical_keycode = keys[action]
			InputMap.action_add_event(action, event)
	for action: String in {"attack": MOUSE_BUTTON_LEFT, "block": MOUSE_BUTTON_RIGHT}:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT if action == "attack" else MOUSE_BUTTON_RIGHT
			InputMap.action_add_event(action, event)
	# Trackpads can't hold a right click while moving: R blocks too (F extracts shadows).
	var block_key := InputEventKey.new()
	block_key.physical_keycode = KEY_R
	if not InputMap.action_has_event("block", block_key):
		InputMap.action_add_event("block", block_key)
