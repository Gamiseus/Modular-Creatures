-- Lantern jelly: it has no front and never turns. It hovers over wire and mines, glows at night, and bursts when it dies.
return {
  name = "Lantern jelly", plan = "floater", size = 46,
  facing = "none",
  attacks = { "sweep" },                       -- the plan's one blow that reaches all round
  parts = {
    chest = { alpha = 0.8 },
    light = { box = { 17, 17 } },              -- the poses of the plan make it glow
  },
  roles = { shell = "4f7f88", skin = "8fbfb4", cord = "78a39c", light = "58c898" },

  body = { health = 120, speed = 60, blood = "9fe8cf" },
  moves = {
    { "strike", damage = { 8, 16 }, gives = { root = 1 } },
    { "burst", radius = 45, damage = { 25, 50 }, use = { dying = true } },
  },
  voice = {
    idle  = { "example-creatures:hum", 0.5, every = 10 },
    hurt  = "example-creatures:bubble",
    burst = "example-creatures:splash",
  },

  -- From wave 7 on every wave brings two to five:
  -- spawn = { waves = { 7, 999 }, count = { 2, 5 } },
}
