class_name Echo
extends Node3D
## Tick's past self. When you rewind, your recent steps become an echo that
## replays them on the world clock: it walks backwards while you rewind and
## forwards again afterwards. Gardeners see it as Tick and chase it, and a
## caught echo fizzles out. It's a decoy made of time.

const MODEL_PATH := "res://player/tick_model.tscn"
const CLOCK_LOOP := 48.0

var level: Level
var samples: Array = []        # [clock time: float, position: Vector3], oldest first
var active := false            # visible on the timeline right now
var moving := false
var hidden: int = Level.Hide.NONE

var _visual: Node3D
var _tree: AnimationTree


func _ready() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var scene := load(MODEL_PATH) as PackedScene
	if scene:
		var model := scene.instantiate()
		_visual.add_child(model)
		var ghost := StandardMaterial3D.new()
		ghost.albedo_color = Color(0.6, 0.8, 1.0, 0.45)
		ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ghost.emission_enabled = true
		ghost.emission = Color(0.3, 0.45, 0.8)
		for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			m.material_override = ghost
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tree = model.get_node_or_null("AnimationTree") as AnimationTree
		if _tree:
			_tree.active = true
			_tree.set("parameters/apply_hide/blend_amount", 1.0)
			_tree.set("parameters/apply_clock/blend_amount", 1.0)
	visible = false
	if not samples.is_empty():
		global_position = samples[samples.size() - 1][1]


func set_hat(node_name: String) -> void:
	Player.apply_hat(_visual, node_name)


func pop() -> void:
	level.clear_echo(self, true)


func _process(_delta: float) -> void:
	var t := TimeFlow.time
	var first: float = samples[0][0]
	var last: float = samples[samples.size() - 1][0]
	if t > last + 0.4:
		level.clear_echo(self)
		return
	active = t >= first and t <= last
	visible = active
	if not active:
		moving = false
		return

	var i := _find(t)
	var j := mini(i + 1, samples.size() - 1)
	var ta: float = samples[i][0]
	var tb: float = samples[j][0]
	var f := 0.0 if tb <= ta else (t - ta) / (tb - ta)
	var pos: Vector3 = (samples[i][1] as Vector3).lerp(samples[j][1], f)

	var step := pos - global_position
	step.y = 0.0
	moving = step.length() > 0.003
	if moving:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(step.x, step.z), 0.3)
	global_position = pos
	hidden = level.hide.get(level.world_to_cell(pos), Level.Hide.NONE)

	if _tree:
		_tree.set("parameters/move/conditions/moving", moving)
		_tree.set("parameters/move/conditions/stopped", not moving)
		_tree.set("parameters/hide/blend_position", float(hidden))
		_tree.set("parameters/clock_seek/seek_request", fposmod(t, CLOCK_LOOP))


## Index of the last sample at or before clock time t.
func _find(t: float) -> int:
	var lo := 0
	var hi := samples.size() - 1
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if float(samples[mid][0]) <= t:
			lo = mid
		else:
			hi = mid - 1
	return lo
