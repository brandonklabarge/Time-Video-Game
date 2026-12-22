extends SceneTree
## Builds the editable object scenes in res://objects/ and the Garden Style
## file res://garden/garden_style.tres. Run from the project folder:
##   godot --headless --script res://tools/build_scenes.gd
## Existing files are never overwritten, so your edits are safe. To rebuild one
## from scratch, delete it and run this again (or pass  -- --force  to rebuild
## everything).
##
## Each scene is plain nodes plus an AnimationPlayer. The scripts look nodes up
## by name, so keep the names listed in each section below.

const OUT := "res://objects/"

var _root: Node3D
var _force := false


func _init() -> void:
	_force = "--force" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://garden"))

	_build("gardener", _gardener)
	_build("sprinkler_burst", _sprinkler_burst)
	_build("sprinkler_sweep", _sprinkler_sweep)
	_build("bee_swarm", _bee_swarm)
	_build("gate", _gate)
	_build("sapling", _sapling)
	_build("seed_bush", _seed_bush)
	_build("field_stop", func() -> Node3D: return _pickup("FieldStop", Color(0.4, 0.7, 1.0), "Stillness Field", _hourglass))
	_build("field_scrub", func() -> Node3D: return _pickup("FieldScrub", Color(0.8, 0.5, 1.0), "Winding Field", _hourglass))
	_build("field_both", func() -> Node3D: return _pickup("FieldBoth", Color(0.6, 1.0, 0.8), "Hourglass Field", _hourglass))
	_build("gear", func() -> Node3D: return _pickup("Gear", Color(1.0, 0.8, 0.35), "Clock gear", _gear_shape))
	_build("seed_packet", func() -> Node3D: return _pickup("SeedPacket", Color(0.95, 0.75, 0.4), "Seeds", _packet_shape))
	_build("exit", _exit)
	_build("checkpoint", _checkpoint)
	_build("door", func() -> Node3D: return _arch_marker("Door", Color(0.6, 0.8, 1.0), "Door", 6))
	_build("endless_gate", func() -> Node3D: return _arch_marker("EndlessGate", Color(0.6, 1.0, 0.7), "Endless Garden", 12))
	_build("hat_stand", _hat_stand)
	_build("tower", _tower)

	var style_path := "res://garden/garden_style.tres"
	if _force or not FileAccess.file_exists(style_path):
		var err := ResourceSaver.save(GardenStyle.new(), style_path)
		print("Saved %s: %s" % [style_path, error_string(err)])
	quit()


func _build(scene_name: String, maker: Callable) -> void:
	var path := OUT + scene_name + ".tscn"
	if FileAccess.file_exists(path) and not _force:
		print("Kept   %s (already exists)" % path)
		return
	_root = maker.call()
	_set_owner(_root, _root)
	var scene := PackedScene.new()
	var err := scene.pack(_root)
	if err == OK:
		err = ResourceSaver.save(scene, path)
	print("Saved  %s: %s" % [path, error_string(err)])
	_root.free()


# --- Gardener ------------------------------------------------------------------
# Faces -Z. Needs: AnimationPlayer with idle, walk, run, alert, search.
# The lantern's OmniLight3D is just looks: vision is decided in guard.gd.

