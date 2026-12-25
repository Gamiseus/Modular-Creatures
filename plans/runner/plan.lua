-- The runner: a fast hunter on two legs. It holds its body level, the head low in front and a long tail behind for balance,
-- and strikes with two arms that end in blades. A man is 20 pixels wide, so at its own size it is a little more than man-high.
--
-- What a creature may want to change:
--   blade            longer, shorter, or the painting of a hand: blade = { art = "hand", box = { 9, 10 }, shape = "hand" }
--   tail             links and taper: a stump, a whip
--   head, jaw        size; horns and crests hang on the head
--   thigh shin foot  wide for a heavy one. The feet stay where the poses put them
--
-- Trunk, head and arms have one height (h), only the legs lie lower: of a big body everything below 14 pixels is drawn
-- under the men who stand beside it.
return {
  size = 80,
  parts = {
    chest   = { box = { 16, 21 }, shape = "plate", order = 20, h = 13 },
    hips    = { on = "chest", at = { 0, -13 }, box = { 13, 16 }, shape = "plate", order = 19, h = 13, core = true },
    neck    = { on = "chest", at = { 0, 8 }, box = { 8, 10 }, shape = "link", order = 21, h = 13 },
    head    = { on = "neck", at = "end", box = { 12, 16 }, shape = "head", order = 30, h = 13 },
    jaw     = { on = "head", at = { 0, 7 }, box = { 7, 9 }, shape = "jaw", order = 29, h = 13 },
    tail    = { on = "hips", at = { 0, -5 }, turn = 180, links = 8, taper = 0.3, box = { 8, 12 }, shape = "link", order = 15, h = 13 },

    thigh   = { pair = true, on = "hips", at = { 5, 1 }, turn = 82, box = { 9, 20 }, shape = "limb", color = "skin", order = 12, h = 8 },
    shin    = { on = "thigh", at = "end", turn = -66, box = { 6, 18 }, shape = "limb", color = "skin", order = 11, h = 4 },
    foot    = { on = "shin", at = "end", turn = -10, box = { 9, 12 }, shape = "claw", order = 10, h = 1 },

    arm     = { pair = true, on = "chest", at = { 6, 5 }, turn = 60, box = { 6, 13 }, shape = "limb", color = "skin", order = 24, h = 13 },
    forearm = { on = "arm", at = "end", turn = -48, box = { 5, 15 }, shape = "limb", color = "skin", order = 25, h = 13 },
    blade   = { on = "forearm", at = "end", turn = -20, box = { 7, 25 }, shape = "blade", order = 26, h = 13 },
  },
  limbs = { leg = { "thigh", "shin", "foot" }, arm = { "arm", "forearm" } },
  sockets = { mouth = { on = "head", at = { 0, 13 } }, back = { on = "chest", at = { 0, -4 } }, grip = { on = "blade", at = "end" } },
  attacks = { "slash", "slash2", "stab", "bite" },
  aims = { head = 40 },
  roles = { shell = "5f6e48", skin = "9c8a5e", claw = "d9cba4" },
}
