# Example Creatures

Twelve creatures for [Modular Creatures](../../README.md), to read and to copy. Each has a folder in `creatures/`, and the comment at the top of its `creature.lua` says what it shows.

| Creature | Plan | Look here for |
| --- | --- | --- |
| `marsh_strider` | runner | A complete creature: painted sheet, skins, voices, a tail that can be shot off |
| `moor_bull` | beast | Armour by side, a charge with a warning, a skin for each army |
| `club_ogre` | upright | New parts on a plan, one arm larger than the other, seizing men and throwing them |
| `trench_rats` | vermin | Several bodies with one health, a picture for each part, eating the dead |
| `ditch_spider` | crawler | A fourth pair of legs, tunnels, spit that leaves a puddle |
| `reed_serpent` | serpent | A long body, hiding, frightening men |
| `dusk_glider` | flyer | Flying, diving, falling |
| `lantern_jelly` | floater | A body without a front, light at night, a last blow when it dies |
| `thorn_nest`, `thornling` | rooted, vermin | A creature that never moves, holds whoever comes near, and has young |
| `paper_newt` | newt, in `plans/` | An animal drawn frame by frame |
| `bog_gunner` | upright | A gun of the game, and poses of its own |

The strider, the bull, the rats and the newt are painted. The others use the plain shapes that Modular Creatures draws for parts without a painting.

## Seeing them in a battle

The mod changes nothing until you edit it. In a `creature.lua`, take the dashes off the line with `spawn`, and the creature comes with the enemy's waves, or once with each mission in the Campaign. Drop the folder `example-creatures` onto the QuarterMaster launcher again after each change. `from_code.lua` shows how to call creatures in from code of your own.

## Copying one

Copy its folder into `creatures/` in your own mod, and list `modular-creatures` under `requires` in your `mod.json`. For the newt, take `plans/newt` as well. For the voices you need `sounds.lua`, the files it names in `sounds/`, and the lines in `qm.toml` that load it. Then change `example-creatures` to the id of your mod in `sounds.lua` and in the voices.

You may use the sounds in your own mod. `sounds/CREDITS.md` says where each one comes from.
