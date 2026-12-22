class_name Level
extends Node3D
## Builds a playable level out of a text map (see the legend in levels.gd).
##
## Two kinds of things get built:
##  - Scenery (lawn, hedges, trees, ponds, fences, grass, bushes, hay, flowers,
##    leaves) is drawn in three fast batches (MultiMeshes). Its colours, sizes
##    and amounts come from the Garden Style file res://garden/garden_style.tres.
##  - Characters and objects (gardeners, sprinklers, bees, gates, saplings,
##    pickups, markers, the bell tower) are scenes from res://objects/, which
##    you can open and edit in Godot. See look.gd.

signal ability_granted(kind: String)
signal checkpoint_reached(pos: Vector3)
signal exit_reached
signal player_caught
signal hazard_hit(kind: String)
signal gear_collected
signal hub_action(kind: String, index: int)
signal echo_created
signal echo_popped

enum Hide { NONE, PARTIAL, FULL }

const NOISE_INTERVAL := 0.3
const ECHO_MAX := 10.0          # clock seconds of your past an echo can replay
const SEEDS_PER_PACKET := 2

const CELL := 2.0
const WALL_H := 2.2
const LAYER_SIGHT := 1   # hedges, trees, gates: block movement and sight
const LAYER_LOW := 4     # ponds, fences: block movement but not sight
const BLOCKING := "#T~=!_"   # gardeners never path through these (saplings included)
const DIRS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

## Which scene in res://objects/ each kind of trigger uses.
const TRIGGER_SCENES := {
	"exit": "exit", "checkpoint": "checkpoint",
	"stop": "field_stop", "scrub": "field_scrub", "both": "field_both",
	"seed": "seed_packet", "gear": "gear",
	"door": "door", "endless": "endless_gate", "hats": "hat_stand",
}

var astar := AStarGrid2D.new()
var hide := {}        # Vector2i -> Hide
var triggers := {}    # Vector2i -> {kind, node}
var guards: Array[Guard] = []
var hazards: Array[Hazard] = []
var noisy := {}       # Vector2i -> true: crunchy leaves
var seeds_held := 0
var plants := {}      # Vector2i -> SeedPlant
var echo: Echo
var player: Player
var start_pos := Vector3.ZERO
var route_warnings := 0

var _style: GardenStyle
var _history: Array = []   # [clock time, position] of the player, for echoes
var _rewinding := false
var _echo_noise_cd := 0.0
var _door_index := 0
var _rows: Array[String] = []
var _w := 0
var _h := 0
var _rng := RandomNumberGenerator.new()
var _xf := {"box": [], "sphere": [], "cyl": []}
var _col := {"box": [], "sphere": [], "cyl": []}
var _sight_body: StaticBody3D
var _low_body: StaticBody3D
var _hedge_shape: BoxShape3D
var _trunk_shape: BoxShape3D
var _low_shape: BoxShape3D
var _last_cell := Vector2i(-99, -99)
var _noise_cd := 0.0


static func make_mat(color: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.8
	return m


func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3(c.x * CELL, 0.0, c.y * CELL)


func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / CELL), roundi(p.z / CELL))


func char_at(c: Vector2i) -> String:
	if c.y < 0 or c.y >= _h:
		return "#"
	var row := _rows[c.y]
	return row[c.x] if c.x >= 0 and c.x < row.length() else "#"


func is_noisy(pos: Vector3) -> bool:
	return noisy.has(world_to_cell(pos))