func _gardener() -> Node3D:
	var root := _root_node("Gardener", "A gardener. Faces -Z.\nguard.gd plays: idle (standing), walk (patrol, at world-clock speed, so it walks backwards when rewound), run (chasing), alert (on spotting), search (lost sight).")
	var overalls := _mat(Color(0.33, 0.45, 0.7))
	var shirt := _mat(Color(0.9, 0.85, 0.7))
	var skin := _mat(Color(0.95, 0.8, 0.65))
	var straw := _mat(Color(0.9, 0.8, 0.45))
	var dark := _mat(Color(0.18, 0.15, 0.12))

	var body := _node("Body", root, Vector3.ZERO)
	_mesh("Torso", body, _capsule(0.4, 1.3), overalls, Vector3(0, 0.65, 0))
	var head := _node("Head", body, Vector3(0, 1.5, 0))
	_mesh("Face", head, _sphere(0.27), skin, Vector3.ZERO)
	_mesh("Nose", head, _sphere(0.06), skin, Vector3(0, -0.02, -0.27))
	_mesh("EyeL", head, _sphere(0.035), dark, Vector3(-0.1, 0.06, -0.24))
	_mesh("EyeR", head, _sphere(0.035), dark, Vector3(0.1, 0.06, -0.24))
	var hat := _node("Hat", body, Vector3(0, 1.68, 0))
	_mesh("Brim", hat, _cylinder(0.48, 0.05), straw, Vector3.ZERO)
	_mesh("Crown", hat, _cylinder(0.25, 0.2), straw, Vector3(0, 0.12, 0))
	_mesh("Band", hat, _cylinder(0.255, 0.05), _mat(Color(0.6, 0.3, 0.2)), Vector3(0, 0.05, 0))

	var arm_l := _node("ArmL", body, Vector3(-0.43, 1.1, 0))
	_mesh("Sleeve", arm_l, _capsule(0.09, 0.55), shirt, Vector3(0, -0.25, 0))
	_mesh("Hand", arm_l, _sphere(0.09), skin, Vector3(0, -0.52, 0))
	var arm_r := _node("ArmR", body, Vector3(0.43, 1.1, 0))
	arm_r.rotation.x = 1.1   # held forward, carrying the lantern
	_mesh("Sleeve", arm_r, _capsule(0.09, 0.55), shirt, Vector3(0, -0.25, 0))
	var lantern := _node("Lantern", arm_r, Vector3(0, -0.6, 0))
	_mesh("Glass", lantern, _box(Vector3(0.22, 0.28, 0.22)), _mat(Color(1.0, 0.9, 0.5), true), Vector3.ZERO)
	_mesh("Cap", lantern, _cylinder(0.14, 0.06), dark, Vector3(0, 0.17, 0))
	var light := OmniLight3D.new()
	light.name = "LanternLight"
	light.light_color = Color(1.0, 0.85, 0.5)
	light.light_energy = 1.2
	light.omni_range = 4.0
	lantern.add_child(light)

	var boot := _sphere(0.13)
	_mesh("FootL", root, boot, dark, FOOT_GL).scale = Vector3(1, 0.6, 1.4)
	_mesh("FootR", root, boot, dark, FOOT_GR).scale = Vector3(1, 0.6, 1.4)

	var reset := _anim(0.001, false)
	_tr(reset, "Body:position", [0.0], [Vector3.ZERO])
	_tr(reset, "Body:rotation", [0.0], [Vector3.ZERO])
	_tr(reset, "Body/Head:rotation", [0.0], [Vector3.ZERO])
	_tr(reset, "Body/Hat:position", [0.0], [Vector3(0, 1.68, 0)])
	_tr(reset, "Body/ArmL:rotation", [0.0], [Vector3.ZERO])
	_tr(reset, "Body/ArmR:rotation", [0.0], [Vector3(1.1, 0, 0)])
	_tr(reset, "FootL:position", [0.0], [FOOT_GL])
	_tr(reset, "FootR:position", [0.0], [FOOT_GR])

	var idle := _anim(2.0, true)
	_tr(idle, "Body:position:y", [0.0, 1.0, 2.0], [0.0, 0.025, 0.0])
	_tr(idle, "Body:rotation:x", [0.0], [0.0])
	_tr(idle, "Body/ArmL:rotation:x", [0.0, 1.0, 2.0], [0.0, 0.08, 0.0])
	_tr(idle, "Body/ArmR:rotation:z", [0.0, 1.0, 2.0], [0.0, 0.06, 0.0])
	_tr(idle, "Body/Head:rotation:y", [0.0], [0.0])
	_tr(idle, "FootL:position", [0.0], [FOOT_GL])
	_tr(idle, "FootR:position", [0.0], [FOOT_GR])

	var walk := _anim(0.8, true)
	_steps(walk, 0.8, 0.2, 0.12)
	_tr(walk, "Body:position:y", [0.0, 0.2, 0.4, 0.6, 0.8], [0.0, 0.04, 0.0, 0.04, 0.0])
	_tr(walk, "Body:rotation:z", [0.0, 0.4, 0.8], [0.04, -0.04, 0.04])
	_tr(walk, "Body:rotation:x", [0.0], [0.0])
	_tr(walk, "Body/ArmL:rotation:x", [0.0, 0.4, 0.8], [-0.5, 0.5, -0.5])
	_tr(walk, "Body/ArmR:rotation:x", [0.0, 0.2, 0.4, 0.6, 0.8], [1.1, 1.18, 1.1, 1.18, 1.1])
	_tr(walk, "Body/Head:rotation:y", [0.0], [0.0])

	var run := _anim(0.5, true)
	_steps(run, 0.5, 0.3, 0.18)
	_tr(run, "Body:position:y", [0.0, 0.125, 0.25, 0.375, 0.5], [0.0, 0.07, 0.0, 0.07, 0.0])
	_tr(run, "Body:rotation:x", [0.0], [-0.15])
	_tr(run, "Body:rotation:z", [0.0, 0.25, 0.5], [0.05, -0.05, 0.05])
	_tr(run, "Body/ArmL:rotation:x", [0.0, 0.25, 0.5], [-0.9, 0.9, -0.9])
	_tr(run, "Body/ArmR:rotation:x", [0.0, 0.125, 0.25, 0.375, 0.5], [1.2, 1.35, 1.2, 1.35, 1.2])
	_tr(run, "Body/Head:rotation:y", [0.0], [0.0])

	var alert := _anim(0.45, false)
	_tr(alert, "Body:position:y", [0.0, 0.15, 0.35], [0.0, 0.35, 0.0])
	_tr(alert, "Body/Hat:position:y", [0.0, 0.15, 0.4], [1.68, 1.98, 1.68])
	_tr(alert, "Body/ArmL:rotation:x", [0.0, 0.15, 0.45], [0.0, 2.6, 0.0])

	var search := _anim(2.0, true)
	_tr(search, "Body/Head:rotation:y", [0.0, 0.5, 1.0, 1.5, 2.0], [0.0, 0.9, 0.0, -0.9, 0.0])
	_tr(search, "Body:position:y", [0.0], [0.0])
	_tr(search, "Body:rotation:x", [0.0], [0.0])
	_tr(search, "Body/ArmL:rotation:x", [0.0, 1.0, 2.0], [0.0, 0.3, 0.0])
	_tr(search, "FootL:position", [0.0], [FOOT_GL])
	_tr(search, "FootR:position", [0.0], [FOOT_GR])

	_player(root, {"RESET": reset, "idle": idle, "walk": walk, "run": run, "alert": alert, "search": search}, "idle")
	return root


const FOOT_GL := Vector3(-0.18, 0.08, 0.0)
const FOOT_GR := Vector3(0.18, 0.08, 0.0)


## Stepping feet for a gardener walk/run cycle. Forward is -Z.
func _steps(a: Animation, length: float, stride: float, lift: float) -> void:
	var fwd := Vector3(0, 0, -stride)
	var up := Vector3(0, lift, 0)
	var q := length / 4.0
	_tr(a, "FootL:position", [0.0, q * 2, q * 3, length], [FOOT_GL + fwd, FOOT_GL - fwd, FOOT_GL + up, FOOT_GL + fwd])
	_tr(a, "FootR:position", [0.0, q, q * 2, length], [FOOT_GR - fwd, FOOT_GR + up, FOOT_GR + fwd, FOOT_GR - fwd])


