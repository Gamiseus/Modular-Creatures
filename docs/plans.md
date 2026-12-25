# The nine plans

A plan is a body with all its poses. A creature names one, changes what it likes and leaves the rest:

```lua
-- creatures/meadow_adder/creature.lua
return {
  name = "Meadow adder", plan = "serpent", size = 60,
  parts = { jaw = false, tailtip = { box = { 4, 22 } } },
  roles = { shell = "6d6a4a", skin = "a89a70" },
}
```

| Plan | For |
| --- | --- |
| [runner](#runner) | Fast hunters on two legs with blades for arms |
| [beast](#beast) | Heavy animals on four legs: bulls, boars, wolves |
| [upright](#upright) | Brutes that walk like a man: apes, ogres |
| [vermin](#vermin) | Small things that come in numbers: rats, lizards, beetles |
| [crawler](#crawler) | Six or eight legs: ants, beetles, spiders |
| [serpent](#serpent) | A head and a long row of links: snakes, eels, worms |
| [flyer](#flyer) | Two wings: birds, bats, small dragons |
| [floater](#floater) | A round body that hovers: jellyfish, gas bags |
| [rooted](#rooted) | What never leaves its place: plants, nests |

`size` is the length from nose to tail in pixels of the game. A soldier is about 20 wide and 36 long with his rifle. If you give another size, everything is scaled, the steps as well.

Each picture shows the plan beside a soldier, then some of its sets with the seconds of each frame. How to read the tables:

- A part's box is its width and length in pixels. "Both sides" means that there is a left and a right one, such as `armL` and `armR`. Write `arm` for both.
- Limbs are rows of parts that can reach for a place. Sockets are named places on the body, where shots leave it or riders sit.
- Colours are those of the plain shapes. A creature changes them under `roles`.
- The number behind a set is how many frames it has. [Posing](posing.md) explains sets and frames.

## runner

It holds its body level, the head low in front and the tail behind for balance. The arms end in blades, and it slashes with one or stabs with both.

![The plan runner: standing, walking, slashing and falling dead](images/plan-runner.png)

<!-- plan runner -->
Size 80. 25 parts are drawn.

| Part | Hangs on | Box | Shape | |
| --- | --- | --- | --- | --- |
| `chest` |  | 16 x 21 | plate |  |
| `arm` | `chest` | 6 x 13 | limb | both sides |
| `forearm` | `arm` | 5 x 15 | limb | both sides |
| `blade` | `forearm` | 7 x 25 | blade | both sides |
| `hips` | `chest` | 13 x 16 | plate |  |
| `thigh` | `hips` | 9 x 20 | limb | both sides |
| `shin` | `thigh` | 6 x 18 | limb | both sides |
| `foot` | `shin` | 9 x 12 | claw | both sides |
| `neck` | `chest` | 8 x 10 | link |  |
| `head` | `neck` | 12 x 16 | head |  |
| `jaw` | `head` | 7 x 9 | jaw |  |
| `tail` | `hips` | 8 x 12 | link | 8 links |

| | |
| --- | --- |
| Limbs | `arm` (`arm`, `forearm`), `leg` (`thigh`, `shin`, `foot`) |
| Sockets | `back`, `grip`, `mouth` |
| Colours | `claw` (d9cba4), `shell` (5f6e48), `skin` (9c8a5e) |
| Sets that loop | `alert` 2, `carry` 2, `cower` 2, `eat` 3, `idle` 3, `run` 4, `sleep` 2, `stun` 2, `walk` 4 |
| Sets that play once | `bite` 3, `dead` 3, `down` 2, `grab` 3, `hurt` 2, `leap` 5, `roar` 5, `slash` 4, `stab` 4, `strike` 4 |
| Blows, in turn | `slash`, `slash2`, `stab`, `bite` |
<!-- /plan runner -->

What creatures often change:

- `blade`: longer or shorter, or a hand instead, `blade = { art = "hand", box = { 9, 10 }, shape = "hand" }`
- `tail`: `links` and `taper`, for a stump or a whip
- `head` and `jaw`: their size, and horns or a crest hung on the head
- `thigh`, `shin`, `foot`: wider for a heavy one

## beast

A broad chest, broad hips and horns. It gores, bites and stamps, and it scrapes the ground before a charge. At its own size it is as wide as three men. For a wolf or a boar, make it smaller and its legs thinner.

![The plan beast: standing, walking, goring and falling dead](images/plan-beast.png)

<!-- plan beast -->
Size 96. 23 parts are drawn.

| Part | Hangs on | Box | Shape | |
| --- | --- | --- | --- | --- |
| `chest` |  | 36 x 36 | plate |  |
| `thigh1` | `chest` | 15 x 25 | limb | both sides |
| `shin1` | `thigh1` | 12 x 21 | limb | both sides |
| `foot1` | `shin1` | 14 x 13 | claw | both sides |
| `hips` | `chest` | 30 x 30 | plate |  |
| `thigh2` | `hips` | 16 x 27 | limb | both sides |
| `shin2` | `thigh2` | 12 x 21 | limb | both sides |
| `foot2` | `shin2` | 14 x 13 | claw | both sides |
| `neck` | `chest` | 21 x 17 | link |  |
| `head` | `neck` | 20 x 26 | head |  |
| `horn` | `head` | 7 x 24 | spike | both sides |
| `jaw` | `head` | 12 x 12 | jaw |  |
| `tail` | `hips` | 9 x 12 | link | 4 links |

| | |
| --- | --- |
| Limbs | `leg1` (`thigh1`, `shin1`, `foot1`), `leg2` (`thigh2`, `shin2`, `foot2`) |
| Sockets | `back`, `mouth` |
| Colours | `claw` (dccfae), `shell` (6e5847), `skin` (8c725a) |
| Sets that loop | `alert` 2, `charge` 4, `cower` 2, `eat` 3, `idle` 3, `paw` 3, `run` 4, `sleep` 2, `stun` 2, `walk` 4 |
| Sets that play once | `bite` 3, `brace` 3, `dead` 3, `down` 2, `gore` 5, `hurt` 2, `leap` 5, `roar` 5, `stamp` 4, `strike` 5 |
| Blows, in turn | `gore`, `bite`, `stamp` |
<!-- /plan beast -->

What creatures often change:

- `horn`: `turn` and `long`, or `false` for none
- `head` and `neck`: size and length, for a bull or a long-necked grazer
- `chest` and `hips`: `wide`, for a lean animal or a barrel
- `tail`: `links` and `taper`

`leg1` is the front pair, `leg2` the hind pair.

## upright

Seen from above it is a pair of broad shoulders with a head in front of them. The legs only show in a stride and when it lies. It slams with both fists, slashes, grabs, throws and carries.

![The plan upright: standing, walking, slashing and falling dead](images/plan-upright.png)

<!-- plan upright -->
Size 46. 18 parts are drawn.

| Part | Hangs on | Box | Shape | |
| --- | --- | --- | --- | --- |
| `chest` |  | 40 x 25 | plate |  |
| `arm` | `chest` | 14 x 23 | limb | both sides |
| `hips` | `chest` | 28 x 18 | plate |  |
| `thigh` | `hips` | 14 x 20 | limb | both sides |
| `shin` | `thigh` | 12 x 17 | limb | both sides |
| `foot` | `shin` | 13 x 14 | hand | both sides |
| `forearm` | `arm` | 13 x 22 | limb | both sides |
| `hand` | `forearm` | 14 x 14 | hand | both sides |
| `head` | `chest` | 16 x 19 | head |  |
| `jaw` | `head` | 11 x 9 | jaw |  |
| `shoulder` | `chest` | 18 x 17 | plate | both sides |

| | |
| --- | --- |
| Limbs | `arm` (`arm`, `forearm`, `hand`), `leg` (`thigh`, `shin`, `foot`) |
| Sockets | `back`, `grip`, `mouth` |
| Colours | `claw` (d8cdb0), `shell` (5d6266), `skin` (8f7a66) |
| Sets that loop | `alert` 2, `carry` 2, `charge` 4, `cower` 2, `eat` 3, `idle` 3, `run` 4, `sleep` 2, `stun` 2, `walk` 4 |
| Sets that play once | `bite` 3, `brace` 3, `dead` 3, `down` 2, `grab` 4, `hurt` 2, `leap` 5, `roar` 5, `slam` 5, `slash` 4, `strike` 4, `throw` 5 |
| Blows, in turn | `slam`, `slash`, `slash2` |
<!-- /plan upright -->

What creatures often change:

- `arm` and `forearm`: `long` and `wide`, for an ape's reach
- `hand`: its size, or a club in it
- `shoulder`: a pad or a hump, or `false` for a slim one
- `armR = { size = 1.25 }`: one arm larger than the other

## vermin

A small, low body on four short legs. There are few parts, because more would not be seen at this size: a leg is one piece, and there is no jaw. Dark colours turn into a spot, so choose bright ones.

![The plan vermin: standing, walking, biting and falling dead](images/plan-vermin.png)

<!-- plan vermin -->
Size 36. 11 parts are drawn.

| Part | Hangs on | Box | Shape | |
| --- | --- | --- | --- | --- |
| `chest` |  | 12 x 18 | blob |  |
| `head` | `chest` | 9 x 11 | head |  |
| `leg1` | `chest` | 5 x 9 | limb | both sides |
| `leg2` | `chest` | 5.5 x 9.5 | limb | both sides |
| `tail` | `chest` | 4 x 5 | link | 5 links |

| | |
| --- | --- |
| Limbs | `leg1` (`leg1`), `leg2` (`leg2`) |
| Sockets | `back`, `mouth` |
| Colours | `claw` (e0c0a8), `shell` (a08a63), `skin` (c9a98a) |
| Sets that loop | `cower` 2, `eat` 2, `idle` 3, `run` 4, `sleep` 2, `stun` 2, `walk` 4 |
| Sets that play once | `birth` 3, `bite` 3, `dead` 3, `down` 2, `hurt` 2, `leap` 5, `roar` 4, `strike` 3 |
| Blows, in turn | `bite` |
<!-- /plan vermin -->

What creatures often change:

- `chest` and `head`: size, `long` and `wide`
- `tail`: `links`, or `false`

Longer legs need other places for the feet in the poses.

## crawler

A front part and a hind part, mandibles, feelers and six legs. Three legs always stand while the other three swing.

![The plan crawler: standing, walking, biting and falling dead](images/plan-crawler.png)

<!-- plan crawler -->
Size 60. 19 parts are drawn.

| Part | Hangs on | Box | Shape | |
| --- | --- | --- | --- | --- |
| `chest` |  | 18 x 22 | plate |  |
| `head` | `chest` | 14 x 13 | head |  |
| `feeler` | `head` | 2.5 x 21 | spike | both sides |
| `hips` | `chest` | 23 x 33 | limb |  |
| `mandible` | `head` | 5 x 13 | blade | both sides |
| `thigh1` | `chest` | 5.5 x 19 | limb | both sides |
| `shin1` | `thigh1` | 4 x 22 | spike | both sides |
| `thigh2` | `chest` | 5.5 x 19 | limb | both sides |
| `shin2` | `thigh2` | 4 x 22 | spike | both sides |
| `thigh3` | `chest` | 5.5 x 20 | limb | both sides |
| `shin3` | `thigh3` | 4 x 24 | spike | both sides |
| `thigh4` | `chest` | 5.5 x 24 | limb | both sides, hidden |
| `shin4` | `thigh4` | 4 x 32 | spike | both sides, hidden |

| | |
| --- | --- |
| Limbs | `leg1` (`thigh1`, `shin1`), `leg2` (`thigh2`, `shin2`), `leg3` (`thigh3`, `shin3`), `leg4` (`thigh4`, `shin4`) |
| Sockets | `back`, `birth`, `mouth` |
| Colours | `claw` (d8c08c), `shell` (7a4632), `skin` (a8754c) |
| Sets that loop | `carry` 2, `charge` 4, `cower` 2, `down` 2, `eat` 4, `idle` 3, `paw` 2, `roar` 2, `run` 4, `sleep` 2, `walk` 4 |
| Sets that play once | `birth` 5, `bite` 4, `brace` 5, `dead` 3, `gore` 3, `grab` 4, `hurt` 2, `leap` 5, `rise` 5, `sink` 5, `spit` 4, `stab` 4, `strike` 4 |
| Blows, in turn | `bite`, `stab`, `stab2` |
<!-- /plan crawler -->

What creatures often change:

- `hips`: its `box`, for a thin waist or a fat belly
- `mandible` and `feeler`: their size, or `false`
- `thigh1` to `shin3`: `long`

The fourth pair of legs is there and walks along, but it is hidden. For a spider, show it:

```lua
parts = { thigh4 = { hide = false }, shin4 = { hide = false } }
```

## serpent

The head comes first, and the row of links called `chest` hangs on it. It coils up when it stands and winds along in a wave when it moves.

![The plan serpent: coiled, crawling, biting and dead](images/plan-serpent.png)

<!-- plan serpent -->
Size 100. 19 parts are drawn.

| Part | Hangs on | Box | Shape | |
| --- | --- | --- | --- | --- |
| `head` |  | 16 x 19 | head |  |
| `chest` | `head` | 14 x 14 | link | 16 links |
| `jaw` | `head` | 10 x 11 | jaw |  |
| `tailtip` | `chest` | 5 x 16 | spike |  |

| | |
| --- | --- |
| Limbs | none |
| Sockets | `back`, `grip`, `mouth`, `sting` |
| Colours | `claw` (d9cba4), `shell` (3f6e68), `skin` (b98d6a) |
| Sets that loop | `carry` 2, `cower` 2, `down` 2, `eat` 4, `idle` 3, `roar` 2, `run` 4, `sleep` 2, `walk` 4 |
| Sets that play once | `bite` 4, `dead` 3, `grab` 4, `hurt` 2, `lash` 4, `rise` 5, `sink` 5, `spit` 4, `strike` 4 |
| Blows, in turn | `bite`, `bite`, `lash`, `bite`, `lash2` |
<!-- /plan serpent -->

What creatures often change:

- `chest`: `links` for its length, `box` for its thickness, `taper` for how fast it gets thin
- `tailtip`: a sting or a rattle, or `false`
- `head`: its size, a hood or horns hung on it

If you give it more links, move the head ahead by 2 for each link over 16, so that it still turns about its middle: `head = { at = { 0, 50 } }` for 20 links.

A long body lies along its heading in the rules. With `chain = true` in `body` it lies along the way its head went.

## flyer

The wings are spread at rest, and the poses on the ground fold them over the back. With this plan a creature takes off for long ways and lands to strike, unless `flies` in its `body` says otherwise.

![The plan flyer: on the ground, walking, biting and dead](images/plan-flyer.png)

<!-- plan flyer -->
Size 68. 18 parts are drawn.

| Part | Hangs on | Box | Shape | |
| --- | --- | --- | --- | --- |
| `chest` |  | 16 x 27 | plate |  |
| `tail` | `chest` | 8 x 11 | link | 3 links |
| `fan` | `tail` | 15 x 18 | claw |  |
| `thigh` | `chest` | 6 x 14 | limb | both sides |
| `shin` | `thigh` | 4 x 13 | limb | both sides |
| `foot` | `shin` | 9 x 11 | claw | both sides |
| `neck` | `chest` | 8 x 10 | link |  |
| `head` | `neck` | 12 x 14 | head |  |
| `jaw` | `head` | 6 x 11 | spike |  |
| `wing` | `chest` | 24 x 32 | wing | both sides |
| `wingtip` | `wing` | 22 x 36 | wing | both sides |

| | |
| --- | --- |
| Limbs | `leg` (`thigh`, `shin`, `foot`) |
| Sockets | `back`, `grip`, `mouth` |
| Colours | `claw` (d3b465), `shell` (4a4f73), `skin` (77698f) |
| Sets that loop | `carry` 2, `cower` 2, `down` 2, `eat` 3, `fly` 4, `hover` 4, `idle` 3, `roar` 2, `run` 4, `sleep` 2, `walk` 4 |
| Sets that play once | `bite` 4, `dead` 3, `dead_fall` 5, `dive` 5, `grab` 4, `hurt` 2, `leap` 5, `slash` 4, `strike` 4 |
| Blows, in turn | `bite`, `slash`, `bite`, `slash2` |
<!-- /plan flyer -->

What creatures often change:

- `wing` and `wingtip`: `long` for the span, `wide` for the depth. Both bend, so a painted wing keeps its outline
- `jaw`: a beak as it is, or a jaw with `jaw = { shape = "jaw", box = { 8, 9 } }`
- `tail` and `fan`: more links for a thin tail, `fan = false` for one without feathers

## floater

A round body with a light in it and six tendrils. It hovers over wire, mud and mines. The light glows and fades in the poses, and shows best at night.

![The plan floater: hovering, moving, lashing out and dead](images/plan-floater.png)

<!-- plan floater -->
Size 60. 40 parts are drawn.

| Part | Hangs on | Box | Shape | |
| --- | --- | --- | --- | --- |
| `chest` |  | 37 x 37 | blob |  |
| `light` | `chest` | 15 x 15 | blob |  |
| `tendril1` | `chest` | 7 x 12 | link | both sides, 7 links |
| `tendril2` | `chest` | 6.5 x 11 | link | both sides, 6 links |
| `tendril3` | `chest` | 6.5 x 11 | link | both sides, 6 links |

| | |
| --- | --- |
| Limbs | none |
| Sockets | `birth`, `grip`, `mouth` |
| Colours | `cord` (8a6a96), `light` (f2d678), `shell` (7d5a86), `skin` (a886ad) |
| Sets that loop | `carry` 2, `cower` 2, `down` 2, `eat` 3, `fly` 4, `hover` 4, `idle` 4, `roar` 2, `run` 4, `sleep` 2, `walk` 4 |
| Sets that play once | `birth` 5, `burst` 5, `dead` 3, `dead_burst` 3, `dead_fall` 4, `grab` 4, `hurt` 2, `lash` 4, `sting` 4, `strike` 4, `sweep` 5 |
| Blows, in turn | `lash`, `sting`, `lash2`, `sweep` |
<!-- /plan floater -->

What creatures often change:

- `chest`: `alpha = 1` for a body you can't see through
- `light`: its colour, or `false`
- `tendril1` to `tendril3`: `links` for their length, `box` for their thickness

For a body without a front, which never turns, let its blows go all round it:

```lua
facing = "none", attacks = { "sweep" }
```

## rooted

A mound with roots, and on it a head with a maw between six petals. The body never turns, but the head follows the foe, and the petals and tendrils go with it. There is no `walk`.

![The plan rooted: standing, striking and dead](images/plan-rooted.png)

<!-- plan rooted -->
Size 96. 49 parts are drawn.

| Part | Hangs on | Box | Shape | |
| --- | --- | --- | --- | --- |
| `chest` |  | 42 x 40 | blob |  |
| `head` | `chest` | 27 x 27 | blob |  |
| `maw` | `head` | 15 x 15 | blob |  |
| `petal1` | `head` | 13 x 22 | blade | both sides |
| `petal2` | `head` | 13 x 22 | blade | both sides |
| `petal3` | `head` | 13 x 22 | blade | both sides |
| `root1` | `chest` | 10 x 16 | limb | both sides, 4 links |
| `root2` | `chest` | 10 x 16 | limb | both sides, 4 links |
| `root3` | `chest` | 10 x 16 | limb | both sides, 4 links |
| `tendril` | `head` | 7 x 12 | link | both sides, 8 links |

| | |
| --- | --- |
| Limbs | none |
| Sockets | `birth`, `grip`, `mouth` |
| Colours | `claw` (d9cba4), `maw` (3a1520), `petal` (a2485a), `root` (6b5a3c), `shell` (5c5a3a), `skin` (6f7d3f) |
| Sets that loop | `carry` 2, `cower` 2, `down` 2, `eat` 4, `idle` 4, `roar` 2, `sleep` 2 |
| Sets that play once | `birth` 5, `bite` 4, `burst` 5, `dead` 3, `dead_burst` 3, `grab` 4, `hurt` 2, `lash` 4, `spit` 4, `strike` 4 |
| Blows, in turn | `lash`, `bite`, `lash2` |
<!-- /plan rooted -->

What creatures often change:

- `petal1` to `petal3`: their box and shape, or `false` for a nest without a mouth
- `tendril`: `links` and `long` for its reach, or `false`
- `chest` and the roots: larger for a nest
- A second head: `head2 = { on = "chest", at = { 14, -8 }, box = { 16, 16 }, shape = "blob", order = 20, h = 14 }`

## A plan of your own

In the workshop, press **New** and then **A plan**. You can start from nothing or from another plan. The files go into your pack, under `plans/`:

```lua
-- plans/three_legs/plan.lua
return {
  size = 40,
  parts = {
    body = { box = { 22, 24 }, shape = "blob", h = 8 },
    leg  = { pair = true, on = "body", at = { 8, 6 }, turn = 60, box = { 6, 16 }, shape = "limb", order = 10, h = 3 },
    prop = { on = "body", at = { 0, -10 }, turn = 180, box = { 7, 18 }, shape = "limb", order = 10, h = 3 },
  },
  limbs = { leg = { "leg" }, prop = { "prop" } },
}
```

```lua
-- plans/three_legs/poses.lua
return {
  walk = { step = 6,
    { legL = { to = { 16, 18 } }, legR = { to = { 16, 12 } }, prop = { to = { 0, -20 } } },
    { legL = { to = { 16, 12 } }, legR = { to = { 16, 18 } }, prop = { to = { 0, -26 } } },
  },
  strike = { hit = 2, times = { 0.2, 0.1, 0.2 }, { body = { y = -4 } }, { body = { y = 8 } }, { body = { y = 3 } } },
  dead = { times = 0.15, { body = 20 }, { body = { turn = 40, h = 3 }, leg = 30 } },
}
```

A creature then says `plan = "three_legs"`. A plan of another pack is named with the pack's id, `plan = "example-mod:three_legs"`. [Posing](posing.md#parts-of-the-body-itself) lists what a part and a plan can say.
