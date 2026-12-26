# Modular Creatures changelog

Versions are `Major.Minor.Patch`.

## 0.1.0

The first version. It needs Mud and Blood 1.0 and QuarterMaster 4.0.0 or later.

- Creatures made of painted parts and poses, in folders of your own mod. Nothing has to be registered, and you need no code for it.
- Nine plans, each with a body and all its poses: runner, beast, upright, vermin, crawler, serpent, flyer, floater, rooted. A creature changes parts and poses and keeps the rest.
- Paint in the program you like: the workshop opens the sheet in it and shows every save at once. A file with layers of Krita, Aseprite or Photoshop, or an OpenRaster file, can lie beside the sheet, which is then made from it.
- Paintings from a sheet or one picture for each part, shared between creatures, with skins, colours for each army and masks. Parts without a painting show plain shapes.
- 38 moves, from bites and charges to digging, flying, spitting, holding, swallowing and riding. They warn first and land at a known moment, and a battle can be saved in the middle of one. How hard and how often a creature strikes comes from its size unless you say otherwise. One that burrows throws up earth, or splashes where it goes through water or ice.
- Nine temperaments, packs with leaders, guns, armour by side, parts that can be lost, several bodies with one health, other forms, voices.
- Creatures come with the waves, once with a mission, or from code, where one can also just stand there until it gets an order. They fight on either side, take orders, and stay in saved battles. A save still opens without the mod.
- Creatures can use the guns that other mods add, lie wounded and get up again, and tow another creature or a vehicle.
- `Creatures`, a table for other mods: calling creatures in, events, moves of your own, and changes to the creatures of other mods.
- Mistakes are named in the log and by the workshop: the creature, the file, the key, and what would be right. A creature with a mistake in it lives on without what was wrong.
- Options for players: creature sounds, screen shake, marks and captions for warnings, pieces and blood.
- `Creatures.reload` reads the creatures of a pack again while the game runs. Those on the field change with their files, and one whose file can't be read stays as it was.
- A test panel for people who make creatures, switched on in the options and opened with F8 in any battle. It calls creatures in, puts targets there, has a creature do each of its moves, draws its reach, and lists what is wrong in a pack. While the option is on, a saved file is read again by itself.
- The workshop, an editor for bodies, poses and rules with a command line for scripts. The rules have a field for every key, with what it means, what it can be, and circles that show ranges on the ground. It writes into the files people edit by hand and keeps their notes. Ctrl+F goes to any creature, set, part, move or rule, and a creature can be copied, renamed and deleted. The letters can be made larger, and on a scaled screen they are from the start. Each release has it as a program that is ready to start, with twelve example creatures. The guides are in the repository.
- Live (cursed) mode in the workshop: the body moves between the frames without a stop. Stopped anywhere, what you see can become a frame of its own.
- The workshop is also a plugin of QM Engine. Turn it on under Mod > Plugins, and the creatures and plans of the open mod are listed with everything else in it.
