class_name Sprinkler
extends Hazard
## The rules for a lawn sprinkler on the world clock.
## Burst sprinklers soak a circle in timed bursts: rewind or fast-forward to
## catch them off. Sweep sprinklers turn one jet in a circle: stop time and
## walk around the frozen jet. (Frozen water still soaks you.)
##
## Looks and animations: res://objects/sprinkler_burst.tscn and
## sprinkler_sweep.tscn. This script plays their animations at world-clock
## speed, turns the sweep "Jet", switches the "Drops" particles and writes the
## "Countdown". If you resize the spray in a scene, change RADIUS / JET_LEN
## here to match.

const RADIUS := 3.0
const JET_LEN := 3.6
const JET_HALF_WIDTH := 0.5
const PLAYER_RADIUS := 0.3
const WARN := 1.2                  # seconds of warning before a burst

var sweep := false
var period := 8.0
var on_for := 3.0
var offset := 0.0
var turn_speed := 1.0              # radians per clock second
var phase := 0.0

var _anim: AnimationPlayer
var _drops: CPUParticles3D
var _jet: Node3D
var _nozzle: Node3D
var _label: Label3D


func _ready() -> void:
	kind = "sprinkler"
	var model := Look.spawn(self, "sprinkler_sweep" if sweep else "sprinkler_burst")
	_anim = Look.anim(model)
	_drops = Look.part(model, "Drops") as CPUParticles3D
	_jet = Look.part(model, "Jet") as Node3D
	_nozzle = Look.part(model, "Nozzle") as Node3D
	_label = Look.part(model, "Countdown") as Label3D
	if sweep:
		Look.play(_anim, "spray", 0.0)
	_process(0.0)


func is_on() -> bool:
	return fposmod(TimeFlow.time + offset, period) < on_for


func _angle() -> float:
	return TimeFlow.time * turn_speed + phase


func hits(pos: Vector3) -> bool:
	var d := pos - global_position
	d.y = 0.0
	if sweep:
		var a := _angle()
		var dir := Vector3(sin(a), 0.0, -cos(a))
		var along := d.dot(dir)
		if along < 0.0 or along > JET_LEN:
			return false
		return (d - dir * along).length() < JET_HALF_WIDTH + PLAYER_RADIUS
	return is_on() and d.length() < RADIUS - 0.2


func _process(_delta: float) -> void:
	var speed := Look.clock_speed()
	if _anim:
		_anim.speed_scale = speed
	# Droplets can't run backwards, so rewinding just plays them normally.
	if _drops:
		_drops.speed_scale = 0.0 if TimeFlow.mode == TimeFlow.Mode.STOP else maxf(1.0, speed)

	if sweep:
		if _jet:
			_jet.rotation.y = -_angle()
		if _nozzle:
			_nozzle.rotation.y = -_angle()
		return

	var t := fposmod(TimeFlow.time + offset, period)
	var on := t < on_for
	var until_on := period - t
	var warning := not on and until_on < WARN
	if _drops:
		_drops.emitting = on
	Look.play(_anim, "spray" if on else ("warning" if warning else "off"), 0.0)

	if _label:
		if on:
			_label.text = "%d" % ceili(on_for - t)
			_label.modulate = Color(0.55, 0.8, 1.0)
		else:
			_label.text = "%d" % ceili(until_on)
			_label.modulate = Color(1.0, 0.7, 0.5) if warning else Color(0.85, 0.9, 1.0)
