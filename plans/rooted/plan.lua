-- Something that never leaves its place: a plant, a nest, a mouth in the ground. A mound with a ring of roots, on it a head
-- with a maw inside six petals, and two tendrils that reach for what comes near.
-- Numbers are map pixels, seen from above and facing down.
--
-- The body has no front and never turns. The head does, with everything on it: petals, maw and tendrils follow the foe.
--
-- What a creature may want to change:
--   petal1, petal2, petal3   their box and shape, or false for a nest without a mouth
--   tendril                  `links` and `long` for their reach, or false
--   chest, root1 to root3    the mound and its roots: larger and wider for a nest
--   head                     more than one: head2 = { on = "chest", at = { 14, -8 }, size = 0.6 }
return {
  size = 96,
  facing = "none",
  aims = { head = 360 },
  parts = {
    chest = { box = { 42, 40 }, shape = "blob", color = "shell", order = 10, h = 4 },
    root1 = { pair = true, on = "chest", at = { 10, 13 }, turn = 34, bend = 26, links = 4, taper = 0.4, box = { 10, 16 }, shape = "limb", color = "root", order = 6, h = 1, under = true },
    root2 = { pair = true, on = "chest", at = { 16, -1 }, turn = 92, bend = -30, links = 4, taper = 0.4, box = { 10, 16 }, shape = "limb", color = "root", order = 5, h = 1, under = true },
    root3 = { pair = true, on = "chest", at = { 9, -13 }, turn = 150, bend = 30, links = 4, taper = 0.4, box = { 10, 16 }, shape = "limb", color = "root", order = 4, h = 1, under = true },

    head    = { on = "chest", box = { 27, 27 }, shape = "blob", order = 20, h = 14 },
    maw     = { on = "head", box = { 15, 15 }, shape = "blob", color = "maw", order = 21, h = 14, shadow = false },
    petal1  = { pair = true, on = "head", at = { 5, 8.5 }, turn = 30, box = { 13, 22 }, shape = "blade", color = "petal", order = 24, h = 15 },
    petal2  = { pair = true, on = "head", at = { 10, 0 }, turn = 90, box = { 13, 22 }, shape = "blade", color = "petal", order = 23, h = 15 },
    petal3  = { pair = true, on = "head", at = { 5, -8.5 }, turn = 150, box = { 13, 22 }, shape = "blade", color = "petal", order = 22, h = 15 },
    tendril = { pair = true, on = "head", at = { 10, 5 }, turn = 62, links = 8, taper = 0.4, box = { 7, 12 }, shape = "link", color = "root", order = 15, h = 9, under = true },
  },
  sockets = {
    mouth = { on = "maw", at = { 0, 0 } },
    birth = { on = "maw", at = { 0, 0 } },
    grip  = { on = "tendril", at = "end" },
  },
  attacks = { "lash", "bite", "lash2" },
  roles = { shell = "5c5a3a", skin = "6f7d3f", root = "6b5a3c", petal = "a2485a", maw = "3a1520", claw = "d9cba4" },
}