# --- Sprinklers ------------------------------------------------------------------
# Burst needs: AnimationPlayer (off, warning, spray), Drops (CPUParticles3D),
#   Countdown (Label3D). Ring is sized to the soak radius in sprinkler.gd (3 m).
# Sweep needs: AnimationPlayer (spray), Jet (turned by code), Head/Nozzle
#   (turned by code), Drops. Ring matches the jet length (3.6 m).

func _sprinkler_head(root: Node3D) -> Node3D:
	var metal := _mat(Color(0.55, 0.58, 0.62))
	var brass := _mat(Color(0.8, 0.62, 0.3))
	var head := _node("Head", root, Vector3.ZERO)
	_mesh("Base", head, _cylinder(0.24, 0.08), metal, Vector3(0, 0.04, 0))
	_mesh("Riser", head, _cylinder(0.07, 0.36), metal, Vector3(0, 0.22, 0))
	var nozzle := _node("Nozzle", head, Vector3(0, 0.42, 0))
	_mesh("Cap", nozzle, _cylinder(0.1, 0.1), brass, Vector3.ZERO)
	_mesh("Arm", nozzle, _box(Vector3(0.06, 0.06, 0.3)), brass, Vector3(0, 0.07, -0.15)).rotation.x = 0.4
	_mesh("Tip", nozzle, _sphere(0.05), brass, Vector3(0, 0.13, -0.29))
	return head


func _ring(root: Node3D, radius: float) -> MeshInstance3D:
	var ring := _mesh("Ring", root, _cylinder(radius, 0.02), _water(0.12), Vector3(0, 0.04, 0))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ring


func _drops(parent: Node3D, amount: int, lifetime: float, dir: Vector3, spread: float, vmin: float, vmax: float) -> CPUParticles3D:
	var drop := _sphere(0.045)
	drop.radial_segments = 6
	drop.rings = 3
	drop.material = _water(0.85)
	var p := CPUParticles3D.new()
	p.name = "Drops"
	p.mesh = drop
	p.amount = amount
	p.lifetime = lifetime
	p.direction = dir.normalized()
	p.spread = spread
	p.initial_velocity_min = vmin
	p.initial_velocity_max = vmax
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	return p


func _sprinkler_burst() -> Node3D:
	var root := _root_node("BurstSprinkler", "Burst sprinkler. sprinkler.gd plays off / warning / spray at world-clock speed, switches Drops on while spraying and writes the Countdown.\nThe soak radius (3 m) is set in sprinkler.gd; Ring and Spray are sized to match.")
	_sprinkler_head(root)
	_ring(root, 3.0)
	var spray := _mesh("Spray", root, _sphere(3.0), _water(0.14), Vector3.ZERO)
	spray.scale = Vector3(1, 0.28, 1)
	spray.visible = false
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var drops := _drops(root, 170, 1.1, Vector3.UP, 48.0, 4.0, 5.8)
	drops.position.y = 0.45
	drops.emitting = false
	_label(root, "Countdown", "", Vector3(0, 1.6, 0), 56, Color.WHITE)

	var off := _anim(0.5, true)
	_tr(off, "Spray:visible", [0.0], [false], Animation.INTERPOLATION_NEAREST, true)
	_tr(off, "Head:position", [0.0], [Vector3.ZERO])
	_tr(off, "Ring:scale", [0.0], [Vector3.ONE])

	var warning := _anim(0.3, true)   # rattles just before a burst
	_tr(warning, "Spray:visible", [0.0], [false], Animation.INTERPOLATION_NEAREST, true)
	_tr(warning, "Head:position:y", [0.0, 0.075, 0.15, 0.225, 0.3], [0.0, 0.035, 0.0, 0.035, 0.0], Animation.INTERPOLATION_LINEAR)
	_tr(warning, "Ring:scale", [0.0, 0.15, 0.3], [Vector3.ONE, Vector3(1.03, 1, 1.03), Vector3.ONE])

	var spray_anim := _anim(2.8, true)   # the head ratchets round, 14 ticks a turn
	_tr(spray_anim, "Spray:visible", [0.0], [true], Animation.INTERPOLATION_NEAREST, true)
	_tr(spray_anim, "Head:position", [0.0], [Vector3.ZERO])
	_tr(spray_anim, "Ring:scale", [0.0], [Vector3.ONE])
	var times: Array = []
	var turns: Array = []
	var pulse_t: Array = []
	var pulse_v: Array = []
	for i in 14:
		times.append(i * 0.2)
		turns.append(i * TAU / 14.0)
		pulse_t.append(i * 0.2)
		pulse_v.append(Vector3(1, 0.28 if i % 2 == 0 else 0.31, 1))
	pulse_t.append(2.8)
	pulse_v.append(Vector3(1, 0.28, 1))
	_tr(spray_anim, "Head/Nozzle:rotation:y", times, turns, Animation.INTERPOLATION_NEAREST, true)
	_tr(spray_anim, "Spray:scale", pulse_t, pulse_v)

	_player(root, {"off": off, "warning": warning, "spray": spray_anim}, "off")
	return root


