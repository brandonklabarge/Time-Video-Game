extends SceneTree
## One-off builder for res://player/tick_model.tscn, Tick's editable model.
## Run from the project folder:
##   godot --headless --script res://tools/build_tick_model.gd
## It refuses to overwrite an existing model, so your edits are safe.
## Pass  -- --force  to rebuild from scratch.

const OUT := "res://player/tick_model.tscn"

var _root: Node3D


func _init() -> void:
	if FileAccess.file_exists(OUT) and not "--force" in OS.get_cmdline_user_args():
		# Keep the existing model and its edits; only add what's missing.
		print("Upgrading existing %s (add -- --force to rebuild from scratch)." % OUT)
		_root = (load(OUT) as PackedScene).instantiate() as Node3D
		_add_animation_tree(_root)
		_add_hats(_root)
		_save()
		return

	_root = Node3D.new()
	_root.name = "TickModel"
	_root.editor_description = "Tick's model. Faces +Z. Edit freely.\nThe game uses: AnimationPlayer with 'idle', 'walk' and 'hurt' animations, and the nodes HandPivotLong / HandPivotShort (spun by code to follow the world clock). Everything else is just looks."

	var gold := _mat(Color(1.0, 0.78, 0.32), 0.45)
	var brass := _mat(Color(0.78, 0.58, 0.25), 0.35, 0.6)
	var cream := _mat(Color(0.98, 0.96, 0.9), 0.8)
	var ink := _mat(Color(0.15, 0.15, 0.2), 0.6)
	var red := _mat(Color(0.7, 0.2, 0.2), 0.6)
	var blush := _mat(Color(1.0, 0.6, 0.6), 0.9)

	var body := _node("Body", _root, Vector3.ZERO)
	_mesh("Torso", body, _capsule(0.38, 1.2), gold, Vector3(0, 0.62, 0))

	var rim := _mesh("ClockRim", body, _cylinder(0.27, 0.04), brass, Vector3(0, 0.62, 0.355))
	rim.rotation.x = PI / 2.0
	var face := _mesh("ClockFace", body, _cylinder(0.235, 0.05), cream, Vector3(0, 0.62, 0.37))
	face.rotation.x = PI / 2.0
	var long_pivot := _node("HandPivotLong", body, Vector3(0, 0.62, 0.40))
	long_pivot.editor_description = "Spun by player.gd to follow the world clock."
	_mesh("HandLong", long_pivot, _box(Vector3(0.04, 0.19, 0.02)), ink, Vector3(0, 0.095, 0))
	var short_pivot := _node("HandPivotShort", body, Vector3(0, 0.62, 0.41))
	short_pivot.editor_description = "Spun by player.gd to follow the world clock."
	_mesh("HandShort", short_pivot, _box(Vector3(0.05, 0.12, 0.02)), red, Vector3(0, 0.06, 0))

	_mesh("EyeL", body, _sphere(0.055), ink, Vector3(-0.12, 0.98, 0.33))
	_mesh("EyeR", body, _sphere(0.055), ink, Vector3(0.12, 0.98, 0.33))
	var cheek_l := _mesh("CheekL", body, _sphere(0.06), blush, Vector3(-0.23, 0.9, 0.29))
	cheek_l.scale = Vector3(1.0, 0.6, 0.5)
	var cheek_r := _mesh("CheekR", body, _sphere(0.06), blush, Vector3(0.23, 0.9, 0.29))
	cheek_r.scale = Vector3(1.0, 0.6, 0.5)

	_mesh("CrownStem", body, _cylinder(0.04, 0.12), brass, Vector3(0, 1.24, 0))
	_mesh("Crown", body, _sphere(0.1), brass, Vector3(0, 1.33, 0))

	# Wind-up key on the back. Spins in the animations.
	var key := _node("Key", body, Vector3(0, 0.7, -0.38))
	var stem := _mesh("KeyStem", key, _cylinder(0.04, 0.24), brass, Vector3(0, 0, -0.12))
	stem.rotation.x = PI / 2.0
	var bow_l := _mesh("KeyBowL", key, _sphere(0.1), brass, Vector3(-0.1, 0, -0.26))
	bow_l.scale = Vector3(1.0, 1.0, 0.35)
	var bow_r := _mesh("KeyBowR", key, _sphere(0.1), brass, Vector3(0.1, 0, -0.26))
	bow_r.scale = Vector3(1.0, 1.0, 0.35)

	var arm_l := _node("ArmL", body, Vector3(-0.37, 0.72, 0))
	arm_l.rotation.z = -0.2
	_mesh("HandL", arm_l, _capsule(0.07, 0.32), gold, Vector3(0, -0.14, 0))
	var arm_r := _node("ArmR", body, Vector3(0.37, 0.72, 0))
	arm_r.rotation.z = 0.2
	_mesh("HandR", arm_r, _capsule(0.07, 0.32), gold, Vector3(0, -0.14, 0))

	var foot_l := _mesh("FootL", _root, _sphere(0.13), brass, Vector3(-0.17, 0.07, 0))
	foot_l.scale = Vector3(1.0, 0.6, 1.3)
	var foot_r := _mesh("FootR", _root, _sphere(0.13), brass, Vector3(0.17, 0.07, 0))
	foot_r.scale = Vector3(1.0, 0.6, 1.3)

	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	_root.add_child(player)
	var lib := AnimationLibrary.new()
	lib.add_animation(&"RESET", _anim_reset())
	lib.add_animation(&"idle", _anim_idle())
	lib.add_animation(&"walk", _anim_walk())
	lib.add_animation(&"hurt", _anim_hurt())
	player.add_animation_library(&"", lib)
	_add_animation_tree(_root)
	_add_hats(_root)
	_save()


