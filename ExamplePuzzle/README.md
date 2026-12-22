# Hourglass Hollow

A cozy 3D stealth puzzle game about time. Tick, a little clock-sprite, sneaks
past gardeners by stopping, rewinding and fast-forwarding the world.
Made with Godot 4.7 (GDScript).

Open the project in Godot and press **F5** to play.

## What to edit, and where

The project keeps **looks** and **rules** apart:

- **Looks and animation** live in scenes (`.tscn`) and resources (`.tres`).
  They contain no code, so you can change them freely in the editor.
- **Rules** live in scripts (`scripts/`): who sees whom, when gates open, what
  happens when you're caught.

### Characters and objects: `player/` and `objects/`

| Scene | What it is | Animations the game uses |
|---|---|---|
| `player/tick_model.tscn` | Tick, the player (and Tick's echo) | AnimationTree: idle/walk, hiding, clock hands, hurt |
| `objects/gardener.tscn` | A gardener | idle, walk, run, alert, search |
| `objects/sprinkler_burst.tscn` | Sprinkler that sprays in bursts | off, warning, spray |
| `objects/sprinkler_sweep.tscn` | Sprinkler with a turning jet | spray |
| `objects/bee_swarm.tscn` | Bee swarm | buzz |
| `objects/gate.tscn` | Timed gate | open (played backwards to close) |
| `objects/sapling.tscn` | Sapling that grows into a tree | grow (held at the world clock) |
| `objects/seed_bush.tscn` | Bush grown from a planted seed | grow (held at the world clock) |
| `objects/field_*.tscn`, `gear.tscn`, `seed_packet.tscn` | Pickups | idle, collect |
| `objects/exit.tscn`, `checkpoint.tscn` | Level markers | idle / lit |
| `objects/door.tscn`, `endless_gate.tscn`, `hat_stand.tscn`, `tower.tscn` | The Bell Tower hub | idle |

To change one, open the scene, select a part to move, resize or recolour it,
and use the **Animation** panel (or **AnimationTree** for Tick) to edit its
motion. Select the scene's root node to read a note on what the game expects.

A few things to keep:

- **Node names.** The scripts find parts by name (for example `AnimationPlayer`,
  `Countdown`, `Jet`, `Drops`, `Stage1`). Rename one and that feature quietly
  stops working.
- **Animation names.** Keep the names in the table above.
- **Facing.** Gardeners face **-Z** and Tick faces **+Z**.

Things on the world clock, like patrols, bees and sprinklers, play their
animations at clock speed. They freeze when time stops and run backwards when
you rewind.

### Garden scenery and lighting: `garden/garden_style.tres`

Open it to change, in the Inspector, the colours and amounts of everything else:
lawn, hedges, trees, ponds, fences, tall grass, bushes, hay, flower beds,
crunchy leaves, sky, sun and fog. Changes show next time you run the game.

### Levels: `scripts/world/levels.gd`

The story levels and the hub are text maps; the legend at the top explains
each symbol. Generated gardens come from `scripts/world/garden_gen.gd`.

### Rules: `scripts/`

| Folder | What's in it |
|---|---|
| `scripts/core/` | Game flow and menus (`game.gd`), on-screen text (`hud.gd`), the world clock (`time_flow.gd`), saved progress (`progress.gd`), and the helper that loads object scenes (`look.gd`) |
| `scripts/world/` | Building a level from its map (`level.gd`), the story levels (`levels.gd`), the garden generator (`garden_gen.gd`), the Garden Style settings (`garden_style.gd`) |
| `scripts/actors/` | Tick (`player.gd`), Tick's echo (`echo.gd`), the gardeners (`guard.gd`) |
| `scripts/objects/` | Sprinklers, bees, gates, saplings and planted bushes |

Each script starts with a comment saying what it does. The tuning numbers sit
at the top as constants. For example, `guard.gd` holds how far gardeners see
and how fast they notice you.

### Saved progress

Gears, finished levels, best Endless Garden depth and the chosen hat are saved
to `%APPDATA%\Godot\app_userdata\Hourglass Hollow\progress.cfg`. Delete that
file to start fresh.

## Tools

Run these from the project folder with Godot's console executable:

| Command | What it does |
|---|---|
| `godot --headless --script res://tools/build_scenes.gd` | Recreates any missing object scene or style file. Never overwrites your edits; delete a file first to rebuild it. |
| `godot --headless --script res://tools/build_tick_model.gd` | Same, for Tick's model. |
| `godot --headless -- --selftest` | Automated checks of the time mechanics. |
| `godot --headless -- --validate-gen` | Generates 200 gardens and checks every one can be finished. |
