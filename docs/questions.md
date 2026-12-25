# Questions

## Where to look first

Let the workshop look through your pack. It names what is wrong, in which file, and what would be right. [Open a command line](painting.md#get-a-sheet) in the workshop's folder and type this, with the path to your pack in place of `my-beasts`:

```
workshop-cmd --pack my-beasts --check
```

In the window, the button at the top right shows the same messages for the creature that is open.

The game writes them into its log, `Mods/qm/log/latest.log`, on lines with `[QM][Creatures]`. The launcher lists them under **Diagnostics** as well. Some mistakes only the game can see, such as the name of a sound or a gun that doesn't exist, or an error in your own code.

## What the messages mean

A message in the log looks like this:

```
my-beasts:fen_hound: creatures/fen_hound/creature.lua: "body.speed" goes from 0 to 600, not 9000; it gets 600.
```

It begins with the creature and the file. Then it says what is wrong with which key, and what the game does instead. Each message comes only once, however often the mistake happens. The creature lives on without what was wrong, unless the message says that it is left out.

| Message | What to do |
| --- | --- |
| `"body.helth" is not a setting. Did you mean "health"?` | The key is misspelt. It is left out until you mend it |
| `"body.speed" goes from 0 to 600, not 9000; it gets 600.` | The value is outside its limits, so the nearest one is taken |
| `"body.water" needs "wade", "swim" or "avoid", not "fly"; it gets "wade".` | This key takes something else. The message says what |
| `"health" is not a setting. It belongs in body.` | The key is right, but it stands in the wrong place. Put it inside `body = { }` |
| `there is no plan "runer". Did you mean "runner"?` | Without its plan a creature is left out. A plan is looked for in your pack, then in Modular Creatures. One of another pack needs that pack's id, `"example-mod:strider"` |
| `its body can't be put together. The lines before this one say why` | The creature is left out. Mend what was said about it above |
| `my-beasts:fen_hound stays as it was: creatures/fen_hound/creature.lua, line 4: ...` | You saved a file while the game was running, and it can't be read. The creature keeps its old values until you mend the line and save again |
| `there is no part "clow".` | A pose or a creature names a part that the plan doesn't have. A new part has to say what it hangs on, with `on` |
| `there is no move "strik". Did you mean "strike"?` | Misspelt, or a move from code that isn't registered when the file is loaded |
| `"grow" doesn't say what it becomes, to = "big". It is left out.` | The move can't do without this key. `grow` and `hatch` need `to`, `spawn` and `launch` need `kind` |
| `"tail.verb": there is no set "tail_swng". Did you mean "tail_swing"?` | A move asks for a set that nobody made |
| `nothing asks for the set "flail".` | You made a set that is never shown. [A blow of your own](posing.md#a-blow-of-your-own) says how a move asks for it |
| `"skins.rust.caot": no part and no sheet asks for this colour. Did you mean "coat"?` | The name of the colour is misspelt, or it isn't in `roles` on the sheet |
| `"spawn.kind": there is no creature "rats:brown". The mod "rats" isn't in the game.` | The creature belongs to a mod that isn't ticked in the profile. If the id is your own, it is misspelt |
| `"voice.hurt": there is no sound "my-beasts:howl".` | The voice names a sound that nobody has registered. The name of a gun, a buff or an explosion can be wrong in the same way |
| `slash has no "hit"` | Say which frame is shown when the blow lands. The message says which one is taken for now |
| `no sheet has a painting "claw_long"` | `art` names a painting that isn't there. A plain shape stands in |
| `this picture is damaged. Save it as a PNG once more` | The file is there, but it can't be read |
| `creature.lua, line 3: '}' expected` | A comma, a bracket or a quote is missing, often at the end of the line before |
| `it never comes to an end` | The file has a loop that doesn't stop. See [what a data file may do](code.md#two-kinds-of-files) |
| `is there twice; the later one counts` | Two creatures have the same id |
| `Creatures.spawn: it is too early.` | Code calls a creature in while the game is still loading. Do it in an event |
| `on_hurt failed and is left out` | Your function stopped with an error. The rest of the line says which one, and where. The creature lives on without the function |

The workshop puts `error`, `warning` or `note` before each line. A `note` only says what isn't done yet, such as a part without a painting.

While a file can't be read, a red bar in the workshop's window names it and the line of the mistake. Mend it in your text editor, and the window reads it again by itself. The workshop never writes over a file it couldn't read.

## No creature comes

- Is Modular Creatures ticked in your profile, and your pack too?
- Did you drop the new version of your pack onto the launcher? The game plays the copy it got last.
- Does the creature have a `spawn` with `waves`? Without it, only code calls it in.
- Is the wave right? With `waves = { 5, 999 }` nothing comes before wave 5, and `chance` may skip a wave.
- Does `modes` name the mode you play?
- Did you wait long enough? In Classic the first wave comes after about a minute.
- Look for `is left out` in the log.

## It is there, but I can't see it

Enemy creatures are like enemy soldiers: you only see them once your men have spotted them. `seen = "always"` in `body` changes that. Bodies that never move are always shown.

One that hides or digs is out of sight until it comes up. If a creature disappears while a man stands under it, it has only faded so that you can see him. A large body never fades completely.

If all creatures disappear at once, look for a line with ERROR in the log. Something failed while they were drawn, and QuarterMaster has switched the drawing off until the next start.

## It dies at once

- Its health comes from its size when you don't give any, and is 300 at most. A large animal needs a number of its own.
- If its full health is less than 150, any explosion that would kill a man tears it apart. Raise `health` above that, or lower `frail`.
- Try it against both armies. Their rifles do very different damage. `hurt = { side = { allied = 0.5 } }` evens it out.
- From 400 health and a radius of 24, soldiers with anti-tank weapons use them on it. `at_target = false` stops that.

## It never dies

Look for armour that adds up: `armour` itself, a `shield`, parts that take a `share`, and the moves `guard` and `brace`. Take them out one by one until you find it.

## It slides

Its steps don't match its speed over the ground. In the set `walk`, a standing foot has to go back by one `step` from each frame to the next. [Posing](posing.md#walking-and-feet) explains how to measure it. If it glides along without moving its legs, it has no `walk`.

## It stands still

- `shooter`, `guardian`, `nest` and `drone` don't go far. The [table of temperaments](rules.md#brain) shows how far.
- With a low `nerve` it cowers under fire. `nerve = 100` ends that.
- If it can't reach somebody for 4 seconds, it leaves him alone for a while and looks for another.
- Large bodies don't enter houses. `houses = "smash"` takes the house down.

## A part comes off

Either a pose pulls two parts away from each other, or their paintings end right at the joint. Let each painting reach beyond the red and orange crosses in a round end. In a pose, leave the outer part where it hangs and stretch the one that carries it: for a bite, make the neck longer.

If a part sits beside its place in every pose, its joint is wrong. Drag the red dot in the workshop's view of the paintings.

## Colours bleed into each other

The game finds an area by its hue. Two areas of nearly the same hue change together, such as white teeth beside pale skin. [A mask](painting.md#when-a-colour-bleeds) keeps them apart.

If parts change colour although you gave no skin, a role on your sheet has the same name as one of the plan's, such as `skin`. Give it a name of its own.

## The painting looks blurred or coarse

`art` in `parts.lua` doesn't fit the picture. It says how many painted pixels make one pixel of the game. If you doubled the size of the picture, double `art` and all numbers of the boxes too.

## The launcher warns about native code

You have installed the whole repository as a mod. It contains the workshop, which opens folders on your disk with native calls. The mod in a release, `Modular-Creatures.zip`, leaves out that part of it and has no such code. Use that one for playing, and keep the repository in a folder of its own.

## Can a battle be saved with creatures in it?

Yes, even in the middle of a leap. If you remove your pack or Modular Creatures, the save still opens, and the creatures are ordinary soldiers. Put it back and they are creatures again.

You can also go on changing your creatures. If you take away a move or a seat that a creature in a saved battle was using, it stops doing that and fights on. If you take away a whole creature or a form, those in the save are ordinary soldiers until it is back.

If you rename a creature's folder, write the old id into its file, `was = "my-beasts:fen_hound"`, so that old saves find it.

## Does it work with other mods?

It doesn't replace the game's soldiers, so mods that change their looks go on working beside it. Creatures count as soldiers, so mods that change the difficulty or the waves reach them too.

## Does it need more memory?

A little. When a mod brings creatures, the game may use up to 32 MB for compiled code, so that large battles run faster. Without creatures nothing changes.

## May I use this in my own mod?

Yes. Let your mod require `modular-creatures`, and players get it along with yours. The licence is MIT with the Commons Clause: everything is allowed except selling it. Your creatures are yours.
