# Painting a creature

You paint each part of the body once, for instance a chest, a thigh and one link of the tail. The poses put the parts together, so there are no frames to draw. This guide is for people who paint, and for those who have a program write the PNG files.

Without a painting a part is drawn as a plain shape. You can therefore start with the head alone, look at it in the game, and paint the rest later.

## Get a sheet

In the [workshop](first-creature.md#1-open-the-workshop), open your creature, click **Paintings** on the left and press **Write a sheet to paint on**.

`workshop-cmd.exe`, in the same folder as the workshop, does this from a command line. To open a command line there, go to the folder in the Explorer, type `cmd` into the address bar and press Enter. `my-beasts` stands for the path to your pack, here and in all other commands:

```
workshop-cmd --pack my-beasts --creature fen_hound --template my-beasts/creatures/fen_hound
```

Three files appear in the creature's folder:

| File | What it is |
| --- | --- |
| `parts.png` | The plain shapes, each in a box with its name. Paint over them |
| `guides.png` | The same boxes with the joints. Lay it over your picture as a layer, and hide it before you save |
| `parts.lua` | Where each box is and where its joints are |

![A sheet for the fen hound: boxes with plain shapes, a red and an orange cross in each and a blue arrow](images/painting-1-sheet.png)

- The red cross is the part's joint, where it hangs on the part before it.
- The orange cross is its far joint, where the next part hangs on it.
- The blue arrow shows which way the creature faces, which is always down.

## Paint it

1. In **Paintings**, press **Paint parts.png**. The first time, the workshop asks what you paint with. It lists the paint programs it finds, and you can name any other. **Another paint program...** changes your choice.
2. Paint on a new layer, one part in each box.
3. Hide the plain shapes and the guides, and save. Keep the size of the picture and its transparent background.

Within a second the workshop shows the new painting, on the body and in the strip of poses at the bottom. You can leave both windows open and save as often as you like.

### Keep your layers

A PNG has no layers. To keep yours, save the picture in your program's own format as well, beside `parts.png` and with the same name:

| Program | Save as |
| --- | --- |
| Krita | `parts.kra` |
| Aseprite | `parts.aseprite` |
| Photoshop, Affinity, Clip Studio Paint | `parts.psd` |
| Others | `parts.ora`, if the program has OpenRaster |

From then on you only save that file. While the workshop is open, it makes `parts.png` from it at each save, out of the layers you can see. The button in **Paintings** opens the file with the layers too. The `parts.png` that was there before is kept as `parts.png.bak`.

- GIMP keeps its layers in `.xcf`, which the workshop can't read. Export to `parts.png` once, and Ctrl+E does it again each time.
- Photoshop has to save with **Maximize compatibility**. If the workshop finds no finished picture in a `.kra`, save it as `parts.ora`.
- Of an Aseprite file the first frame counts. Layers mixed in another way than Normal look as if they were Normal, and the workshop tells you.
- The game only reads `parts.png`. If you painted while the workshop was closed, open the creature in it once.
- A skin works the same way: `parts@rust.kra` makes `parts@rust.png`.

### While you paint

- Everything is seen from above and faces down, with the nose towards the bottom of the box. A leg or a tail hangs straight down from its red cross, even if the creature holds it out to the side. The poses turn it.
- Of a pair you paint the left one, and the right one is its mirror image. The creature's left is on the right side of the picture, since it faces down.
- The light comes from the upper left, because the game's shadows fall to the lower right. Leave out the shadow and the ground. The game adds the shadow.
- Light from one side only suits the chest and the head. The other parts hang turned on the body, a tail even the other way round, and their light would turn with them. Shade those evenly, lighter along the middle and darker towards both edges, as the plain shapes are.
- A dark outline should be about as thick as one pixel of the game. On a sheet with `art = 2` that is 2 painted pixels, and with `art = 4` it is 4.
- Let each end reach past its joint. Where two parts meet, one lies over the other. If a thigh ends exactly at its cross, a gap opens as soon as the knee bends. Paint a round end beyond each cross that sticks out by about half the width of the limb.
- Arms, legs, necks and tongues are stretched in the poses, and a spot or a stripe in the middle is stretched as well. Keep the middle plain and put patterns near the ends.
- Use a few strong shapes. At the game's size a dog-like beast is about as large as a soldier. You can still make out teeth, eyes and plates there, but no fine fur.

A box that you leave empty shows the plain shape again.

### Size

`art` in `parts.lua` says how many painted pixels make one pixel of the game. The usual 2 is as fine as the game's own soldiers. For more room, ask for `--art 4` when you write the sheet. A creature whose `size` differs from its plan's is scaled along with its paintings.

The boxes are only numbers. If the head needs more room, paint it somewhere free on the sheet and write the new box into `parts.lua`. It has to lie inside the picture. A painted part is as large as its box, so a larger box also makes a larger head.

## What parts.lua says

```lua
-- creatures/fen_hound/parts.lua
return { art = 2, pieces = {
  head = { 66, 128, 40, 52, 20, 10.4, 20, 52 },
  tail = { 158, 128, 18, 24, 9, 6, 9, 18 },
} }
```

Each entry is `{ x, y, width, height, joint x, joint y, far joint x, far joint y }`. The first four say where the box is on the picture. The joints are counted from the box's upper left corner.

You don't have to type the joints. In the workshop's view of the paintings, drag the red and orange dots to where they belong.

![The paintings of the marsh strider in the workshop, with coloured dots on the joints and a line of blue dots along the curved blade](images/painting-2-joints.png)

If the whole sheet faces another way, say so once with `facing = "up"`, `"left"` or `"right"` beside `art`. A single entry can have a `facing` of its own, and a number of degrees works too.

## One picture for each part

A program that paints one part at a time doesn't need a sheet. Put each part into a file of its own and name it in `parts.lua`:

```lua
-- creatures/hedge_mouse/parts.lua
return { art = 2, pieces = {
  head  = { image = "head.png", at = { 14, 8 }, to = { 14, 26 } },
  chest = { image = "chest.png", at = { 14, 20 }, to = { 14, 37 } },
} }
```

`at` is the joint and `to` the far joint, both counted from the upper left corner of the picture. The whole picture is the box. Both kinds of entry can stand in one file.

## Which name a painting gets

A painting has the name of its part. A longer name is more exact, and the most exact one wins:

| Name | Is for |
| --- | --- |
| `claw` | Both claws |
| `clawR` | The right claw, if it looks different |
| `tail` | Every link of the tail |
| `tail3` | Its third link |
| `head@open` | The head, in poses that say `head = { art = "open" }` |
| `light@glow` | What shines at night while the part glows. Without it the whole part shines |

The game looks through the creature's own sheet first, then the shared sheets it names under `sheets`. After those come the shared sheets the plan names, and last the plan's own sheet. The workshop's view of the paintings shows all of them.

If you paint a right part yourself, paint it as it looks on the creature, unmirrored.

## Curved parts

A horn, a blade or a tentacle can be painted curved. Give it a middle line, from the joint to the tip, and it can be bent and straightened without breaking its outline:

```lua
-- in parts.lua
blade = { 46, 66, 22, 59, 7, 8, 4, 55, spine = { { 7, 8 }, { 13, 20 }, { 15, 32 }, { 12, 44 }, { 4, 55 } } }
```

In the workshop, a right click on a painting adds a point to its line, and a right click on a point takes it away. Four or five points are enough for a hook.

The poses then use `bend` to curve it further and `straight = 1` to straighten it. [Posing](posing.md#curves) shows how. A part that is painted straight can be bent too, and needs no line.

## One painting on many creatures

A creature can make a part longer, wider, more curved or another colour without a new painting.

![The same strider four times: with its claw as painted, long and flatter, short and thick, and red](images/painting-3-one-claw.png)

To share a sheet, put it into a folder under `sheets/` and name it in each creature:

```lua
-- creatures/long_claw/creature.lua
return {
  name = "Long claw", plan = "runner", size = 72,
  sheets = { "claws" },
  parts = { blade = { art = "sickle", long = 1.5 } },
}
```

```lua
-- sheets/claws/parts.lua
return { art = 2, pieces = {
  sickle = { image = "sickle.png", at = { 7, 8 }, to = { 4, 55 } },
} }
```

`art` picks a painting by its name on the sheet. Without it, the part's own name is looked for. If all creatures of a plan should wear the same sheet, write the line `sheets` into the plan instead.

The workshop can write one sheet for several creatures of a pack. It lists each painting once, large enough for the creature that shows it largest:

```
workshop-cmd --pack my-beasts --template my-beasts/sheets/hounds --sheet-of fen_hound,bone_wolf
```

Do this with creatures that look alike. Parts of the same name get the same painting, so a beast and a runner on one sheet would share a chest.

Run it again when you add a creature. What is on the sheet stays as it is, and only new boxes are added below. `--sheet-of all` takes every creature of the pack.

## Colours that change

You can paint once and dye the painting in the game. First name the colours as they are painted, in `parts.lua`:

```lua
-- in parts.lua
roles = { coat = "7a4c30", belly = "a07a5c" }
```

Then the creature says what they become:

```lua
roles = { coat = "4f4a44" },
skins = {
  rust = { coat = "8a4a34" },
  ash  = { coat = "6e7480", belly = "a89a8c" },
},
sides = { axis = "ash" },
```

- `roles` in the creature replaces a painted colour. What it doesn't name stays as painted.
- `skins` are further sets of colours. Code can call the creature in with one of them, by its name.
- `sides` picks a skin for each army, `axis` or `allied`.

A plan can have all three as well. They are joined name by name, and the creature has the last word. `skins = { rust = false }` takes a skin of the plan away.

![Three marsh striders from one sheet: green as painted, rust red, and ash grey](images/painting-4-skins.png)

Light and shade keep their steps, and dark outlines stay dark. For this to work, choose a colour from the middle of an area, neither its highlight nor its shadow.

Use names of your own for the roles. The plans already have the roles `shell`, `skin` and `claw` for their plain shapes, and a role of the same name on your sheet would be dyed to the plan's colour.

### When a colour bleeds

The game finds an area by its hue. White teeth beside pale skin are too close to tell apart, so the teeth change with the skin. In that case paint a mask, `mask.png`. It has the size and the boxes of `parts.png`. You fill the areas with up to six pure colours, without soft edges, and name them in `parts.lua`:

```lua
-- sheets/moths/parts.lua
return { art = 2,
  roles = { wing = "8a7a64", eye = "c8b040" },
  mask  = { "wing", "eye" },
  pieces = {
    head = { image = "head.png", at = { 14, 8 }, to = { 14, 26 } },
  },
}
```

The names in `mask` belong to red, green, blue, yellow, cyan and magenta, in that order. Here everything red on the mask is `wing` and everything green is `eye`. What is black, white or empty stays as painted. For a picture of its own the mask is called like the picture, `head@mask.png`.

### Painted in greys

A sheet in greys takes one colour as a whole. Write `grey = "coat"` in `parts.lua` and give the creature the role `coat`.

### A skin painted by hand

If a skin needs more than other colours, paint it: `parts@rust.png` has the same boxes as `parts.png` and belongs to the skin `rust`. The creature needs an entry for it in `skins`, which may be empty: `skins = { rust = {} }`. Boxes you leave empty fall back to the dyed main sheet. For a picture of its own it is `head@rust.png`.

## Outlines across a joint

Every part has its outline, so a dark line runs across each knee. If that bothers you, name the limbs that should look like one piece:

```lua
joined = { "leg1", "leg2" }
```

The names are those of limbs or of [groups](posing.md#names-for-several-parts). The width of the outline is measured. If it is measured wrongly, `line = 3` gives it in painted pixels, and `line = false` says there is none.

## A creature drawn frame by frame

You can also draw the whole animal for each frame, as the game does with its soldiers. The plan then has a single part, and every frame of a set names another painting. [`paper_newt`](../examples/example-creatures/creatures/paper_newt/creature.lua) in the examples does it, with its plan in `plans/newt`. Put the joint at the same place of the body in every painting, or the animal jumps.

## Look at the result without the window

These commands write a picture, which is useful for scripts and for programs that paint:

```
workshop-cmd --pack my-beasts --creature fen_hound --sheet out.png
workshop-cmd --pack my-beasts --creature fen_hound --sheet out.png --sets idle,bite --zoom 4 --dark
workshop-cmd --pack my-beasts --creature fen_hound --sheet parts-check.png --parts
workshop-cmd --pack my-beasts --check
```

The first one shows every frame of every set, with a soldier beside the body for scale and both at the game's size. `--parts` shows each painting by itself with its joints. `--skin rust` shows a skin. `--check` looks through the whole pack and says which painting is missing, misspelt or never used. It ends with exit code 1 when something has to be mended.

The small figures in the picture show what a player will see, so judge by those as well.