func build(data: Dictionary) -> void:
	_style = Look.style()
	for r: String in data["map"]:
		_rows.append(r)
		_w = maxi(_w, r.length())
	_h = _rows.size()
	_rng.seed = hash(data["name"]) ^ int(data.get("seed", 0))

	astar.region = Rect2i(0, 0, _w, _h)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()

	_sight_body = _make_body(LAYER_SIGHT)
	_low_body = _make_body(LAYER_LOW)
	_hedge_shape = BoxShape3D.new()
	_hedge_shape.size = Vector3(CELL, WALL_H, CELL)
	_trunk_shape = BoxShape3D.new()
	_trunk_shape.size = Vector3(CELL * 0.5, WALL_H, CELL * 0.5)
	_low_shape = BoxShape3D.new()
	_low_shape.size = Vector3(CELL, 1.0, CELL)

	# Ground beyond the map, so the garden doesn't float in the sky.
	var ground := PlaneMesh.new()
	ground.size = Vector2(_w * CELL + 160.0, _h * CELL + 160.0)
	ground.material = make_mat(_style.outside_ground_color)
	var ground_node := MeshInstance3D.new()
	ground_node.mesh = ground
	ground_node.position = Vector3((_w - 1) * CELL * 0.5, -0.12, (_h - 1) * CELL * 0.5)
	add_child(ground_node)

	var gate_defs: Dictionary = data.get("gates", {})
	var waypoints := {}
	for y in _h:
		for x in _w:
			var cell := Vector2i(x, y)
			var ch := char_at(cell)
			var p := cell_to_world(cell)
			if BLOCKING.contains(ch):
				astar.set_point_solid(cell, true)
			if ch != "~":
				_tile(p, cell)
			match ch:
				"#":
					_hedge(p)
				"T":
					_tree(p)
				"~":
					_pond(p, cell)
				"=":
					_fence(p, cell)
				",":
					hide[cell] = Hide.PARTIAL
					_tall_grass(p)
				"*":
					hide[cell] = Hide.PARTIAL
					_bush(p)
				"&":
					hide[cell] = Hide.FULL
					_hay(p)
				"+":
					_flower_bed(p)
				".":
					_meadow(p)
				":":
					noisy[cell] = true
					_leaves(p)
				"^":
					_add_sprinkler(p, false)
				"%":
					_add_sprinkler(p, true)
				"!":
					_add_sapling(p)
				"$":
					_add_trigger(cell, "seed")
				"G":
					if not data.get("gear_taken", false):
						_add_trigger(cell, "gear")
					_meadow(p)
				"_":   # solid but invisible (around the bell tower)
					_add_shape(_sight_body, _hedge_shape, p + Vector3(0.0, WALL_H * 0.5, 0.0))
				"W":
					_add_shape(_sight_body, _hedge_shape, p + Vector3(0.0, WALL_H * 0.5, 0.0))
					_add_tower(p)
				"D":
					_add_door(cell)
				"E":
					var gate := _add_trigger(cell, "endless")
					_set_label(gate, "Endless Garden\n(best: %d)" % Progress.best_depth)
				"H":
					_add_trigger(cell, "hats")
				"P":
					start_pos = p
				"X":
					_add_trigger(cell, "exit")
				"C":
					_add_trigger(cell, "checkpoint")
				"S":
					_add_trigger(cell, "stop")
				"R":
					_add_trigger(cell, "scrub")
				"B":
					_add_trigger(cell, "both")
				_:
					if gate_defs.has(ch):
						_add_gate(cell, p, gate_defs[ch])
					elif ch >= "a" and ch <= "z":
						waypoints[ch] = cell
						_meadow(p)
					else:
						push_warning("Unknown map character '%s' at %s" % [ch, cell])
	for def: Dictionary in data.get("bees", []):
		_add_bees(def)
	_flush_parts()

	player = Player.new()
	player.level = self
	player.position = start_pos
	add_child(player)

	for def: Dictionary in data.get("guards", []):
		var g := Guard.new()
		g.level = self
		g.speed = def.get("speed", 3.0)
		g.set_route(_route_points(def["route"], def.get("loop", true), waypoints))
		g.caught.connect(func() -> void: player_caught.emit())
		add_child(g)
		guards.append(g)