func _sprinkler_sweep() -> Node3D:
	var root := _root_node("SweepSprinkler", "Sweeping sprinkler. sprinkler.gd turns Jet and Head/Nozzle to follow the world clock and plays spray. The jet length (3.6 m) is set in sprinkler.gd.")
	_sprinkler_head(root)
	_ring(root, 3.6)
	var jet := _node("Jet", root, Vector3(0, 0.45, 0))
	var stream := _mesh("Stream", jet, _box(Vector3(0.12, 0.12, 3.6)), _water(0.35), Vector3(0, 0.25, -1.8))
	stream.rotation.x = 0.14
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops(jet, 90, 1.0, Vector3(0, 0.5, -1), 5.0, 6.0, 6.8).emitting = true

	var spray := _anim(0.2, true)
	_tr(spray, "Jet/Stream:scale", [0.0, 0.1, 0.2], [Vector3.ONE, Vector3(1.3, 1.3, 1), Vector3.ONE])
	_player(root, {"spray": spray}, "spray")
	return root


# --- Bees ----------------------------------------------------------------------
# Needs: AnimationPlayer with buzz (played at world-clock speed).

func _bee_swarm() -> Node3D:
	var root := _root_node("BeeSwarm", "A bee swarm. bee_swarm.gd moves the whole scene along its flight path and plays buzz at world-clock speed (frozen when time stops, backwards when rewinding). The sting radius (1 m) is set in bee_swarm.gd.")
	var shadow := _mesh("Shadow", root, _cylinder(1.0, 0.02), _mat(Color(0.25, 0.2, 0.05, 0.25)), Vector3(0, 0.05, 0))
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var swarm := _node("Swarm", root, Vector3(0, 1.0, 0))
	var yellow := _mat(Color(1.0, 0.82, 0.2))
	var dark := _mat(Color(0.2, 0.17, 0.1))
	var wing := _mat(Color(1, 1, 1, 0.6))
	var buzz := _anim(2.0, true)
	for i in 7:
		var bee := _node("Bee%d" % i, swarm, Vector3.ZERO)
		var b := _mesh("Body", bee, _sphere(0.1), dark if i % 3 == 0 else yellow, Vector3.ZERO)
		b.scale = Vector3(1, 0.85, 1.25)
		var wl := _mesh("WingL", bee, _box(Vector3(0.14, 0.01, 0.07)), wing, Vector3(-0.09, 0.07, 0))
		var wr := _mesh("WingR", bee, _box(Vector3(0.14, 0.01, 0.07)), wing, Vector3(0.09, 0.07, 0))
		wl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Each bee loops round the swarm on its own wobbly circle.
		var r := 0.35 + 0.05 * i
		var dir := 1.0 if i % 2 == 0 else -1.0
		var phase := i * 0.9
		var times: Array = []
		var spots: Array = []
		for k in 9:
			var a := dir * TAU * k / 8.0 + phase
			times.append(k * 0.25)
			spots.append(Vector3(cos(a) * r, sin(a * 2.0 + i) * 0.25, sin(a) * r))
		_tr(buzz, "Swarm/Bee%d:position" % i, times, spots)
		var wt: Array = []
		var wv_l: Array = []
		var wv_r: Array = []
		for k in 41:
			wt.append(k * 0.05)
			wv_l.append(0.7 if k % 2 == 0 else -0.5)
			wv_r.append(-0.7 if k % 2 == 0 else 0.5)
		_tr(buzz, "Swarm/Bee%d/WingL:rotation:z" % i, wt, wv_l, Animation.INTERPOLATION_LINEAR)
		_tr(buzz, "Swarm/Bee%d/WingR:rotation:z" % i, wt, wv_r, Animation.INTERPOLATION_LINEAR)
	_player(root, {"buzz": buzz}, "buzz")
	return root


# --- Gate ----------------------------------------------------------------------
# Needs: AnimationPlayer with open (closing plays it backwards), Countdown.
# The door spans X; level.gd turns the gate to fit the hedge it sits in.

func _gate() -> Node3D:
	var root := _root_node("Gate", "A timed garden gate. gate.gd plays open when it opens and plays it backwards to close, and writes the Countdown. Collision is handled in gate.gd.")
	var wood := _mat(Color(0.6, 0.42, 0.25))
	var post := _mat(Color(0.45, 0.32, 0.2))
	_mesh("PostL", root, _box(Vector3(0.25, 2.6, 0.25)), post, Vector3(-0.9, 1.3, 0))
	_mesh("PostR", root, _box(Vector3(0.25, 2.6, 0.25)), post, Vector3(0.9, 1.3, 0))
	_mesh("CapL", root, _sphere(0.17), post, Vector3(-0.9, 2.66, 0))
	_mesh("CapR", root, _sphere(0.17), post, Vector3(0.9, 2.66, 0))
	var door := _node("Door", root, Vector3.ZERO)
	for i in 4:
		_mesh("Plank%d" % i, door, _box(Vector3(0.36, 2.0, 0.1)), wood, Vector3(-0.6 + 0.4 * i, 1.1, 0))
	_mesh("RailTop", door, _box(Vector3(1.6, 0.14, 0.16)), post, Vector3(0, 1.8, 0))
	_mesh("RailBottom", door, _box(Vector3(1.6, 0.14, 0.16)), post, Vector3(0, 0.5, 0))
	_label(root, "Countdown", "", Vector3(0, 3.1, 0), 72, Color.WHITE)

	var open := _anim(0.5, false)
	_tr(open, "Door:position", [0.0, 0.35, 0.5], [Vector3.ZERO, Vector3(0, -2.15, 0), Vector3(0, -2.05, 0)])
	_tr(open, "Door:rotation:z", [0.0, 0.1, 0.2, 0.5], [0.0, 0.03, -0.03, 0.0])
	_player(root, {"open": open}, "")
	return root


# --- Growing things ------------------------------------------------------------
# Both need: AnimationPlayer with grow. The scripts don't play it: they hold it
# at the point matching the world clock, so rewinding un-grows the plant.

