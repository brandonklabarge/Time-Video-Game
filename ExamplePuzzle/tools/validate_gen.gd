extends Node
## Generates and builds 200 gardens (depths 1-8) and checks that each can be
## finished. Run from the project folder:
##   godot --headless -- --validate-gen
## Prints a few sample maps and a summary line, then quits.


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var maps := 0
	var bad := 0
	var fallbacks := 0
	var guard_count := 0
	var warnings := 0
	var hazard_count := 0
	for depth in range(1, 9):
		for s in 25:
			var data := GardenGen.generate(depth, s * 7919 + depth)
			var err := GardenGen.check(data)
			if err != "":
				bad += 1
				print("BAD depth %d seed %d: %s" % [depth, s, err])
			if int(data["attempts"]) < 0:
				fallbacks += 1
			var lvl := Level.new()
			add_child(lvl)
			lvl.build(data)
			guard_count += lvl.guards.size()
			warnings += lvl.route_warnings
			hazard_count += lvl.hazards.size()
			remove_child(lvl)
			lvl.free()
			maps += 1
			if s == 0 and depth in [1, 4, 8]:
				print("--- sample depth %d: %s" % [depth, data["name"]])
				for row: String in data["map"]:
					print(row)
	print("VALIDATE maps=%d bad=%d fallbacks=%d guards=%d hazards=%d route_warnings=%d" % [
			maps, bad, fallbacks, guard_count, hazard_count, warnings])
	get_tree().quit()
