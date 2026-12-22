class_name GardenGen
extends RefCounted
## Builds random garden levels in the same text-map format as levels.gd, so
## Level builds them exactly like the handmade ones.
## The same depth + seed always gives the same garden.
##
## Layout: the garden is split into sections, left to right, by hedge walls.
## Each wall has one or two openings (some are timed gates) with a checkpoint
## just past it. Each section gets scenery, hiding spots and gardeners.

# Saplings ("!") count as blocking: once grown they're trees, so the garden
# must be finishable even if every one of them has grown.
const BLOCKING := "#T~=!"
const LETTERS := "abcdefghijklmnopqrstuvwxyz"

const ADJECTIVES: Array[String] = [
	"Overgrown", "Sleepy", "Moonlit", "Tangled", "Dewy", "Forgotten",
	"Whispering", "Golden", "Misty", "Bramble", "Sunken", "Lavender",
]
const NOUNS: Array[String] = [
	"Allotment", "Orchard", "Herb Garden", "Rose Walk", "Pumpkin Patch",
	"Greenhouse Yard", "Meadow", "Cabbage Rows", "Berry Field", "Pond Garden",
	"Topiary", "Sunflower Beds",
]
const OUTROS: Array[String] = [
	"Tick slips out past the last hedge. Nobody noticed a thing.",
	"A gardener yawns somewhere behind you. The next garden is already waiting.",
	"The garden settles back into its slow, green afternoon.",
	"Somewhere, a clock ticks a little more smoothly.",
	"Tick pauses to smell the roses. Then keeps going.",
]
const TIPS: Array[String] = [
	"Hay piles hide you completely, even from a gardener right beside you.",
	"Tall grass and bushes hide you, unless a gardener gets close.",
	"Gardeners can see across ponds and over fences, but can't walk through them.",
	"Gardeners can't see behind themselves. Following one is often the safest path.",
	"If you're chased, break line of sight and hide. They give up after a few seconds.",
	"The numbers over each gate count down to when it next opens or closes.",
]
const DANGER_TEXT := {
	"sprinklers": "Sprinklers: round ones burst on a timer (rewind or fast-forward past the burst), spinning ones sweep a jet (stop time and step around it).",
	"bees": "Bees: they fly over hedges along the dotted line. Stopped bees still sting, so walk around them.",
	"crunchy leaves": "Crunchy leaves: gardeners nearby hear you and turn to look. Stopped time is silent.",
}
const FEATURE_TEXT := {
	"seeds": "Seed packets: press F to plant one, then fast-forward to grow a bush to hide in.",
	"saplings": "Saplings grow into trees when their timer runs out. Trees block sight (and paths).",
	"gear": "A clock gear for the bell tower is hidden somewhere here.",
}
const FIELD_TEXT := {
	"S": "a Stillness Field (stop time)",
	"R": "a Winding Field (rewind and fast-forward)",
	"B": "an Hourglass Field (every time power)",
}


static func generate(depth: int, seed: int) -> Dictionary:
	depth = maxi(1, depth)
	for attempt in 60:
		var data := _attempt(depth, seed, attempt, 1.0)
		if not data.is_empty():
			data["attempts"] = attempt + 1
			return data
	# Practically never needed: no scenery at all is always connected.
	var sparse := _attempt(depth, seed, 999, 0.0)
	sparse["attempts"] = -1
	return sparse


## Returns "" if the map is sound, otherwise a reason. Used by --validate-gen.
static func check(data: Dictionary) -> String:
	if data.is_empty():
		return "empty level"
	var rows: Array = data["map"]
	var g: Array = []
	var start := Vector2i(-1, -1)
	var goals: Array[Vector2i] = []
	for y in rows.size():
		var row: String = rows[y]
		if row.length() != (rows[0] as String).length():
			return "row %d has a different width" % y
		var arr: Array = []
		for x in row.length():
			var ch := row[x]
			arr.append(ch)
			if ch == "P":
				start = Vector2i(x, y)
			elif ch in ["X", "C", "S", "R", "B", "G", "$"]:
				goals.append(Vector2i(x, y))
		g.append(arr)
	if start.x < 0:
		return "no start"
	var seen := _flood(g, start, 0, rows[0].length() - 1, true)
	for goal in goals:
		if not seen.has(goal):
			return "can't reach %s at %s" % [g[goal.y][goal.x], goal]
	return ""


