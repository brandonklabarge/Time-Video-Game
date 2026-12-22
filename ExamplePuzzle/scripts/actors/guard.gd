class_name Guard
extends Node3D
## A gardener. While patrolling, its position is a pure function of the world
## clock, so rewinding time walks it backwards. Once it spots Tick (or Tick's
## echo) it steps "off the timeline" and chases in real time; only stopped
## time holds it.

signal caught

enum State { PATROL, CHASE, RETURN }

const VIEW_RANGE := 9.0
const VIEW_HALF_ANGLE := 0.85      # radians, about 49 degrees
const REVEAL_DIST := 3.0           # grass and bushes stop hiding you this close
const BUMP_DIST := 1.3             # walking into a gardener always alerts it
const CATCH_DIST := 1.0
const NOTICE_NEAR := 2.2           # suspicion/second up close (~0.45 s to spot)
const NOTICE_FAR := 0.7            # at the edge of view (~1.4 s)
const FORGET_RATE := 0.4
const CHASE_SPEED := 4.4           # slower than the player, so you can escape
const RETURN_SPEED := 5.0
const LOSE_TIME := 3.0             # seconds without sight before giving up
const HEAR_RADIUS := 8.0           # crunchy leaves are heard this far away
const LOOK_TIME := 1.8             # seconds spent looking towards a noise
const CONE_RAYS := 16
const EYE := Vector3(0.0, 1.0, 0.0)
const CONE_LIFT := Vector3(0.0, 0.08, 0.0)

var level: Level
var speed := 3.0
var state := State.PATROL
var suspicion := 0.0
var chasing_echo := false          # true while chasing Tick's echo, not Tick

var _pts := PackedVector3Array()
var _cum := PackedFloat32Array()
var _total := 0.0
var _lost := 0.0
var _last_seen := Vector3.ZERO
var _look_at := Vector3.ZERO
var _look_time := 0.0
var _path: Array[Vector2i] = []
var _repath := 0.0
var _anim: AnimationPlayer
var _cone := ImmediateMesh.new()
var _cone_mat: StandardMaterial3D
var _mark: Label3D


func set_route(points: PackedVector3Array) -> void:
	_pts = points
	_cum.clear()
	_cum.append(0.0)
	_total = 0.0
	for i in range(1, points.size()):
		_total += points[i - 1].distance_to(points[i])
		_cum.append(_total)


func _ready() -> void:
	# Looks and animations: res://objects/gardener.tscn (faces -Z).
	_anim = Look.anim(Look.spawn(self, "gardener"))

	_cone_mat = StandardMaterial3D.new()
	_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cone := MeshInstance3D.new()
	cone.mesh = _cone
	cone.material_override = _cone_mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cone)

	_mark = Label3D.new()
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.font_size = 110
	_mark.outline_size = 20
	_mark.no_depth_test = true
	_mark.position.y = 2.7
	add_child(_mark)

	reset()


func reset() -> void:
	state = State.PATROL
	suspicion = 0.0
	chasing_echo = false
	_look_time = 0.0
	_path.clear()
	var s := _sample(TimeFlow.time)
	global_position = s[0]
	rotation.y = _yaw(s[1])
	_refresh_look()


## Called when something crunches through leaves nearby.
func hear(pos: Vector3) -> void:
	if state != State.PATROL or _flat_dist(pos) > HEAR_RADIUS:
		return
	_look_at = pos
	_look_time = LOOK_TIME
	suspicion = maxf(suspicion, 0.15)