func _physics_process(delta: float) -> void:
	if player.grace <= 0.0:
		for hz in hazards:
			if hz.hits(player.global_position):
				hazard_hit.emit(hz.kind)
				return

	var c := world_to_cell(player.global_position)
	_record_history()
	_update_noise(c, delta)
	if c == _last_cell:
		return
	_last_cell = c
	if not triggers.has(c):
		return
	var t: Dictionary = triggers[c]
	var node: Node3D = t["node"]
	match t["kind"]:
		"exit":
			exit_reached.emit()
		"checkpoint":
			var anim := Look.anim(node)
			if anim and anim.assigned_animation != "lit":
				Look.play(anim, "lit", 0.0)
			checkpoint_reached.emit(cell_to_world(c))
		"door", "endless", "hats":
			hub_action.emit(t["kind"], int(t.get("index", 0)))
		_:
			triggers.erase(c)
			_collect(node)
			match t["kind"]:
				"seed":
					seeds_held += SEEDS_PER_PACKET
				"gear":
					gear_collected.emit()
				_:
					ability_granted.emit(t["kind"])


## Play a pickup's "collect" animation, then remove it.
func _collect(node: Node3D) -> void:
	var anim := Look.anim(node)
	if anim and anim.has_animation("collect"):
		anim.play("collect")
		anim.animation_finished.connect(func(_n: StringName) -> void: node.queue_free(), CONNECT_ONE_SHOT)
	else:
		node.queue_free()


# --- Seeds and echoes ------------------------------------------------------------

## Plant a seed where Tick stands. Returns "" on success, else why not.
func try_plant() -> String:
	if seeds_held <= 0:
		return "No seeds. Look for seed packets."
	var c := world_to_cell(player.global_position)
	var ch := char_at(c)
	var plain := ch == "." or ch == ":" or (ch >= "a" and ch <= "z")
	if not plain or plants.has(c) or triggers.has(c) or hide.has(c):
		return "Can't plant here. Try open grass."
	var plant := SeedPlant.new()
	plant.level = self
	plant.cell = c
	plant.planted_at = TimeFlow.time
	plant.position = cell_to_world(c)
	add_child(plant)
	plants[c] = plant
	seeds_held -= 1
	return ""


## Rewound to before the seed was planted: it's back in Tick's pocket.
func unplant(plant: SeedPlant) -> void:
	if plants.get(plant.cell) == plant:
		plants.erase(plant.cell)
		hide.erase(plant.cell)
	seeds_held += 1
	plant.queue_free()


## Remember where Tick was at each clock time. Starting a rewind turns that
## history into an echo.
func _record_history() -> void:
	var mode := TimeFlow.mode
	if mode == TimeFlow.Mode.REWIND:
		if not _rewinding:
			_rewinding = true
			_start_echo()
		return
	_rewinding = false
	if mode == TimeFlow.Mode.STOP:
		return
	var t := TimeFlow.time
	if not _history.is_empty() and t <= float(_history[_history.size() - 1][0]):
		return
	_history.append([t, player.global_position])
	while _history.size() > 2 and float(_history[0][0]) < t - ECHO_MAX:
		_history.pop_front()


func _start_echo() -> void:
	var span := 0.0
	if _history.size() >= 2:
		span = float(_history[_history.size() - 1][0]) - float(_history[0][0])
	if span < 1.0:
		_history.clear()
		return
	if echo:
		clear_echo(echo)
	echo = Echo.new()
	echo.level = self
	echo.samples = _history
	_history = []
	add_child(echo)
	echo.set_hat(player.hat)
	echo_created.emit()


func clear_echo(e: Echo, popped := false) -> void:
	if e == echo:
		echo = null
	if is_instance_valid(e):
		e.queue_free()
	if popped:
		echo_popped.emit()


## Forget Tick's recent path (after being sent back to a checkpoint).
func reset_history() -> void:
	_history.clear()


## Walking on crunchy leaves makes nearby gardeners turn and look.
## Stopped time is silent.
func _update_noise(c: Vector2i, delta: float) -> void:
	_noise_cd -= delta
	_echo_noise_cd -= delta
	if TimeFlow.mode == TimeFlow.Mode.STOP:
		return
	if _noise_cd <= 0.0 and noisy.has(c) and player.velocity.length_squared() >= 0.5:
		_noise_cd = NOISE_INTERVAL
		player.show_noise()
		for g in guards:
			g.hear(player.global_position)
	# Echoes crunch too: a handy way to send gardeners looking the wrong way.
	if echo and echo.active and echo.moving and _echo_noise_cd <= 0.0 \
			and noisy.has(world_to_cell(echo.global_position)):
		_echo_noise_cd = NOISE_INTERVAL
		for g in guards:
			g.hear(echo.global_position)


