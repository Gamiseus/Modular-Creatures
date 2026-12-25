-- A body between two wings, legs tucked under it, a tail behind: birds, bats, dragonflies, small dragons.
-- Numbers are map pixels, seen from above and facing down. At rest the wings are spread; the poses on the ground fold them.
--
-- What a creature may want to change:
--   wing, wingtip   `long` for the span, `wide` for the depth. Both bend as strips, so a painted wing keeps its outline
--   head, jaw       a beak as here, or a jaw: jaw = { shape = "jaw", box = { 8, 9 } }
--   tail            more links for a long thin one, `fan = false` for one without feathers
--   thigh, foot     heavy ones for a creature that carries men away
return {
  size = 68,
  parts = {
    chest   = { box = { 16, 27 }, shape = "plate", order = 20, h = 9 },
    neck    = { on = "chest", at = { 0, 10 }, box = { 8, 10 }, shape = "link", order = 21, h = 10 },
    head    = { on = "neck", at = "end", box = { 12, 14 }, shape = "head", order = 30, h = 10 },
    jaw     = { on = "head", at = { 0, 8 }, box = { 6, 11 }, shape = "spike", order = 29, h = 10 },
    tail    = { on = "chest", at = { 0, -9 }, turn = 180, links = 3, taper = 0.7, box = { 8, 11 }, shape = "link", order = 15, h = 8 },
    fan     = { on = "tail", at = "end", box = { 15, 18 }, shape = "claw", color = "skin", order = 14, h = 8 },

    wing    = { pair = true, on = "chest", at = { 5, 6 }, turn = 84, box = { 24, 32 }, shape = "wing", order = 18, h = 9, slices = 6 },
    wingtip = { on = "wing", at = "end", turn = 14, box = { 22, 36 }, shape = "wing", order = 17, h = 9, slices = 6 },

    thigh   = { pair = true, on = "chest", at = { 5, -3 }, turn = 60, box = { 6, 14 }, shape = "limb", order = 12, h = 5 },
    shin    = { on = "thigh", at = "end", turn = -45, box = { 4, 13 }, shape = "limb", color = "claw", order = 11, h = 3 },
    foot    = { on = "shin", at = "end", box = { 9, 11 }, shape = "claw", order = 10, h = 2 },
  },
  limbs = { leg = { "thigh", "shin", "foot" } },
  sockets = {
    mouth = { on = "head", at = { 0, 14 } },
    back  = { on = "chest", at = { 0, -2 } },
    grip  = { on = "foot", at = "end" },
  },
  attacks = { "bite", "slash", "bite", "slash2" },
  roles = { shell = "4a4f73", skin = "77698f", claw = "d3b465" },
}