func _save() -> void:
	_set_owner(_root)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://player"))
	var scene := PackedScene.new()
	var err := scene.pack(_root)
	if err == OK:
		err = ResourceSaver.save(scene, OUT)
	print("Saved %s: %s" % [OUT, error_string(err)])
	_root.free()
	quit()


# --- Hats ------------------------------------------------------------------------
#
# Body/HatMount holds one child per hat. The game shows the chosen one and
# hides the rest (by node name: see Progress.HATS). Add or restyle hats freely.

func _add_hats(root: Node3D) -> void:
	var body := root.get_node_or_null("Body")
	if not body or body.get_node_or_null("HatMount"):
		return
	var mount := _node("HatMount", body, Vector3(0, 1.22, 0))
	mount.editor_description = "One child per hat; the game shows one by name (see Progress.HATS in progress.gd)."

	var straw := _mat(Color(0.92, 0.8, 0.45), 0.9)
	var hat := _node("HatStraw", mount, Vector3.ZERO)
	_mesh("Brim", hat, _cylinder(0.42, 0.04), straw, Vector3(0, 0.06, 0))
	_mesh("Crown", hat, _cylinder(0.22, 0.2), straw, Vector3(0, 0.16, 0))
	_mesh("Band", hat, _cylinder(0.225, 0.05), _mat(Color(0.75, 0.25, 0.25), 0.7), Vector3(0, 0.1, 0))

	hat = _node("HatFlowers", mount, Vector3.ZERO)
	var petals: Array[Color] = [Color(1.0, 0.55, 0.7), Color(1.0, 0.88, 0.35), Color(0.97, 0.96, 0.92)]
	for i in 8:
		var a := i * TAU / 8.0
		_mesh("Flower%d" % i, hat, _sphere(0.075), _mat(petals[i % 3], 0.8),
				Vector3(cos(a) * 0.27, 0.05, sin(a) * 0.27))

	var black := _mat(Color(0.12, 0.12, 0.15), 0.5)
	hat = _node("HatTop", mount, Vector3.ZERO)
	_mesh("Brim", hat, _cylinder(0.32, 0.03), black, Vector3(0, 0.05, 0))
	_mesh("Crown", hat, _cylinder(0.2, 0.42), black, Vector3(0, 0.26, 0))
	_mesh("Band", hat, _cylinder(0.205, 0.06), _mat(Color(0.5, 0.3, 0.7), 0.6), Vector3(0, 0.1, 0))

	var brass := _mat(Color(0.82, 0.62, 0.28), 0.3, 0.7)
	hat = _node("HatBell", mount, Vector3.ZERO)
	var dome := _sphere(0.26)
	dome.is_hemisphere = true
	_mesh("Dome", hat, dome, brass, Vector3(0, 0.0, 0))
	_mesh("Knob", hat, _sphere(0.06), brass, Vector3(0, 0.28, 0))

	for h in mount.get_children():
		(h as Node3D).visible = false


