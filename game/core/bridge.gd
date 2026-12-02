extends Node
## The door to the Android app (Kotlin `CourierBridge`, a GodotPlugin named "Courier").
## Kotlin queues commands and touch inputs; Godot polls them once per frame (one JNI call) and reports events back.
## On a desktop (editor, tests) it fakes the app: keyboard → inputs, command-line args → commands.

signal command(name: String, data: Dictionary)

var native: Object = null
var boot := {}                 # from the app: quality, debug flags, volumes, ...
var debug_tools := true
var _inputs: Array = []

func _ready() -> void:
	process_priority = -100
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Engine.has_singleton("Courier"):
		native = Engine.get_singleton("Courier")
		var parsed: Variant = JSON.parse_string(str(native.call("hello")))
		if parsed is Dictionary:
			boot = parsed
		debug_tools = bool(boot.get("debug_tools", false))
	else:
		boot = {quality = 2, debug_tools = true, music = 0.8, sfx = 1.0}

func is_native() -> bool:
	return native != null

func _process(_dt: float) -> void:
	if native == null:
		return
	var s := str(native.call("poll"))
	if s.is_empty():
		return
	for line in s.split("\n", false):
		_dispatch(line)

func _dispatch(line: String) -> void:
	var bar := line.find("|")
	var name := line if bar < 0 else line.substr(0, bar)
	var payload := "" if bar < 0 else line.substr(bar + 1)
	if name == "in":
		_inputs.append(payload)
		return
	var data := {}
	if not payload.is_empty():
		var parsed: Variant = JSON.parse_string(payload)
		if parsed is Dictionary:
			data = parsed
	command.emit(name, data)

## Inputs since the last call: L R U D (lane left/right, jump, roll), T (double tap), P (pause).
func take_inputs() -> Array:
	var out := _inputs
	_inputs = []
	return out

func push_input(key: String) -> void:
	_inputs.append(key)

func send(type: String, data := {}) -> void:
	if native != null:
		native.call("event", type, JSON.stringify(data))
	elif type != "perf":
		print("[bridge] ", type, " ", data)

func haptic(kind: String) -> void:
	if native != null:
		native.call("haptic", kind)

func _unhandled_input(e: InputEvent) -> void:
	if native != null:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_LEFT, KEY_A:
				_inputs.append("L")
			KEY_RIGHT, KEY_D:
				_inputs.append("R")
			KEY_UP, KEY_W:
				_inputs.append("U")
			KEY_DOWN, KEY_S:
				_inputs.append("D")
			KEY_SPACE:
				_inputs.append("T")
			KEY_P, KEY_ESCAPE:
				_inputs.append("P")
