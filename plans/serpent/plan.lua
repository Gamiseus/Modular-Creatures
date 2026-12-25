-- A head and a long row of links behind it: snakes, eels, worms, centipedes without their legs.
-- Numbers are map pixels, seen from above and facing down. The row hangs on the head, and the head lies as far ahead of the
-- middle as makes the body turn about its own middle.
--
-- What a creature may want to change:
--   chest    `box` for a thick or a thin body, `taper` for how fast it gets thin. More `links` make it longer: the coils close
--            tighter then, and `head = { at = { 0, 42 } }` wants 2 more for each link
--   head     size, horns, a hood hung on it
--   tailtip  a sting or a rattle, or false
return {
  size = 100,
  parts = {
    head    = { at = { 0, 42 }, box = { 16, 19 }, shape = "head", order = 30, h = 6 },
    jaw     = { on = "head", at = { 0, 9 }, box = { 10, 11 }, shape = "jaw", order = 29, h = 5 },
    chest   = { on = "head", at = { 0, -2 }, turn = 180, links = 16, taper = 0.35, box = { 14, 14 }, shape = "link", order = 20, h = 4, core = true, under = true },
    tailtip = { on = "chest", at = "end", box = { 5, 16 }, shape = "spike", order = 19, h = 3 },
  },
  sockets = {
    mouth = { on = "head", at = { 0, 15 } },
    back  = { on = "chest5", at = { 0, 0 } },
    grip  = { on = "chest4", at = { 0, 0 } },
    sting = { on = "tailtip", at = "end" },
  },
  attacks = { "bite", "bite", "lash", "bite", "lash2" },
  roles = { shell = "3f6e68", skin = "b98d6a", claw = "d9cba4" },
}