# --- Scenery (colours and amounts from the Garden Style file) ---------------------

func _put(kind: String, pos: Vector3, size: Vector3, color: Color, yaw := 0.0, tilt := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(size)
	(_xf[kind] as Array).append(Transform3D(b, pos))
	(_col[kind] as Array).append(color)


func _flush_parts() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	var box := BoxMesh.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 12
	sphere.rings = 6
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 12
	var meshes := {"box": box, "sphere": sphere, "cyl": cyl}
	for kind: String in meshes:
		var xfs: Array = _xf[kind]
		if xfs.is_empty():
			continue
		var mesh: PrimitiveMesh = meshes[kind]
		mesh.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		var cols: Array = _col[kind]
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
			mm.set_instance_color(i, cols[i])
		var node := MultiMeshInstance3D.new()
		node.name = "Scenery_" + kind
		node.multimesh = mm
		add_child(node)


func _shade(c: Color, lo := 0.88, hi := 1.1) -> Color:
	var f := _rng.randf_range(lo, hi)
	return Color(c.r * f, c.g * f, c.b * f)


func _jitter(r: float) -> Vector3:
	return Vector3(_rng.randf_range(-r, r), 0.0, _rng.randf_range(-r, r))


func _flower() -> Color:
	return _style.pick(_style.flower_colors, _rng)


func _tile(p: Vector3, cell: Vector2i) -> void:
	var base := _style.lawn_color_a if (cell.x + cell.y) % 2 == 0 else _style.lawn_color_b
	_put("box", p + Vector3(0.0, -0.05, 0.0), Vector3(CELL, 0.1, CELL), _shade(base, 0.96, 1.04))


func _hedge(p: Vector3) -> void:
	_add_shape(_sight_body, _hedge_shape, p + Vector3(0.0, WALL_H * 0.5, 0.0))
	var hh := _rng.randf_range(_style.hedge_height_min, maxf(_style.hedge_height_min, _style.hedge_height_max))
	var base := _shade(_style.hedge_color)
	_put("box", p + Vector3(0.0, hh * 0.5, 0.0), Vector3(CELL, hh, CELL), base)
	for i in _style.hedge_lumps:
		_put("sphere", p + _jitter(0.5) + Vector3(0.0, hh - 0.1, 0.0),
				Vector3.ONE * _rng.randf_range(0.9, 1.3), base.lightened(0.08))
	if _rng.randf() < _style.hedge_rose_chance:   # a few roses climbing the hedge
		var rose := _flower()
		for i in 3:
			_put("sphere", p + _jitter(0.8) + Vector3(0.0, hh + 0.2, 0.0), Vector3.ONE * 0.22, rose)


func _tree(p: Vector3) -> void:
	_add_shape(_sight_body, _trunk_shape, p + Vector3(0.0, WALL_H * 0.5, 0.0))
	_put("cyl", p + Vector3(0.0, 0.9, 0.0), Vector3(0.45, 1.8, 0.45), _shade(_style.trunk_color))
	var leaf := _shade(_style.tree_leaf_color)
	var fruit := _rng.randf() < _style.fruit_chance
	var fruit_col := _style.pick(_style.fruit_colors, _rng)
	for i in 3:
		var c := p + _jitter(0.45) + Vector3(0.0, _rng.randf_range(2.3, 2.8), 0.0)
		var s := _rng.randf_range(1.7, 2.2)
		_put("sphere", c, Vector3.ONE * s, _shade(leaf, 0.92, 1.08))
		if fruit:
			for j in 2:
				var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 0.5), _rng.randf_range(-1, 1)).normalized()
				_put("sphere", c + dir * s * 0.48, Vector3.ONE * 0.24, fruit_col)


