# How a creature lives and fights

You write a creature's rules into its `creature.lua`: how much it can take, whom it goes for, what it can do and when it comes. This one is complete:

```lua
-- creatures/marsh_hound/creature.lua
return {
  name = "Marsh hound",
  plan = "runner", size = 64,
  body = { health = 120, speed = 115 },
  brain = "hunter",
  moves = { "strike", "leap" },
  voice = { hurt = "dogBark" },
  spawn = { side = "axis", waves = { 3, 999 }, count = { 2, 4 } },
}
```

You only write what you want to change. Without `body` its health comes from its size, and without `moves` it only strikes. Without `brain` it is a hunter, or a nest if its plan is rooted.

In the workshop, **Rules** has a field for each of these keys and explains it. The names there are the ones in the file, so you can use this guide with either.

The end of this guide lists [every key](#every-key) with its default and its limits. If you misspell a key or give a value that can't be, the game writes a line about it into its log. `workshop-cmd --pack my-beasts --check` tells you without starting the game.

## The body

```lua
body = {
  health = 400, speed = 90,
  armour = { front = 40, flank = 20 },
  water = "swim", houses = "smash", trees = "push",
}
```

A soldier has 100 health and a radius of 10 pixels. The radius `r` comes from the picture: it is half the width of the trunk, which is the chest and the hips. It decides how easily the creature is hit, how much cover helps it, how far a blast reaches it, and whether it fits into a house. From a radius of 30 on cover doesn't help it at all, and at 40 it is hit twice as easily as a man.

What kills a man outright, such as a shell or a shot in the head, is a heavy wound for a creature. Small creatures are the exception. An explosion tears apart any creature whose full health is less than 150 (`frail`).

`armour` takes a percentage off each wound. Front is 50 degrees to each side of where it faces, rear the 50 degrees to each side behind it, and flank is what remains. Fire on the body, gas and falls ignore armour.

`hurt` changes how much a kind of wound does. The kinds are `shot`, `blast`, `fire`, `gas`, `melee`, `mine` and `wire`:

```lua
body = { hurt = { fire = 2, gas = 0, side = { allied = 0.5 } } }
```

`side` multiplies what one army does to it. The two armies' rifles do very different damage, so try your creature against both.

### How wounds heal

```lua
body = { heals = { rest = 1, medic = 3, between = 0.5 } }
```

`rest` is the percentage of its health that comes back each second, once nothing has hurt it for 10 seconds. `medic` is the health it gets each second while a medic stands beside it and no enemy is near. Both are 0 unless you write them.

`between` is for creatures that the player keeps from one mission to the next. At 1, the usual value, they begin the next one in full health and with all their parts, like his soldiers. At 0.5 half of what is missing comes back, and a part that was lost stays lost.

### Parts that can be lost

```lua
body = {
  parts = {
    { id = "shell", at = { "chest", "hips" }, health = 200, share = 70, side = "rear" },
    { id = "tail", health = 60, regrow = 30, speed = 0.7 },
  },
}
```

A wound meets the first part in the list that still stands and lies on the side the wound comes from. The part takes `share` percent of it, and the body takes the rest. When a part has no health left it is gone from the picture, with everything that hangs on it. A list has up to 12 parts.

| Key | Is |
| --- | --- |
| `id` | Its name |
| `at` | The parts of the picture it stands for. Unset, the one with its name |
| `health` | Its own health. Unset, 50 |
| `share` | The percentage of a wound it takes. Unset, 20 |
| `side` | `"front"`, `"flank"` or `"rear"`: only wounds from there meet it |
| `speed` | Times the creature's speed once it is lost |
| `moves` | Moves that are lost with it, `{ "leap" }` |
| `regrow` | Seconds until it is back |
| `vital` | `true`: when all vital parts are lost, the creature dies |

### Flying, swimming, digging

`flies = "low"` hovers over wire, mud and mines, and a blade can still reach it. `"moves"` takes off for long ways and lands to strike. `"always"` never lands. Bullets reach a creature in the air, and mines and blades don't. If it is killed up there, it falls.

`water` is `"wade"`, `"swim"` or `"avoid"`. One that wades is slow in the water, and one that swims isn't. One that avoids water goes round it or over a bridge, and wades only where there is no other way. For digging, see the move `burrow` [below](#moves).

`digs = "water"` is for one that lives under ice. It goes down and comes up with a splash and leaves no earth behind. On its way below, only a faint dark shape shows where it is. In a river or a pond, a digging creature does the same without this key.

## The brain

A brain begins with a temperament and changes what doesn't fit:

```lua
brain = { "hunter", flank = 1, flee_at = 0.2, smell = 400 }
```

| Temperament | How it lives |
| --- | --- |
| `hunter` | Goes for the nearest foe and stays with it for a while |
| `swarm` | Keeps close to its leader and spreads round the foe |
| `brute` | Goes straight ahead, alone |
| `stalker` | Lies in wait, comes from the side, and flees when it is badly hurt |
| `shooter` | Keeps its distance |
| `grazer` | Wanders with its herd and runs from every enemy |
| `guardian` | Stays near its post or its leader |
| `nest` | Never leaves its place |
| `drone` | Does nothing without an order |

Bullets don't stop most of them. `nerve` decides that: at 100 a creature runs on through fire, and the lower it is, the more easily it cowers like a pinned man. `slowed` takes speed from it while it is shot at.

`prey` says what it goes for. The higher the number, the more it wants that kind, and a near foe counts for more than a far one:

```lua
brain = { "hunter", prey = { man = 1, vehicle = 0, ["my-beasts:fen_hound"] = 3 }, fears = { fire = 150 } }
```

Unless you say otherwise, they are:

<!-- prey -->
`man` 1,
`creature` 1,
`vehicle` 0.5,
`downed` 0,
`fire` 0.
<!-- /prey -->

It only goes for vehicles if one of its moves or weapons has a `vehicle` damage, or if you give `vehicle` a number under `prey` yourself.

`fears` takes the same names, with the distance in pixels from which it runs away. It only fears enemies, unless you name a creature by its id: with `["my-beasts:fen_hound"] = 200` it runs from every fen hound. `fire` is a burning place on the ground. Without that name, a creature keeps 50 pixels away from fire if its `nerve` is below 100 or fire hurts it more than usual.

`prey` and `fears` can also be functions in `rules.lua`. [Code](code.md#two-kinds-of-files) shows how.

Creatures that come together are a pack, like wolves. The largest one leads, and the others follow it as closely as their `pack` says. If the leader dies, the next one takes over, unless `leaderless` says that they flee, scatter or go into a rage.

## Moves

A move has a warning, an act that lands at a known moment, and a recovery. `"strike"` is the plain blow, shown with the sets the plan lists under `attacks`. Write the name of a move to take it as it is, or a table to change its numbers:

```lua
moves = {
  { "strike", damage = { 30, 50 }, bleed = 3 },
  { "leap", use = { range = { 80, 260 }, every = 8 } },
  { "charge", warn = 1.6, recover_miss = 3 },
  { "roar", fright = 40, use = { hurt = true, every = 30 } },
},
```

Damage written as two numbers is a roll between them.

### How hard and how often it strikes

A blow without numbers of its own goes by the size of the body you see. What is small nips quickly and does little. What is large takes its time, and two or three blows can kill a man, who has 100 health.

| `r` in the workshop | Such as | One blow | Seconds from one to the next |
| --- | --- | --- | --- |
| 5 | a rat | 2 to 5 | as quick as its poses, about 0.4 |
| 8 | a strider | 4 to 12 | 0.9 |
| 10 | a hound | 7 to 18 | 1.3 |
| 17 | a bull | 20 to 52 | 1.7 |
| 24 | an ogre | 40 to 104 | 2.1 |
| 27 and more | | 50 to 131 | 2.3, up to 3 for the largest |

This holds for `strike` and `bite`. `leap`, `pounce` and `sweep` have the same damage and a longer wait, and each of the quick blows of `flurry` does half. `{ "strike", damage = { 30, 50 }, use = { every = 1 } }` sets both numbers yourself. In a swarm the size of a single body counts. The swarm strikes as one, and each body it has lost makes the blow weaker.

### When it does what

`use` says when it does the move by itself: how far away the foe is, how long ago it last did it, whether it was just wounded, and so on. All conditions have to hold. Most moves have a `use` already, and yours is laid over it key by key.

What a blow does to whoever it hits is the same for all moves: `damage`, `push`, `down`, `bleed`, `burn`, `drain`, `gives` and `leaves`. `vehicle` is the damage to a vehicle, and without it a vehicle takes none. If you list the same move twice, give each an `id` of its own:

```lua
moves = {
  "strike",
  { "spit", id = "acid", color = "9ab83c", leaves = { color = "7a9a2c", radius = 35, seconds = 15, gives = { slow = 0.5 } } },
  { "spit", id = "flame", fire = 1, use = { range = { 150, 300 }, every = 20 } },
},
```

| For | There is |
| --- | --- |
| Blows | `strike`, `bite`, `flurry`, `sweep`, `slam` |
| Getting at somebody | `charge`, `leap`, `rush`, `pounce` |
| Going underground | `burrow`, then `tunnel` and `surface` follow by themselves |
| Flying | `take_off`, `land`, `hover`, `dive` |
| Striking from afar | `spit`, `spray`, `tongue`, `launch`, `brace` |
| All round | `roar`, `cloud`, `burst` |
| Holding and eating | `seize`, `drag`, `throw`, `swallow`, `feed` |
| Protecting itself and others | `guard`, `hide` |
| Young, and other bodies | `spawn`, `hatch`, `change`, `grow`, `revive` |
| Riding | `mount`, `dismount` |

`spawn` and `launch` need a `kind`, the creature they bring. `grow` and `hatch` need a `to`, which says what comes of them. Without it, the move is left out with a message.

`burst`, `spawn` and `cloud` can also happen as the creature dies, with `use = { dying = true }`.

A wound of 15 percent of its health (`break_at`) breaks a move off while it still warns. Once the act has begun, most moves are seen through.

Large attacks mark the ground they will hit, in red for the enemy's creatures and in yellow for the player's. `mark = false` turns that off, and `mark = true` turns it on for others. Give a blow enough warning for a player to see it coming.

![A bull before its charge: a long red strip on the ground runs from its horns to a soldier](images/rules-1-charge.png)

### Moves on buttons

If the player commands the creature, a move can be a button on his screen:

```lua
moves = {
  "strike",
  { "charge", button = { name = "Charge", text = "Runs down whoever stands in the way", cooldown = 25, aim = "spot" } },
}
```

`aim = "spot"` lets him click where it goes, `"foe"` takes the nearest enemy, and `"none"` starts at once. Without an `icon`, the button shows the creature itself in the frame in which the move strikes.

## Holding, throwing, swallowing

![Three scenes: an ogre holds a soldier in both hands, two soldiers ride on a horned beast, a swarm of mice reaches a soldier](images/rules-2-together.png)

```lua
-- creatures/cave_ogre/creature.lua
return {
  name = "Cave ogre", plan = "upright", size = 60,
  body = { health = 1200, speed = 60 },
  brain = "brute",
  moves = {
    "strike",
    { "seize", hold = 6, use = { every = 10 } },
    { "throw", far = 220 },
    { "swallow", most = 40, digest = 8 },
  },
}
```

`seize` takes a man in its grip. While it has him it can go on to `drag`, `throw` or `swallow` him, if those moves are listed. A held man can do nothing, and half of what is shot at him hits the creature. With `link = "pin"` it presses him to the ground and stays there.

It goes on striking while it holds somebody, with another limb if it has one. `grips` lets it hold up to four at once.

He gets free when

- the creature dies, is stunned, or loses the limb that holds him,
- it has lost 25 percent of its health since it took him (`lets_go`),
- a comrade stands within 40 pixels of him for two seconds (not one who is stunned, held or lying wounded himself),
- its time is up (`hold`), unless it is just dragging him somewhere,
- or he burns.

It can hold whatever is as big as itself, or up to the `bulk` you give as `lifts`. A creature's `bulk` goes by its radius, and below 7 it counts as `"light"`. A slim one needs `lifts = "man"` to hold a soldier.

`swallow` takes somebody who lies wounded on the ground, or whom it holds if he is smaller than itself. He may have no more than `most` health left. Nobody attacks or helps him in there. If the creature dies before he is digested, he comes out with half his health.

`drag` takes whoever it holds somewhere else: `to` says where, such as `"away"`, `"nest"` or `"down"` into the ground. A flyer can carry him up and drop him:

```lua
-- creatures/carrion_crow/creature.lua
return {
  name = "Carrion crow", plan = "flyer", size = 110,
  body = { health = 250, speed = 140, bulk = "heavy" },
  moves = { "strike", { "seize", use = { every = 10 } }, { "drag", to = "up" } },
}
```

`tongue` seizes from afar and pulls him in. `pounce` leaps at him and pins him down. With `link = "cling"` a small creature hangs on to him and bites until he shakes it off.

These moves never kill the player's last man. `spares_last = false` changes that.

## Weapons

```lua
-- creatures/gun_crab/creature.lua
return {
  name = "Gun crab", plan = "crawler", size = 72,
  parts = {
    turret = { on = "chest", at = { 0, -12 }, box = { 16, 16 }, shape = "plate", color = "6f7468", order = 26, h = 12 },
    gun    = { on = "turret", at = { 0, 5 }, box = { 5, 24 }, shape = "gun", order = 27, h = 12, recoil = 3 },
  },
  aims = { turret = 360 },
  body = { health = 500, speed = 50, armour = { front = 30, flank = 20 } },
  brain = { "shooter", range = 350 },
  weapons = {
    { gun = "mg42", socket = "gun", with = "turret", turns = true, burst = 8, every = 3 },
    { with = "mandible", blow = { damage = { 20, 35 }, bleed = 2 } },
  },
}
```

A weapon is a gun or a blow. A gun is one of the game's by its name, or like one of them with other numbers: `gun = { like = "mg42", damage = 30 }`. It fires beside whatever else the creature does, and one creature can have up to 8. `socket` is where the shots leave, and any part's name will do. With `turns` its joint follows the foe if the part also stands under `aims`. Otherwise the body turns. If its shots burst, give it a `closest`, the distance in pixels from the creature's edge within which it doesn't fire. Without one it hurts itself when the foe stands right in front of it.

A weapon with `blow` gives the ordinary strike other numbers for each limb. Several of them take turns.

If the creature should carry a gun in its hands, `hold` shows the game's picture of it:

```lua
hold = { gun = "mg42", at = "chest", x = -4, y = 12 },
weapons = { { gun = "mg42", burst = 7, every = 2.5 } },
```

`hold` is only the picture. [`bog_gunner`](../examples/example-creatures/creatures/bog_gunner/creature.lua) in the examples has poses that keep both hands on it.

## Riders

```lua
-- creatures/tower_mule/creature.lua
return {
  name = "Tower mule", plan = "beast", size = 100,
  parts = { saddle = { on = "chest", at = { 0, -10 }, box = { 28, 44 }, shape = "plate", color = "8a7a58", order = 35, h = 22 } },
  sockets = { seat1 = { on = "saddle", at = { 0, 10 } }, seat2 = { on = "saddle", at = { 0, -12 } } },
  seats = { { rider = "man", steered = "mount" }, { rider = "man", steered = "mount" } },
  body = { health = 700, speed = 70 },
  brain = "brute",
}
```

Each entry in `seats` is a place for one, up to 8. `rider = "man"` brings a soldier of its side along, and a creature's name brings that creature. A rider keeps his weapon and fires it. `seat1`, `seat2` and so on are the sockets he sits on, or `at` names another one. Riders are drawn over the parts that carry them, also when they sit on different ones. Only what lies above the highest seat, such as a raised neck, is drawn over them, and only if the sockets are called `seat1`, `seat2` and so on.

With `steered = "rider"`, the default, an order to the rider moves the animal, and a click picks the rider. An order is the player's click, `Creatures.order` or `QM.AI.move`. While `QM.AI.hold` holds the rider, the animal goes on with what it does. With `"mount"` it goes where it wants. `riderless` says what it does when he is dead: it `"fights"`, `"flees"` or `"waits"`.

A seat without a `rider` stays empty until somebody mounts. The move `mount` takes up a soldier or a smaller creature that stands beside it.

## Several bodies

```lua
-- creatures/field_mice/creature.lua
return {
  name = "Field mice", plan = "vermin", size = 26,
  bodies = { count = 8, radius = 30 },
  body = { health = 120, speed = 95 },
  brain = "swarm",
  moves = { { "strike", damage = { 6, 14 } } },
}
```

Eight mice share 120 health, so one of them falls for every 15 that is lost. A bullet takes one at most, and a blast takes those it reaches. The fewer are left, the weaker they strike. If you name another creature as `kind`, so many of that one go round the first.

For animals that each have their own health, let several come at once with `count` in `spawn`.

## Other forms

A form is another version of the same creature. It has everything the creature has, with its own keys laid on top:

```lua
-- creatures/pill_bug/creature.lua
return {
  name = "Pill bug", plan = "crawler", size = 50,
  body = { health = 260, speed = 60 },
  moves = {
    "strike",
    { "change", to = "ball", back = 8, use = { hurt = true, every = 20 } },
  },
  forms = {
    ball = {
      parts = { feeler = false, mandible = false },
      body = { armour = 80, speed = 0 },
      moves = {},
    },
  },
}
```

When it is wounded it rolls up for 8 seconds, with the same share of its health. `to` can also name another creature. `grow` changes for good, after so many meals (`fed`), `kills` or `seconds`. `hatch` turns an egg into what comes out of it. Whenever its body changes, riders fall off, and whoever it holds or has swallowed goes free.

A list, such as `moves`, replaces the creature's list as a whole.

A creature can also be a form from the start. Wherever code takes a creature's id, a form's is the same with a slash: `"my-beasts:pill_bug/ball"`. So a few of a kind can be different from the rest, such as one brood that flies:

```lua
forms = { winged = { body = { flies = "low", height = 14 } } },
```

## Its voice

```lua
voice = {
  idle  = { "horseSound", 0.6, pitch = { 0.8, 0.9 }, every = 12 },
  hurt  = "dogBark",
  leap  = { "dogBark", pitch = 1.3 },
}
```

A voice is the name of a sound, alone or in a table with its loudness from 0 to 1, its `pitch`, the seconds between two (`every`) and its `chance`. It can be one of the [game's sounds](#sounds), or one of your own by its name in QuarterMaster's [`QM.Sounds`](https://gamiseus.github.io/wiki/replacing-art-and-sound/#qmsounds). The occasions are:

<!-- voices -->
| Occasion | When | Seconds between two | Chance |
| --- | --- | --- | --- |
| `idle` | Now and then, while it has no foe; one voice for a whole pack | 8 | 0.5 |
| `alert` | It finds a foe | 0 | 1 |
| `hurt` | A wound | 1 | 1 |
| `death` | It dies | 0 | 1 |
| `step` | Each step | 0 | 1 |
| `spotted` | The player's men see it; what they say | 20 | 1 |
<!-- /voices -->

The name of a move works too, as `leap` does here. If you give no `step`, heavy creatures get steps by themselves.

## How it comes into a battle

```lua
spawn = { side = "axis", waves = { 5, 999 }, count = { 2, 4 }, chance = 0.33, where = "flank" }
```

It comes with every wave from 5 to 999, one time in three, two to four at once. In the Campaign and in Mazocore, which have no waves, it comes once with each mission. `modes` limits it to some of the game's modes, by [QuarterMaster's names for them](https://gamiseus.github.io/wiki/game-modes/#telling-the-modes-apart): `modes = { "classic", "rush" }`.

`where` picks a place: `"front"`, `"flank"`, `"rear"`, `"edge"`, or near `"water"`, a `"house"`, `"trees"` or a `"grave"`. `arrive` says how it comes. `"ground"` brings it up out of the earth, `"sky"` down from above, and `"asleep"` leaves it lying there until an enemy comes near.

All creatures together bring at most 30 with one wave. Without `waves`, a creature only comes when code calls it. [Code](code.md#calling-creatures-in) shows how.

In Classic, a German soldier who gets past your men to the left edge has broken through, and that counts against the player. Creatures aren't counted, and neither is a man who rides on one or is in its grip. They stay and go on hunting. With `crosses = true` in `body` one counts like a soldier, and the game sends it back to the far end.

## Trying it out

Some things are rare in a battle, such as a tail that is shot off or a move with a long pause. To see them, change the numbers for a while:

```lua
body = { health = 300, seen = "always", parts = { { id = "tail", health = 5, share = 100 } } },
moves = { { "roar", use = { every = 3, range = { 0, 900 } } } },
spawn = { waves = { 1, 999 }, count = 3 },
```

- `health = 5` and `share = 100` make the tail come off at the first shot or two that meet it.
- The move stands alone in the list, so no other comes before it. With a low `every` and a wide `range` it comes again and again.
- It comes with the first wave, about a minute after the start in Classic, and `seen = "always"` shows it from the beginning.

Remember to put the old numbers back.

## For all creatures of your mod

What you write in `creatures/defaults.lua` holds for every creature in your mod. A creature's own keys win:

```lua
-- creatures/defaults.lua
return {
  body = { blood = "7a2c2c" },
  brain = { nerve = 100 },
}
```

## Settings for the player

A value can hang on an option of your mod. First make the option in `config.toml`:

```toml
# config.toml
name = "My Beasts"

[[options]]
id = "tough_beasts"
label = "Tough Beasts"
type = "checkbox"
default = false
description = "Beasts have half as much health again"
```

Then use it in the creature:

```lua
body = { health = { option = "tough_beasts", values = { [true] = 180, [false] = 120 }, default = 120 } }
```

Without `values`, the option's own value is taken. A change counts at the next battle.

This works for the rules: `body`, `brain`, `moves`, `weapons` and so on. The picture is put together before the options are read, so `size` and `parts` can't hang on one.

## Names from the game

These are the game's own sounds, explosions, buffs and guns for the keys that take one. Other mods can add more of each. If a name is wrong, the log says so.

### Sounds

These suit creatures. If there are several recordings, the game picks one each time. A lower `pitch` makes a voice sound larger, and a higher one smaller.

| Sound | In the game it is | Recordings | Seconds |
| --- | --- | --- | --- |
| **Voices** | | | |
| `dogBark` | dogs in the distance | 5 | 1.6 to 6.4 |
| `horseSound` | a horse | 8 | 0.9 to 2.4 |
| `horseScared` | a frightened horse | 4 | 1.4 to 5.5 |
| `horseDeath` | a dying horse | 1 | 3.1 |
| `chickenSound` | a chicken | 5 | 1.5 to 2 |
| `chickenScared` | a frightened chicken | 4 | 1.4 to 4 |
| `zombieAttack` | a zombie that attacks | 3 | 1.5 to 1.8 |
| `zombieHit` | a wounded zombie | 3 | 0.6 |
| `cough` | a man in gas | 7 | 0.9 to 2.2 |
| **Bites and blows** | | | |
| `cqcHit` | a blow in close combat | 5 | 0.3 to 0.6 |
| `cqcMiss` | a blow that misses | 6 | 0.2 to 0.4 |
| `thump` | a bullet that hits a man | 8 | 0.5 to 0.7 |
| `tear` | clothes caught in barbed wire | 3 | 0.7 to 1.2 |
| `testGibSound` | a man blown to pieces | 1 | 3.8 |
| `bodyFalls` | a body that falls | 5 | 0.6 to 0.9 |
| **Leaves, water, breath** | | | |
| `bushMove` | somebody walking into bushes | 5 | 3 to 3.5 |
| `vegeHit` | a shot through leaves | 4 | 1.6 to 2.2 |
| `waterStep` | a step in water | 5 | 1.7 to 2 |
| `waterExplo` | an explosion in water | 4 | 2.6 to 3 |
| `steamSound` | a fire that is put out | 1 | 1.5 |
| `flamerSound` | a flamethrower | 1 | 1.8 |
| **Large things** | | | |
| `treeDestroyed` | a tree that breaks | 4 | 3 to 4 |
| `treeLand` | a tree that hits the ground | 5 | 1.2 to 1.8 |
| `rockDestroyed` | a rock that bursts | 1 | 4 |
| `wallExplosion` | a wall that is blown up | 1 | 3.7 |

### Explosions

For `explosion` in `spit` and `burst`. They hurt both sides. A man closer than the first number is killed outright. Out to the second he loses some health, a random amount up to the third.

| Explosion | Kills within | Wounds within | Health it takes |
| --- | --- | --- | --- |
| `flakExplosion` | 5 | 50 | 25 |
| `contactExplosion` | 0 | 50 | 35 |
| `mortarExplosion` | 12 | 50 | 25 |
| `rifleGrenadeExplosion` | 12 | 100 | 50 |
| `mineExplosion` | 37 | 100 | 50 |
| `artyExplosion` | 37 | 100 | 100 |
| `tntExplosion` | 50 | 100 | 100 |

The distances are in pixels. Up to twice as far away as the second, a man can still lose a third of that health. For numbers of your own, make an explosion with [QuarterMaster's `[[explosions]]`](https://gamiseus.github.io/wiki/ordnance/#ordnance-ordnance-and-explosions).

### Buffs

For `helps` in `roar`. Those of the game do good, so for `buff` in `gives`, which is for enemies, make one with [QuarterMaster's `[buffs]`](https://gamiseus.github.io/wiki/buffs-and-perks/#buffs-buffs).

Buffs work on creatures too. `move_bonus` changes how fast one walks and charges, `damage_bonus` what its guns do, and `damage_resist` how much of a shot it takes.

| Buff | Seconds | Does |
| --- | --- | --- |
| `rally` | 10 | Bullets don't pin him down |
| `charge` | 10 | The same, and he takes 20 percent less damage |
| `tactical` | 60 | He hits 20 percent more often and reacts 50 percent quicker |
| `iron cross` | 60 | He takes 15 percent less damage, deals 10 percent more, and hits 5 percent more often |

### Guns

For `gun` in `weapons` and `hold`:

| | |
| --- | --- |
| Rifles | `m1`, `springfield`, `m1Carbine`, `k98`, `g43`, `mas36`, `svt40` |
| Submachine guns | `tommy`, `m3`, `sten`, `mp40`, `ppsh41` |
| Automatic rifles and machine guns | `bar`, `bren`, `m1919`, `stg44`, `fg42`, `mg34`, `mg42` |
| Shotgun | `shotgun` |
| Anti-tank rifles | `boysRifle`, `pz39` |

A gun that a mod adds with `[[weapons]]` in its `qm.toml` goes by its `tag` in the same way.

## Every key

A key without a default is empty until you write it. A list or range is written in curly brackets.

### body

<!-- keys body -->
| Key | Default | Can be | |
| --- | --- | --- | --- |
| `armour` | `0` | 0 to 95, or { front = 40, flank = 20, rear = 0 } | Percent taken off a wound, or by side: { front = 40, flank = 20, rear = 0 } |
| `at_target` |  | `true` or `false` | Anti-tank men fire at it. Unset: from 400 health and 24 pixels |
| `blood` | `"red"` | "red", "none" or a colour, "7fae3c" | red, none or a colour |
| `bulk` |  | `"light"`, `"man"`, `"heavy"`, `"huge"` | Unset: by r, light under 7, man to 15, heavy to 29 |
| `burns` | `8` | 0 to 600 | Seconds it burns at most; 0: never |
| `chain` | `false` | `true` or `false` | A long body lies along the way its head went, not along its heading |
| `click` |  | 0, or 10 to 400 | Side of the square it is clicked in. Unset: twice r |
| `climbs` | `false` | `true` or `false` | One that hovers goes up to a foe in the air |
| `cover` |  | 0 to 2 | How much of the cover helps it. Unset: by r, a man 1, from 30 pixels none |
| `crosses` | `false` | `true` or `false` | In Classic it counts as a German who got through when it passes the left edge, and is sent to the far end |
| `digs` |  | `"earth"`, `"water"` | What it goes down through when it burrows. water: it splashes and leaves no earth, as through a hole in ice. Unset: water where there is some, else earth |
| `downed` | `false` | `true` or `false` | Lies wounded before it dies, and a medic can raise it |
| `flies` | `"low"` with the plan floater, `"moves"` with flyer, else none | `"low"`, `"moves"`, `"always"` | low: hovers over wire and mud. moves: takes off and lands. always: never lands |
| `frail` | `150` | 0 to 100000 | Below this much maximum health an explosion under it tears it apart |
| `fright_on_death` | `0` | 0 to 100 | Morale the death of an Allied creature takes from Allied soldiers within 350 pixels. The Axis has no morale |
| `guard` | `10` | 0 to 100 | How well it wards off a man's blade |
| `heals` | `{ rest = 0, medic = 0, between = 1 }` | { rest = 0, medic = 0, between = 1 } | Percent a second after 10 quiet seconds; what a medic beside it gives a second; share of what is missing that comes back between missions |
| `health` | 6 times `r`, plus 20; from 20 to 300 | 11 to 100000 | Health |
| `height` | 90, or 14 for `flies = "low"` | 60 to 400, or 8 to 40 for one that hovers | How high it flies |
| `hit` |  | 0.1 to 5 | Times the chance to hit it. Unset: by r, a man 1, 40 pixels 2 |
| `houses` |  | `"enter"`, `"avoid"`, `"smash"` | Unset: enter under 16 pixels, else avoid |
| `hurt` | 1 for each | `{ shot = 1, fire = 0.5 }` and so on, each 0 to 10; `side` 0 to 100 | Times a wound of each kind, and side = { axis = 4 }: times one from that side |
| `ignored` | `false` | `true` or `false` | Nobody aims at it |
| `length` | the length of its trunk if that is over 1.9 times its width, else 0 | 0 to 800 | Length of a long body along its heading |
| `loot` | `false` | `true` or `false` | Leaves a man's loot |
| `meat` |  | 0 to 1000 | What eats it gains; a man is 1. Unset: a hundredth of its health |
| `morale` | `100` | 0 to 100 | Morale |
| `mourned` | `false` | `true` or `false` | One of the player's is mourned like a man, with a letter and a place on the memorial |
| `parts` |  | a list of up to 12, each { id = "tail", health = 80, share = 20 } | Limbs and plates with health of their own |
| `prints` |  | a picture in its folder, "print.png" | The picture its feet leave on the ground, painted at twice the size of the game |
| `quickens` | 4 times `speed` | 0 to 100000 | Pixels a second it gains in a second |
| `r` | half the width of its trunk, plus the `radius` of `bodies` | 3 to 200 | Radius in the rules, pixels |
| `reach` | `12` | 0 to 200 | Pixels a blow reaches beyond its edge |
| `ring` |  | 0.5 to 10 | Size of the circle under it when it is picked, times a man's. Unset: by r |
| `rooted` | `true` with the plan rooted | `true` or `false` | Never moves |
| `run` | `1.5` | 1 to 4 | Times its speed when it runs |
| `seen` |  | `"spotted"`, `"always"` | always: drawn though nobody spotted it |
| `shield` |  | { 40, regrow = 5 }, each up to 100000 | { 40, regrow = 5 }: takes wounds first and grows back after 5 quiet seconds |
| `skill` | `40` | 0 to 100 | How well it aims |
| `solid` | `true` | `true` or `false` | Bodies and vehicles push it aside |
| `speed` | `85` | 0 to 600 | Pixels a second |
| `stun` | `1` | 0 to 10 | Times the seconds it is stunned |
| `tall` | its highest part plus 12 | 2 to 400 | Height; a man is 20 |
| `tread` |  | { damage = { 10, 30 }, vehicle = 0 }, each from 0 to 100000 | What a heavy one's steps do to enemies under it: { damage = { 10, 30 }, vehicle = 0 } |
| `trees` |  | `"push"` | push: breaks the trees it walks through |
| `turn` | by `weight`: 286 at 1, less when heavier | 5 to 720 | Degrees it turns in a second |
| `water` | `"wade"` | `"wade"`, `"swim"`, `"avoid"` | wade: walks through at half speed. swim: as fast as on land, and low in the water. avoid: goes round it and over bridges, and wades only where there is no other way |
| `weight` | `(size / 36)^2` | 0.05 to 1000 | How heavy it is; a man is 1. Steps, shaking and how fast it turns |
| `wire` |  | `"hurts"`, `"tears"`, `"ignore"` | Unset: it tears wire down from 24 pixels on |
| `worth` | `200` | 0 to 100000 | Wounding it gives experience for no more health than this |
<!-- /keys body -->

### brain

The first table has the keys that every temperament starts with alike, the second those that make the difference. A `leash` of 100000 is as good as none.

<!-- keys brain -->
| Key | Default | Can be | |
| --- | --- | --- | --- |
| `alarm` | `400` | 0 to 5000 | How near an enemy has to be to make it run, pixels |
| `fears` |  | man, creature, vehicle, downed, fire or a creature's id, each with a number | Whom it runs from, by the names of prey, and from how near in pixels. Or function(soldier, other) |
| `hearing` | `500` | 0 to 5000 | How far it hears shots and explosions, pixels |
| `leaderless` |  | `"flee"`, `"rage"`, `"scatter"` | What its pack does without its leader. Unset: the next one leads |
| `obey` | `"yes"` | `"yes"`, `"loose"`, `"no"` | loose: goes where it is told, but not past prey. no: takes no orders |
| `prey` | see [the brain](#the-brain) | man, creature, vehicle, downed, fire or a creature's id, each with a number | How much it wants a man, a creature, a vehicle, a downed man, a fire or a creature by its id |
| `rate` | `4` | 1 to 10 | Thoughts a second |
| `sees_hidden` | `false` | `true` or `false` | Sees those who hide |
| `sight` | `900` | 0 to 5000 | How far it sees, pixels; half as far at night |
| `slowed` | `0` | 0 to 1 | How much of its speed being shot at takes |
| `smell` | `0` | 0 to 5000 | How far it smells blood and bodies, pixels |
| `stroll` | `0.5` | 0 to 2 | Times its speed when it wanders |
<!-- /keys brain -->

<!-- temper -->
| Key | `hunter` | `swarm` | `brute` | `stalker` | `shooter` | `grazer` | `guardian` | `nest` | `drone` | Can be | |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `aggression` | 1 | 1 | 0.8 | 0.6 | 0.5 | 0 | 0.4 | 0 | 0 | 0 to 1 | How far it goes for a foe: 1 to the end, 0 only for what comes into reach |
| `finishes` | true | true | true | true | false | false | false | false | true | `true` or `false` | Strikes a man who is down until he is dead, while nobody standing is in its reach |
| `flank` | 0.3 | 0.6 | 0 | 1 | 0 | 0 | 0 | 0 | 0 | 0 to 1 | How far it goes round to come from the side |
| `flee_at` | 0 | 0 | 0 | 0.35 | 0.2 | 1 | 0 | 0 | 0 | 0 to 1 | Share of its health from which on it runs from an enemy; 1: always |
| `focus` | 4 | 2 | 8 | 10 | 5 | 0 | 3 | 5 | 0 | 0 to 600 | Seconds it keeps to a foe |
| `leash` | 100000 | 100000 | 100000 | 900 | 400 | 100000 | 250 | 0 | 0 | 0 to 100000 | How far from its post it goes for a foe, pixels |
| `nerve` | 100 | 100 | 100 | 60 | 80 | 20 | 100 | 100 | 100 | 0 to 100 | 100: bullets never stop it |
| `pack` | 0.3 | 0.8 | 0 | 0 | 0.4 | 0.7 | 0.5 | 0 | 0 | 0 to 1 | How close it keeps to its leader; 0: it follows nobody |
| `patience` | 0 | 0 | 0 | 20 | 0 | 0 | 0 | 0 | 0 | 0 to 600 | Seconds it lies in wait for a foe to come nearer |
| `range` | 0 | 0 | 0 | 0 | 350 | 0 | 0 | 0 | 0 | 0 to 2000 | Pixels it keeps from its foe; 0: it goes as near as it can |
| `roam` | 300 | 150 | 200 | 500 | 100 | 400 | 80 | 0 | 0 | 0 to 5000 | How far it wanders, pixels |
| `space` | 10 | 2 | 20 | 60 | 30 | 25 | 20 | 0 | 0 | 0 to 400 | Pixels between it and the next of its side. In a fight half of it, and fewer go at the same foe |
<!-- /temper -->

### spawn

<!-- keys spawn -->
| Key | Default | Can be | |
| --- | --- | --- | --- |
| `arrive` | `"walk"` | `"walk"`, `"ground"`, `"sky"`, `"asleep"` | How it comes |
| `chance` | `1` | 0 to 1 | How likely it comes, each time |
| `count` | `1` | a number, or { least, most }, from 0 to 100000 | How many come at once, or { 2, 4 } |
| `goes` |  | `"edge"` | edge: once it runs it leaves the map |
| `modes` |  |  | The game's modes it comes in, { "classic", "campaign" }. Unset: all |
| `near` | `200` | 0 to 5000 | How near an enemy wakes it when it comes asleep, pixels |
| `pack` | `true` | `true` or `false` | Those who come together are a pack |
| `side` |  | `"axis"`, `"allied"` | Whose it is |
| `waves` |  | a number, or { least, most }, from 0 to 100000 | { 5, 999 }: comes with these waves; in modes without waves once, with the mission |
| `where` |  | front, flank, rear, water, house, trees, edge, grave or a function(kind, side) that gives x, y | Where it comes from. Unset: from where the wave comes |
<!-- /keys spawn -->

### Keys of every move

<!-- keys move -->
| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` |  | 0 to 600 | Seconds from there to the contact; unset: as its set |
| `bleed` |  | a number, or { least, most }, from 0 to 100000 | Health a second he loses for 5 seconds |
| `break_at` | `15` | 1 to 100 | Percent of its health one wound takes to break it off before the act |
| `burn` |  | 0 to 100 | Percent that he catches fire |
| `button` |  | a table, { name = "Roar" } | A button for the player |
| `caption` |  | a name in quotes | What a player reads who has captions on, when it warns |
| `damage` |  | a number, or { least, most }, from 0 to 100000 | Health it takes, or { least, most } |
| `down` |  | a number, or { least, most }, from 0 to 100000 | Seconds he lies on the ground |
| `drain` |  | 0 to 10 | Share of the damage it heals itself with |
| `friends` |  | 0 to 1 | Share of it all its own side gets; unset: none |
| `gives` |  | a table, { slow = 0.3, seconds = 6 } | { root = 2, slow = 0.3, seconds = 6, buff = "example_mod_poison", drops_gun = true } |
| `leaves` |  | a table, { radius = 40, seconds = 20 } | { color = "5a7a2c", radius = 40, seconds = 20, gives = { slow = 0.5 } } on the ground |
| `mark` | `false` | `true` or `false` | Its place is shown on the ground while it warns |
| `on_contact` |  | a function in rules.lua | function(soldier, victims, x, y) |
| `on_end` |  | a function in rules.lua | function(soldier, how): done, missed, broken or dead |
| `on_warn` |  | a function in rules.lua | function(soldier) |
| `push` |  | a number, or { least, most }, from 0 to 100000 | Pixels it throws him back |
| `recover` |  | 0 to 60 | Seconds after the contact; unset: as its set |
| `use` |  | a table, { every = 8 } | When it does it by itself, { range = { 80, 300 }, every = 8 }: all of it has to hold |
| `vehicle` |  | a number, or { least, most }, from 0 to 100000 | What a vehicle takes; unset: nothing |
| `verb` |  | a name in quotes | The set of poses it shows |
| `warn` |  | 0 to 60 | Seconds of warning; unset: as its set has them |
| `when` |  | a function in rules.lua | function(soldier, foe): false: not now |
| `with` |  | a name in quotes | The limb that does it |
<!-- /keys move -->

In `use`:

<!-- keys use -->
| Key | Default | Can be | |
| --- | --- | --- | --- |
| `alone` |  | 0 to 5000 | No friend within so many pixels |
| `burning` |  | `true` or `false` | It burns, or doesn't |
| `chance` |  | 0 to 1 | How likely, at each thought |
| `dying` |  | `true` or `false` | It dies of a wound: for burst, spawn and cloud, at once and without a warning |
| `every` |  | 0 to 36000 | Seconds since the last time |
| `fed` |  | 1 to 1000 | So many meals |
| `foes` |  | 1 to 100 | So many enemies in that range |
| `health` |  | two numbers from 0 to 100000, { least, most } | Its share of health, { 0, 0.5 } |
| `held` |  | `true` or `false` | Somebody holds it |
| `hurt` |  | `true` or `false` | It was wounded in the last 3 seconds |
| `night` |  | `true` or `false` | It is night, or day |
| `pressed` |  | 0 to 1 | It is shot at that much |
| `range` |  | two numbers from 0 to 100000, { least, most } | How far its foe is from its edge, { least, most } in pixels |
<!-- /keys use -->

In `gives`:

<!-- keys gives -->
| Key | Default | Can be | |
| --- | --- | --- | --- |
| `buff` |  | a name in quotes | A buff, by its name in [buffs] or the game's |
| `drops_gun` |  | `true` or `false` | His gun is jammed for 4 seconds |
| `root` |  | 0 to 600 | Seconds he can't walk |
| `seconds` |  | 0 to 600 | How long he is slow; unset: 4 |
| `slow` |  | 0 to 1 | Share of his speed that is gone |
<!-- /keys gives -->

In `leaves`:

<!-- keys leaves -->
| Key | Default | Can be | |
| --- | --- | --- | --- |
| `color` |  | a colour, "7fae3c" | Its colour on the ground |
| `gives` |  | a table, { slow = 0.5 } | What enemies in it get |
| `radius` |  | 5 to 400 | Pixels; unset: 40 |
| `seconds` |  | 1 to 600 | How long it lies there; unset: 20 |
<!-- /keys leaves -->

In `button`:

<!-- keys button -->
| Key | Default | Can be | |
| --- | --- | --- | --- |
| `aim` |  | `"none"`, `"foe"`, `"spot"` | none: at once. foe: at the nearest. spot: where the player clicks |
| `cooldown` |  | 0 to 3600 | Seconds between two uses; unset: 20 |
| `icon` |  | a name in quotes | A picture of the game or of a mod, by its name. Unset: the creature itself, as it strikes |
| `name` |  | a name in quotes | What it is called |
| `text` |  | a name in quotes | What it does |
| `unlock` |  | 1 to 20 | The skill level it comes with; unset: 1, from the start |
<!-- /keys button -->

### weapons

<!-- keys weapon -->
| Key | Default | Can be | |
| --- | --- | --- | --- |
| `arc` | `60` | 1 to 360 | Degrees within which it can fire; the body turns for the rest |
| `bleed` |  | a number, or { least, most }, from 0 to 100000 | Health a second he loses for 5 seconds |
| `blow` |  | a table, { damage = 30 } | Its numbers as a blow; what isn't there is the move's |
| `braced` | `false` | `true` or `false` | Fires only while it stands fast (the move brace) |
| `burn` |  | 0 to 100 | Percent that he catches fire |
| `burst` | `1` | 1 to 200 | Shots one after another |
| `closest` |  | 0 to 3000 | Pixels from its edge within which it doesn't fire, for a gun whose shots burst |
| `down` |  | a number, or { least, most }, from 0 to 100000 | Seconds he lies on the ground |
| `drain` |  | 0 to 10 | Share of the damage it heals itself with |
| `every` | `3` | 0.05 to 600 | Seconds between two bursts |
| `friends` |  | 0 to 1 | Share of it all its own side gets; unset: none |
| `gives` |  | a table, { slow = 0.3, seconds = 6 } | { root = 2, slow = 0.3, seconds = 6, buff = "example_mod_poison", drops_gun = true } |
| `gun` |  | a gun of the game, "mg42", or { like = "mg42", damage = 30 }, with numbers up to 100000 | A gun of the game or of a mod, or one like it with other numbers |
| `leaves` |  | a table, { radius = 40, seconds = 20 } | { color = "5a7a2c", radius = 40, seconds = 20, gives = { slow = 0.5 } } on the ground |
| `push` |  | a number, or { least, most }, from 0 to 100000 | Pixels it throws him back |
| `range` | `700` | 10 to 3000 | Pixels at which it opens fire |
| `reload` | `5` | 0 to 600 | Seconds that takes |
| `rounds` |  | 1 to 100000 | Shots before it has to reload; unset: endless |
| `socket` | `"muzzle"` | a name in quotes | Where its shots leave the body |
| `turns` | `false` | `true` or `false` | Its joint turns by itself, all round |
| `with` |  | a name in quotes | The limb that does it |
<!-- /keys weapon -->

### seats

<!-- keys seat -->
| Key | Default | Can be | |
| --- | --- | --- | --- |
| `at` |  | a name in quotes | A socket. Unset: seat1, seat2 ..., or its back |
| `dismount_for` |  | `"cover"` | cover: he gets off when he is pinned |
| `h` |  | 0 to 400 | Pixels above the ground; unset: the socket's |
| `rider` |  | a name in quotes | Who comes with it: "man", a plain soldier of its side, or a creature's id |
| `riderless` | `"fights"` | `"fights"`, `"flees"`, `"waits"` | What it does when he is dead |
| `steered` | `"rider"` | `"rider"`, `"mount"` | rider: his orders move it. mount: it goes where it wants |
| `x` | `0` | -400 to 400 | Pixels from there to its left |
| `y` | `0` | -400 to 400 | Pixels from there ahead |
<!-- /keys seat -->

## Keys of each move

Besides [the keys of every move](#keys-of-every-move), each has some of its own. Where a common key has a default in a move, it stands above the table.

<!-- keys moves -->
### Blows

#### strike

Defaults of the common keys: `damage` [by its size](#how-hard-and-how-often-it-strikes), `use` `every` [by its size](#how-hard-and-how-often-it-strikes).

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `arc` | 70; 360 without a front or rooted | 1 to 360 | Degrees in front of it that are in reach |
| `hit` | `85` | 0 to 100 | Percent that a blow lands |
| `parry` | `true` if `r` is under 7 | `true` or `false` | A man can ward it off, by half his skill |
| `reach` | the `reach` of `body` | 0 to 400 | Pixels beyond its edge |
| `victims` | `1` | 1 to 60 | How many at once |

#### bite

As for `strike`: `arc`, `damage`, `hit`, `parry`, `reach`, `use`, `victims`.

Defaults of the common keys: `verb` `"bite"`.

#### flurry

As for `strike`: `arc`, `damage`, `hit`, `parry`, `reach`, `victims`.

Defaults of the common keys: `use` `{ every = 5 }`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `blows` | `4` | 1 to 30 | How many blows |
| `every` | `0.2` | 0.05 to 10 | Seconds between two |

#### sweep

As for `strike`: `damage`, `hit`, `parry`, `reach`.

Defaults of the common keys: `push` `40`, `use` `{ every = 4, foes = 2 }`, `verb` `"sweep"`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `arc` | `180` | 1 to 360 | Degrees in front of it that are in reach |
| `victims` | `6` | 1 to 60 | How many at once |

#### slam

Defaults of the common keys: `damage` `{ 30, 60 }`, `down` `1.5`, `use` `{ every = 6 }`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `ahead` | `r` | 0 to 400 | How far ahead of its middle the spot is |
| `radius` | `70` | 1 to 500 | Pixels round the spot |
| `shake` | `6` | 0 to 60 | How much the ground shakes |

### Going at the foe

#### charge

Defaults of the common keys: `damage` `{ 40, 80 }`, `down` `2`, `mark` `true`, `push` `60`, `recover` `0.8`, `use` `{ every = 10, range = { 150, 500 } }`, `warn` `1.2`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` | `2.5` | 0 to 600 | Seconds it runs at most |
| `arc` | `20` | 1 to 360 | Degrees within which it has to face its foe before the warning |
| `far` | `600` | 0 to 5000 | How far it runs |
| `faster` | `3` | 1 to 10 | Times its speed |
| `recover_miss` | `2` | 0 to 600 | Seconds it needs when it hit nobody |
| `through` | `true` | `true` or `false` | Runs on through those it hits; false: stops at the first |

#### leap

Defaults of the common keys: `damage` [by its size](#how-hard-and-how-often-it-strikes), `mark` `true`, `recover` `0.4`, `use` `{ every = 6, range = { 60, 300 } }`, `warn` `0.4`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `far` | `400` | 0 to 5000 | How far it leaps |
| `high` | `{ 30, 90 }` | two numbers from 0 to 100000, { least, most } | Pixels above the ground, for a short leap and a long one |
| `quick` | `450` | 50 to 3000 | Pixels a second in the air |
| `reach` | `15` | 0 to 400 | Pixels beyond its edge, where it lands |
| `victims` | `3` | 1 to 60 | How many at once |

#### rush

Defaults of the common keys: `use` `{ every = 12, range = { 150, 700 } }`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` | `4` | 0 to 600 | Seconds it runs at most |
| `faster` | `1.6` | 1 to 10 | Times its speed |

#### pounce

As for `leap`: `damage`, `far`, `high`, `mark`, `quick`, `reach`, `recover`, `use`, `victims`, `warn`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `clings` | `{ 1, 4 }` | a number, or { least, most }, from 0 to 100000 | Health a second it takes while it clings |
| `hold` | `8` | 0 to 600 | Seconds it holds him at most |
| `lets_go` | `25` | 1 to 100 | Percent of its health it can lose before it lets go |
| `lifts` |  | `"light"`, `"man"`, `"heavy"`, `"huge"` | The biggest it can hold; unset: as big as itself |
| `link` | `"pin"` | `"pin"`, `"held"`, `"cling"` | What it does with whom it lands on. cling: it rides on him and bites, until he shakes it off |
| `spares_last` | `true` | `true` or `false` | Lets the player's last man live |

### Underground

#### burrow

Defaults of the common keys: `use` `{ every = 20, range = { 200, 900 } }`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` | `0.8` | 0 to 600 | Seconds until it is under; a long body takes its length by its speed |

#### tunnel

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` | `12` | 0 to 600 | Seconds it stays under at most |
| `far` | `500` | 0 to 5000 | How far it goes |
| `faster` | `0.8` | 0.1 to 10 | Times its speed |
| `trace` | `false` | `true` or `false` | Leaves a faint ridge above it |

#### surface

Defaults of the common keys: `damage` `{ 30, 60 }`, `mark` `true`, `push` `50`, `recover` `0.5`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` | `0.5` | 0 to 600 | Seconds it takes to come up |
| `leave_hole` | `false` | `true` or `false` | A hole stays, for others of its side |
| `reach` | `20` | 0 to 400 | Pixels beyond its edge |
| `shake` | `4` | 0 to 60 | How much the ground shakes |
| `through_floor` | `true` | `true` or `false` | Comes up through floors and stone |
| `warn` | `4` | 0 to 600 | Seconds the ground cracks before |

### In the air

#### take_off

Defaults of the common keys: `recover` `0.2`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` | `0.7` | 0 to 600 | Seconds until it is up |

#### land

Defaults of the common keys: `damage` `20`, `down` `1`, `recover` `0.2`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` | `0.7` | 0 to 600 | Seconds until it is down |

#### hover

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` | `3` | 0 to 600 | Seconds it stays there |
| `drift` | `8` | 0 to 5000 | How far it sways |

#### dive

Defaults of the common keys: `damage` `{ 30, 60 }`, `down` `1.5`, `mark` `true`, `recover` `0.6`, `use` `{ every = 6, range = { 0, 400 } }`, `warn` `0.7`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `pull_up` | `true` for one that always flies | `true` or `false` | Doesn't land, but climbs again |
| `quick` | `220` | 20 to 3000 | Pixels a second it comes down |
| `reach` | `20` | 0 to 400 | Pixels beyond its edge |
| `shake` | `3` | 0 to 60 | How much the ground shakes |

### From afar

#### spit

Defaults of the common keys: `damage` `{ 15, 40 }`, `recover` `0.4`, `use` `{ every = 4, range = { 80, 400 } }`, `verb` `"spit"`, `warn` `0.4`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `cloud` |  | true, or a table with the keys of the move cloud | A cloud where it lands |
| `color` |  | a colour, "7fae3c" | Its colour; unset: that of its blood |
| `explosion` |  | a name in quotes | An explosion instead, by its id |
| `far` | `400` | 0 to 5000 | How far it spits |
| `fire` |  | 0.1 to 20 | A fire of that size where it lands |
| `quick` | `500` | 50 to 5000 | Pixels a second it flies |
| `size` | `5` | 1 to 60 | Pixels across |
| `splash` | `25` | 0 to 5000 | Who is that near to where it lands is hit |

#### spray

Defaults of the common keys: `damage` `{ 2, 6 }`, `recover` `0.6`, `use` `{ every = 6, range = { 0, 160 } }`, `warn` `0.5`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` | `1.5` | 0 to 600 | Seconds it sprays |
| `color` |  | a colour, "7fae3c" | Its colour; unset: that of its blood |
| `every` | `0.2` | 0.05 to 10 | Seconds between two wounds |
| `far` | `180` | 0 to 5000 | How far it reaches |
| `fire` | `false` | `true` or `false` | Flame: whoever it reaches catches fire |
| `width` | `25` | 1 to 180 | Degrees across |

#### tongue

Defaults of the common keys: `damage` unset, `mark` `true`, `recover` `0.5`, `use` `{ every = 10, range = { 50, 200 } }`, `warn` `0.6`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `far` | `200` | 0 to 5000 | How far it reaches |
| `hold` | `8` | 0 to 600 | Seconds it holds him at most |
| `lets_go` | `25` | 1 to 100 | Percent of its health it can lose before it lets go |
| `lifts` |  | `"light"`, `"man"`, `"heavy"`, `"huge"` | The biggest it can hold; unset: as big as itself |
| `pull` | `0.5` | 0 to 600 | Seconds until he is there |
| `quick` | `700` | 50 to 5000 | Pixels a second |
| `rope` |  | a table, { width = 3 } | { width = 3, color = "a0506a" }: how it looks where no part of the body is painted as one |
| `spares_last` | `true` | `true` or `false` | Lets the player's last man live |

#### launch

Defaults of the common keys: `act` `0.2`, `recover` `0.6`, `use` `{ every = 15, range = { 80, 350 } }`, `warn` `0.6`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `kind` |  | a name in quotes | The creature it throws out |
| `most` | `12` | 1 to 200 | How many of its own may live at once |
| `n` | `3` | 1 to 30 | How many |

#### brace

Defaults of the common keys: `recover` `0.8`, `use` `{ every = 15, range = { 150, 800 } }`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `armour` | `20` | 0 to 95 | Percent taken off its wounds meanwhile |
| `hold` | `6` | 0 to 600 | Seconds it stands |
| `volley` |  | a name in quotes | Ordnance it calls in at the end, by its id |
| `volleys` | `1` | 1 to 100 | How often, each after another hold |
| `warn` | `0.8` | 0 to 600 | Seconds it takes to stand fast |

### Round itself

#### roar

Defaults of the common keys: `act` `1`, `recover` `0.4`, `use` `{ every = 20, range = { 0, 300 } }`, `warn` `0.5`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `fright` | `25` | 0 to 100 | Morale it takes from enemies |
| `helps` |  | a name in quotes | A buff for its own side |
| `radius` | `300` | 0 to 5000 | How far it is heard |

#### cloud

Defaults of the common keys: `act` `0.4`, `recover` `0.4`, `use` `{ every = 20, range = { 0, 300 } }`, `warn` `0.4`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `color` |  | a colour, "7fae3c" | Its colour; unset: that of its blood |
| `damage_per_second` | `0` | 0 to 1000 | What enemies in it lose |
| `heals` | `0` | 0 to 1000 | What its own side in it gains, a second |
| `radius` | `90` | 0 to 5000 | Pixels round it nobody sees through |
| `seconds` | `12` | 0 to 600 | How long it stays |

#### burst

Defaults of the common keys: `act` `0`, `damage` `{ 30, 60 }`, `recover` `0`, `use` `{ every = 1, range = { 0, 25 } }`, `warn` `0.6`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `explosion` |  | a name in quotes | An explosion instead, by its id |
| `radius` | `60` | 0 to 5000 | Pixels beyond its edge |

#### guard

Defaults of the common keys: `recover` `0.3`, `use` `{ every = 8, pressed = 0.4 }`, `warn` `0.3`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `armour` | `80` | 0 to 95 | Percent taken off wounds from the front |
| `cover` | `60` | 0 to 5000 | Friends so near behind it aren't hit; it is |
| `hold` | `5` | 0 to 600 | Seconds it stands |

#### hide

Defaults of the common keys: `recover` `0`, `use` `{ every = 30 }`, `warn` `1`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `found` | `80` | 0 to 5000 | An enemy so near finds it |
| `hold` | `600` | 0 to 600 | Seconds it lies there at most |

#### feed

Defaults of the common keys: `recover` `0.3`, `use` `{ every = 5, health = { 0, 0.9 } }`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `feeds` | `40` | 0 to 100000 | Health a body gives |
| `time` | `8` | 0 to 600 | Seconds it eats |

#### spawn

Defaults of the common keys: `act` `0.6`, `recover` `0.8`, `use` `{ every = 20 }`, `warn` `1`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `kind` |  | a name in quotes | The creature it gives birth to |
| `most` | `12` | 1 to 200 | How many of its own may live at once |
| `n` | `3` | 1 to 30 | How many |
| `socket` |  | a name in quotes | Where they come out; unset: behind it |

### Holding

#### seize

As for `strike`: `arc`, `hit`, `parry`, `reach`.

Defaults of the common keys: `damage` unset, `use` `{ every = 8 }`, `verb` `"grab"`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `grips` | `1` | 1 to 4 | How many it can hold at once |
| `hold` | `8` | 0 to 600 | Seconds it holds him at most |
| `lets_go` | `25` | 1 to 100 | Percent of its health it can lose before it lets go |
| `lifts` |  | `"light"`, `"man"`, `"heavy"`, `"huge"` | The biggest it can hold; unset: as big as itself |
| `link` | `"held"` | `"held"`, `"pin"` | held: in its grip, and it can carry him. pin: under it, on the ground |
| `spares_last` | `true` | `true` or `false` | Lets the player's last man live |

#### drag

Defaults of the common keys: `use` `{ every = 1 }`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` | `20` | 0 to 600 | Seconds it takes at most |
| `far` | `300` | 0 to 5000 | How far away |
| `spares_last` | `true` | `true` or `false` | Lets the player's last man live |
| `to` | `"away"` | `"away"`, `"post"`, `"nest"`, `"up"`, `"down"`, `"off"` | up: a flyer lets go at the top. down: under the ground if it has the move burrow, or into water if it swims. off: over the edge of the map |

#### throw

Defaults of the common keys: `act` `0.2`, `damage` `{ 30, 60 }`, `down` `2`, `recover` `0.5`, `use` `{ every = 6, range = { 0, 250 } }`, `warn` `0.5`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `far` | `250` | 0 to 5000 | How far it throws |
| `quick` | `350` | 50 to 3000 | Pixels a second it flies |
| `rounds` |  | 1 to 1000 | How often it can; unset: always |
| `spin` | `540` | -3600 to 3600 | Degrees a second it turns in the air |
| `splash` | `15` | 0 to 5000 | Who is that near to where it lands is hit as well |
| `what` | `"held"` | a name in quotes | held: whom it holds; a creature's id; or a picture in its folder, "barrel.png" |

#### swallow

Defaults of the common keys: `act` `0.3`, `recover` `1`, `use` `{ every = 4 }`, `warn` `0.6`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `digest` | `10` | 0 to 600 | Seconds until nothing is left of him |
| `feeds` | `100` | 0 to 100000 | Health it gains by then |
| `most` | `60` | 1 to 100000 | Health he may have left |
| `reach` | the `reach` of `body` | 0 to 400 | Pixels beyond its edge |
| `room` | `1` | 1 to 60 | How many fit in |
| `shows` |  | 0 to 1 | How clearly he is seen in there; unset: not at all |
| `spares_last` | `true` | `true` or `false` | Lets the player's last man live |

### Riding

#### mount

Defaults of the common keys: `act` `0.5`, `recover` `0.2`, `use` `{ every = 5 }`, `warn` `0.3`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `within` | `40` | 0 to 5000 | Pixels beyond its edge |

#### dismount

Defaults of the common keys: `act` `0.4`, `recover` `0.2`.

### Changing

#### change

Defaults of the common keys: `recover` `0.3`, `use` `{ every = 20 }`, `warn` `0.3`.

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` | `2` | 0 to 600 | Seconds it changes |
| `back` |  | 0 to 36000 | Seconds until it changes back |
| `to` |  | a form of this creature, a creature, or a list of creatures | What it becomes; of a list it splits |

#### grow

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` | `2` | 0 to 600 | Seconds it changes |
| `fed` |  | 1 to 1000 | After so many meals |
| `kills` |  | 1 to 1000 | After so many kills |
| `seconds` |  | 1 to 36000 | At that age |
| `to` |  | a form of this creature, a creature, or a list of creatures | What it becomes |

#### hatch

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` | `1` | 0 to 600 | Seconds it shakes |
| `after` |  | 0 to 36000 | Seconds after it was laid |
| `n` | `1` | 1 to 30 | How many |
| `near` |  | 0 to 5000 | When an enemy is so near |
| `to` |  | a form of this creature, a creature, or a list of creatures | What comes out |
| `wounded` | `false` | `true` or `false` | At its first wound |

#### revive

| Key | Default | Can be | |
| --- | --- | --- | --- |
| `act` | `1.5` | 0 to 600 | Seconds it takes to stand up |
| `after` | `4` | 0 to 600 | Seconds it lies dead |
| `chance` | `50` | 0 to 100 | Percent that it stands up again, once |
| `share` | `0.5` | 0.01 to 1 | Share of its health it has then |
<!-- /keys moves -->
