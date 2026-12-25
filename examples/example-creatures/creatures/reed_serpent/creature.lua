-- Reed serpent: a long body that follows its head. It lies in wait rolled up, rears, and slows men down with its bite.
return {
  name = "Reed serpent", plan = "serpent", size = 128,
  parts = {
    head  = { at = { 0, 50 } },                -- 42 in the plan, and 2 more for each link over 16
    chest = { links = 20, taper = 0.3 },
    hood  = { pair = true, on = "head", at = { 3, 2 }, turn = 128, box = { 13, 20 }, shape = "plate", color = "hood", order = 28, h = 6 },
  },
  roles = { shell = "7c7a3e", skin = "c79a62", hood = "b5562e" },     -- hood is a new name, used as `color` above

  body = { health = 400, speed = 100, armour = 30, chain = true, water = "swim", wire = "ignore" },
  brain = { "stalker", patience = 10, aggression = 0.9, nerve = 100, flee_at = 0 },
  moves = {
    { "strike", damage = { 14, 28 }, gives = { slow = 0.6, seconds = 6 } },
    { "roar", radius = 220, fright = 40, use = { range = { 80, 200 }, every = 20 } },
    { "hide", found = 110, hold = 20, use = { every = 60 } },
  },
  voice = {
    idle  = { "example-creatures:hiss", 0.4, every = 12 },
    alert = "example-creatures:rattle",
    roar  = "example-creatures:hiss",
    hurt  = { "example-creatures:hiss", pitch = 1.3 },
    death = { "example-creatures:hiss", pitch = 0.6 },
  },

  -- From wave 6 on about three waves in ten bring one, out of a river or pond if the map has one:
  -- spawn = { waves = { 6, 999 }, chance = 0.3, where = "water" },
}