func _pond(p: Vector3, cell: Vector2i) -> void:
	_add_shape(_low_body, _low_shape, p + Vector3(0.0, 0.5, 0.0))
	_put("box", p + Vector3(0.0, -0.1, 0.0), Vector3(CELL, 0.12, CELL), _shade(_style.water_color, 0.97, 1.03))
	for d in DIRS:
		if char_at(cell + d) == "~":
			continue
		var edge := Vector3(d.x, 0.0, d.y) * CELL * 0.45
		var along := Vector3(absf(d.y), 0.0, absf(d.x))
		for i in 3:
			var off := along * _rng.randf_range(-0.85, 0.85)
			_put("sphere", p + edge + off + Vector3(0.0, 0.02, 0.0),
					Vector3(0.45, 0.22, 0.45) * _rng.randf_range(0.8, 1.2), _shade(_style.pond_stone_color))
	if _rng.randf() < _style.lily_pad_chance:
		var pad := p + _jitter(0.5) + Vector3(0.0, -0.02, 0.0)
		_put("cyl", pad, Vector3(0.55, 0.03, 0.55), _style.lily_pad_color)
		if _rng.randf() < 0.4:
			_put("sphere", pad + Vector3(0.0, 0.08, 0.0), Vector3.ONE * 0.18, _style.lily_flower_color)


func _fence(p: Vector3, cell: Vector2i) -> void:
	_add_shape(_low_body, _low_shape, p + Vector3(0.0, 0.5, 0.0))
	var wood := _shade(_style.fence_wood_color)
	_put("box", p + Vector3(0.0, 0.5, 0.0), Vector3(0.16, 1.0, 0.16), wood)
	var links: Array[Vector2i] = []
	for d in DIRS:
		var n := char_at(cell + d)
		if n == "=" or n == "#" or (n >= "1" and n <= "9"):
			links.append(d)
	if links.is_empty():
		links = [Vector2i.LEFT, Vector2i.RIGHT]
	for d in links:
		var size := Vector3(CELL * 0.5, 0.08, 0.08) if d.x != 0 else Vector3(0.08, 0.08, CELL * 0.5)
		var mid := p + Vector3(d.x, 0.0, d.y) * CELL * 0.25
		for y in [0.4, 0.8]:
			_put("box", mid + Vector3(0.0, y, 0.0), size, wood)


func _tall_grass(p: Vector3) -> void:
	_put("box", p + Vector3(0.0, 0.02, 0.0), Vector3(CELL * 0.95, 0.04, CELL * 0.95), _style.tall_grass_ground_color)
	for i in _style.tall_grass_blades:
		var hh := _rng.randf_range(_style.tall_grass_height_min, maxf(_style.tall_grass_height_min, _style.tall_grass_height_max))
		var col := _style.tall_grass_color.lerp(_style.tall_grass_tip_color, _rng.randf() * 0.5)
		_put("box", p + _jitter(0.85) + Vector3(0.0, hh * 0.5, 0.0), Vector3(0.08, hh, 0.08),
				col, _rng.randf() * TAU, _rng.randf_range(-0.25, 0.25))


func _bush(p: Vector3) -> void:
	var leaf := _shade(_style.bush_color)
	var berry := _style.pick(_style.berry_colors, _rng)
	for i in 3:
		var s := _rng.randf_range(1.1, 1.5)
		var c := p + _jitter(0.4) + Vector3(0.0, _rng.randf_range(0.55, 0.75), 0.0)
		_put("sphere", c, Vector3(s, s * 0.9, s), _shade(leaf, 0.92, 1.1))
		for j in 2:
			var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.0, 1.0), _rng.randf_range(-1, 1)).normalized()
			_put("sphere", c + dir * s * 0.46, Vector3.ONE * 0.15, berry)


func _hay(p: Vector3) -> void:
	var gold := _shade(_style.hay_color)
	_put("cyl", p + Vector3(0.0, 0.3, 0.0), Vector3(1.7, 0.6, 1.7), gold)
	_put("sphere", p + Vector3(0.0, 0.6, 0.0), Vector3(1.6, 0.55, 1.6), gold.lightened(0.1))
	for i in 7:
		_put("box", p + _jitter(0.6) + Vector3(0.0, 0.7, 0.0), Vector3(0.04, 0.5, 0.04),
				gold.lightened(0.2), _rng.randf() * TAU, _rng.randf_range(-0.9, 0.9))


