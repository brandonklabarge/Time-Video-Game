extends Node3D
## Root of the game: world setup, camera, title, hub, level flow and story cards.
##
## Flow: title -> Bell Tower hub -> story levels / Endless Garden -> back to hub.
##
## Command-line testing (after "--" on the Godot command line):
##   --smoke=N          load story level N, skipping story cards
##   --gen=DEPTH[:SEED] load a generated garden
##   --hub              load the Bell Tower hub
##   --validate-gen     generate and build many gardens, print a report, quit

enum Mode { TITLE, HUB, STORY, ENDLESS }

const CAM_OFFSET := Vector3(0.0, 17.0, 11.0)
const TITLE_TEXT := "H O U R G L A S S    H O L L O W\n\n\nEnter:   go to the Bell Tower\n\nG:   jump straight into the Endless Garden"
const CAUGHT_LINES := [
	"\"Shoo! Out of my beds!\"  Tick is walked back, gently but firmly.",
	"\"Not again, little one.\"  Back you go.",
	"The gardener tuts and carries Tick back down the path.",
]
const HAZARD_LINES := {
	"sprinkler": [
		"Splash! A soggy Tick squelches back to the checkpoint.",
		"Soaked through. Tick wrings out and tries again.",
	],
	"bees": [
		"Bzzz! Tick beats a hasty retreat.",
		"The bees were not in the mood for visitors.",
	],
}
const ABILITY_TEXT := {
	"stop": "Stillness Field: hold Space to stop time.",
	"scrub": "Winding Field: hold Q to rewind, E to fast-forward. Rewinding leaves an echo of you that gardeners will chase!",
	"both": "Hourglass Field: Space stops time, Q rewinds (leaving a decoy echo), E fast-forwards.",
}
const HIDE_TEXT := ["", "Hidden  (but not up close)", "Fully hidden"]

var _mode: Mode = Mode.TITLE
var _index := 0       # story level
var _depth := 1       # endless garden number
var _seed := 0
var _data: Dictionary = {}
var _level: Level
var _hud: Hud
var _cam: Camera3D
var _checkpoint := Vector3.ZERO
var _in_story := false
var _after_story := Callable()
var _smoke := false   # automated test run: skips story cards
var _echo_explained := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_world()
	_hud = Hud.new()
	add_child(_hud)

	for arg in OS.get_cmdline_user_args():
		if arg == "--validate-gen":
			add_child((load("res://tools/validate_gen.gd") as GDScript).new())
			return
		if arg == "--selftest":
			add_child((load("res://tools/selftest.gd") as GDScript).new())
			return
		if arg == "--hub":
			_smoke = true
			_start_hub()
			return
		if arg.begins_with("--smoke="):
			_smoke = true
			_start_story(clampi(int(arg.get_slice("=", 1)), 0, Levels.ALL.size() - 1))
			return
		if arg.begins_with("--gen="):
			_smoke = true
			var parts := arg.get_slice("=", 1).split(":")
			_start_endless(maxi(1, int(parts[0])), int(parts[1]) if parts.size() > 1 else 1234)
			return
	_show_title()


func _setup_world() -> void:
	# Lighting comes from the Garden Style file (res://garden/garden_style.tres).
	var style := Look.style()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = style.sky_color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = style.ambient_color
	env.ambient_light_energy = style.ambient_energy
	env.fog_enabled = style.fog_density > 0.0
	env.fog_light_color = style.fog_color
	env.fog_density = style.fog_density
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = style.sun_rotation
	sun.light_color = style.sun_color
	sun.shadow_enabled = style.sun_shadows
	add_child(sun)

	_cam = Camera3D.new()
	_cam.fov = 50.0
	add_child(_cam)
	_cam.look_at_from_position(CAM_OFFSET, Vector3.ZERO)


# --- Flow ----------------------------------------------------------------------

func _show_title() -> void:
	_clear_level()
	_mode = Mode.TITLE
	_in_story = false
	_after_story = Callable()
	get_tree().paused = false
	TimeFlow.reset()
	_hud.show_info(false)
	_hud.toast("")
	_hud.show_story(TITLE_TEXT, "")


