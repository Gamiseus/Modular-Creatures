# Creatures from code

This guide is for people who write Lua. You don't need it to make a creature. With code you can call creatures in when you want, react to what they do, write new moves for them, and change the creatures of other mods.

## Two kinds of files

`creature.lua`, `plan.lua`, `poses.lua` and `parts.lua` hold data. They can calculate with `math`, `string` and `table`, but they can't reach the game. The workshop can open them without running anybody's code.

A data file that goes too far is refused with a message. That happens if a loop in it doesn't end or if it uses more than 64 MB. Its tables may lie up to 20 deep and hold 200,000 values in all, but no table may hold itself, and a table or a function can't stand as a key.

Code that belongs to one creature goes into `rules.lua` beside its `creature.lua`. Its functions see the whole game. Whatever it returns is laid over the creature:

```lua
-- creatures/bone_wolf/creature.lua
return {
  name = "Bone wolf", plan = "beast", size = 60,
  body = { health = 160, speed = 120 },
  brain = "hunter",
  moves = { "strike", { "roar", use = { every = 20 } } },
}
```

```lua
-- creatures/bone_wolf/rules.lua
return {
  -- It would rather have the weak.
  brain = {
    prey = function(wolf, other) return other.health < 50 and 3 or 1 end,
  },
  -- Wounds from behind do half.
  on_hurt = function(wolf, amount, source)
    if Creatures.side_of(wolf, source) == "rear" then return amount / 2 end
  end,
  -- It only roars as one of a pack.
  moves = {
    roar = { when = function(wolf, foe) return Creatures.leader(wolf) ~= nil end },
  },
}
```

