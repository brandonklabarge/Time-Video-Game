class_name Sapling
extends Node3D
## The rules for a sapling that grows into a tree when the world clock
## reaches grow_at, and shrinks back if time is rewound. A grown tree blocks
## walking and sight. Fast-forward to grow it early (to block a gardener's
## view); rewind to clear it out of the way again.
##
## Looks: res://objects/sapling.tscn. Its "grow" animation (start = sapling,
## end = full tree) is held at the point matching the world clock.

const GROW_ANIM := 1.5    # clock seconds the visible growing takes

var level: Level
var grow_at := 10.0

var _anim: AnimationPlayer
var _label: Label3D
var _shape: CollisionShape3D


func _ready() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Level.LAYER_SIGHT
	body.collision_mask = 0
	add_child(body)
	var box := BoxShape3D.new()
	box.size = Vector3(Level.CELL * 0.6, Level.WALL_H, Level.CELL * 0.6)
	_shape = CollisionShape3D.new()
	_shape.shape = box
	_shape.position.y = Level.WALL_H * 0.5
	_shape.disabled = true
	body.add_child(_shape)

	var model := Look.spawn(self, "sapling")
	_anim = Look.anim(model)
	_label = Look.part(model, "Countdown") as Label3D
	_physics_process(0.0)


func is_grown() -> bool:
	return TimeFlow.time >= grow_at


func _physics_process(_delta: float) -> void:
	var t := TimeFlow.time
	Look.seek(_anim, "grow", (t - (grow_at - GROW_ANIM)) / GROW_ANIM)

	# Never grow on top of the player; wait until they step out.
	var grown := is_grown()
	var inside := false
	if level.player:   # not built yet during level setup
		var d := level.player.global_position - global_position
		inside = absf(d.x) < 1.0 and absf(d.z) < 1.0
	if not grown:
		_shape.disabled = true
	elif not inside:
		_shape.disabled = false

	if _label:
		_label.visible = not grown
		_label.text = "%d" % ceili(grow_at - t)