func _start_hub() -> void:
	_mode = Mode.HUB
	_load_level(Levels.HUB, "The Bell Tower")
	_hud.set_hint("Walk into a door to play    Esc title")
	var unlock := Progress.next_unlock_text()
	_hud.toast("Walk into a door to play." + ("  " + unlock if unlock != "" else ""), 6.0)


func _start_story(index: int) -> void:
	_mode = Mode.STORY
	_index = index
	var data: Dictionary = (Levels.ALL[index] as Dictionary).duplicate()
	data["gear_taken"] = Progress.story_gears.has(index)
	_load_level(data, "%d. %s" % [index + 1, data["name"]])


func _start_endless(depth: int, seed: int) -> void:
	_mode = Mode.ENDLESS
	_depth = depth
	_seed = seed
	if not _smoke:   # test runs mustn't touch the player's saved progress
		Progress.reach_depth(depth)
	var data := GardenGen.generate(depth, seed)
	_load_level(data, "Wild Garden %d: %s   (seed %d)" % [depth, data["name"], seed])


func _reload() -> void:
	match _mode:
		Mode.STORY:
			_start_story(_index)
		Mode.ENDLESS:
			_start_endless(_depth, _seed)


func _load_level(data: Dictionary, title: String) -> void:
	_clear_level()
	_data = data
	TimeFlow.reset()
	_in_story = false
	_after_story = Callable()
	get_tree().paused = false

	_level = Level.new()
	_level.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_level)
	_level.build(data)
	_level.ability_granted.connect(_on_ability)
	_level.checkpoint_reached.connect(_on_checkpoint)
	_level.exit_reached.connect(_on_exit)
	_level.player_caught.connect(_on_caught)
	_level.hazard_hit.connect(_on_hazard)
	_level.gear_collected.connect(_on_gear)
	_level.hub_action.connect(_on_hub_action)
	_level.echo_created.connect(_on_echo_created)
	_level.echo_popped.connect(_on_echo_popped)
	_level.player.set_hat(Progress.hat_node())

	_checkpoint = _level.start_pos
	_cam.global_position = _level.start_pos + CAM_OFFSET
	_hud.show_info(true)
	_hud.set_hub(_mode == Mode.HUB)
	_hud.set_title(title)
	_hud.toast("")
	var hint := "R restart    F plant    Esc bell tower"
	if _mode == Mode.ENDLESS:
		hint += "    N new garden"
	_hud.set_hint(hint)
	if str(data.get("intro", "")) != "":
		_show_story(data["intro"], Callable())


func _clear_level() -> void:
	if _level:
		remove_child(_level)
		_level.queue_free()
		_level = null


func _new_seed() -> int:
	return randi_range(1, 99999)


func _process(delta: float) -> void:
	if not _level:
		return
	var target := _level.player.global_position + CAM_OFFSET
	_cam.global_position = _cam.global_position.lerp(target, 1.0 - exp(-6.0 * delta))

	var chased := false
	var echo_chased := false
	for g in _level.guards:
		if g.state == Guard.State.CHASE:
			if g.chasing_echo:
				echo_chased = true
			else:
				chased = true
	if chased:
		_hud.set_status("Spotted! Break line of sight, or hide.", Color(1.0, 0.55, 0.45))
	elif echo_chased:
		_hud.set_status("A gardener is chasing your echo!", Color(0.75, 0.7, 1.0))
	elif _level.is_noisy(_level.player.global_position):
		_hud.set_status("Crunchy leaves: gardeners can hear you", Color(1.0, 0.75, 0.4))
	else:
		_hud.set_status(HIDE_TEXT[_level.player.hidden], Color(0.7, 1.0, 0.7))

	var items: PackedStringArray = []
	if _level.seeds_held > 0:
		items.append("F: plant a seed (%d left)" % _level.seeds_held)
	items.append("Gears: %d" % Progress.gears())
	_hud.set_items("\n".join(items))


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.is_pressed() or event.is_echo():
		return
	if _mode == Mode.TITLE:
		if event.is_action_pressed("ui_accept"):
			_hud.hide_story()
			_start_hub()
		elif event.is_action_pressed("endless"):
			_hud.hide_story()
			_start_endless(1, _new_seed())
		return
	if event.is_action_pressed("ui_cancel"):
		if _mode == Mode.HUB:
			_show_title()
		else:
			_start_hub()
		return
	if _in_story:
		if event.is_action_pressed("ui_accept"):
			_continue_story()
		return
	if _mode == Mode.HUB:
		return
	if event.is_action_pressed("restart"):
		_reload()
	elif event.is_action_pressed("plant"):
		var why := _level.try_plant()
		if why != "":
			_hud.toast(why, 2.5)
	elif _mode == Mode.ENDLESS and event.is_action_pressed("new_garden"):
		_start_endless(_depth, _new_seed())


