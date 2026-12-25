-- The upright one: a brute that walks on two legs, an ape or an ogre. From above it is a pair of broad shoulders with the
-- head in front of them; the legs show in a stride and when it lies. It slams, grabs, throws and carries.
-- At its own size it is as wide as two and a half men.
--
-- What a creature may want to change:
--   arm, forearm     long and wide: an ape's reach, a troll's fists
--   hand             size, or a club in it: club = { on = "hand", at = { 0, 6 }, box = { 9, 34 }, shape = "limb", order = 34, h = 22 }
--   shoulder         a pad, a hump, a spike; shoulder = false for a slim one
--   head, jaw        size; horns, a beard or a helmet hang on the head
--
-- Trunk, head and arms have one height (h), only the legs lie lower: of a big body everything below 14 pixels is drawn
-- under the men who stand beside it.
return {
  size = 46,
  parts = {
    chest    = { box = { 40, 25 }, shape = "plate", order = 22, h = 22 },
    hips     = { on = "chest", at = { 0, -9 }, box = { 28, 18 }, shape = "plate", order = 18, h = 22, core = true },
    head     = { on = "chest", at = { 0, 9 }, box = { 16, 19 }, shape = "head", order = 32, h = 22 },
    jaw      = { on = "head", at = { 0, 9 }, box = { 11, 9 }, shape = "jaw", order = 31, h = 22 },

    arm      = { pair = true, on = "chest", at = { 18, -1 }, turn = 32, box = { 14, 23 }, shape = "limb", color = "skin", order = 25, h = 22 },
    forearm  = { on = "arm", at = "end", turn = -42, box = { 13, 22 }, shape = "limb", color = "skin", order = 26, h = 22 },
    hand     = { on = "forearm", at = "end", turn = -14, box = { 14, 14 }, shape = "hand", order = 27, h = 22 },
    shoulder = { pair = true, on = "chest", at = { 17, -1 }, turn = 15, box = { 18, 17 }, shape = "plate", order = 28, h = 22 },

    thigh    = { pair = true, on = "hips", at = { 8, 1 }, turn = 28, box = { 14, 20 }, shape = "limb", color = "skin", order = 12, h = 10 },
    shin     = { on = "thigh", at = "end", turn = -24, box = { 12, 17 }, shape = "limb", color = "skin", order = 11, h = 5 },
    foot     = { on = "shin", at = "end", turn = 4, box = { 13, 14 }, shape = "hand", order = 10, h = 1 },
  },
  limbs = { leg = { "thigh", "shin", "foot" }, arm = { "arm", "forearm", "hand" } },
  sockets = { mouth = { on = "head", at = { 0, 14 } }, back = { on = "chest", at = { 0, -6 } }, grip = { on = "hand", at = "end" } },
  attacks = { "slam", "slash", "slash2" },
  aims = { head = 50 },
  roles = { shell = "5d6266", skin = "8f7a66", claw = "d8cdb0" },
}