func _sapling() -> Node3D:
	var root := _root_node("Sapling", "A sapling. sapling.gd holds the grow animation at the point matching the world clock (start = sapling, end = full tree), and writes the Countdown.")
	var bark := _mat(Color(0.45, 0.31, 0.19))
	var sprout := _node("Sprout", root, Vector3.ZERO)
	_mesh("Stick", sprout, _cylinder(0.04, 0.6), bark, Vector3(0, 0.3, 0))
	_mesh("LeafA", sprout, _sphere(0.14), _mat(Color(0.42, 0.72, 0.3)), Vector3(0.08, 0.6, 0))
	_mesh("LeafB", sprout, _sphere(0.11), _mat(Color(0.48, 0.76, 0.33)), Vector3(-0.07, 0.52, 0.03))
	var tree := _node("Tree", root, Vector3.ZERO)
	tree.visible = false
	_mesh("Trunk", tree, _cylinder(0.22, 1.8), bark, Vector3(0, 0.9, 0))
	_mesh("Canopy1", tree, _sphere(1.0), _mat(Color(0.3, 0.56, 0.25)), Vector3(0, 2.4, 0))
	_mesh("Canopy2", tree, _sphere(0.8), _mat(Color(0.34, 0.6, 0.27)), Vector3(0.45, 2.7, 0.2))
	_mesh("Canopy3", tree, _sphere(0.75), _mat(Color(0.28, 0.52, 0.24)), Vector3(-0.4, 2.8, -0.2))
	_label(root, "Countdown", "", Vector3(0, 1.3, 0), 52, Color(0.6, 1.0, 0.55))

	var grow := _anim(1.0, false)
	_tr(grow, "Sprout:scale", [0.0, 0.35], [Vector3.ONE, Vector3(0.01, 0.01, 0.01)])
	_tr(grow, "Tree:visible", [0.0, 0.01], [false, true], Animation.INTERPOLATION_NEAREST, true)
	_tr(grow, "Tree:scale", [0.0, 0.8, 1.0], [Vector3.ONE * 0.15, Vector3.ONE * 1.08, Vector3.ONE])
	_player(root, {"grow": grow}, "")
	return root


func _seed_bush() -> Node3D:
	var root := _root_node("SeedBush", "A bush grown from a seed Tick planted. seed_plant.gd holds the grow animation at the point matching the world clock.")
	var mound := _mesh("Mound", root, _sphere(0.5), _mat(Color(0.42, 0.29, 0.18)), Vector3.ZERO)
	mound.scale = Vector3(1, 0.25, 1)
	var bush := _node("Bush", root, Vector3.ZERO)
	bush.visible = false
	var leaf := Color(0.26, 0.5, 0.26)
	_mesh("LeafA", bush, _sphere(0.75), _mat(leaf), Vector3(0, 0.65, 0))
	_mesh("LeafB", bush, _sphere(0.6), _mat(leaf.lightened(0.08)), Vector3(0.4, 0.5, 0.15))
	_mesh("LeafC", bush, _sphere(0.6), _mat(leaf.darkened(0.08)), Vector3(-0.35, 0.5, -0.2))
	var flowers := _node("Flowers", bush, Vector3.ZERO)
	for i in 5:
		var a := i * TAU / 5.0
		_mesh("Flower%d" % i, flowers, _sphere(0.1), _mat(Color(1.0, 0.7, 0.85)), Vector3(cos(a) * 0.6, 0.85, sin(a) * 0.6))

	var grow := _anim(1.0, false)
	_tr(grow, "Bush:visible", [0.0, 0.03], [false, true], Animation.INTERPOLATION_NEAREST, true)
	_tr(grow, "Bush:scale", [0.0, 0.85, 1.0], [Vector3.ONE * 0.05, Vector3.ONE * 1.08, Vector3.ONE])
	_tr(grow, "Bush/Flowers:scale", [0.0, 0.7, 1.0], [Vector3.ONE * 0.01, Vector3.ONE * 0.01, Vector3.ONE])
	_player(root, {"grow": grow}, "")
	return root


# --- Pickups and markers ---------------------------------------------------------
# Pickups need: AnimationPlayer with idle (loops) and collect (played when
# picked up; the scene is removed when it finishes). Label is just looks.

func _pickup(root_name: String, color: Color, text: String, shape: Callable) -> Node3D:
	var root := _root_node(root_name, "A pickup. idle loops; level.gd plays collect when Tick picks it up, then removes it.")
	_disc(root, color)
	var floater := _node("Floater", root, Vector3(0, 1.5, 0))
	shape.call(floater, color)
	_label(root, "Label", text, Vector3(0, 2.6, 0), 56, color.lightened(0.4))

	var idle := _anim(4.0, true)
	_tr(idle, "Floater:rotation:y", [0.0, 4.0], [0.0, TAU], Animation.INTERPOLATION_LINEAR)
	_tr(idle, "Floater:position:y", [0.0, 1.0, 2.0, 3.0, 4.0], [1.5, 1.65, 1.5, 1.35, 1.5])
	_tr(idle, "Floater:scale", [0.0], [Vector3.ONE])
	_tr(idle, "Disc:scale", [0.0], [Vector3.ONE])
	var collect := _anim(0.5, false)
	_tr(collect, "Floater:position:y", [0.0, 0.5], [1.5, 3.0])
	_tr(collect, "Floater:scale", [0.0, 0.15, 0.5], [Vector3.ONE, Vector3.ONE * 1.4, Vector3.ONE * 0.01])
	_tr(collect, "Floater:rotation:y", [0.0, 0.5], [0.0, TAU * 2.0], Animation.INTERPOLATION_LINEAR)
	_tr(collect, "Disc:scale", [0.0, 0.5], [Vector3.ONE, Vector3(0.01, 1, 0.01)])
	_tr(collect, "Label:visible", [0.0], [false], Animation.INTERPOLATION_NEAREST, true)
	_player(root, {"idle": idle, "collect": collect}, "idle")
	return root


