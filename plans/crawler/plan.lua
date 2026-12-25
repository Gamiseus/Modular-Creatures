-- Six legs under a front part and a hind part, with mandibles and feelers: ants, beetles, spiders.
-- Numbers are map pixels, seen from above and facing down.
--
-- What a creature may want to change: the box of `hips` (a thin waist or a fat belly), `mandible` and `feeler` (or false),
-- `long` of the thighs and shins, and the fourth pair of legs. That one is here and walks with the others, only hidden:
--   thigh4 = { hide = false }, shin4 = { hide = false }
return {
  size = 60,
  parts = {
    chest    = { box = { 18, 22 }, shape = "plate", order = 20, h = 9 },
    hips     = { on = "chest", at = { 0, -6 }, turn = 180, box = { 23, 33 }, shape = "limb", order = 19, h = 9, core = true },
    head     = { on = "chest", at = { 0, 9 }, box = { 14, 13 }, shape = "head", order = 23, h = 9 },
    mandible = { pair = true, on = "head", at = { 4, 8 }, turn = 12, box = { 5, 13 }, shape = "blade", order = 22, h = 9 },
    feeler   = { pair = true, on = "head", at = { 4, 6 }, turn = 38, box = { 2.5, 21 }, shape = "spike", color = "skin", order = 21, h = 9 },

    thigh1 = { pair = true, on = "chest", at = { 7, 6 }, turn = 60, box = { 5.5, 19 }, shape = "limb", order = 16, h = 7 },
    shin1  = { on = "thigh1", at = "end", turn = -30, box = { 4, 22 }, shape = "spike", color = "shell", order = 11, h = 3 },
    thigh2 = { pair = true, on = "chest", at = { 8, 0 }, turn = 90, box = { 5.5, 19 }, shape = "limb", order = 15, h = 7 },
    shin2  = { on = "thigh2", at = "end", turn = -20, box = { 4, 22 }, shape = "spike", color = "shell", order = 10, h = 3 },
    thigh3 = { pair = true, on = "chest", at = { 7, -6 }, turn = 108, box = { 5.5, 20 }, shape = "limb", order = 14, h = 7 },
    shin3  = { on = "thigh3", at = "end", turn = 25, box = { 4, 24 }, shape = "spike", color = "shell", order = 9, h = 3 },
    thigh4 = { pair = true, on = "chest", at = { 5, -9 }, turn = 135, box = { 5.5, 24 }, shape = "limb", order = 13, h = 7, hide = true },
    shin4  = { on = "thigh4", at = "end", turn = 25, box = { 4, 32 }, shape = "spike", color = "shell", order = 8, h = 3, hide = true },
  },
  limbs = { leg1 = { "thigh1", "shin1" }, leg2 = { "thigh2", "shin2" }, leg3 = { "thigh3", "shin3" }, leg4 = { "thigh4", "shin4" } },
  sockets = {
    mouth = { on = "head", at = { 0, 13 } },
    back  = { on = "chest", at = { 0, -4 } },
    birth = { on = "hips", at = "end" },
  },
  attacks = { "bite", "stab", "stab2" },
  roles = { shell = "7a4632", skin = "a8754c", claw = "d8c08c" },
}
