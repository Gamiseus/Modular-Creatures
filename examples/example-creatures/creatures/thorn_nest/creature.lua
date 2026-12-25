-- Thorn nest: it never moves. It lashes at whoever comes near or holds him in its tendrils, and gives birth to
-- thornlings (creatures/thornling).
return {
  name = "Thorn nest", plan = "rooted", size = 110,
  parts = {
    chest = { wide = 1.1 },
    thorn = { pair = true, on = "chest", at = { 15, 9 }, turn = 55, box = { 6, 16 }, shape = "spike", order = 12, h = 6 },
    spur  = { pair = true, on = "chest", at = { 14, -10 }, turn = 125, box = { 6, 16 }, shape = "spike", order = 12, h = 6 },
  },
  roles = { shell = "57603a", root = "6b5a3c", petal = "9a4668", maw = "331420", claw = "d8cba0" },

  body = { health = 700, reach = 60, hurt = { fire = 3 }, blood = "7d9a3a" },
  moves = {                                    -- no brain here: with the plan "rooted" it is "nest"
    { "strike", damage = { 20, 40 } },
    { "seize", use = { every = 8 } },
    { "spawn", kind = "thornling", n = 2, most = 6, use = { every = 20 } },
  },
  voice = {
    idle  = { "example-creatures:maw_gurgle", 0.4, every = 15 },
    spawn = "example-creatures:splat",
    hurt  = { "example-creatures:crunch", every = 2 },
    death = "example-creatures:maw_gurgle",
  },

  -- From wave 15 on about one wave in five brings a nest, among trees if the map has any:
  -- spawn = { waves = { 15, 999 }, chance = 0.2, where = "trees" },
}