func _hourglass(parent: Node3D, color: Color) -> void:
	var glass := _mat(color, true)
	var top := _cone(0.35, 0.45, false)
	_mesh("Top", parent, top, glass, Vector3(0, 0.23, 0))
	_mesh("Bottom", parent, _cone(0.35, 0.45, true), glass, Vector3(0, -0.23, 0))
	var wood := _mat(Color(0.55, 0.4, 0.26))
	_mesh("FrameTop", parent, _cylinder(0.4, 0.06), wood, Vector3(0, 0.48, 0))
	_mesh("FrameBottom", parent, _cylinder(0.4, 0.06), wood, Vector3(0, -0.48, 0))


func _gear_shape(parent: Node3D, color: Color) -> void:
	var metal := _mat(color, true)
	_mesh("Wheel", parent, _cylinder(0.32, 0.12), metal, Vector3.ZERO).rotation.x = PI / 2.0
	for i in 8:
		var a := i * TAU / 8.0
		var tooth := _mesh("Tooth%d" % i, parent, _box(Vector3(0.14, 0.14, 0.12)), metal,
				Vector3(cos(a), sin(a), 0) * 0.38)
		tooth.rotation.z = a
	_mesh("Hub", parent, _cylinder(0.1, 0.16), _mat(Color(0.5, 0.35, 0.15)), Vector3.ZERO).rotation.x = PI / 2.0


func _packet_shape(parent: Node3D, color: Color) -> void:
	_mesh("Packet", parent, _box(Vector3(0.4, 0.5, 0.06)), _mat(Color(0.95, 0.9, 0.75)), Vector3.ZERO)
	_mesh("Picture", parent, _sphere(0.11), _mat(color, true), Vector3(0, 0.05, 0.04))
	_mesh("Fold", parent, _box(Vector3(0.42, 0.08, 0.07)), _mat(Color(0.8, 0.6, 0.35)), Vector3(0, 0.23, 0))


func _arch(root: Node3D, vines: int) -> void:
	var wood := _mat(Color(0.55, 0.4, 0.26))
	var arch := _node("Arch", root, Vector3.ZERO)
	_mesh("PostL", arch, _box(Vector3(0.18, 2.4, 0.18)), wood, Vector3(-0.85, 1.2, 0))
	_mesh("PostR", arch, _box(Vector3(0.18, 2.4, 0.18)), wood, Vector3(0.85, 1.2, 0))
	_mesh("Beam", arch, _box(Vector3(2.0, 0.18, 0.28)), wood, Vector3(0, 2.4, 0))
	var leaf := _mat(Color(0.3, 0.55, 0.28))
	var rose := _mat(Color(0.95, 0.45, 0.6))
	for i in vines:
		var x := -0.9 + 1.8 * float(i) / maxf(1.0, vines - 1.0)
		_mesh("Vine%d" % i, arch, _sphere(0.15), leaf if i % 2 == 0 else rose,
				Vector3(x, 2.5 + 0.05 * (i % 3), 0.05 * ((i % 2) * 2 - 1)))


func _exit() -> Node3D:
	var root := _root_node("Exit", "The level exit. idle loops.")
	_disc(root, Color(1.0, 0.85, 0.3))
	_arch(root, 6)
	_label(root, "Label", "Exit", Vector3(0, 3.0, 0), 56, Color(1.0, 0.95, 0.7))
	var idle := _anim(2.0, true)
	_tr(idle, "Disc:scale", [0.0, 1.0, 2.0], [Vector3.ONE, Vector3(1.1, 1, 1.1), Vector3.ONE])
	_player(root, {"idle": idle}, "idle")
	return root


func _checkpoint() -> Node3D:
	var root := _root_node("Checkpoint", "A checkpoint. level.gd plays lit when Tick first reaches it.")
	_disc(root, Color(0.5, 0.8, 1.0))
	var post := _node("LampPost", root, Vector3(0.75, 0, -0.75))
	_mesh("Pole", post, _box(Vector3(0.12, 1.4, 0.12)), _mat(Color(0.3, 0.3, 0.32)), Vector3(0, 0.7, 0))
	_mesh("Lamp", post, _sphere(0.15), _mat(Color(0.75, 0.9, 1.0), true), Vector3(0, 1.45, 0))
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(0.75, 0.9, 1.0)
	light.light_energy = 0.0
	light.omni_range = 4.0
	light.position = Vector3(0, 1.45, 0)
	post.add_child(light)
	var reset := _anim(0.001, false)
	_tr(reset, "LampPost/Light:light_energy", [0.0], [0.0])
	_tr(reset, "LampPost/Lamp:scale", [0.0], [Vector3.ONE])
	var lit := _anim(0.6, false)
	_tr(lit, "LampPost/Light:light_energy", [0.0, 0.25, 0.6], [0.0, 2.5, 1.4])
	_tr(lit, "LampPost/Lamp:scale", [0.0, 0.25, 0.6], [Vector3.ONE, Vector3.ONE * 1.8, Vector3.ONE * 1.25])
	_player(root, {"RESET": reset, "lit": lit}, "")
	return root


## Hub doors and the Endless Garden gate. level.gd writes Label's text.
func _arch_marker(root_name: String, color: Color, text: String, vines: int) -> Node3D:
	var root := _root_node(root_name, "A hub marker. level.gd writes the Label text. idle loops.")
	_disc(root, color)
	_arch(root, vines)
	_label(root, "Label", text, Vector3(0, 3.0, 0), 52, color.lightened(0.3))
	var idle := _anim(2.4, true)
	_tr(idle, "Disc:scale", [0.0, 1.2, 2.4], [Vector3.ONE, Vector3(1.08, 1, 1.08), Vector3.ONE])
	_player(root, {"idle": idle}, "idle")
	return root