func _flower_bed(p: Vector3) -> void:
	_put("box", p + Vector3(0.0, 0.09, 0.0), Vector3(CELL * 0.9, 0.18, CELL * 0.9), _shade(_style.soil_color))
	var a := _flower()
	var b := _flower()
	for i in _style.flowers_per_bed:
		var sh := _rng.randf_range(0.3, 0.55)
		var at := p + _jitter(0.7)
		_put("box", at + Vector3(0.0, 0.18 + sh * 0.5, 0.0), Vector3(0.04, sh, 0.04), _style.stem_color)
		_put("sphere", at + Vector3(0.0, 0.18 + sh, 0.0), Vector3.ONE * 0.22, a if i % 2 == 0 else b)


func _meadow(p: Vector3) -> void:
	if _rng.randf() < _style.tuft_chance:
		var at := p + _jitter(0.75)
		for i in _rng.randi_range(2, 4):
			var hh := _rng.randf_range(0.2, 0.4)
			_put("box", at + _jitter(0.12) + Vector3(0.0, hh * 0.5, 0.0), Vector3(0.05, hh, 0.05),
					_style.tuft_color, _rng.randf() * TAU, _rng.randf_range(-0.4, 0.4))
	if _rng.randf() < _style.wildflower_chance:
		var at := p + _jitter(0.75)
		_put("box", at + Vector3(0.0, 0.17, 0.0), Vector3(0.03, 0.34, 0.03), _style.stem_color)
		_put("sphere", at + Vector3(0.0, 0.36, 0.0), Vector3.ONE * 0.16, _flower())
	if _rng.randf() < _style.pebble_chance:
		_put("sphere", p + _jitter(0.75), Vector3(0.3, 0.14, 0.24), _style.pebble_color)


func _leaves(p: Vector3) -> void:
	_put("box", p + Vector3(0.0, 0.01, 0.0), Vector3(CELL * 0.95, 0.02, CELL * 0.95), _style.leaf_ground_color)
	for i in _style.leaves_per_cell:
		_put("box", p + _jitter(0.9) + Vector3(0.0, 0.035, 0.0), Vector3(0.28, 0.02, 0.18),
				_style.pick(_style.leaf_litter_colors, _rng), _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2))
	for i in 2:   # twigs
		_put("box", p + _jitter(0.7) + Vector3(0.0, 0.04, 0.0), Vector3(0.04, 0.03, 0.6),
				_style.trunk_color, _rng.randf() * TAU)


# --- Objects (scenes from res://objects/) ------------------------------------------