func _physics_process(delta: float) -> void:
	# Stopped time holds every gardener, chasing or not.
	if TimeFlow.mode == TimeFlow.Mode.STOP:
		return

	var player := level.player
	var p_pos := player.global_position
	var p_dist := _flat_dist(p_pos)
	var p_ok := player.grace <= 0.0
	var sees_p := p_ok and _can_see(p_pos, player.hidden, p_dist)

	var echo := level.echo
	var e_live := echo != null and is_instance_valid(echo) and echo.active
	var e_pos := echo.global_position if e_live else Vector3.ZERO
	var e_dist := _flat_dist(e_pos) if e_live else INF
	var sees_e := e_live and _can_see(e_pos, echo.hidden, e_dist)

	match state:
		State.PATROL:
			var s := _sample(TimeFlow.time)
			global_position = s[0]
			var seen_pos := p_pos if sees_p else e_pos
			if (sees_p or sees_e) and suspicion > 0.2:
				_face_towards(seen_pos, delta)   # "Hm? What was that?"
			elif _look_time > 0.0:
				_look_time -= delta
				_face_towards(_look_at, delta)
			else:
				_face(s[1], delta * absf(TimeFlow.scale()))
			_watch(delta, player, sees_p, p_pos, p_dist, echo, sees_e, e_pos, e_dist)
		State.CHASE:
			if chasing_echo and sees_p:
				chasing_echo = false            # wait, that's the real one!
			elif chasing_echo and not e_live:
				_give_up()
				_refresh_look()
				return
			var sees := sees_e if chasing_echo else sees_p
			if sees:
				_lost = 0.0
				_last_seen = e_pos if chasing_echo else p_pos
			else:
				_lost += delta
			if not chasing_echo and p_dist < CATCH_DIST and p_ok and player.hidden != Level.Hide.FULL:
				caught.emit()
			elif chasing_echo and e_dist < CATCH_DIST:
				echo.pop()
				_give_up()
			elif _lost > LOSE_TIME:
				_give_up()
			else:
				_travel(_last_seen, CHASE_SPEED, delta)
		State.RETURN:
			var home: Vector3 = _sample(TimeFlow.time)[0]
			if global_position.distance_to(home) < 0.6:
				state = State.PATROL
			else:
				_travel(home, RETURN_SPEED, delta)
			_watch(delta, player, sees_p, p_pos, p_dist, echo, sees_e, e_pos, e_dist)

	_refresh_look()
	_update_cone()


func _watch(delta: float, player: Player, sees_p: bool, p_pos: Vector3, p_dist: float,
		echo: Echo, sees_e: bool, e_pos: Vector3, e_dist: float) -> void:
	var bump_p := p_dist < BUMP_DIST and player.grace <= 0.0 and player.hidden != Level.Hide.FULL
	var bump_e := e_dist < BUMP_DIST and echo != null and echo.hidden != Level.Hide.FULL
	# Tick takes priority over the echo.
	var on_echo := not (bump_p or sees_p) and (bump_e or sees_e)
	var dist := e_dist if on_echo else p_dist
	if bump_p or bump_e:
		suspicion = 1.0
	elif sees_p or sees_e:
		suspicion += delta * lerpf(NOTICE_NEAR, NOTICE_FAR, clampf(dist / VIEW_RANGE, 0.0, 1.0))
	else:
		suspicion = maxf(0.0, suspicion - FORGET_RATE * delta)
	if suspicion >= 1.0:
		state = State.CHASE
		if _anim and _anim.has_animation("alert"):
			_anim.speed_scale = 1.0
			_anim.play("alert", 0.05)
		chasing_echo = on_echo
		_lost = 0.0
		_last_seen = e_pos if on_echo else p_pos
		_repath = 0.0


## Pick the animation for what the gardener is doing. Patrolling happens on the
## world clock, so the walk plays at clock speed: backwards while rewinding.
func _process(_delta: float) -> void:
	if not _anim:
		return
	if TimeFlow.mode == TimeFlow.Mode.STOP:
		_anim.speed_scale = 0.0
		return
	if _anim.current_animation == "alert":
		_anim.speed_scale = 1.0
		return
	match state:
		State.PATROL:
			if _total > 0.0:
				Look.play(_anim, "walk")
				_anim.speed_scale = Look.clock_speed()
			else:
				Look.play(_anim, "idle")
				_anim.speed_scale = 1.0
		State.CHASE:
			Look.play(_anim, "search" if _lost > 0.8 else "run")
			_anim.speed_scale = 1.0
		State.RETURN:
			Look.play(_anim, "walk")
			_anim.speed_scale = 1.0


func _give_up() -> void:
	state = State.RETURN
	suspicion = 0.0
	chasing_echo = false
	_repath = 0.0


func _can_see(pos: Vector3, hidden: int, dist: float) -> bool:
	if dist > VIEW_RANGE or hidden == Level.Hide.FULL:
		return false
	if hidden == Level.Hide.PARTIAL and dist > REVEAL_DIST:
		return false
	var to := pos - global_position
	to.y = 0.0
	var fwd := -global_transform.basis.z
	if dist > 0.01 and fwd.angle_to(to) > VIEW_HALF_ANGLE:
		return false
	var query := PhysicsRayQueryParameters3D.create(
			global_position + EYE, pos + EYE, Level.LAYER_SIGHT)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _flat_dist(pos: Vector3) -> float:
	return Vector2(pos.x - global_position.x, pos.z - global_position.z).length()