func _hat_stand() -> Node3D:
	var root := _root_node("HatStand", "The hub hat stand. idle loops.")
	_disc(root, Color(1.0, 0.6, 0.8))
	var wood := _mat(Color(0.55, 0.4, 0.26))
	var stand := _node("Stand", root, Vector3(0.7, 0, -0.6))
	_mesh("Foot", stand, _cylinder(0.3, 0.04), wood, Vector3(0, 0.02, 0))
	_mesh("Pole", stand, _box(Vector3(0.12, 1.6, 0.12)), wood, Vector3(0, 0.8, 0))
	var hat := _node("Hat", stand, Vector3(0, 1.62, 0))
	var straw := _mat(Color(0.9, 0.8, 0.45))
	_mesh("Brim", hat, _cylinder(0.28, 0.04), straw, Vector3.ZERO)
	_mesh("Crown", hat, _cylinder(0.15, 0.2), straw, Vector3(0, 0.12, 0))
	_label(root, "Label", "Hat stand", Vector3(0, 2.6, 0), 52, Color(1.0, 0.8, 0.9))
	var idle := _anim(3.0, true)
	_tr(idle, "Stand/Hat:rotation:y", [0.0, 3.0], [0.0, TAU], Animation.INTERPOLATION_LINEAR)
	_tr(idle, "Disc:scale", [0.0, 1.5, 3.0], [Vector3.ONE, Vector3(1.08, 1, 1.08), Vector3.ONE])
	_player(root, {"idle": idle}, "idle")
	return root


# --- Bell tower ----------------------------------------------------------------
# Needs: Rubble, Stage1..Stage7 (level.gd shows the stages you've earned
# gears for), Label. idle loops (hands turn, bell swings, flag waves).

func _tower() -> Node3D:
	var root := _root_node("BellTower", "The hub's bell tower. level.gd shows Rubble at 0 gears and each StageN once you have N gears, and writes the Label. Add detail to any stage freely.")
	var stone := Color(0.84, 0.8, 0.72)
	var brass := Color(0.82, 0.62, 0.28)
	_mesh("Base", root, _box(Vector3(5.6, 0.6, 5.6)), _mat(Color(0.6, 0.6, 0.62)), Vector3(0, 0.3, 0))
	var rubble := _node("Rubble", root, Vector3.ZERO)
	var spots := [Vector3(-1.5, 0.8, 1.2), Vector3(1.4, 0.75, 1.5), Vector3(0.2, 0.9, -1.3), Vector3(-1.2, 0.7, -1.6),
			Vector3(1.8, 0.8, -0.6), Vector3(-0.3, 1.0, 0.4), Vector3(0.9, 0.7, 0.2), Vector3(-1.9, 0.75, 0.0)]
	for i in spots.size():
		_mesh("Stone%d" % i, rubble, _sphere(0.35 + 0.05 * (i % 3)), _mat(stone.darkened(0.15)), spots[i])

	var s1 := _node("Stage1", root, Vector3.ZERO)
	_mesh("LowerWalls", s1, _box(Vector3(4.4, 3.0, 4.4)), _mat(stone), Vector3(0, 2.1, 0))
	_mesh("Door", s1, _box(Vector3(1.0, 1.6, 0.05)), _mat(Color(0.45, 0.3, 0.2)), Vector3(0, 1.4, 2.22))
	const LOGO := "res://objects/textures/otech_logo.png"
	if ResourceLoader.exists(LOGO):
		_logo_plaque(s1, load(LOGO) as Texture2D)
	var s2 := _node("Stage2", root, Vector3.ZERO)
	_mesh("UpperWalls", s2, _box(Vector3(3.8, 3.0, 3.8)), _mat(stone.darkened(0.05)), Vector3(0, 5.1, 0))
	var s3 := _node("Stage3", root, Vector3.ZERO)
	_mesh("ClockFace", s3, _cylinder(1.3, 0.12), _mat(Color(0.98, 0.95, 0.88)), Vector3(0, 5.0, 1.95)).rotation.x = PI / 2.0
	_mesh("ClockRim", s3, _cylinder(1.4, 0.08), _mat(brass), Vector3(0, 5.0, 1.92)).rotation.x = PI / 2.0
	var s4 := _node("Stage4", root, Vector3(0, 5.0, 2.04))
	var long_hand := _node("LongHand", s4, Vector3.ZERO)
	_mesh("Hand", long_hand, _box(Vector3(0.12, 1.0, 0.05)), _mat(Color(0.15, 0.15, 0.2)), Vector3(0, 0.45, 0))
	var short_hand := _node("ShortHand", s4, Vector3(0, 0, 0.01))
	_mesh("Hand", short_hand, _box(Vector3(0.14, 0.7, 0.05)), _mat(Color(0.6, 0.2, 0.2)), Vector3(0, 0.3, 0))
	var s5 := _node("Stage5", root, Vector3.ZERO)
	for sx in [-1.5, 1.5]:
		for sz in [-1.5, 1.5]:
			_mesh("Pillar", s5, _box(Vector3(0.35, 1.8, 0.35)), _mat(stone), Vector3(sx, 7.5, sz))
	var bell := _node("Bell", s5, Vector3(0, 8.3, 0))
	_mesh("BellBody", bell, _cone2(0.35, 0.75, 0.9), _mat(brass, true), Vector3(0, -0.7, 0))
	var s6 := _node("Stage6", root, Vector3.ZERO)
	_mesh("Roof", s6, _cone(2.8, 2.4, false), _mat(Color(0.75, 0.3, 0.25)), Vector3(0, 9.6, 0))
	var s7 := _node("Stage7", root, Vector3.ZERO)
	_mesh("FlagPole", s7, _box(Vector3(0.08, 1.4, 0.08)), _mat(Color(0.4, 0.3, 0.2)), Vector3(0, 11.5, 0))
	var flag := _node("Flag", s7, Vector3(0, 11.9, 0))
	_mesh("Cloth", flag, _box(Vector3(0.7, 0.4, 0.04)), _mat(Color(1.0, 0.85, 0.3), true), Vector3(0.38, 0, 0))
	var lit := _mat(Color(1.0, 0.85, 0.45), true)
	_mesh("WindowFront", s7, _box(Vector3(0.6, 0.9, 0.05)), lit, Vector3(0, 2.6, 2.22))
	_mesh("WindowEast", s7, _box(Vector3(0.05, 0.9, 0.6)), lit, Vector3(2.22, 2.6, 0))
	_mesh("WindowWest", s7, _box(Vector3(0.05, 0.9, 0.6)), lit, Vector3(-2.22, 2.6, 0))
	_label(root, "Label", "The Bell Tower", Vector3(0, 6.0, 3.2), 64, Color(1.0, 0.9, 0.6)).no_depth_test = false

	var idle := _anim(12.0, true)
	_tr(idle, "Stage4/LongHand:rotation:z", [0.0, 12.0], [0.0, -TAU], Animation.INTERPOLATION_LINEAR)
	_tr(idle, "Stage4/ShortHand:rotation:z", [0.0, 12.0], [0.0, -TAU / 12.0], Animation.INTERPOLATION_LINEAR)
	var bt: Array = []
	var bv: Array = []
	for k in 9:
		bt.append(k * 1.5)
		bv.append(0.0 if k % 2 == 0 else (0.25 if k % 4 == 1 else -0.25))
	_tr(idle, "Stage5/Bell:rotation:z", bt, bv)
	var ft: Array = []
	var fv: Array = []
	for k in 13:
		ft.append(k * 1.0)
		fv.append(0.25 if k % 2 == 0 else -0.25)
	_tr(idle, "Stage7/Flag:rotation:y", ft, fv)
	_player(root, {"idle": idle}, "idle")
	return root


