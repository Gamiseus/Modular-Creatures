-- Paper newt: drawn frame by frame, each frame a painting of the whole animal. Its plan and poses are in plans/newt.
return {
  name = "Paper newt", plan = "newt",
  body = { health = 120, speed = 70, water = "swim" },
  moves = { { "strike", damage = { 15, 30 } } },
  voice = {
    strike = "example-creatures:bite",
    hurt   = { "example-creatures:small_hurt", pitch = 0.7 },
    death  = { "example-creatures:small_death", pitch = 0.6 },
  },

  -- From wave 4 on every wave brings two:
  -- spawn = { waves = { 4, 999 }, count = 2 },
}
