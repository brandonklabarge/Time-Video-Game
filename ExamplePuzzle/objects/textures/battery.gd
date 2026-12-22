extends Area3D

@export var refill := 0.5  # 0.5 = half the bar


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	rotate_y(2.0 * delta)  # slow spin


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	TimeFlow.energy = minf(TimeFlow.energy + refill, 1.0)
	queue_free()