static func _attempt(depth: int, seed: int, attempt: int, density: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%d:%d" % [seed, depth, attempt])

	var sections := clampi(2 + depth / 2, 2, 5)
	var sec_w := rng.randi_range(8, 10)
	var w := sections * sec_w + sections + 1
	var h := rng.randi_range(11, 13) + mini(depth - 1, 4)

	var g: Array = []
	for y in h:
		var row: Array = []
		for x in w:
			var edge := x == 0 or y == 0 or x == w - 1 or y == h - 1
			row.append("#" if edge else ".")
		g.append(row)

	var reserved := {}
	var keep_away: Array[Vector2i] = []
	var openings: Array[Vector2i] = []
	var gates := {}
	var gate_chance := clampf(0.15 + 0.12 * (depth - 1), 0.0, 0.7)

	# Hedge walls between sections, with openings and checkpoints.
	for k in sections - 1:
		var dx := _sec_x0(k, sec_w) + sec_w
		for y in range(1, h - 1):
			g[y][dx] = "#"
		var count := 1 if rng.randf() < 0.55 else 2
		var ys := _pick_spread(rng, 2, h - 3, count, 3)
		for oy in ys:
			var c := Vector2i(dx, oy)
			keep_away.append(c)
			openings.append(c)
			if depth >= 2 and gates.size() < 9 and rng.randf() < gate_chance:
				var key := str(gates.size() + 1)
				g[c.y][c.x] = key
				gates[key] = _gate_def(rng, depth)
			else:
				g[c.y][c.x] = "."
			for ox in range(-2, 3):
				reserved[Vector2i(c.x + ox, c.y)] = true
		var cp := Vector2i(dx + 1, ys[0])
		g[cp.y][cp.x] = "C"
		keep_away.append(cp)

	# Start, ability field and exit.
	var start := Vector2i(2, rng.randi_range(2, h - 3))
	g[start.y][start.x] = "P"
	_reserve_around(reserved, start)
	keep_away.append(start)

	var field_kind := _pick_field(rng)
	var field := Vector2i(rng.randi_range(4, sec_w - 1), rng.randi_range(2, h - 3))
	if field.distance_to(start) < 2.0:
		field.x = mini(field.x + 2, sec_w)
	g[field.y][field.x] = field_kind
	_reserve_around(reserved, field)
	keep_away.append(field)

	var exit := Vector2i(w - 3, rng.randi_range(2, h - 3))
	g[exit.y][exit.x] = "X"
	_reserve_around(reserved, exit)

	# Scenery and hiding spots, section by section.
	var area := float(h - 2) / 11.0
	for k in sections:
		var x0 := _sec_x0(k, sec_w)
		var x1 := x0 + sec_w - 1
		var n_obs := roundi(rng.randi_range(4, 6) * area * density)
		for i in n_obs:
			_place_scenery(rng, g, reserved, x0, x1, h)
		var n_hide := rng.randi_range(2, 3) + (1 if depth >= 3 else 0)
		for i in n_hide:
			_place_hide(rng, g, reserved, x0, x1, h)

	# Saplings that grow on the clock, seed packets, and the clock gear.
	var features := {}
	for k in range(1, sections):
		if rng.randf() < clampf(0.35 + 0.08 * depth, 0.0, 0.8):
			var x0 := _sec_x0(k, sec_w)
			for i in rng.randi_range(1, 2):
				var c := _free_spot(rng, g, reserved, keep_away, x0, x0 + sec_w - 1, h, 2)
				if c.x >= 0:
					g[c.y][c.x] = "!"
					features["saplings"] = true
	for i in 1 + (1 if depth >= 3 else 0):
		var x0 := _sec_x0(mini(i, sections - 1), sec_w)
		var c := _free_spot(rng, g, reserved, keep_away, x0, x0 + sec_w - 1, h, 2)
		if c.x >= 0:
			g[c.y][c.x] = "$"
			keep_away.append(c)
			features["seeds"] = true
	var gx0 := _sec_x0(rng.randi_range(1, sections - 1), sec_w)
	var gear := _free_spot(rng, g, reserved, keep_away, gx0, gx0 + sec_w - 1, h, 3)
	if gear.x >= 0:
		g[gear.y][gear.x] = "G"
		keep_away.append(gear)
		features["gear"] = true

	# Every important spot must be reachable from the start.
	var seen := _flood(g, start, 0, w - 1, true)
	for goal in keep_away + [exit]:
		if not seen.has(goal):
			return {}

	# Environmental dangers. None of them block the way, they just need timing.
	var bees: Array = []
	var dangers := {}
	for k in sections:
		if k == 0 and depth < 3:
			continue
		var x0 := _sec_x0(k, sec_w)
		var x1 := x0 + sec_w - 1

		# Crunchy leaves, often right in front of a gap in the hedge.
		var n_leaves := rng.randi_range(0, 1) + (1 if depth >= 2 and rng.randf() < 0.6 else 0)
		for i in n_leaves:
			var at := Vector2i(rng.randi_range(x0, x1), rng.randi_range(1, h - 2))
			var near: Array[Vector2i] = []
			for o in openings:
				if o.x == x0 - 1:
					near.append(o + Vector2i.RIGHT)
				elif o.x == x1 + 1:
					near.append(o + Vector2i.LEFT)
			if not near.is_empty() and rng.randf() < 0.5:
				at = near[rng.randi_range(0, near.size() - 1)]
			if _walk(rng, g, x0, x1, h, at, rng.randi_range(3, 6), ":") > 0:
				dangers["crunchy leaves"] = true

		var spots: Array[Vector2i] = []
		for y in range(1, h - 1):
			for x in range(x0, x1 + 1):
				var c := Vector2i(x, y)
				if g[y][x] == "." and not reserved.has(c) and _far_from(c, keep_away, 3):
					spots.append(c)

		# Sprinklers.
		var n_spr := 1 if rng.randf() < clampf(0.2 + 0.1 * depth, 0.0, 0.8) else 0
		if depth >= 5 and rng.randf() < 0.4:
			n_spr += 1
		var placed: Array[Vector2i] = []
		for i in n_spr:
			for tries in 20:
				if spots.is_empty():
					break
				var c: Vector2i = spots[rng.randi_range(0, spots.size() - 1)]
				if _far_from(c, placed, 5):
					g[c.y][c.x] = "%" if rng.randf() < 0.4 else "^"
					placed.append(c)
					dangers["sprinklers"] = true
					break

		# A bee swarm flying back and forth, straight over the hedges.
		if depth >= 2 and k > 0 and rng.randf() < clampf(0.1 * depth, 0.0, 0.6):
			for tries in 30:
				if spots.size() < 2:
					break
				var a: Vector2i = spots[rng.randi_range(0, spots.size() - 1)]
				var b: Vector2i = spots[rng.randi_range(0, spots.size() - 1)]
				var length := absi(a.x - b.x) + absi(a.y - b.y)
				if length < 4 or length > 9 or not _segment_clear(a, b, keep_away, 1.6):
					continue
				bees.append({"path": [a, b], "speed": snappedf(minf(2.0 + 0.1 * depth, 3.2), 0.1)})
				dangers["bees"] = true
				break

	# Gardeners.
	var guards: Array = []
	var letter := 0
	for k in sections:
		var x0 := _sec_x0(k, sec_w)
		var x1 := x0 + sec_w - 1
		var n := 0 if (k == 0 and depth < 3) else 1
		if k > 0 and rng.randf() < 0.2 * depth:
			n += 1
		var candidates: Array[Vector2i] = []
		for y in range(1, h - 1):
			for x in range(x0, x1 + 1):
				var c := Vector2i(x, y)
				if g[y][x] == "." and _far_from(c, keep_away, 3):
					candidates.append(c)
		for gi in n:
			if candidates.is_empty() or letter >= LETTERS.length() - 3:
				break
			var first: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
			var reach := _flood(g, first, x0, x1, false)
			var route: Array[Vector2i] = [first]
			var want := rng.randi_range(2, 3)
			for tries in 30:
				if route.size() >= want:
					break
				var c: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)]
				if reach.has(c) and _far_from(c, route, 4):
					route.append(c)
			var letters := ""
			for c in route:
				var ch := LETTERS[letter]
				letter += 1
				g[c.y][c.x] = ch
				letters += ch
			# Keep the next gardener's route away from this one.
			candidates = candidates.filter(func(c: Vector2i) -> bool: return _far_from(c, route, 2))
			guards.append({
				"route": letters,
				"loop": route.size() >= 3 and rng.randf() < 0.6,
				"speed": snappedf(minf(2.6 + 0.15 * depth, 3.8), 0.1),
			})

	var map: Array[String] = []
	for row: Array in g:
		map.append("".join(PackedStringArray(row)))

	var name := "%s %s" % [ADJECTIVES[rng.randi_range(0, ADJECTIVES.size() - 1)],
			NOUNS[rng.randi_range(0, NOUNS.size() - 1)]]
	var intro := "Wild Garden %d: The %s\n\nThe gardens past the bell tower regrow differently every night. This one hides %s near the start." % [
			depth, name, FIELD_TEXT[field_kind]]
	var notes: PackedStringArray = []
	for d: String in dangers:
		notes.append(DANGER_TEXT[d])
	for f: String in features:
		notes.append(FEATURE_TEXT[f])
	if notes.size() <= 1:
		notes.append("Tip: " + TIPS[rng.randi_range(0, TIPS.size() - 1)])
	intro += "\n\n" + "\n".join(notes)
	return {
		"name": name,
		"intro": intro,
		"outro": OUTROS[rng.randi_range(0, OUTROS.size() - 1)],
		"map": map,
		"gates": gates,
		"guards": guards,
		"bees": bees,
		"seed": seed,
	}


