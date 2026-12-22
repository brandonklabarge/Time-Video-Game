class_name Levels
extends RefCounted
## Handmade story levels. Edit the maps here to make new puzzles.
## Generated gardens (garden_gen.gd) use exactly the same format.
##
## Map legend (every cell is 2x2 metres):
##   #  hedge   (blocks walking and sight)   T  tree  (blocks walking and sight)
##   ~  pond    (blocks walking, not sight)  =  fence (blocks walking, not sight)
##   .  grass                                +  flower bed (just scenery)
##   ,  tall grass  *  berry bush   hide you, unless a gardener is close
##   &  hay pile                    hides you completely
##   P  player start     X  exit     C  checkpoint
##   S  field: Stop time  R  field: Rewind / Fast-forward   B  field: both
##   1-9  timed gate, configured in "gates"
##   a-z  gardener waypoint, used by "guards" routes
##   ^  burst sprinkler   %  sweeping sprinkler   :  crunchy leaves (noisy)
##   G  clock gear (optional collectible)   $  seed packet (F to plant)
##   !  sapling: grows into a tree (blocks walking and sight) on a timer
##   Hub only: D story door (in reading order), E endless gate, H hat stand,
##             W bell tower centre, _ invisible wall
##   Bee swarms aren't on the map: add "bees": [{"path": [Vector2i(x, y), ...],
##   "speed": 2.5}] to a level. (Generated gardens use all of these.)
##
## gates:  period = seconds per cycle; open while open_from <= time < open_to.
##         The clock starts at 0 and can be rewound below 0.
## guards: route = waypoint letters; loop = true walks back to the first
##         letter, false walks there and back again.

const ENDING := "The bell tower door swings open.\n\nTick climbs inside, and somewhere above, the old clock creaks and tries to turn. But it's missing gears.\n\nBeyond the tower, the Endless Garden grows, never the same twice. Perhaps the gears are out there."

## The bell tower courtyard: walk into a door to play.
const HUB := {
	"name": "The Bell Tower",
	"intro": "",
	"outro": "",
	"map": [
		"###################",
		"#+.T...+...+...T.+#",
		"#..D....___....E..#",
		"#......._W_.......#",
		"#..D....___....H..#",
		"#...,,.......,,...#",
		"#..D.....P.....*..#",
		"#.................#",
		"#..D..............#",
		"#+..*..+...+..~~.+#",
		"###################",
	],
	"gates": {},
	"guards": [],
}

const ALL: Array[Dictionary] = [
	{
		"name": "The Kitchen Garden",
		"intro": "Tick, a small clock-sprite, has woken up a long way from the bell tower.\n\nThe gardeners don't care for sprites in their beds. Stay out of their lantern light. Tall grass and bushes hide you, unless a gardener gets close. Hay hides you completely.\n\nMove: WASD or arrow keys.   Restart: R   Menu: Esc",
		"outro": "Past the first gardener. The tower is a little closer.",
		"map": [
			"###################",
			"#P..+..#....a..T.G#",
			"#..+++.#..........#",
			"#......#.**.......#",
			"#..S..........~~..#",
			"#......#.,,...~~..#",
			"#.T....#.,,.b....X#",
			"#......#&.........#",
			"###################",
		],
		"gates": {},
		"guards": [
			{"route": "ab", "loop": false, "speed": 3.0},
		],
	},
	{
		"name": "The Clockwork Gate",
		"intro": "The first gate closed just before Tick arrived. If only it were a little earlier...\n\nThe number over each gate counts down to when it next opens or closes.\n\nGardeners can't see behind them. Sometimes the safest place is right on their heels.",
		"outro": "The gates tick on behind you, none the wiser.",
		"map": [
			"#####################",
			"#P..+#,.......,#.T..#",
			"#....#.a.....b.#....#",
			"#....#*..###..*#..+.#",
			"#.R..1..&###G..2..+X#",
			"#....#*..###..*#....#",
			"#....#.d.....c.#....#",
			"#+...#,.......,#.T..#",
			"#####################",
		],
		"gates": {
			# Shut at clock 0, so Tick just missed it. Rewinding reopens it.
			"1": {"period": 40.0, "open_from": 28.0, "open_to": 40.0},
			"2": {"period": 10.0, "open_from": 0.0, "open_to": 4.0},
		},
		"guards": [
			{"route": "abcd", "loop": true, "speed": 3.0},
		],
	},
	{
		"name": "The Lantern Orchard",
		"intro": "Two gardeners, two gates, and narrow paths between the apple trees.\n\nA gardener frozen in stopped time can't see or catch you. You can slip right past.",
		"outro": "The last of the orchard is behind you.",
		"map": [
			"#####################",
			"#P.+.#a.....b#e....f#",
			"#.T..#.TTTTT.#.####G#",
			"#.B....#####.1C#X.#.#",
			"#..*.#.TTTTT.#,#+.2.#",
			"#&...#d.....c#,####g#",
			"#####################",
		],
		"gates": {
			"1": {"period": 16.0, "open_from": 0.0, "open_to": 3.0},
			"2": {"period": 12.0, "open_from": 0.0, "open_to": 4.0},
		},
		"guards": [
			{"route": "abcd", "loop": true, "speed": 3.0},
			{"route": "efg", "loop": false, "speed": 3.0},
		],
	},
	{
		"name": "Test Level",
		"intro": "Brandon is struggling to make a video game.\n\nHe's not entirely sure what he is doing.\n\nMove: WASD or arrow keys.   Restart: R   Menu: Esc",
		"outro": "This level is not that good.",
		"map": [
			"###################",
			"#P..+..#....a..T.G#",
			"#..+++.#..........#",
			"#......#.**.......#",
			"#..S..........~~..#",
			"#......#.,,...~~..#",
			"#.T....#.,,.b....X#",
			"#......#&.........#",
			"###################",
		],
		"gates": {},
		"guards": [
			{"route": "ab", "loop": false, "speed": 3.0},
		],
	},
]
