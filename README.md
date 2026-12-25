# Modular Creatures

A Mud and Blood mod for [QuarterMaster](https://github.com/Gamiseus/QuarterMaster) that puts animals and monsters on the battlefield. Each is put together from painted body parts and a few poses, so nobody has to draw every frame of it. In the battle a creature takes a soldier's place: it can be shot, set on fire, given orders and saved with the game.

![Long-tailed striders, a swarm of rats, a bull, an ogre with a club and a winged beast attack a line of riflemen](docs/images/battle.png)

## If you play

This mod adds nothing to your battles by itself. Other mods use it to bring their creatures, and QuarterMaster fetches it along with them. It needs Mud and Blood 1.0 and QuarterMaster 3.3.0 or later.

Its options change how creatures look and sound, whichever mod they come from:

| Option | Does | At first |
| --- | --- | --- |
| Creature Sounds | How loud their voices and steps are | 100% |
| Screen Shake | Very heavy creatures shake the screen when they walk or land nearby | on |
| Marks For Warnings | The ground a dangerous attack will hit is marked | on |
| Captions For Warnings | A line of text for warnings you would otherwise only hear | off |
| Pieces And Blood | What creatures leave behind when they are hit or blown apart | as in the game |

If you remove the mod, a saved battle still opens, with ordinary soldiers where the creatures were.

## If you want to make a creature

You build creatures in the workshop, an editor for bodies, poses and rules. It is a program for Windows that you don't have to install. Download `Modular-Creatures-Workshop.zip` from the [latest release](https://github.com/Gamiseus/Modular-Creatures/releases/latest), unpack it and start `Workshop.exe`. Twelve example creatures are in the same folder. If you make your mod in QM Engine, QuarterMaster's own editor, you can [open the workshop there](docs/first-creature.md#the-workshop-in-qm-engine).

Start with [Your first creature](docs/first-creature.md). It takes you from an empty folder to a battle, and you don't have to know any Lua. After that:

| You want to | Read |
| --- | --- |
| paint the parts, or have a program paint them | [Painting](docs/painting.md) |
| change how it moves and strikes | [Posing](docs/posing.md) |
| choose a body to start from | [The nine plans](docs/plans.md) |
| decide how it lives and fights | [The rules](docs/rules.md) |
| call creatures in from your own code, or write a new move | [Code](docs/code.md) |
| find out why something doesn't work | [Questions](docs/questions.md) |

[`examples/example-creatures`](examples/example-creatures/README.md) is a mod with twelve creatures to copy from.

## What is in this repository

| Folder | Holds |
| --- | --- |
| `rig/`, `lua/`, `plans/`, `languages/` | The mod itself |
| `workshop/` | The source of the workshop. `python workshop/build.py` makes the program. With [LÖVE 11.5](https://love2d.org), `love workshop` runs it from here |
| `editor/` | Lets QM Engine find the workshop |
| `examples/` | The example creatures |
| `docs/` | The guides |

## Licence

MIT with the Commons Clause: use it, change it, build on it and share it, but don't sell it. See [LICENSE](LICENSE). The creatures you make with it are yours.