| In `rules.lua` | Is called |
| --- | --- |
| `on_think(s, c)` | At each thought, about four times a second. Return `true` if the brain should leave the rest alone |
| `on_hurt(s, amount, source)` | For each wound, after armour and parts. Return a number to change it |
| `moves = { <id> = { when, on_warn, on_contact, on_end } }` | See [the keys of every move](rules.md#keys-of-every-move) |
| `brain.prey(s, other)` | For each enemy it looks at. Return how much it wants him |
| `brain.fears(s, other)` | For everybody near it, its own side too. Return from how many pixels it runs from him, or nil |
| `spawn.where(kind, side)` | When it comes with a wave. Return `x, y` |

In all of them `s` is the soldier in whose place the creature lives. He is an ordinary entry of `player.deployedTroops`, with `x`, `y`, `health`, `faction` and the rest. What belongs to the creature is in `s.creature`: its id as `kind`, its heading `h`, its height `z`, the move it is doing as `move`, and its foe's id as `foe`. You can keep plain values of your own there, and they are saved with the battle. The second value of `on_think`, `c`, is this same table. In `on_hurt`, `source.by` is whoever dealt the wound, if anybody did.

`on_contact(s, victims, x, y)` gets a list of those who were hit. `on_end(s, how)` gets `"done"`, `"missed"`, `"broken"` or `"dead"`.

If one of these functions fails, a line in the log says which one, and where in your file. `on_think`, `on_hurt` and `when` are left out from then on. `prey` and `fears` count as 0, and a creature whose `where` fails comes from the front.

## Your own file

Code for the whole mod goes into a file that `qm.toml` loads. Your pack already has a short `qm.toml` from the workshop. Replace it with this one:

```toml
# qm.toml
[manifest]
version = "0.1.0"

[[module]]
id = "my-beasts:beasts"
source = "lua/beasts.lua"
name = "my_beasts/beasts"
before = "main.lua"

[[copy]]
id = "my-beasts:load"
target = "main.lua"
position = "append"
payload = """

require "my_beasts/beasts"
"""
```

`mod.json` has to require `modular-creatures`, as the workshop writes it. The lines above load your file at the end of `main.lua`, when the table `Creatures` is there. If your mod loads its code earlier, right after `require "includes/directives"` as the examples do, that works too. The creatures themselves are read a little later, before the menu appears, so call them in from an event. If you run QuarterMaster's `qm lint --fix` on your mod, it adds the features your code uses to `mod.json`.

## Calling creatures in

```lua
-- lua/beasts.lua
QM.Events.on("battle_start", function()
  if player.missionTime > 0 then return end   -- a battle that goes on
  if QM.Mode.name() ~= "classic" then return end
  Creatures.spawn("my-beasts:bone_wolf", 1100, 360, { side = "axis", n = 3 })
end, "my-beasts")
```

`battle_start` also comes when a player leaves a battle and resumes it. `player.missionTime` counts the seconds of the battle, so the first line keeps the wolves from coming a second time. In the Campaign, creatures with `control = true` go along into the next mission. Look for them with `Creatures.list` before you call in more.

A creature's id is the id of its mod, a colon and the name of its folder. A form is `"my-beasts:pill_bug/ball"`.

`Creatures.spawn(id, x, y, opts)` returns the soldier, a list if you give `n`, or nil if it can't be done. All options may be left out:

| Option | Does |
| --- | --- |
| `side` | `"axis"` or `"allied"`. Unset, what `spawn` in the creature says, else `"axis"` |
| `control` | `true`: the player commands it, if it is on his side |
| `n` | How many, up to 200. They come as a pack with a leader, unless `pack = false` |
| `skin` | The name of a skin |
| `name` | Its name on the screen |
| `size` | Times its size in the picture, from 0.1 to 10. The rules don't follow |
| `seed` | A number that decides its small differences from the others |
| `arrive`, `near` | As in [`spawn`](rules.md#how-it-comes-into-a-battle). Here `arrive` can also be `"stands"`: it stays where it is, awake, and only moves its body. It looks for no foe and no way until somebody gives it an order. That suits a scene, and costs next to nothing |
| `crew` | `false`: without the riders its seats name |
| `gun` | The name of a gun, such as `"m1"`, for this one creature. It takes the place of the first `gun` in its `weapons`; range, bursts and pauses stay as they are there. Or a table with other numbers as well, `{ gun = "mg42", burst = 8, range = 200, rounds = 40 }`: any key of [a weapon](rules.md#weapons) but `blow` and `with`, and what you leave out is as in its `weapons`. With a shorter `range` it goes nearer to its foe. It is saved, and stays when the creature changes its form. The picture of the body stays the same |

The other ways to bring them in:

| Call | Does |
| --- | --- |
| `Creatures.dress(s, id, opts)` | Turns a soldier into a creature, with `skin`, `size`, `name`, `gun`, `control`, `arrive` and `near`. Without `arrive` it begins at once, whatever its `spawn` says. One of the squad's own keeps his place: when the creature dies, the game sends a recruit. With `control = false`, or as a creature with `obey = "no"`, he is himself again after the mission |
| `Creatures.undress(s)` | Makes him a man again, with his share of the health |
| `Creatures.muster(owner, opts)` | Replaces enemies the game sends. `kinds` is a list of ids, `share` how many of them from 0 to 1, `side` (`"axis"`), `modes` (`{ "classic" }`) and `battles`, after how many it ends. Large ones come less often. `opts` nil ends it |
| `Creatures.dresser(fn, owner)` | Asks `fn(soldier)` once about each soldier the game makes, before he is seen. It returns a creature's id and options, or nil |
| `Creatures.define(id, table)` | A creature from code in place of a file. The table is what `creature.lua` would return |

```lua
-- lua/beasts.lua
Creatures.muster("my-beasts", { kinds = { "my-beasts:bone_wolf", "my-beasts:field_mice" }, share = 0.2 })
```

`owner` is a name for your mod, here and in all calls that take it. A second call of the same owner about the same creatures replaces the first.

### When a call can't be done

No call stops the game. One that can't be done gives false, or nil where you would get a soldier, a name or a picture.

If you gave it something wrong, a line in the log says what it was and where the call stands, once for each place:

```
my-beasts: Creatures.spawn: there is no creature "my-beasts:bone_wulf". Did you mean "my-beasts:bone_wolf"? Called in lua/beasts.lua, line 4.
```

You can hand over any soldier without looking first. For an ordinary man or a dead creature you get false or nil, without a line in the log.

## Calls for creatures on the field

| Call | Gives or does |
| --- | --- |
| `Creatures.of(s)` | The creature's id, or nil for a man |
| `Creatures.kind(id)` | Its keys with every default filled in, such as `kind.body.health` |
| `Creatures.list(id, side)` | All that live now. Both may be nil |
| `Creatures.near(x, y, radius, side, fn)` | Calls `fn(soldier, distance)` for everybody alive in the circle, men and creatures. `side` may be nil. It stops when `fn` returns true |
| `Creatures.edge(s, x, y)` | The nearest point of its body and the distance to it, 0 inside |
| `Creatures.side_of(s, thing)` | `"front"`, `"flank"` or `"rear"`: where something with `x` and `y` lies, or where a wound came from |
| `Creatures.member(s, i)` | Where the i-th of several bodies is |
| `Creatures.socket(s, name)` | Where a part or a [socket](posing.md#parts-of-the-body-itself) of its body is now: `x`, `y`, the direction it points in and its height |
| `Creatures.watched(s)` | Whether an enemy who can see it looks its way |
| `Creatures.portrait(id, look, w, h)` | A picture of its head. Don't call it while a battle is drawn |
| `Creatures.order(s, x, y)` | Sends it somewhere, like a player's click. For a rider it steers his mount |
| `Creatures.post(s, x, y, leash)` | Gives it a post, and how far from there it goes for a foe. `post(s, other, leash)` keeps it near somebody. `post(s)` ends it |
| `Creatures.pack(list, leader)` | Makes a pack |
| `Creatures.leader(s)` | The leader of its pack, or nil |
| `Creatures.mood(s, name, seconds)` | Makes it look `"calm"`, `"alert"`, `"angry"`, `"afraid"` or `"asleep"` for a while |
| `Creatures.freeze(s, seconds, tint)` | It stands still as it is. With `tint` it turns blue |
| `Creatures.down(s)` | It lies wounded, as with [`downed`](rules.md#body), though its kind has no such key. Whoever holds or rides it lets go. Bullets do nothing to it now, a blast or fire kills it |
| `Creatures.up(s, health)` | One that lies wounded gets up within two seconds and has that health then, a fifth if unset. It is up at once if something else gives it more than 10 health |
| `Creatures.act(s, move, x, y, foe, opts)` | Starts a move. False if it can't now. With `{ go = true }` as `opts` it walks into reach first. `burrow` then goes on under the ground to `x, y`, or to the foe |
| `Creatures.busy(s)` | The id of the move it is doing, or false |
| `Creatures.stop(s)` | Breaks a move off, if it can be broken off now |
| `Creatures.change(s, to, opts)` | Changes it into a form or another creature. `opts.at_once` skips the move |
| `Creatures.link(a, b, type, opts)` | `a` has `b`: `"held"`, `"pin"`, `"inside"`, `"ride"`, `"cling"` (`b` hangs on `a`), `"lead"` (`b` is pulled along, never more than `opts.length` pixels away, 60 if unset) or [`"tow"`](#pulling-a-wagon). False if it can't be |
| `Creatures.unlink(a, b, type)` | Ends it. Without `type`, all there is between the two |
| `Creatures.linked(s, type)` | Everybody it has such a link with, one after the other |
| `Creatures.corpses(x, y, radius)` | What there is to eat: `x`, `y`, `meat`, `of` (`"man"` or a creature's id), `look`, and `eat(share)`. `look` is the `modularVariant` of a dead man, if a mod gave him one |
| `Creatures.holes(x, y, radius)` | The holes that `surface` left: `x`, `y`, `side`, and `close()` |
| `Creatures.fright(x, y, radius, amount, side)` | Takes morale from the men in the circle |

### Keeping one from dying

`Creatures.down` may be called while a wound is worked out. Give back 0 then, so that nothing is taken from it:

```lua
-- lua/beasts.lua
QM.Damage.on(function(s, amount, source)
  if s.name ~= "Old Grey" or not s.creature or source.sure then return end
  if s.health > 10 and s.health - amount <= 10 and Creatures.down(s) then return 0 end
end, "my-beasts")
```

### Pulling a wagon

`Creatures.link(a, b, "tow", opts)` hangs `b` behind `a`. `a` is a creature, `b` a creature or a vehicle:

```lua
-- lua/beasts.lua
Creatures.link(ox, cart, "tow", { socket = "back", length = 70, rope = { width = 3, color = "3a2c1c" } })
```

The middle of `b` stays `length` pixels (60 if unset, 1000 at most) from the [socket](posing.md#parts-of-the-body-itself) of `a`, with its front to it, like a trailer. Without `socket` it hangs at the hind end. `rope` draws a line between the two. `b` is put there at once. It doesn't walk or drive by itself as long as it is in tow, but its guns fire. One in tow can pull the next.

It ends when one of them dies, when `b` is seized or swallowed, when `a` goes under the ground, or when `a` flies up and `b` doesn't. A leap takes `b` along. `b` stays inside the map, and stays behind if `a` leaves it. You can end it with `Creatures.unlink`, and `unlinked` tells of every end. It isn't possible with a man, or with a creature that is `rooted`.

## Events

```lua
-- lua/beasts.lua
Creatures.on("died", function(s, killer, how)
  if killer and Creatures.of(s) == "my-beasts:bone_wolf" then
    print(s.name .. " was brought down by " .. tostring(killer.name))
  end
end, "my-beasts")
```

`print` writes into the game's log, `Mods/qm/log/latest.log`, on a line marked `[G]`. The game writes hundreds of those itself, so search for your own words.

Most events come at the end of the frame, and their handlers may kill, spawn and explode. `spawned`, `woke`, `arrived` and `leader_lost` come while the game goes through its lists. In a handler for those, use `QM.Events.after` to do such things a moment later. In `died` the soldier is already a plain dead man, but `Creatures.of` still knows what he was.

| Event | Arguments after the soldier `s` | When |
| --- | --- | --- |
| `spawned` | | It is there, also after a change of body |
| `woke` | foe | It found a foe and had none before |
| `hurt` | amount, source, side | A wound |
| `burning` | | It caught fire |
| `part_lost`, `part_back` | id | A part of `body.parts` is gone, or has grown back |
| `died` | killer, how, corpse | |
| `left` | | It left the map alive |
| `arrived` | x, y | It is where it was ordered to |
| `leader_lost` | old leader's id, new leader | `s` is a list here, the pack |
| `move_start` | move | |
| `warning` | move, x, y | A move with a mark on the ground begins to warn |
| `move_contact` | move, victims, x, y | A blow landed. The list may be empty |
| `move_end` | move, how | |
| `fed` | what it ate, the body | `"man"` or a creature's id. The body is its entry of `Creatures.corpses`, and nil for somebody it had swallowed |
| `changed` | new id, old id | |
| `linked` | other, type | `s` holds or carries the other |
| `unlinked` | other, type, why | |
| `taken` | holder | `s` was carried off the map |

## A move of your own

```lua
-- lua/beasts.lua
Creatures.register_move("shockwave", {
  verb = "slam",
  phases = { warn = 0.5, act = 0.15, recover = 0.6 },
  keys = {
    wide   = { 80, 10, 400, "Pixels round it" },
    strong = { 60, 0, 300, "Pixels it throws them" },
  },
  contact = function(s, m, k)
    local M, victims = Creatures.Moves, {}
    local list, n = M.gather(s, s.x, s.y, k.wide)
    for i = 1, n do victims[i] = list[i] end
    for _, v in ipairs(victims) do
      M.hit(s, v, k, m)
      M.push(v, v.x - s.x, v.y - s.y, k.strong)
    end
    return victims
  end,
})
```

Any creature can use it now, with your keys and all the common ones:

```lua
moves = { "strike", { "shockwave", strong = 90, damage = { 5, 10 }, use = { foes = 2, every = 10, range = { 0, 60 } } } }
```

Call `register_move` as your file is loaded, outside any event, so that the move is known before the creatures are read. The workshop can't run your code, but its `--check` finds the name if you write it into the call in quotes. If one of the move's functions fails, the log says which one, and the battle goes on.

| Field | Is |
| --- | --- |
| `verb` | The set of poses it shows, or a function `(s, m, k)` that returns it. Without one the creature walks on in the picture |
| `phases` | Seconds for `warn`, `act` and `recover`. A number is the default, which a creature can change with the key of that name. A function `(s, m, k)` always decides. What is missing comes from the times of the poses |
| `keys` | Its own keys: default, least, most and a description. `"flag"` in place of the least makes it true or false |
| `start(s, m, k)` | Return `false` if it can't begin now |
| `step(s, m, dt, k)` | Each frame, in every phase (`m.phase`). Return `"next"` to end the phase, `"missed"` or `"broken"` to end the move |
| `contact(s, m, k)` | Once, when it lands, at the end of the frame. Return the list of those who were hit |
| `finish(s, m, how, k)` | When it is over, however it ended |
| `from(c)` | Whether it can begin in this state. Unset: on the ground, hovering or in the air |
| `turns` | `false`: it doesn't turn to its foe first |
| `blow` | `true`: it ends as `"missed"` if nobody was hit |
| `open` | `true`: an order may end it while it acts |
| `walks` | `true`: the brain goes on steering meanwhile |
| `steady`, `timid` | `true`: no wound breaks it off, or any wound does |

`k` has the move's keys with every default. `m` is the move that is running. It is saved in the middle of a battle, so keep only plain values in it.

These helpers of `Creatures.Moves` do what the built-in moves do:

| Helper | Does |
| --- | --- |
| `gather(s, x, y, radius, friends)` | The enemies of `s` in a circle, measured to the edge of their bodies: a list and how many. The next call uses the same list again, so copy it before you hurt anybody |
| `hit(s, victim, k, m)` | Everything the common keys in `k` say: damage, push, bleed, fire and so on |
| `push(victim, dx, dy, pixels)` | Throws him in a direction |
| `give(victim, gives)` | What `gives` says |
| `foe(s, m)` | Whom the move is meant for, or nil if he is gone |
| `gap(a, b)` | Pixels between the edges of two bodies |

## Changing creatures of other mods

`Creatures.tune` changes the rules of creatures that are already there, for all of a mod or one of them, also in the middle of a battle:

```lua
-- lua/beasts.lua
Creatures.tune("my-beasts:*", { body = { health = { times = 1.5 } } }, "my-beasts")
Creatures.tune("my-beasts:bone_wolf", {
  body = { speed = { add = 10 } },
  moves = { strike = { damage = { times = 0.8 } } },
}, "my-beasts")
```

The first argument is an id, all of a mod with `*`, or a function `(id, kind)` that returns true. A value replaces the old one, and `{ times = 1.5 }` or `{ add = 10 }` works on it. On a range such as `{ 15, 40 }` they work on both numbers. Moves are reached by their ids. A move the creature hasn't got is new if you say its `type`: `moves = { spring = { type = "leap", far = 200 } }`. What a move takes from the body, such as the reach of a blow, follows a change of the body unless the move has a number of its own. To end a change, call it again with the same first argument and owner, and `nil` for the keys. A function counts as the same only if it is the very same one, so write it once outside your events: a new one at each `battle_start` adds its change to the earlier ones.

Creatures that are on the field keep their share of health. The picture can't be tuned: with `size` or `parts` in the table, nothing is changed and the call gives false.

`Creatures.rule(which, rule, owner)` changes what a brain decides. `which` is an id, `"example-mod:*"`, a list of them or a function `(s)`:

```lua
-- lua/beasts.lua
Creatures.rule("my-beasts:field_mice", {
  -- They leave alone whoever is far to the right.
  target = function(mouse, foe, score)
    if foe.x > 11000 then return 0 end
  end,
}, "my-beasts")
```

| Field | Returns |
| --- | --- |
| `target(s, foe, score)` | Another score for this foe. 0: never. It is asked about every foe in sight that the creature wants at all |
| `move(s, id, foe)` | `false` if it shouldn't do that move now |
| `order(s, order)` | `false` if it shouldn't take that order |
| `think(s, c)` | `true` if the brain should leave the rest alone |

## Reading the files again

`Creatures.reload(pack)` reads the creatures of a pack again while the game runs, with their plans, poses and pictures. Without `pack` it reads all packs. Call it in an event or from a key, not while something is drawn. It takes a moment, a tenth of a second or two for a dozen creatures.

```lua
-- lua/beasts.lua
QM.Input.registerAction({
  id = "my_beasts_reload", name = "Read My Beasts Again", tab = "My beasts", default = "ctrl+r",
  on_trigger = function()
    for _, text in ipairs(Creatures.reload("my-beasts")) do print(text) end
  end,
})
```

It returns a list of texts that say what is wrong, empty if nothing is. The same lines go into the log. For a pack that isn't in the game it gives false.

- Creatures on the field get their new numbers, body, pictures and moves, and keep their share of health. What `Creatures.tune` changed still applies.
- If a file can't be read, the creature stays as it was.
- A creature whose folder is gone stays until the last living one has left the field.
- A creature from `Creatures.define` keeps its table and gets the new plan and pictures.
- `rules.lua` runs again. Code that `qm.toml` loads does not.

The game finds changed files only if it runs the pack from its folder, as on the launcher's Workspace side. With the option **Test Panel** switched on, it looks for them by itself, and reads only the creatures whose files changed. See [Try it without restarting](first-creature.md#8-try-it-without-restarting).

## Who is whose enemy

Two creatures are enemies if they are on different sides. All brains and moves ask one function for this, `Creatures.hostile(a, b)`, and you can put your own in its place:

```lua
-- lua/beasts.lua
local usual = Creatures.hostile
-- Wolves and mice fight each other, whichever side they are on.
function Creatures.hostile(a, b)
  local x, y = Creatures.of(a), Creatures.of(b)
  if x == "my-beasts:bone_wolf" and y == "my-beasts:field_mice" or x == "my-beasts:field_mice" and y == "my-beasts:bone_wolf" then return true end
  return usual(a, b)
end
```

This decides whom creatures attack. The game's own soldiers only know the sides `axis` and `allied`, and shoot accordingly.
