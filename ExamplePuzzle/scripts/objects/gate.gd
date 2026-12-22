class_name Gate
extends StaticBody3D
## The rules for a gate that opens and closes on the world clock.
##
## Looks: res://objects/gate.tscn. Its "open" animation plays when the gate
## opens and plays backwards when it closes. This script also blocks the way
## while closed and writes the "Countdown".

var level: Level
var period := 10.0
var open_from := 0.0
var open_to := 4.0

var _anim: AnimationPlayer
var _label: Label3D
var _shape: CollisionShape3D
var _open := false


func _ready() -> void:
	collision_layer = Level.LAYER_SIGHT
	var shape := BoxShape3D.new()
	shape.size = Vector3(Level.CELL, Level.WALL_H, Level.CELL)
	_shape = CollisionShape3D.new()
	_shape.shape = shape
	_shape.position.y = Level.WALL_H * 0.5
	add_child(_shape)

	var model := Look.spawn(self, "gate")
	_anim = Look.anim(model)
	_label = Look.part(model, "Countdown") as Label3D
	_open = is_open()
	if _open and _anim and _anim.has_animation("open"):
		_anim.play("open")
		_anim.seek(_anim.get_animation("open").length, true)


func is_open() -> bool:
	var t := fposmod(TimeFlow.time, period)
	return t >= open_from and t < open_to


func _physics_process(_delta: float) -> void:
	var open := is_open()
	if open != _open:
		_open = open
		if _anim and _anim.has_animation("open"):
			if open:
				_anim.play("open")
			else:
				_anim.play_backwards("open")

	# Never close on top of the player; wait until they step out.
	var d := level.player.global_position - global_position
	var player_inside := absf(d.x) < 1.4 and absf(d.z) < 1.4
	if open:
		_shape.disabled = true
	elif not player_inside:
		_shape.disabled = false

	if _label:
		var t := fposmod(TimeFlow.time, period)
		if open:
			_label.text = "%d" % ceili(open_to - t)
			_label.modulate = Color(0.6, 1.0, 0.6)
		else:
			_label.text = "%d" % ceili(fposmod(open_from - t, period))
			_label.modulate = Color(1.0, 0.7, 0.5)
