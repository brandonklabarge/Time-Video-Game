class_name BeeSwarm
extends Hazard
## The rules for a bee swarm flying back and forth on the world clock. Bees
## fly straight over hedges. Stopped bees still sting: freeze them, then walk
## around.
##
## Looks: res://objects/bee_swarm.tscn. Its "buzz" animation plays at
## world-clock speed, so the bees freeze and rewind along with everything else.

const HIT_RADIUS := 1.0

var points := PackedVector3Array()
var speed := 2.5

var _cum := PackedFloat32Array()
var _total := 0.0
var _anim: AnimationPlayer


func _ready() -> void:
	kind = "bees"
	_cum.append(0.0)
	for i in range(1, points.size()):
		_total += points[i - 1].distance_to(points[i])
		_cum.append(_total)
	_anim = Look.anim(Look.spawn(self, "bee_swarm"))
	Look.play(_anim, "buzz", 0.0)
	_process(0.0)


func hits(pos: Vector3) -> bool:
	var d := pos - global_position
	d.y = 0.0
	return d.length() < HIT_RADIUS


func _process(_delta: float) -> void:
	if _anim:
		_anim.speed_scale = Look.clock_speed()
	if _total > 0.0:
		var d := pingpong(TimeFlow.time * speed, _total)
		var i := 0
		while i < _cum.size() - 2 and _cum[i + 1] < d:
			i += 1
		var seg := _cum[i + 1] - _cum[i]
		var f := 0.0 if seg <= 0.0 else (d - _cum[i]) / seg
		position = points[i].lerp(points[i + 1], f)
	elif points.size() > 0:
		position = points[0]
