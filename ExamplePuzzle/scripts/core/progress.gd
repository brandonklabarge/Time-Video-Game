extends Node
## Autoload "Progress": what the player has achieved, saved between sessions
## in user://progress.cfg.

const PATH := "user://progress.cfg"
const TOWER_STAGES := 7
const HATS: Array[Dictionary] = [
	{"name": "No hat", "node": "", "gears": 0},
	{"name": "Straw hat", "node": "HatStraw", "gears": 1},
	{"name": "Flower crown", "node": "HatFlowers", "gears": 3},
	{"name": "Top hat", "node": "HatTop", "gears": 5},
	{"name": "Bell cap", "node": "HatBell", "gears": 7},
]

var story_done: Array = []     # story level indexes finished
var story_gears: Array = []    # story level indexes whose gear was found
var endless_gears := 0
var best_depth := 0
var hat := 0


func _ready() -> void:
	load_progress()


func gears() -> int:
	return story_gears.size() + endless_gears


func level_unlocked(index: int) -> bool:
	return index == 0 or story_done.has(index - 1)


func finish_story(index: int) -> void:
	if not story_done.has(index):
		story_done.append(index)
		save_progress()


## story_index < 0 means a gear from the Endless Garden.
func add_gear(story_index := -1) -> void:
	if story_index >= 0:
		if story_gears.has(story_index):
			return
		story_gears.append(story_index)
	else:
		endless_gears += 1
	save_progress()


func reach_depth(depth: int) -> void:
	if depth > best_depth:
		best_depth = depth
		save_progress()


func hat_node() -> String:
	return HATS[hat]["node"]


## Switch to the next unlocked hat and return its name.
func next_hat() -> String:
	for step in range(1, HATS.size() + 1):
		var i := (hat + step) % HATS.size()
		if gears() >= int(HATS[i]["gears"]):
			hat = i
			save_progress()
			break
	return HATS[hat]["name"]


## Text about the next hat still to unlock, or "" if all are unlocked.
func next_unlock_text() -> String:
	for h in HATS:
		if gears() < int(h["gears"]):
			return "%s unlocks at %d gears." % [h["name"], h["gears"]]
	return ""


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	story_done = cfg.get_value("progress", "story_done", [])
	story_gears = cfg.get_value("progress", "story_gears", [])
	endless_gears = cfg.get_value("progress", "endless_gears", 0)
	best_depth = cfg.get_value("progress", "best_depth", 0)
	hat = clampi(cfg.get_value("progress", "hat", 0), 0, HATS.size() - 1)


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "story_done", story_done)
	cfg.set_value("progress", "story_gears", story_gears)
	cfg.set_value("progress", "endless_gears", endless_gears)
	cfg.set_value("progress", "best_depth", best_depth)
	cfg.set_value("progress", "hat", hat)
	cfg.save(PATH)