func _make_body(layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	add_child(body)
	return body


func _add_shape(body: StaticBody3D, shape: Shape3D, pos: Vector3) -> void:
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	body.add_child(col)


func _add_trigger(cell: Vector2i, kind: String) -> Node3D:
	var node := Look.spawn(self, TRIGGER_SCENES[kind])
	node.position = cell_to_world(cell)
	triggers[cell] = {"kind": kind, "node": node}
	return node


func _set_label(node: Node3D, text: String, color := Color(-1, 0, 0)) -> void:
	var label := Look.part(node, "Label") as Label3D
	if label:
		label.text = text
		if color.r >= 0.0:
			label.modulate = color


func _add_gate(cell: Vector2i, pos: Vector3, def: Dictionary) -> void:
	astar.set_point_solid(cell, true)   # gardeners never use the gates
	var gate := Gate.new()
	gate.level = self
	gate.period = def.get("period", 10.0)
	gate.open_from = def.get("open_from", 0.0)
	gate.open_to = def.get("open_to", 4.0)
	gate.position = pos
	# The gate scene's door spans X; turn it if the hedge runs north-south.
	if char_at(cell + Vector2i.UP) == "#" or char_at(cell + Vector2i.DOWN) == "#":
		gate.rotation.y = PI / 2.0
	add_child(gate)


func _add_sapling(pos: Vector3) -> void:
	var s := Sapling.new()
	s.level = self
	s.grow_at = snappedf(_rng.randf_range(6.0, 22.0), 1.0)
	s.position = pos
	add_child(s)


func _add_sprinkler(pos: Vector3, sweep: bool) -> void:
	var s := Sprinkler.new()
	s.sweep = sweep
	s.period = snappedf(_rng.randf_range(6.0, 10.0), 0.5)
	s.on_for = snappedf(_rng.randf_range(2.0, 3.5), 0.5)
	s.offset = snappedf(_rng.randf_range(0.0, s.period), 0.5)
	s.turn_speed = _rng.randf_range(0.8, 1.3) * (1.0 if _rng.randf() < 0.5 else -1.0)
	s.phase = _rng.randf() * TAU
	s.position = pos
	add_child(s)
	hazards.append(s)


func _add_bees(def: Dictionary) -> void:
	var b := BeeSwarm.new()
	for c: Vector2i in def["path"]:
		b.points.append(cell_to_world(c))
	b.speed = def.get("speed", 2.5)
	add_child(b)
	hazards.append(b)
	# Dotted flight path on the ground, so the route can be planned around.
	for i in range(1, b.points.size()):
		var a := b.points[i - 1]
		var z := b.points[i]
		var n := maxi(1, int(a.distance_to(z) / 1.0))
		for j in n + 1:
			_put("cyl", a.lerp(z, float(j) / n) + Vector3(0.0, 0.02, 0.0),
					Vector3(0.16, 0.02, 0.16), _style.bee_path_color)


# --- Bell tower hub ---------------------------------------------------------------

func _add_door(cell: Vector2i) -> void:
	var index := _door_index
	_door_index += 1
	var door := _add_trigger(cell, "door")
	triggers[cell]["index"] = index
	if index >= Levels.ALL.size():
		_set_label(door, "(no level)", Color(0.6, 0.6, 0.6))
		return
	var open := Progress.level_unlocked(index)
	var text := "%d. %s" % [index + 1, Levels.ALL[index]["name"]]
	if not open:
		text += "\n(locked)"
	elif Progress.story_gears.has(index):
		text += "\n(gear found)"
	_set_label(door, text, Color(0.8, 0.9, 1.0) if open else Color(0.6, 0.6, 0.6))


## The bell tower scene: shows Rubble at 0 gears and each StageN once there
## are N gears.
func _add_tower(p: Vector3) -> void:
	var tower := Look.spawn(self, "tower")
	tower.position = p
	var n := mini(Progress.gears(), Progress.TOWER_STAGES)
	var rubble := Look.part(tower, "Rubble") as Node3D
	if rubble:
		rubble.visible = n == 0
	for i in range(1, Progress.TOWER_STAGES + 1):
		var stage := Look.part(tower, "Stage%d" % i) as Node3D
		if stage:
			stage.visible = n >= i
	_set_label(tower, "The Bell Tower\n%d / %d gears" % [Progress.gears(), Progress.TOWER_STAGES])


func _route_points(letters: String, loop: bool, waypoints: Dictionary) -> PackedVector3Array:
	var stops: Array[Vector2i] = []
	for ch in letters:
		if waypoints.has(ch):
			stops.append(waypoints[ch])
	if stops.is_empty():
		route_warnings += 1
		return PackedVector3Array([start_pos])
	if loop:
		stops.append(stops[0])
	else:
		for i in range(stops.size() - 2, -1, -1):
			stops.append(stops[i])
	var pts := PackedVector3Array([cell_to_world(stops[0])])
	for i in range(1, stops.size()):
		var leg := astar.get_id_path(stops[i - 1], stops[i])
		if leg.is_empty():
			route_warnings += 1
			push_warning("Gardener route %s: no path %s -> %s" % [letters, stops[i - 1], stops[i]])
			continue
		for j in range(1, leg.size()):
			pts.append(cell_to_world(leg[j]))
	return pts
