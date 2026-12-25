# Posing a creature

For each thing it does, a creature has a set of frames: `idle` for standing, `walk`, `slash`, `dead`. A set has one to nine frames. Each frame is a pose: it says which parts turn, move or stretch. The body jumps from frame to frame, like the game's soldiers.

The nine [plans](plans.md) come with all their sets made. You need this guide when you want to change one, or when your body is so different that it needs its own.

You can pose with the mouse or write the frames as text. Both end up in the same file, `poses.lua`, so you can switch between them.

## With the mouse

![The workshop with the third frame of a slash: the body in the middle, sets on the left, numbers on the right, frames below](images/posing-1-window.png)

Click a set on the left and a frame at the bottom. The pale blue shade is the frame before, the pale red one the frame after. This is what the mouse and the keys do:

| Do this | And |
| --- | --- |
| Drag a part | it turns about its joint |
| Shift and drag | it moves |
| Alt and drag | it gets longer or wider; towards its joint, shorter or narrower |
| Ctrl and drag | it bends; a tail bends as a whole |
| Drag the small square at a foot | the leg reaches for the place |
| Turn the wheel | the picked part turns by 1 degree, with Shift by 5 |
| `[` and `]` | it goes a layer down or up |
| `H` | hides the part, then all that hangs on it too, then shows it again |
| `A` | shows its next painting |
| `M`, Shift+M | does the same on the other side; turns the whole frame round |
| Insert, Delete | adds a copy of the frame; removes the frame |
| Ctrl+C, Ctrl+V | copies a frame; puts it in after this one |
| `T` | marks this frame as the hit |
| Space | plays and stops |
| `L`, `K` | turns [Live mode](#live-cursed-mode) on and off; keeps what it shows as a frame |
| Ctrl+Z, Ctrl+Y, Ctrl+S | undoes, does it again, saves |

F1 shows this list in the window. Every number on the right can be typed, dragged, or turned with the wheel. A right click on a number puts it back to how the part is at rest.

The window has words of its own for some keys, such as Layer for `order`. With the mouse on a number, its label shows the word that stands in the file.

**Only this creature** decides where a change goes. When it is lit, the set is copied into the creature and changed there. When it isn't, you change the plan, and with it every creature that uses it. It is lit by itself if the plan belongs to another pack, like the nine plans of Modular Creatures. For a plan of your own pack it is off. The line beside the button names the file, and it turns red if that file lies outside your pack.

Under **Not made** are the sets nobody has made, each with what the game shows instead. Press **Make this set** to start one from there.

**Over idle** plays a blow over a standing body, or over a walking one if you click it. A blow has to look right over both.

## As text

```lua
-- creatures/fen_hound/poses.lua
return {
  idle = { every = 0.9,
    { leg1 = { to = { 27, 18 } }, leg2 = { to = { 26, -18 } } },
    { leg1 = { to = { 27, 18 } }, leg2 = { to = { 26, -18 } }, chest = { wide = 1.04 }, tail = { bend = 30 } },
  },
  bite = { hit = 2, times = { 0.22, 0.09, 0.20 }, with = "head",
    { chest = { y = -4 }, neck = { long = 0.6 }, head = -10 },
    { chest = { y = 7 }, neck = { long = 2.4 }, head = 6 },
    { chest = { y = 3 }, neck = { long = 1.3 }, head = 16 },
  },
}
```

A frame only says what differs from the body at rest. `head = 16` is short for `head = { turn = 16 }`. A creature's file holds the sets that differ from its plan's, and all others come from the plan.

How to read the numbers:

- Everything is seen from above and faces down. `x` counts to the creature's left, which is the right of the picture. `y` counts ahead, which is down. One pixel is one pixel of the game, in the size of the plan.
- A turn counts in degrees towards the creature's left, and on its right side the other way round. So a positive turn swings an arm or a leg outwards on both sides.
- A name without a side means both sides. `arm` is `armL` and `armR`.

### What a frame can say about a part

| Key | Does | Unset |
| --- | --- | --- |
| `turn` | Degrees from its rest | 0 |
| `x`, `y` | Moves it, seen from the part it hangs on | 0 |
| `long`, `wide` | Times its length and width. What hangs on it goes along but isn't stretched | 1 |
| `size` | Times its size, with everything that hangs on it | 1 |
| `bend`, `bends`, `wave`, `straight` | Its curve, see [below](#curves) | 0 |
| `order` | Its layer. Higher is nearer to the eye | as at rest |
| `h` | Pixels above the ground. This moves its shadow | follows what it hangs on |
| `art` | Another painting, `head = { art = "open" }` | as at rest |
| `hide` | `true` hides the part. `"all"` hides it with everything that hangs on it. `false` shows it again | as at rest |
| `glow` | It shines at night. `true`, or how much from 0 to 1 | as at rest |
| `alpha` | 1 is solid, 0 is gone | as at rest |
| `flip` | Mirrors it in itself | as at rest |
| `under` | In a row of links, each lies under the one before it | as at rest |
| `to` | For a limb: its end goes to this place | |
| `bow` | With `to`: `"out"` or `"in"`, the way the knee points | as at rest |

### What a set can say

| Key | Does |
| --- | --- |
| `every` | Seconds for each frame, over and over. For what lasts, such as `idle` and `sleep` |
| `step` | Pixels it goes ahead in each frame, over and over. For `walk`, `run` and `charge`, the run of the move `charge` |
| `times` | Seconds for each frame, once. One number, or one for each frame |
| `hit` | The frame in which the blow lands. A list for several blows, `{ 2, 4 }` |
| `warn`, `act`, `after` | In long moves, the frame from which it warns, acts and recovers |
| `with` | The limb, part or group that strikes. Unset: if the hit frame names parts of one side only, the outermost of them |
| `like` | Starts from another set, `like = "run"`, and changes what follows |
| `mirror` | The mirror image of another set, `mirror = "slash"` |
| `smooth` | Seconds in which one frame flows into the next. Unset, it jumps |
| `whole` | `true`: parts that a frame doesn't name go back to rest |

Give a set one of `every`, `step` and `times`. If you give two, a message says which one counts. If you give none, a way of standing gets `every = 0.5` and everything else `times = 0.12`.

A frame can start from another one, so you don't have to repeat it. `{ from = "slash:2", head = 20 }` is frame 2 of the slash with the head turned, and `{ from = "walk:1", mirror = true }` is the first step with the other leg.

## Live (cursed) mode

The game shows one frame after the other and nothing between them. In Live mode the workshop fills the gaps, and the body moves without a stop, as in an animation program. If you are used to the game, that looks cursed. It is only for looking: in the game your creature still jumps from frame to frame.

It is useful when two frames lie too far apart. Click **Live** below the body and press Space. Space again stops the body wherever it is, and you can drag along the line above the frames to put it exactly where you want it. **Keep as a frame** then makes a frame out of what you see. A set of two frames has three now, and you only correct what looks wrong instead of working out where everything should be. The set takes as long as before.

![Live mode in the workshop: the strider stopped halfway between the second and the third frame of its slash, and a yellow mark on the line above the frames](images/posing-5-live.png)

Limbs turn about their joints, and a foot that stands on the ground in both frames stays there. Layers, other paintings and hidden parts can't lie between two frames, so they change halfway. A set that goes round moves from its last frame back to the first. One that plays once stops at its last frame and starts again.

If a set should flow like this in the game too, give it `smooth`.

## A blow and its hit

![Four frames of a slash: the strider draws back, reaches its furthest point, hits, and follows through](images/posing-2-slash.png)

The rules decide when a blow lands, and frame `hit` is shown in that moment. The frames before it are counted backwards from there, with their own times. If there is more time than they need, the first frame is held. If there is less, they are squeezed together.

The first frames are the warning a player gets, so make them clearly different from standing. The hit itself can be short, since 0.08 seconds is enough.

A blow without a `hit` gets one: the last frame but one, with a message.

The mirror image of a blow is made for you. `slash2` is `slash` with the other arm, and you only write it if it should look different.

Long moves, such as a leap or a roar, go by phases. Their sets say where each one begins:

```lua
-- in poses.lua
roar = { warn = 1, act = 2, hit = 3, after = 4, times = 0.2,
  { neck = { long = 0.7 } },
  { neck = { long = 1.3 }, head = { size = 1.1 } },
  { neck = { long = 1.4 }, head = { size = 1.2 }, tail = { bend = 40 } },
  {},
}
```

The frames of a phase share its time evenly, however long the move takes. If `act` and `hit` name the same frame, that frame is shown for the whole act.

### A blow of your own

A set can have any name, and a move asks for it with `verb`. This beast strikes as its plan does, and every few seconds it swings its tail:

```lua
-- creatures/whip_tail/poses.lua
return {
  tail_swing = { hit = 2, times = { 0.3, 0.1, 0.25 }, with = "tail",
    { chest = 6, tail1 = -40, tail = { bend = -60 } },
    { chest = -12, tail1 = 70, tail = { long = 1.3, bend = 50 } },
    { chest = -5, tail1 = 30, tail = { bend = 20 } },
  },
}
```

```lua
-- creatures/whip_tail/creature.lua
return {
  name = "Whip tail", plan = "beast", size = 80,
  parts = { tail = { links = 9, taper = 0.4 } },
  body = { health = 300, speed = 80 },
  moves = {
    "strike",
    { "strike", id = "tail", verb = "tail_swing", arc = 360, reach = 35,
      damage = { 15, 30 }, push = 50, use = { every = 6 } },
  },
}
```

1. Make the set. In the window, press **New set**, type its name and pose the frames. Press `T` on the frame that hits, pick the tail and click **Strikes with**.
2. Add a move with `verb = "tail_swing"` to `creature.lua`. It is the second `"strike"` in the list, so it needs an `id` of its own.
3. Say with `use` how often it comes. Without `every`, the creature would keep to the strike that stands first in the list.

`arc = 360` lets it hit somebody behind the beast, where the tail is. If your pose should only be one more ordinary blow, you don't need a second move. Name it under `attacks` with the blows the creature keeps: `attacks = { "gore", "bite", "tail_swing" }`.

### Guns

When a creature fires a gun, the part with the gun kicks back by its `recoil`. If you want more than that, make a set `fire`:

```lua
-- in poses.lua
fire = { hit = 1, times = { 0.05, 0.1 },
  { chest = { y = -3 }, head = -4 },
  { chest = { y = -1 } },
}
```

It lies over the way the creature walks or stands, and it begins with the frame of the shot, `hit`. It needs `times`. `fire1` to `fire8` belong to a single gun, by its place in the list `weapons`, and are shown instead of `fire`. While the creature shows a move, there is only the kick.

## Walking and feet

`to` puts the end of a limb in a place and works out how its joints have to turn. The place is counted from the middle of the body. On the right side `x` counts to the right, so the same numbers are the mirrored place.

```lua
-- in poses.lua
walk = { step = 14,
  { legL = { to = { 17, 12 } }, legR = { to = { 17, -16 } } },
  { legL = { to = { 17, -2 } }, legR = { to = { 18, 0 } }, footR = { h = 5 } },
  { from = "walk:1", mirror = true },
  { from = "walk:2", mirror = true },
}
```

Look at the left foot. From frame 1 to frame 2 it goes from 12 to -2, which is 14 pixels back. The body goes 14 pixels ahead in the same time, because `step = 14`. So the foot stays where it is on the ground. The right foot is in the air meanwhile, and its higher `h` shows that in the shadow.

If a standing foot goes back by more or less than one `step`, the creature slides. In the workshop, let it walk and watch a foot against the squares of the ground.

A limb is a row of one to three parts that the plan names under `limbs`. With three, the last one keeps its angle to the ground, as a foot should. A limb that can't reach far enough is stretched by up to 15 percent, and after that it only points there. Limbs with more parts, such as a tail, are bent instead.

## A blow while it walks

Sets lie over each other. The way it moves or stands comes first, then the blow. Parts that the blow doesn't name keep on walking.

So let a slash name the arms, the chest and the head, and leave the legs out. The same slash then serves for standing, running and flying.

The feet stay in their places when the blow turns or moves the chest, because the legs are worked out again. A blow that names a leg takes the whole leg over, and that foot is no longer held.

A death takes over the whole body. Its last frame is the corpse.

## Curves

A row of links, such as a tail, turns link by link:

![Four tails: every link turned by 30 degrees so that the tail curls up, bent by 90 degrees in all, bent more towards the tip, and in a wave](images/posing-3-curves.png)

| Write | And the tail |
| --- | --- |
| `tail = 30` | turns every link by 30 degrees. It curls up |
| `tail = { bend = 90 }` | bends by 90 degrees in all, evenly |
| `tail = { bends = { 0, 0, 0, 10, 30 } }` | turns link by link. The last number holds for the rest |
| `tail = { wave = { 50, 1, 0 } }` | swings by 50 degrees to each side, in one wave |
| `tail1 = 20` | turns at its root and stays straight |

The third number of `wave` is how far the wave has gone. Four frames with 0, 0.25, 0.5 and 0.75 make a snake.

One long piece, such as a horn or a blade, bends with the same words. It is cut into 8 slices for that, or as many as the part's `slices` says. If it is [painted curved](painting.md#curved-parts), `straight = 1` straightens it and `0.5` does half of that.

For everything else you stretch. Seen from above, a blade that is raised towards the eye looks short and wide, and one that reaches forward looks long.

## Layers and heights

`order` decides what lies over what. It is 20 unless a plan says otherwise. A claw that comes down over the head needs a higher `order` than the head in that frame.

`h` is the height above the ground and moves the shadow away. If a frame doesn't say it, a part goes up and down with what it hangs on. When the chest lies down with `h = 3`, the head and the arms follow. The feet of a limb placed with `to` stay on the ground.

A tall body, whose highest part is 14 pixels up or more, is drawn partly under the soldiers and partly over them. Its lowest layers, those less than 14 pixels up at rest, lie under the men who stand beside it. Its topmost layers, more than 45 pixels up, lie over the roofs.

## Names for several parts

If you often write the same thing for several parts, give them a name in the plan or the creature:

```lua
groups = { petals = { "petal1", "petal2", "petal3" } }
```

A frame can then say `petals = { long = 0.7 }`. What a part is told by its own name wins. If the parts of a group are on both sides, `petalsL` and `petalsR` are its left and its right half.

A group can hold parts, rows and single links, but no limbs and no other groups. Its name works in `with`, `joined`, `aims` and `sockets` too. Only `to` needs a limb. If the plan has a group of the same name, the creature's list replaces it, and `false` takes it away.

In the workshop, a value that comes from a group has the group's name beside it. If you change it there, it becomes the part's own. Groups are made in the text file.

## Parts of the body itself

### Adding a part

Click **At rest**, then the part on which the new one should hang, and press **Add a part**:

![The window for a new part: a name, a list of parts it can hang on, the middle or both sides, and thirteen shapes](images/posing-4-part.png)

Type a name and choose a shape. **Links** makes a row, such as a tail. After **Make it** the new part is picked. Drag the ring at its joint to move it, drag the part to turn it, and hold Alt to stretch it. **Reset this part** takes back what you changed on a part.

The workshop writes all this into `rest.lua`, beside `creature.lua` or `plan.lua`. Before it saves over a file for the first time since you opened it, or after another program changed that file, it keeps a copy, such as `rest.lua.bak`. You can delete the copies.

### In the file

The body at rest is written in `plan.lua`, under `parts`. A creature changes it with the same words under its own `parts`:

```lua
parts = {
  tail  = { links = 7, taper = 0.3 },
  horn  = false,
  crest = { on = "head", at = { 0, 2 }, turn = 180, box = { 6, 15 }, shape = "spike", order = 33 },
}
```

`false` takes a part away with everything that hangs on it. A new part has to say what it hangs on. One body can have up to 128 parts, counting each link and both sides.

| Key | Is | Unset |
| --- | --- | --- |
| `on` | The part it hangs on | nothing: it is the body itself |
| `at` | Where its joint is on that part, `{ x, y }`, or `"end"` for its far joint | `{ 0, 0 }` |
| `pair` | `true` makes a left and a right one | as what it hangs on |
| `turn` | Degrees at rest. 0 hangs down the picture | 0 |
| `box` | Width and length of its plain shape | by its name |
| `shape` | `plate`, `blob`, `eye`, `head`, `limb`, `link`, `jaw`, `hand`, `gun`, `wing`, `blade`, `claw` or `spike` | by its name |
| `color` | A colour, or the name of a role | by its shape |
| `links`, `taper` | A row of so many parts, up to 40, and the size of the last one | 1, 1 |
| `slices` | Into how many slices it is cut to bend, up to 64 | 8 once a pose bends it |
| `core` | `true`: it belongs to the trunk, whose width counts in the rules | `true` for what hangs on nothing |
| `shadow` | `false`: it throws no shadow | `true` |
| `recoil` | Pixels it kicks back when its gun fires | 0 |

`long`, `wide`, `size`, `order`, `h`, `bend`, `bends`, `wave`, `straight`, `art`, `hide`, `glow`, `alpha`, `flip` and `under` work here as in a frame. What a frame says comes on top.

These stand beside `parts`, in a plan or a creature:

| Key | Does | Unset |
| --- | --- | --- |
| `size` | Nose to tail in pixels, from 1 to 5000. A creature of another size than its plan is scaled. Only the plan's own body counts: a tail you add comes on top | the plan's |
| `limbs` | Rows of parts that can reach, `leg = { "thigh", "shin", "foot" }` | |
| `groups` | Names for several parts | |
| `sockets` | Named places for the rules, `mouth = { on = "head", at = { 0, 13 } }` | the ends of its parts |
| `attacks` | The sets of its ordinary blows, one after the other | every blow it has |
| `poses` | Sets, as in `poses.lua` | |
| `sheets` | Shared sheets of paintings | |
| `aims` | Parts that turn towards the foe, with the most degrees, `{ head = 40 }`. 180 and more turns all round | none |
| `aim_rate` | How fast they turn, degrees a second | 360 |
| `run_from` | Times its walking speed from which `run` is shown | 1.3 |
| `flinch` | Pixels it is pushed by a wound when there is no set `hurt` | 2 |
| `smooth` | For every set that doesn't say it | 0 |
| `individuals` | How much one differs from the next, `{ size = 0.06, light = 0.05 }`, or `false` | as shown |
| `facing` | `"none"`: it has no front and never turns | |
| `roles`, `skins`, `sides`, `grey`, `art`, `line`, `joined` | See [Painting](painting.md) | |

In a plan, `like = "beast"` starts from another plan.

## Sets nobody made

A new body needs only four sets: `idle`, `walk`, `strike` and `dead`. For everything else another set stands in:

<!-- falls -->
| Asked for | Shown instead, the first there is |
| --- | --- |
| `eat` | `bite` |
| `grab` | `bite`, `strike` |
| `birth`, `brace`, `burst`, `paw`, `rise`, `shield`, `sink` | `cower`, `idle` |
| `sleep` | `down`, `idle` |
| `hover` | `fly`, `idle` |
| `carry`, `engulf`, `pin`, `snatch` | `grab`, `bite`, `strike` |
| `fly` | `hover`, `idle` |
| `alert`, `cower`, `dead`, `fire`, `held`, `stand`, `stun`, `walk` | `idle` |
| `breath`, `call`, `point`, `roar`, `spit` | `roar`, `bite` |
| `charge`, `dive`, `leap` | `run` |
| `burn` | `run`, `idle` |
| `down` | `sleep`, `idle` |
| `bite`, `gore`, `lash`, `lunge`, `slam`, `slash`, `slash2`, `stab`, `stamp`, `sting`, `sweep`, `throw` | `strike` |
| `crawl`, `run`, `swim` | `walk` |
<!-- /falls -->

- `slash2`, `bite2` and so on are the blow itself, mirrored.
- `dead_burst` or `dead_fall` is `dead`. Any other name shows `strike`.
- `stand`, for getting up again, is `down` or `dead` played backwards.
- Without `strike`, the whole body jumps forward by 3 pixels.
- Without `hurt`, the body is pushed a little by a wound.
- A gun without a set `fire` only kicks back.

A set can have any other name, for [a blow of your own](#a-blow-of-your-own).

## Common mistakes

| What you see | What helps |
| --- | --- |
| The head comes off in a bite | The head was moved, but the neck didn't follow. Stretch the neck and the head goes along |
| Nobody sees the blow coming | The first frame looks like standing. Draw back further, with the chest too |
| The feet slide | A standing foot has to go back by exactly one `step` from frame to frame |
| The legs vanish while it runs | They lie under the body in one line. Place the feet further out |
| A tail or tentacle curls up | A plain number turns every link. Use `bend`, or turn only the first link |
| A blade lies across the face after the hit | Follow through further, or give the last frame a lower `order` |
| The corpse looks asleep | Spread it out: one leg away, the head to the side |
| One frame shows the body at rest | Sizes multiply along the body until a part is too large or too far away to be drawn. The messages name the frame |
| A horn stays in the air when the head is hidden | `hide = true` hides one part. Use `hide = "all"` |
| A burrowing creature stands there while the ground cracks | The first frame of `rise` is held through the warning, so it has to be empty. The last frame of `sink` should be empty too |

To look at everything at once, let the workshop write a picture of all sets:

```
workshop-cmd --pack my-beasts --creature fen_hound --sheet out.png
```