static func _sec_x0(k: int, sec_w: int) -> int:
	return 1 + k * (sec_w + 1)


static func _pick_field(rng: RandomNumberGenerator) -> String:
	var r := rng.randf()
	if r < 0.4:
		return "S"
	if r < 0.75:
		return "R"
	return "B"


static func _gate_def(rng: RandomNumberGenerator, depth: int) -> Dictionary:
	var period := snappedf(rng.randf_range(8.0, 14.0 + depth), 0.5)
	var window := snappedf(rng.randf_range(maxf(2.0, 4.5 - 0.3 * depth), 5.0), 0.5)
	var open_from := snappedf(rng.randf_range(0.0, period - window), 0.5)
	return {"period": period, "open_from": open_from, "open_to": open_from + window}


static func _pick_spread(rng: RandomNumberGenerator, lo: int, hi: int, count: int, gap: int) -> Array[int]:
	var out: Array[int] = [rng.randi_range(lo, hi)]
	for tries in 20:
		if out.size() >= count:
			break
		var y := rng.randi_range(lo, hi)
		var ok := true
		for o in out:
			if absi(o - y) < gap:
				ok = false
		if ok:
			out.append(y)
	return out


## A random plain-grass cell in columns x0..x1 that isn't reserved and is at
## least `dist` cells from everything in keep_away. (-1, -1) if none found.
static func _free_spot(rng: RandomNumberGenerator, g: Array, reserved: Dictionary,
		keep_away: Array, x0: int, x1: int, h: int, dist: int) -> Vector2i:
	for tries in 40:
		var c := Vector2i(rng.randi_range(x0, x1), rng.randi_range(1, h - 2))
		if g[c.y][c.x] == "." and not reserved.has(c) and _far_from(c, keep_away, dist):
			return c
	return Vector2i(-1, -1)


