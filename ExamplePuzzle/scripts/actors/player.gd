class_name Player
extends CharacterBody3D
## Tick, a small clock-sprite. Moves freely in real time, whatever the world
## clock is doing.
##
## The look and all animation live in res://player/tick_model.tscn. Its
## AnimationTree does the work; this script only feeds it parameters:
##   parameters/move/conditions/moving + stopped   walking or not
##   parameters/hide/blend_position                0 seen, 1 grass/bush, 2 hay
##   parameters/clock_seek/seek_request            world clock time (hands)
##   parameters/hurt/request                       fired when sent back
## Edit the tree in Godot's AnimationTree panel.

const SPEED := 5.5
const MODEL_PATH := "res://player/tick_model.tscn"
const TURN_SPEED := 12.0
const HIDE_BLEND_SPEED := 4.0
const CLOCK_LOOP := 48.0           # length of the "clock" animation

var level: Level
var hidden: int = Level.Hide.NONE
var grace := 0.0                   # seconds of "just reset" invisibility
var hat := ""                      # node name under HatMount, "" for none

var _visual: Node3D
var _tree: AnimationTree
var _hide_blend := 0.0
var _noise: Label3D
var _noise_time := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = Level.LAYER_SIGHT | Level.LAYER_LOW
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING

	_visual = Node3D.new()
	add_child(_visual)
	var scene := load(MODEL_PATH) as PackedScene
	if scene:
		var model := scene.instantiate()
		_visual.add_child(model)
		_tree = model.get_node_or_null("AnimationTree") as AnimationTree
		if _tree:
			_tree.active = true
			_tree.set("parameters/apply_hide/blend_amount", 1.0)
			_tree.set("parameters/apply_clock/blend_amount", 1.0)
		else:
			push_warning("%s has no AnimationTree; Tick won't animate." % MODEL_PATH)
	else:
		push_warning("Couldn't load %s, using a plain capsule." % MODEL_PATH)
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.38
		capsule.height = 1.25
		capsule.material = Level.make_mat(Color(1.0, 0.78, 0.32))
		var mesh := MeshInstance3D.new()
		mesh.mesh = capsule
		mesh.position.y = 0.62
		_visual.add_child(mesh)

	_noise = Label3D.new()
	_noise.text = "crunch!"
	_noise.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_noise.font_size = 48
	_noise.outline_size = 10
	_noise.modulate = Color(1.0, 0.75, 0.4)
	_noise.no_depth_test = true
	_noise.visible = false
	add_child(_noise)

	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.25
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.62
	add_child(col)


func _physics_process(delta: float) -> void:
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = Vector3(v.x, 0.0, v.y) * SPEED
	move_and_slide()
	position.y = 0.0

	var moving := v.length_squared() > 0.01
	if moving:   # the model faces +Z, so turn it towards where we're going
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(v.x, v.y), minf(1.0, TURN_SPEED * delta))

	grace = maxf(0.0, grace - delta)
	hidden = level.hide.get(level.world_to_cell(global_position), Level.Hide.NONE)
	_hide_blend = move_toward(_hide_blend, float(hidden), HIDE_BLEND_SPEED * delta)

	if _tree:
		_tree.set("parameters/move/conditions/moving", moving)
		_tree.set("parameters/move/conditions/stopped", not moving)
		_tree.set("parameters/hide/blend_position", _hide_blend)


func set_hat(node_name: String) -> void:
	hat = node_name
	apply_hat(_visual, node_name)


## Show only the named hat under the model's HatMount node.
static func apply_hat(model_root: Node, node_name: String) -> void:
	var mount := model_root.find_child("HatMount", true, false)
	if not mount:
		return
	for h in mount.get_children():
		if h is Node3D:
			(h as Node3D).visible = h.name == node_name


func play_hurt() -> void:
	if _tree:
		_tree.set("parameters/hurt/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func show_noise() -> void:
	_noise_time = 0.45


func _process(delta: float) -> void:
	_noise_time = maxf(0.0, _noise_time - delta)
	_noise.visible = _noise_time > 0.0
	_noise.position.y = 1.7 + (0.45 - _noise_time) * 1.2
	if _tree:   # the clock hands follow the world clock, even backwards
		_tree.set("parameters/clock_seek/seek_request", fposmod(TimeFlow.time, CLOCK_LOOP))
