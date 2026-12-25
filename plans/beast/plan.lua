-- The beast: a heavy animal on four strong legs, with a broad chest, broad hips and horns. It charges, gores and stamps.
-- At its own size it is as wide as three men; a wolf or a boar is the same plan, smaller, with thinner legs.
--
-- What a creature may want to change:
--   horn             turn, long and at; horn = false for none, and a new part on the head for one on the nose
--   head, neck       size and long: a bull, a boar, a long-necked grazer
--   chest, hips      wide, for a lean one or a barrel
--   tail             links and taper
--
-- Trunk, head and arms have one height (h), only the legs lie lower: of a big body everything below 14 pixels is drawn
-- under the men who stand beside it.
return {
  size = 96,
  parts = {
    chest  = { box = { 36, 36 }, shape = "plate", order = 22, h = 20 },
    hips   = { on = "chest", at = { 0, -23 }, box = { 30, 30 }, shape = "plate", order = 21, h = 20, core = true },
    neck   = { on = "chest", at = { 0, 12 }, box = { 21, 17 }, shape = "link", order = 23, h = 20 },
    head   = { on = "neck", at = "end", box = { 20, 26 }, shape = "head", order = 30, h = 20 },
    jaw    = { on = "head", at = { 0, 13 }, box = { 12, 12 }, shape = "jaw", order = 29, h = 20 },
    horn   = { pair = true, on = "head", at = { 7, 3 }, turn = 42, box = { 7, 24 }, shape = "spike", order = 31, h = 20 },
    tail   = { on = "hips", at = { 0, -12 }, turn = 180, links = 4, taper = 0.45, box = { 9, 12 }, shape = "link", order = 15, h = 20 },

    thigh1 = { pair = true, on = "chest", at = { 12, 5 }, turn = 105, box = { 15, 25 }, shape = "limb", color = "skin", order = 12, h = 13 },
    shin1  = { on = "thigh1", at = "end", turn = -95, box = { 12, 21 }, shape = "limb", color = "skin", order = 11, h = 6 },
    foot1  = { on = "shin1", at = "end", turn = -10, box = { 14, 13 }, shape = "claw", order = 10, h = 1 },
    thigh2 = { pair = true, on = "hips", at = { 9, -2 }, turn = 110, box = { 16, 27 }, shape = "limb", color = "skin", order = 12, h = 12 },
    shin2  = { on = "thigh2", at = "end", turn = -95, box = { 12, 21 }, shape = "limb", color = "skin", order = 11, h = 6 },
    foot2  = { on = "shin2", at = "end", turn = -15, box = { 14, 13 }, shape = "claw", order = 10, h = 1 },
  },
  limbs = { leg1 = { "thigh1", "shin1", "foot1" }, leg2 = { "thigh2", "shin2", "foot2" } },
  sockets = { mouth = { on = "head", at = { 0, 20 } }, back = { on = "chest", at = { 0, -8 } } },
  attacks = { "gore", "bite", "stamp" },
  aims = { head = 30 },
  roles = { shell = "6e5847", skin = "8c725a", claw = "dccfae" },
}
