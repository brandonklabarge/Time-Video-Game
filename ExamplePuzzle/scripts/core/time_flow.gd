extends Node
## Autoload "TimeFlow": the world clock.
## Anything "on the timeline" (patrols, gates) reads TimeFlow.time, so
## stopping, rewinding or fast-forwarding it moves the whole world at once.

enum Mode { NORMAL, STOP, REWIND, FORWARD }

const REWIND_SCALE := -2.5
const FORWARD_SCALE := 3.0
const STOP_DRAIN := 0.22    # energy per second
const SCRUB_DRAIN := 0.20
const REGEN := 0.10
const RECOVER_AT := 0.25    # after running dry, powers return at this energy

var time := 0.0
var mode: Mode = Mode.NORMAL
var energy := 1.0
var can_stop := false
var can_scrub := false
var exhausted := false


func _ready() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("move_up", [KEY_W, KEY_UP])
	_add_action("move_down", [KEY_S, KEY_DOWN])
	_add_action("time_stop", [KEY_SPACE])
	_add_action("time_rewind", [KEY_Q])
	_add_action("time_forward", [KEY_E])
	_add_action("restart", [KEY_R])
	_add_action("new_garden", [KEY_N])
	_add_action("endless", [KEY_G])
	_add_action("plant", [KEY_F])


func reset() -> void:
	time = 0.0
	mode = Mode.NORMAL
	energy = 1.0
	can_stop = false
	can_scrub = false
	exhausted = false


func scale() -> float:
	match mode:
		Mode.STOP:
			return 0.0
		Mode.REWIND:
			return REWIND_SCALE
		Mode.FORWARD:
			return FORWARD_SCALE
	return 1.0


func _process(delta: float) -> void:
	var want := Mode.NORMAL
	if not exhausted:
		if can_stop and Input.is_action_pressed("time_stop"):
			want = Mode.STOP
		elif can_scrub and Input.is_action_pressed("time_rewind"):
			want = Mode.REWIND
		elif can_scrub and Input.is_action_pressed("time_forward"):
			want = Mode.FORWARD
	mode = want

	if mode == Mode.NORMAL:
		energy = minf(1.0, energy + REGEN * delta)
		if energy >= RECOVER_AT:
			exhausted = false
	else:
		var drain := STOP_DRAIN if mode == Mode.STOP else SCRUB_DRAIN
		energy = maxf(0.0, energy - drain * delta)
		if energy <= 0.0:
			exhausted = true

	time += delta * scale()


func _add_action(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for key: Key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)
