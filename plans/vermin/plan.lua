-- Vermin: small and low, four short legs, a long tail; it comes in numbers. A rat, a lizard, a beetle-like thing.
-- At its own size its body is half as wide as a man, so it has few parts and strong shapes: a leg is one piece, and there is no jaw.
--
-- What a creature may want to change:
--   chest, head      size, long and wide: a round one, a flat one
--   tail             links, or tail = false
--   leg1, leg2       wide; a longer leg needs other places for its feet in the poses
--   color            bright against the ground. Dark colours turn into a spot at this size
--
-- Everything but the legs has one height (h): of a big body what lies below 14 pixels is drawn under the men who stand beside it.
return {
  size = 36,
  parts = {
    chest = { box = { 12, 18 }, shape = "blob", color = "shell", order = 20, h = 5 },
    head  = { on = "chest", at = { 0, 7 }, box = { 9, 11 }, shape = "head", color = "skin", order = 22, h = 5 },
    leg1  = { pair = true, on = "chest", at = { 4, 5 }, turn = 65, box = { 5, 9 }, shape = "limb", color = "skin", order = 10, h = 1 },
    leg2  = { pair = true, on = "chest", at = { 4, -5 }, turn = 105, box = { 5.5, 9.5 }, shape = "limb", color = "skin", order = 10, h = 1 },
    tail  = { on = "chest", at = { 0, -7 }, turn = 180, links = 5, taper = 0.5, box = { 4, 5 }, shape = "link", color = "skin", order = 15, h = 5 },
  },
  limbs = { leg1 = { "leg1" }, leg2 = { "leg2" } },
  sockets = { mouth = { on = "head", at = { 0, 8 } }, back = { on = "chest", at = { 0, 0 } } },
  attacks = { "bite" },
  roles = { shell = "a08a63", skin = "c9a98a", claw = "e0c0a8" },
}