## A framed white board with the logo on it, on the front of the lower walls,
## above the door.
func _logo_plaque(parent: Node3D, logo: Texture2D) -> void:
	var plaque := _node("LogoPlaque", parent, Vector3(0, 2.95, 2.21))
	plaque.editor_description = "The logo on the bell tower. Move or scale this node to reposition it; swap the texture on Logo to change the image."
	var brass := _mat(Color(0.82, 0.62, 0.28))
	brass.metallic = 0.6
	brass.roughness = 0.35
	_mesh("Frame", plaque, _box(Vector3(1.3, 1.3, 0.06)), brass, Vector3.ZERO)
	_mesh("Board", plaque, _box(Vector3(1.2, 1.2, 0.07)), _mat(Color(1, 1, 1)), Vector3.ZERO)
	var sprite := Sprite3D.new()
	sprite.name = "Logo"
	sprite.texture = logo
	sprite.pixel_size = 1.05 / float(logo.get_height())   # about 1 m tall
	sprite.position = Vector3(0, 0, 0.04)
	plaque.add_child(sprite)


# --- Helpers -------------------------------------------------------------------

func _root_node(root_name: String, note: String) -> Node3D:
	var root := Node3D.new()
	root.name = root_name
	root.editor_description = note
	return root


func _node(n: String, parent: Node, pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = n
	node.position = pos
	parent.add_child(node)
	return node


func _mesh(n: String, parent: Node, mesh: PrimitiveMesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.name = n
	node.mesh = mesh
	node.position = pos
	parent.add_child(node, true)
	return node


func _disc(root: Node3D, color: Color) -> void:
	_mesh("Disc", root, _cylinder(0.85, 0.1), _mat(color, true), Vector3(0, 0.05, 0))


func _label(parent: Node3D, n: String, text: String, pos: Vector3, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.name = n
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = size
	l.outline_size = 12
	l.no_depth_test = true
	l.modulate = color
	l.position = pos
	parent.add_child(l)
	return l


func _mat(color: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.8
	return m


func _water(alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.8, 1.0, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	return m


func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	return m


func _cylinder(r: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	return m


## A cone: point up (or down when flipped).
func _cone(r: float, h: float, flipped: bool) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r if flipped else 0.0
	m.bottom_radius = 0.0 if flipped else r
	m.height = h
	return m


func _cone2(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	return m


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _anim(length: float, loop: bool) -> Animation:
	var a := Animation.new()
	a.length = length
	if loop:
		a.loop_mode = Animation.LOOP_LINEAR
	return a


func _tr(a: Animation, path: String, times: Array, values: Array,
		interp := Animation.INTERPOLATION_CUBIC, discrete := false) -> void:
	var t := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(t, NodePath(path))
	a.track_set_interpolation_type(t, interp)
	if discrete:
		a.value_track_set_update_mode(t, Animation.UPDATE_DISCRETE)
	for i in times.size():
		a.track_insert_key(t, times[i], values[i])


func _player(root: Node3D, anims: Dictionary, autoplay: String) -> void:
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	root.add_child(player)
	var lib := AnimationLibrary.new()
	for n: String in anims:
		lib.add_animation(StringName(n), anims[n])
	player.add_animation_library(&"", lib)
	if autoplay != "":
		player.autoplay = StringName(autoplay)


func _set_owner(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		child.owner = owner_node
		_set_owner(child, owner_node)
