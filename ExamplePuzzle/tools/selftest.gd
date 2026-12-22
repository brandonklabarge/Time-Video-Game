extends Node
## Automated checks for the time mechanics. Run from the project folder:
##   godot --headless -- --selftest
## Prints PASS/FAIL lines and quits.

var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
		await get_tree().physics_frame


func _run() -> void:
	TimeFlow.reset()
	var lvl := Level.new()
	add_child(lvl)
	lvl.build(GardenGen.generate(3, 99))
	await _frames(2)

	# --- Seeds: plant, grow, rewind back into the pocket.
	var spot := _find_cell(lvl, func(ch: String) -> bool: return ch == ".", 99)
	lvl.player.global_position = lvl.cell_to_world(spot)
	await _frames(2)
	lvl.seeds_held = 1
	_check(lvl.try_plant() == "", "plant a seed on open grass")
	_check(lvl.seeds_held == 0, "planting uses the seed")
	_check(lvl.try_plant() != "", "can't plant with no seeds")
	TimeFlow.time += SeedPlant.GROW_TIME + 1.0
	await _frames(3)
	_check(lvl.hide.get(spot, Level.Hide.NONE) == Level.Hide.PARTIAL, "grown bush hides Tick")
	TimeFlow.time -= SeedPlant.GROW_TIME + 5.0
	await _frames(3)
	_check(not lvl.plants.has(spot) and lvl.seeds_held == 1, "rewinding before planting returns the seed")
	_check(not lvl.hide.has(spot), "un-planted cell no longer hides")

	# --- Saplings: tree when grown, gone when rewound.
	var saplings := lvl.find_children("*", "Sapling", false, false)
	if saplings.is_empty():
		print("SKIP  no sapling in this garden")
	else:
		var s := saplings[0] as Sapling
		var shape := s.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
		TimeFlow.time = s.grow_at + 2.0
		await _frames(2)
		_check(not shape.disabled, "grown sapling blocks")
		TimeFlow.time = s.grow_at - 3.0
		await _frames(2)
		_check(shape.disabled, "rewound sapling no longer blocks")

	# --- Echo: walk for a while, then rewind.
	TimeFlow.time = 100.0
	lvl.reset_history()
	var start := lvl.player.global_position
	for i in 90:
		lvl.player.global_position = start + Vector3(0.02 * i, 0.0, 0.0)
		await get_tree().physics_frame
	_check(lvl.echo == null, "no echo before rewinding")
	TimeFlow.can_scrub = true
	Input.action_press("time_rewind")
	await _frames(30)
	Input.action_release("time_rewind")
	await _frames(2)
	_check(lvl.echo != null, "rewinding creates an echo")
	if lvl.echo:
		_check(lvl.echo.active and lvl.echo.visible, "echo is on the timeline after rewinding")
		var a := lvl.echo.global_position
		await _frames(20)
		_check(lvl.echo != null and lvl.echo.global_position.x > a.x + 0.05, "echo replays the walk forwards")
		TimeFlow.time += 30.0
		await _frames(3)
		_check(lvl.echo == null, "echo is gone once its replay is over")

	# --- Echo as a decoy: put it in front of a gardener.
	if lvl.guards.is_empty():
		print("SKIP  no gardener in this garden")
	else:
		var g := lvl.guards[0]
		lvl.player.global_position = lvl.cell_to_world(_find_cell(lvl, func(ch: String) -> bool: return ch == ".", 0))
		var e := Echo.new()
		e.level = lvl
		var t := TimeFlow.time
		var front := g.global_position - g.global_transform.basis.z * 3.0
		e.samples = [[t - 1.0, front], [t + 30.0, front]]
		lvl.echo = e
		lvl.add_child(e)
		TimeFlow.mode = TimeFlow.Mode.STOP   # hold the patrol still for the test
		g.state = Guard.State.PATROL
		await _frames(1)
		TimeFlow.mode = TimeFlow.Mode.NORMAL
		var chased := false
		for i in 120:
			await get_tree().physics_frame
			if g.state == Guard.State.CHASE and g.chasing_echo:
				chased = true
				break
		_check(chased, "a gardener who sees the echo chases it")

	# --- Hub builds with doors, gate and hat stand.
	remove_child(lvl)
	lvl.free()
	var hub := Level.new()
	add_child(hub)
	hub.build(Levels.HUB)
	var kinds := {}
	for c in hub.triggers:
		kinds[hub.triggers[c]["kind"]] = true
	_check(kinds.has("door") and kinds.has("endless") and kinds.has("hats"), "hub has doors, endless gate and hat stand")

	print("SELFTEST %s (%d failed)" % ["OK" if _fails == 0 else "FAILED", _fails])
	get_tree().quit()


func _find_cell(lvl: Level, ok: Callable, skip: int) -> Vector2i:
	var found := 0
	var last := Vector2i.ZERO
	for y in range(1, 30):
		for x in range(1, 60):
			var c := Vector2i(x, y)
			if ok.call(lvl.char_at(c)) and not lvl.triggers.has(c):
				last = c
				if found >= skip:
					return c
				found += 1
	return last
