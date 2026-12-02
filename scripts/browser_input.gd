extends Node
## Browser Escape releases pointer lock before Godot can always see the key.
signal pause_requested
var document: JavaScriptObject
var lock_callback: JavaScriptObject
var visibility_callback: JavaScriptObject

func _ready() -> void:
	if not OS.has_feature("web"):
		return
	document = JavaScriptBridge.get_interface("document")
	lock_callback = JavaScriptBridge.create_callback(_pointer_lock_changed)
	visibility_callback = JavaScriptBridge.create_callback(_visibility_changed)
	document.addEventListener("pointerlockchange", lock_callback)
	document.addEventListener("visibilitychange", visibility_callback)
	# Browsers only grant pointer lock inside a click or key press, and refuse it for a moment after
	# Esc. Godot asks once, outside any press, and gives up; so the page asks again on the next press.
	JavaScriptBridge.eval("""(function(){var c=document.getElementById('canvas');if(!c||c.__lockHook)return;c.__lockHook=true;
var f=function(){if(window.__wantLock&&document.pointerLockElement!==c){try{var p=c.requestPointerLock();if(p&&p.catch)p.catch(function(){});}catch(e){}}};
c.addEventListener('mousedown',f);c.addEventListener('keydown',f);})();""", true)

## True while play wants the mouse captured (no menu or System window to click).
func set_want_lock(on: bool) -> void:
	if document != null:
		JavaScriptBridge.eval("window.__wantLock=%s;" % ("true" if on else "false"), true)

func _pointer_lock_changed(_args: Array) -> void:
	if document.pointerLockElement == null:
		pause_requested.emit()

func _visibility_changed(_args: Array) -> void:
	if document.hidden:
		pause_requested.emit()

func _exit_tree() -> void:
	if document != null:
		document.removeEventListener("pointerlockchange", lock_callback)
		document.removeEventListener("visibilitychange", visibility_callback)