static func _reserve_around(reserved: Dictionary, c: Vector2i) -> void:
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			reserved[c + Vector2i(ox, oy)] = true


static func _far_from(c: Vector2i, others: Array, dist: int) -> bool:
	for o: Vector2i in others:
		if absi(o.x - c.x) + absi(o.y - c.y) < dist:
			return false
	return true


static func _stamp(g: Array, reserved: Dictionary, x0: int, x1: int, h: int, c: Vector2i, ch: String) -> void:
	if c.x < x0 or c.x > x1 or c.y < 1 or c.y > h - 2:
		return
	if g[c.y][c.x] != "." or reserved.has(c):
		return
	g[c.y][c.x] = ch


static func _stamp_rect(g: Array, reserved: Dictionary, x0: int, x1: int, h: int, r: Rect2i, ch: String) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			_stamp(g, reserved, x0, x1, h, Vector2i(x, y), ch)


static func _place_scenery(rng: RandomNumberGenerator, g: Array, reserved: Dictionary, x0: int, x1: int, h: int) -> void:
	var at := Vector2i(rng.randi_range(x0, x1), rng.randi_range(1, h - 2))
	var roll := rng.randf()
	if roll < 0.3:      # hedge block
		var size := Vector2i(rng.randi_range(1, 3), rng.randi_range(1, 3))
		if size == Vector2i.ONE:
			size.x = 2
		_stamp_rect(g, reserved, x0, x1, h, Rect2i(at, size), "#")
	elif roll < 0.5:    # tree, or a short orchard row of them
		var n := 1 if rng.randf() < 0.5 else rng.randi_range(2, 3)
		var step := Vector2i(2, 0) if rng.randf() < 0.5 else Vector2i(0, 2)
		for i in n:
			_stamp(g, reserved, x0, x1, h, at + step * i, "T")
	elif roll < 0.62:   # pond
		_stamp_rect(g, reserved, x0, x1, h, Rect2i(at, Vector2i(rng.randi_range(2, 3), 2)), "~")
	elif roll < 0.76:   # fence
		var horizontal := rng.randf() < 0.5
		var size := Vector2i(rng.randi_range(2, 4), 1) if horizontal else Vector2i(1, rng.randi_range(2, 4))
		_stamp_rect(g, reserved, x0, x1, h, Rect2i(at, size), "=")
	else:               # flower bed
		_stamp_rect(g, reserved, x0, x1, h, Rect2i(at, Vector2i(rng.randi_range(2, 3), rng.randi_range(1, 2))), "+")