func _show_story(text: String, then: Callable) -> void:
	if _smoke:
		if then.is_valid():
			then.call_deferred()
		return
	_in_story = true
	_after_story = then
	get_tree().paused = true
	_hud.show_story(text)


func _continue_story() -> void:
	_in_story = false
	_hud.hide_story()
	get_tree().paused = false
	var then := _after_story
	_after_story = Callable()
	if then.is_valid():
		then.call()


# --- Level events --------------------------------------------------------------

func _on_ability(kind: String) -> void:
	if kind == "stop" or kind == "both":
		TimeFlow.can_stop = true
	if kind == "scrub" or kind == "both":
		TimeFlow.can_scrub = true
	_hud.toast(ABILITY_TEXT[kind], 8.0)


func _on_checkpoint(pos: Vector3) -> void:
	if pos != _checkpoint:
		_checkpoint = pos
		_hud.toast("Checkpoint reached.")


func _on_caught() -> void:
	_send_back(CAUGHT_LINES.pick_random())


func _on_hazard(kind: String) -> void:
	_send_back((HAZARD_LINES[kind] as Array).pick_random())


func _send_back(line: String) -> void:
	_level.player.global_position = _checkpoint
	_level.player.grace = 1.5
	_level.player.play_hurt()
	_level.reset_history()
	for g in _level.guards:
		g.reset()
	TimeFlow.energy = 1.0
	TimeFlow.exhausted = false
	_hud.toast(line)


func _on_gear() -> void:
	Progress.add_gear(_index if _mode == Mode.STORY else -1)
	var line := "A clock gear! The bell tower will be glad of it.  (%d gears)" % Progress.gears()
	var unlock := Progress.next_unlock_text()
	if unlock != "":
		line += "\n" + unlock
	_hud.toast(line, 6.0)


func _on_echo_created() -> void:
	if not _echo_explained:
		_echo_explained = true
		_hud.toast("Your echo replays your steps on the clock. Gardeners will chase it!", 6.0)


func _on_echo_popped() -> void:
	_hud.toast("Your echo fizzles out. The gardener scratches their head.", 3.0)


## Doors, gates and the hat stand in the Bell Tower hub. Deferred, because
## starting a level frees the hub level that sent the signal.
func _on_hub_action(kind: String, index: int) -> void:
	match kind:
		"door":
			if Progress.level_unlocked(index):
				_start_story.call_deferred(index)
			else:
				_hud.toast("Finish level %d first." % index, 3.0)
		"endless":
			_start_endless.call_deferred(1, _new_seed())
		"hats":
			if Progress.gears() < int(Progress.HATS[1]["gears"]):
				_hud.toast("Bring clock gears back to the tower to unlock hats.", 4.0)
				return
			var hat_name := Progress.next_hat()
			_level.player.set_hat(Progress.hat_node())
			var unlock := Progress.next_unlock_text()
			_hud.toast(hat_name + (".  " + unlock if unlock != "" else "."), 4.0)


func _on_exit() -> void:
	if _mode == Mode.STORY:
		Progress.finish_story(_index)
	_show_story(_data["outro"], _after_exit)


func _after_exit() -> void:
	if _mode == Mode.STORY:
		if _index == Levels.ALL.size() - 1:
			_show_story(Levels.ENDING, _start_hub)
		else:
			_start_hub()
	else:
		_start_endless(_depth + 1, _new_seed())