# --- AnimationTree ---------------------------------------------------------------
#
#   move (state machine: idle <-> walk) ─┐
#   hide (blend space: stand/crouch/burrow) ─ apply_hide ─┐
#   clock ─ clock_seek ──────────────────────────────── apply_clock ─ hurt (one-shot) ─ output
#
# Parameters the game sets (see player.gd):
#   parameters/move/conditions/moving, .../stopped   bools
#   parameters/hide/blend_position                   0 seen, 1 grass/bush, 2 hay
#   parameters/clock_seek/seek_request               world clock time, mod 48
#   parameters/hurt/request                          fire on caught / soaked / stung

const TREE_NOTE := "Drives all of Tick's animation. Open the AnimationTree panel to edit it.\nThe game sets: move/conditions/moving + stopped, hide/blend_position (0 seen, 1 grass or bush, 2 hay), clock_seek/seek_request (world clock), and fires hurt/request."


func _add_animation_tree(root: Node3D) -> void:
	var player := root.get_node("AnimationPlayer") as AnimationPlayer
	player.autoplay = &""   # the AnimationTree is in charge now
	var lib := player.get_animation_library(&"")

	_ensure_anim(lib, &"stand", _pose(Vector3.ONE))
	_ensure_anim(lib, &"crouch", _pose(Vector3(1.05, 0.6, 1.05)))
	_ensure_anim(lib, &"burrow", _pose(Vector3(1.1, 0.45, 1.1)))
	_ensure_anim(lib, &"clock", _anim_clock())

	var reset := lib.get_animation(&"RESET")
	_ensure_track(reset, ".:scale", Vector3.ONE)
	_ensure_track(reset, ".:visible", true, true)
	_ensure_track(reset, "Body/HandPivotLong:rotation:z", 0.0)
	_ensure_track(reset, "Body/HandPivotShort:rotation:z", 0.0)

	# Flicker after being sent back, while gardeners can't see Tick.
	# (Matches the 1.5 s of grace in game.gd.)
	var hurt := lib.get_animation(&"hurt")
	if hurt and hurt.find_track(NodePath(".:visible"), Animation.TYPE_VALUE) == -1:
		hurt.length = maxf(hurt.length, 1.5)
		var t := hurt.add_track(Animation.TYPE_VALUE)
		hurt.track_set_path(t, NodePath(".:visible"))
		hurt.value_track_set_update_mode(t, Animation.UPDATE_DISCRETE)
		var time := 0.6
		var shown := false
		while time < 1.5:
			hurt.track_insert_key(t, time, shown)
			shown = not shown
			time += 0.12
		hurt.track_insert_key(t, 1.5, true)

	if root.get_node_or_null("AnimationTree"):
		return

	var bt := AnimationNodeBlendTree.new()

	var sm := AnimationNodeStateMachine.new()
	sm.add_node(&"idle", _clip(&"idle"), Vector2(200, 100))
	sm.add_node(&"walk", _clip(&"walk"), Vector2(450, 100))
	var start := AnimationNodeStateMachineTransition.new()
	start.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(&"Start", &"idle", start)
	sm.add_transition(&"idle", &"walk", _when(&"moving"))
	sm.add_transition(&"walk", &"idle", _when(&"stopped"))
	bt.add_node(&"move", sm, Vector2(0, 0))

	var hide := AnimationNodeBlendSpace1D.new()
	hide.min_space = 0.0
	hide.max_space = 2.0
	hide.add_blend_point(_clip(&"stand"), 0.0)
	hide.add_blend_point(_clip(&"crouch"), 1.0)
	hide.add_blend_point(_clip(&"burrow"), 2.0)
	bt.add_node(&"hide", hide, Vector2(0, 200))

	var apply_hide := AnimationNodeBlend2.new()
	apply_hide.filter_enabled = true
	apply_hide.set_filter_path(NodePath(".:scale"), true)
	bt.add_node(&"apply_hide", apply_hide, Vector2(250, 80))
	bt.connect_node(&"apply_hide", 0, &"move")
	bt.connect_node(&"apply_hide", 1, &"hide")

	bt.add_node(&"clock", _clip(&"clock"), Vector2(0, 380))
	bt.add_node(&"clock_seek", AnimationNodeTimeSeek.new(), Vector2(200, 380))
	bt.connect_node(&"clock_seek", 0, &"clock")

	var apply_clock := AnimationNodeBlend2.new()
	apply_clock.filter_enabled = true
	apply_clock.set_filter_path(NodePath("Body/HandPivotLong:rotation:z"), true)
	apply_clock.set_filter_path(NodePath("Body/HandPivotShort:rotation:z"), true)
	bt.add_node(&"apply_clock", apply_clock, Vector2(450, 160))
	bt.connect_node(&"apply_clock", 0, &"apply_hide")
	bt.connect_node(&"apply_clock", 1, &"clock_seek")

	var hurt_shot := AnimationNodeOneShot.new()
	hurt_shot.fadein_time = 0.05
	hurt_shot.fadeout_time = 0.2
	bt.add_node(&"hurt", hurt_shot, Vector2(680, 160))
	bt.add_node(&"hurt_clip", _clip(&"hurt"), Vector2(450, 320))
	bt.connect_node(&"hurt", 0, &"apply_clock")
	bt.connect_node(&"hurt", 1, &"hurt_clip")
	bt.connect_node(&"output", 0, &"hurt")
	bt.set_node_position(&"output", Vector2(900, 160))

	var tree := AnimationTree.new()
	tree.name = "AnimationTree"
	tree.editor_description = TREE_NOTE
	root.add_child(tree)
	tree.tree_root = bt
	tree.anim_player = NodePath("../AnimationPlayer")
	tree.set("parameters/apply_hide/blend_amount", 1.0)
	tree.set("parameters/apply_clock/blend_amount", 1.0)
	tree.active = true