## Position and travel direction on the patrol loop at world time t.
func _sample(t: float) -> Array:
	if _pts.size() < 2 or _total <= 0.0:
		return [_pts[0] if _pts.size() > 0 else Vector3.ZERO, Vector3.FORWARD]
	var d := fposmod(t * speed, _total)
	var i := 0
	while i < _cum.size() - 2 and _cum[i + 1] < d:
		i += 1
	var seg := _cum[i + 1] - _cum[i]
	var f := 0.0 if seg <= 0.0 else (d - _cum[i]) / seg
	return [_pts[i].lerp(_pts[i + 1], f), (_pts[i + 1] - _pts[i]).normalized()]


## Walk towards goal along the level grid (used off the timeline).
func _travel(goal: Vector3, spd: float, delta: float) -> void:
	var my_cell := level.world_to_cell(global_position)
	var goal_cell := level.world_to_cell(goal)
	_repath -= delta
	if _repath <= 0.0:
		_repath = 0.3
		_path = level.astar.get_id_path(my_cell, goal_cell, true)
		if not _path.is_empty():
			_path.remove_at(0)   # drop the cell we are standing in

	var target := global_position
	var target_is_cell := false
	if _path.is_empty():
		if my_cell == goal_cell:
			target = goal
	elif _path.size() == 1 and _path[0] == goal_cell:
		target = goal
	else:
		target = level.cell_to_world(_path[0])
		target_is_cell = true

	var to := target - global_position
	to.y = 0.0
	var step := spd * delta
	if to.length() <= step:
		global_position = Vector3(target.x, global_position.y, target.z)
		if target_is_cell:
			_path.remove_at(0)
	else:
		global_position += to.normalized() * step
		_face(to.normalized(), delta)


func _yaw(dir: Vector3) -> float:
	return atan2(-dir.x, -dir.z)


func _face(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, _yaw(dir), minf(1.0, 9.0 * delta))


func _face_towards(pos: Vector3, delta: float) -> void:
	var to := pos - global_position
	to.y = 0.0
	_face(to.normalized(), delta)


func _refresh_look() -> void:
	match state:
		State.PATROL:
			_cone_mat.albedo_color = Color(1.0, 0.95, 0.6, 0.24).lerp(
					Color(1.0, 0.5, 0.1, 0.45), clampf(suspicion, 0.0, 1.0))
			_mark.text = "?" if suspicion > 0.1 else ""
			_mark.modulate = Color(1.0, 0.8, 0.3)
		State.CHASE:
			_cone_mat.albedo_color = Color(1.0, 0.2, 0.15, 0.45)
			_mark.text = "!?" if chasing_echo else "!"
			_mark.modulate = Color(0.7, 0.6, 1.0) if chasing_echo else Color(1.0, 0.3, 0.25)
		State.RETURN:
			_cone_mat.albedo_color = Color(0.7, 0.8, 1.0, 0.2)
			_mark.text = "..."
			_mark.modulate = Color(0.8, 0.85, 1.0)


## Rebuild the vision cone so it stops at hedges, trees and closed gates.
func _update_cone() -> void:
	var space := get_world_3d().direct_space_state
	var origin := global_position + EYE
	var b := global_transform.basis
	_cone.clear_surfaces()
	_cone.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev := Vector3.ZERO
	for i in CONE_RAYS + 1:
		var a := lerpf(-VIEW_HALF_ANGLE, VIEW_HALF_ANGLE, float(i) / CONE_RAYS)
		var local := Vector3(sin(a), 0.0, -cos(a))
		var length := VIEW_RANGE
		var query := PhysicsRayQueryParameters3D.create(
				origin, origin + b * local * VIEW_RANGE, Level.LAYER_SIGHT)
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			length = origin.distance_to(hit["position"])
		var p := local * length + CONE_LIFT
		if i > 0:
			_cone.surface_add_vertex(CONE_LIFT)
			_cone.surface_add_vertex(prev)
			_cone.surface_add_vertex(p)
		prev = p
	_cone.surface_end()
