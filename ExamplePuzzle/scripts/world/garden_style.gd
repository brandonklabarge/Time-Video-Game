class_name GardenStyle
extends Resource
## The look of every garden: colours, sizes and how much scenery there is.
## Open res://garden/garden_style.tres and edit it in the Inspector; changes
## show the next time a level loads.
##
## This file is only about looks. Where things are comes from the level map
## (levels.gd / garden_gen.gd), and how characters and objects look and move
## is in their scenes in res://objects/.

@export_group("Lighting")
@export var sky_color := Color(0.58, 0.75, 0.82)
@export var ambient_color := Color(0.9, 0.88, 0.8)
@export_range(0.0, 2.0, 0.05) var ambient_energy := 0.6
@export var sun_color := Color(1.0, 0.95, 0.85)
## Sun direction as rotation in degrees (x = height, y = compass).
@export var sun_rotation := Vector3(-55.0, 35.0, 0.0)
@export var sun_shadows := true
@export var fog_color := Color(0.7, 0.8, 0.85)
@export_range(0.0, 0.05, 0.001) var fog_density := 0.006

@export_group("Lawn")
@export var lawn_color_a := Color(0.56, 0.7, 0.36)
@export var lawn_color_b := Color(0.53, 0.68, 0.34)
@export var outside_ground_color := Color(0.33, 0.48, 0.26)
@export var tuft_color := Color(0.4, 0.6, 0.28)
@export_range(0.0, 1.0, 0.01) var tuft_chance := 0.45
@export_range(0.0, 1.0, 0.01) var wildflower_chance := 0.1
@export_range(0.0, 1.0, 0.01) var pebble_chance := 0.05
@export var pebble_color := Color(0.62, 0.6, 0.57)

@export_group("Hedges")
@export var hedge_color := Color(0.24, 0.43, 0.22)
@export_range(0.5, 4.0, 0.05) var hedge_height_min := 1.9
@export_range(0.5, 4.0, 0.05) var hedge_height_max := 2.5
@export_range(0, 6) var hedge_lumps := 2
@export_range(0.0, 1.0, 0.01) var hedge_rose_chance := 0.15

@export_group("Trees")
@export var trunk_color := Color(0.45, 0.3, 0.18)
@export var tree_leaf_color := Color(0.27, 0.52, 0.23)
@export_range(0.0, 1.0, 0.01) var fruit_chance := 0.35
@export var fruit_colors: Array[Color] = [Color(1.0, 0.55, 0.2), Color(0.9, 0.25, 0.25)]

@export_group("Ponds")
@export var water_color := Color(0.32, 0.56, 0.76)
@export var pond_stone_color := Color(0.62, 0.62, 0.6)
@export_range(0.0, 1.0, 0.01) var lily_pad_chance := 0.45
@export var lily_pad_color := Color(0.3, 0.6, 0.3)
@export var lily_flower_color := Color(1.0, 0.7, 0.8)

@export_group("Fences")
@export var fence_wood_color := Color(0.62, 0.47, 0.3)

@export_group("Hiding places")
@export_range(0, 40) var tall_grass_blades := 14
@export_range(0.2, 3.0, 0.05) var tall_grass_height_min := 0.9
@export_range(0.2, 3.0, 0.05) var tall_grass_height_max := 1.4
@export var tall_grass_color := Color(0.38, 0.62, 0.28)
@export var tall_grass_tip_color := Color(0.72, 0.72, 0.36)
@export var tall_grass_ground_color := Color(0.36, 0.52, 0.25)
@export var bush_color := Color(0.2, 0.42, 0.22)
@export var berry_colors: Array[Color] = [Color(0.85, 0.15, 0.25), Color(0.35, 0.3, 0.8)]
@export var hay_color := Color(0.86, 0.72, 0.36)

@export_group("Flower beds")
@export var soil_color := Color(0.4, 0.27, 0.17)
@export var stem_color := Color(0.3, 0.55, 0.25)
@export_range(0, 30) var flowers_per_bed := 9
@export var flower_colors: Array[Color] = [
	Color(0.95, 0.45, 0.6), Color(1.0, 0.85, 0.3), Color(0.97, 0.96, 0.92),
	Color(0.7, 0.5, 0.95), Color(0.95, 0.35, 0.3), Color(1.0, 0.6, 0.25),
]

@export_group("Crunchy leaves")
@export var leaf_ground_color := Color(0.55, 0.45, 0.25)
@export var leaf_litter_colors: Array[Color] = [
	Color(0.85, 0.45, 0.15), Color(0.75, 0.3, 0.15), Color(0.9, 0.7, 0.25), Color(0.55, 0.35, 0.2),
]
@export_range(0, 40) var leaves_per_cell := 16

@export_group("Markings")
@export var bee_path_color := Color(0.95, 0.8, 0.3)


func pick(colors: Array[Color], rng: RandomNumberGenerator, fallback := Color.WHITE) -> Color:
	return colors[rng.randi_range(0, colors.size() - 1)] if not colors.is_empty() else fallback
