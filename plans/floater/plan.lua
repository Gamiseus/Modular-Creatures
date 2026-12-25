-- A round body that hangs in the air, a light inside it, six tendrils under it: jellyfish, gas bags, eyes with arms.
-- Numbers are map pixels, seen from above and facing down.
--
-- What a creature may want to change:
--   chest      its box, `alpha` (1 for a body one can't see through), a shell or an eye hung on it
--   light      its colour, or false. The poses make it glow and go out
--   tendril1   the front pair, which lashes, stings and seizes; tendril2 at the sides, tendril3 behind.
--              `links` for how long they are, `box` for how thick
-- `facing = "none"` makes a body without a front, which never turns. Its blows should go all round it then:
--   facing = "none", attacks = { "sweep" }
return {
  size = 60,
  parts = {
    chest = { box = { 37, 37 }, shape = "blob", order = 20, h = 14, alpha = 0.9 },
    light = { on = "chest", at = { 0, 1 }, box = { 15, 15 }, shape = "blob", color = "light", order = 21, h = 14, shadow = false },

    tendril1 = { pair = true, on = "chest", at = { 7, 11 }, turn = 14, bend = 24, links = 7, taper = 0.4, box = { 7, 12 }, shape = "link", color = "cord", order = 12, h = 6, under = true },
    tendril2 = { pair = true, on = "chest", at = { 14, 0 }, turn = 74, bend = 30, links = 6, taper = 0.4, box = { 6.5, 11 }, shape = "link", color = "cord", order = 11, h = 6, under = true },
    tendril3 = { pair = true, on = "chest", at = { 8, -11 }, turn = 162, bend = -30, links = 6, taper = 0.4, box = { 6.5, 11 }, shape = "link", color = "cord", order = 10, h = 6, under = true },
  },
  sockets = {
    mouth = { on = "chest", at = { 0, 14 } },
    birth = { on = "chest", at = { 0, -14 } },
    grip  = { on = "tendril1", at = "end" },
  },
  attacks = { "lash", "sting", "lash2", "sweep" },
  roles = { shell = "7d5a86", skin = "a886ad", cord = "8a6a96", light = "f2d678" },
}