static func _place_hide(rng: RandomNumberGenerator, g: Array, reserved: Dictionary, x0: int, x1: int, h: int) -> void:
	var at := Vector2i(rng.randi_range(x0, x1), rng.randi_range(1, h - 2))
	var roll := rng.randf()
	var ch := ","
	var steps := rng.randi_range(3, 6)
	if roll < 0.15:
		ch = "&"
		steps = 1
	elif roll < 0.5:
		ch = "*"
		steps = rng.randi_range(1, 3)
	var dirs := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	for i in steps:
		_stamp(g, reserved, x0, x1, h, at, ch)
		at += dirs[rng.randi_range(0, 3)] as Vector2i


## Random walk stamping `ch` onto plain grass (ignores reserved cells, so it
## can cover the approach to a gap). Returns how many cells it changed.
static func _walk(rng: RandomNumberGenerator, g: Array, x0: int, x1: int, h: int, at: Vector2i, steps: int, ch: String) -> int:
	var changed := 0
	var dirs := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	for i in steps:
		if at.x >= x0 and at.x <= x1 and at.y >= 1 and at.y <= h - 2 and g[at.y][at.x] == ".":
			g[at.y][at.x] = ch
			changed += 1
		at += dirs[rng.randi_range(0, 3)] as Vector2i
	return changed


## True if the straight line a-b stays at least `dist` cells from every point.
static func _segment_clear(a: Vector2i, b: Vector2i, points: Array, dist: float) -> bool:
	var av := Vector2(a)
	var ab := Vector2(b) - av
	for p: Vector2i in points:
		var t := clampf((Vector2(p) - av).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if (av + ab * t).distance_to(Vector2(p)) < dist:
			return false
	return true


## Cells reachable from `from` within columns x0..x1. Gates count as open for
## the player (allow_gates) but not for gardeners, who never use them.
static func _flood(g: Array, from: Vector2i, x0: int, x1: int, allow_gates: bool) -> Dictionary:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var dirs := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in dirs:
			var n := c + d
			if n.x < x0 or n.x > x1 or n.y < 0 or n.y >= g.size() or seen.has(n):
				continue
			var ch: String = g[n.y][n.x]
			if BLOCKING.contains(ch):
				continue
			if not allow_gates and ch >= "1" and ch <= "9":
				continue
			seen[n] = true
			queue.append(n)
	return seen
