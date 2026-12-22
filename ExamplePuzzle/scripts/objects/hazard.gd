class_name Hazard
extends Node3D
## Base for environmental dangers. Touching one sends Tick back to the last
## checkpoint, the same gentle reset as being caught.

var kind := "hazard"


func hits(_pos: Vector3) -> bool:
	return false
