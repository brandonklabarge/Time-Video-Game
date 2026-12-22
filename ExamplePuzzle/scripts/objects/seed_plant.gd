class_name SeedPlant
extends Node3D
## The rules for a seed Tick planted. It grows on the world clock into a bush
## you can hide in. Rewind to before it was planted and the seed pops back into
## your pocket.
##
## Looks: res://objects/seed_bush.tscn. Its "grow" animation is held at the
## point matching the world clock.

const GROW_TIME := 6.0    # clock seconds from seed to full bush

var level: Level
var cell := Vector2i.ZERO
var planted_at := 0.0

var _anim: AnimationPlayer
var _grown := false


func _ready() -> void:
	_anim = Look.anim(Look.spawn(self, "seed_bush"))
	_process(0.0)


func _process(_delta: float) -> void:
	var age := TimeFlow.time - planted_at
	if age < 0.0:
		level.unplant(self)
		return
	var g := clampf(age / GROW_TIME, 0.0, 1.0)
	Look.seek(_anim, "grow", g)
	var grown := g >= 1.0
	if grown != _grown:
		_grown = grown
		if grown:
			level.hide[cell] = Level.Hide.PARTIAL
		else:
			level.hide.erase(cell)