func _clip(anim: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = anim
	return node


func _when(condition: StringName) -> AnimationNodeStateMachineTransition:
	var t := AnimationNodeStateMachineTransition.new()
	t.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	t.advance_condition = condition
	t.xfade_time = 0.15
	return t


func _ensure_anim(lib: AnimationLibrary, anim_name: StringName, anim: Animation) -> void:
	if not lib.has_animation(anim_name):
		lib.add_animation(anim_name, anim)


func _ensure_track(anim: Animation, path: String, value: Variant, discrete := false) -> void:
	if anim.find_track(NodePath(path), Animation.TYPE_VALUE) != -1:
		return
	var t := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(t, NodePath(path))
	if discrete:
		anim.value_track_set_update_mode(t, Animation.UPDATE_DISCRETE)
	anim.track_insert_key(t, 0.0, value)


## A held pose for the hide blend space: just the model's overall squash.
func _pose(scale: Vector3) -> Animation:
	var a := Animation.new()
	a.length = 1.0
	a.loop_mode = Animation.LOOP_LINEAR
	_track(a, ".:scale", [0.0], [scale])
	return a


## 48 clock-seconds of hand movement. The long hand turns every 4 s and the
## short hand every 48 s. The game seeks this to the world clock.
func _anim_clock() -> Animation:
	var a := Animation.new()
	a.length = 48.0
	a.loop_mode = Animation.LOOP_LINEAR
	_track(a, "Body/HandPivotLong:rotation:z", [0.0, 48.0], [0.0, -TAU * 12.0], Animation.INTERPOLATION_LINEAR)
	_track(a, "Body/HandPivotShort:rotation:z", [0.0, 48.0], [0.0, -TAU], Animation.INTERPOLATION_LINEAR)
	return a


# --- Animations ----------------------------------------------------------------

const FOOT_L := Vector3(-0.17, 0.07, 0.0)
const FOOT_R := Vector3(0.17, 0.07, 0.0)


func _anim_reset() -> Animation:
	var a := Animation.new()
	a.length = 0.001
	_track(a, "Body:position", [0.0], [Vector3.ZERO])
	_track(a, "Body:rotation", [0.0], [Vector3.ZERO])
	_track(a, "Body:scale", [0.0], [Vector3.ONE])
	_track(a, "Body/ArmL:rotation:x", [0.0], [0.0])
	_track(a, "Body/ArmR:rotation:x", [0.0], [0.0])
	_track(a, "Body/Key:rotation:z", [0.0], [0.0])
	_track(a, "FootL:position", [0.0], [FOOT_L])
	_track(a, "FootR:position", [0.0], [FOOT_R])
	return a


func _anim_idle() -> Animation:
	var a := Animation.new()
	a.length = 1.6
	a.loop_mode = Animation.LOOP_LINEAR
	_track(a, "Body:position:y", [0.0, 0.8, 1.6], [0.0, 0.03, 0.0])
	_track(a, "Body:scale", [0.0, 0.8, 1.6], [Vector3.ONE, Vector3(1.03, 0.97, 1.03), Vector3.ONE])
	_track(a, "Body:rotation:z", [0.0], [0.0])
	_track(a, "Body/ArmL:rotation:x", [0.0, 0.8, 1.6], [0.0, 0.12, 0.0])
	_track(a, "Body/ArmR:rotation:x", [0.0, 0.8, 1.6], [0.0, -0.12, 0.0])
	_track(a, "Body/Key:rotation:z", [0.0, 1.6], [0.0, TAU], Animation.INTERPOLATION_LINEAR)
	_track(a, "FootL:position", [0.0], [FOOT_L])
	_track(a, "FootR:position", [0.0], [FOOT_R])
	return a


func _anim_walk() -> Animation:
	var a := Animation.new()
	a.length = 0.5
	a.loop_mode = Animation.LOOP_LINEAR
	var up := Vector3(0, 0.12, 0)
	var fwd := Vector3(0, 0, 0.16)
	_track(a, "FootL:position", [0.0, 0.25, 0.375, 0.5],
			[FOOT_L + fwd, FOOT_L - fwd, FOOT_L + up, FOOT_L + fwd])
	_track(a, "FootR:position", [0.0, 0.125, 0.25, 0.5],
			[FOOT_R - fwd, FOOT_R + up, FOOT_R + fwd, FOOT_R - fwd])
	_track(a, "Body:position:y", [0.0, 0.125, 0.25, 0.375, 0.5], [0.0, 0.06, 0.0, 0.06, 0.0])
	_track(a, "Body:rotation:z", [0.0, 0.25, 0.5], [0.07, -0.07, 0.07])
	_track(a, "Body:scale", [0.0], [Vector3.ONE])
	_track(a, "Body/ArmL:rotation:x", [0.0, 0.25, 0.5], [0.6, -0.6, 0.6])
	_track(a, "Body/ArmR:rotation:x", [0.0, 0.25, 0.5], [-0.6, 0.6, -0.6])
	_track(a, "Body/Key:rotation:z", [0.0, 0.5], [0.0, TAU], Animation.INTERPOLATION_LINEAR)
	return a


func _anim_hurt() -> Animation:
	var a := Animation.new()
	a.length = 0.6
	_track(a, "Body:position:y", [0.0, 0.2, 0.45, 0.6], [0.0, 0.5, 0.0, 0.0])
	_track(a, "Body:rotation:y", [0.0, 0.45], [0.0, TAU], Animation.INTERPOLATION_LINEAR)
	_track(a, "Body:scale", [0.0, 0.45, 0.52, 0.6],
			[Vector3.ONE, Vector3.ONE, Vector3(1.2, 0.75, 1.2), Vector3.ONE])
	_track(a, "Body/ArmL:rotation:x", [0.0, 0.2, 0.6], [0.0, -2.4, 0.0])
	_track(a, "Body/ArmR:rotation:x", [0.0, 0.2, 0.6], [0.0, -2.4, 0.0])
	_track(a, "Body/Key:rotation:z", [0.0, 0.6], [0.0, TAU * 2.0], Animation.INTERPOLATION_LINEAR)
	return a


func _track(a: Animation, path: String, times: Array, values: Array,
		interp := Animation.INTERPOLATION_CUBIC) -> void:
	var t := a.add_track(Animation.TYPE_VALUE)
	a.track_set_path(t, NodePath(path))
	a.track_set_interpolation_type(t, interp)
	for i in times.size():
		a.track_insert_key(t, times[i], values[i])


# --- Building helpers ----------------------------------------------------------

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
	parent.add_child(node)
	return node


func _mat(color: Color, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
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


func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _set_owner(node: Node) -> void:
	for child in node.get_children():
		child.owner = _root
		_set_owner(child)
