class_name Look
extends RefCounted
## The "looks" side of the game.
##
## Every character and object has a scene in res://objects/ made of plain
## nodes (meshes, lights, particles, labels) and an AnimationPlayer. Those
## scenes have no code, so you can open and change them freely in the editor.
## The scripts in res://scripts/ hold the rules: they load a scene with
## spawn(), then tell its AnimationPlayer what to play and how fast.
##
## Things that live "on the world clock" (patrols, bees, sprinklers) play
## their animations at clock_speed(): frozen when time is stopped, backwards
## while rewinding, faster while fast-forwarding.

const OBJECTS := "res://objects/"
const STYLE_PATH := "res://garden/garden_style.tres"

static var _style: GardenStyle


## Instance res://objects/<scene_name>.tscn under parent. If the scene is
## missing, an empty node is used so the game still runs.
static func spawn(parent: Node, scene_name: String) -> Node3D:
	var path := OBJECTS + scene_name + ".tscn"
	var node: Node3D
	if ResourceLoader.exists(path):
		node = (load(path) as PackedScene).instantiate() as Node3D
	if not node:
		push_warning("Missing %s. Run: godot --headless --script res://tools/build_scenes.gd" % path)
		node = Node3D.new()
	parent.add_child(node)
	return node


static func anim(root: Node) -> AnimationPlayer:
	return root.get_node_or_null("AnimationPlayer") as AnimationPlayer


## Find a named node anywhere inside a spawned scene (null if it was removed).
static func part(root: Node, node_name: String) -> Node:
	return root.find_child(node_name, true, false)


## Play an animation unless it's already playing. Missing animations are skipped.
static func play(player: AnimationPlayer, anim_name: StringName, blend := 0.15) -> void:
	if player and player.has_animation(anim_name) and player.current_animation != anim_name:
		player.play(anim_name, blend)


## Show an animation frozen at a point (0..1) of its length. Used for things
## that grow with the world clock, so rewinding un-grows them.
static func seek(player: AnimationPlayer, anim_name: StringName, fraction: float) -> void:
	if not player or not player.has_animation(anim_name):
		return
	if player.assigned_animation != anim_name or player.is_playing():
		player.play(anim_name)
		player.pause()
	player.seek(clampf(fraction, 0.0, 1.0) * player.get_animation(anim_name).length, true)


## Animation speed for things on the world clock.
static func clock_speed() -> float:
	return TimeFlow.scale()


static func style() -> GardenStyle:
	if not _style:
		if ResourceLoader.exists(STYLE_PATH):
			_style = load(STYLE_PATH) as GardenStyle
		if not _style:
			_style = GardenStyle.new()
	return _style
