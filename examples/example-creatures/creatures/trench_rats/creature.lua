-- Trench rats: six bodies that share one health and eat the dead. Each part is a picture of its own instead of a place on a sheet.
return {
  name = "Trench rats", plan = "vermin", size = 28,
  bodies = { count = 6, radius = 30 },
  body = {
    health = 150,                              -- for all six; one falls for every 25 lost
    speed = 95,
  },
  brain = { "swarm", smell = 600 },
  moves = {
    "strike",                                  -- each bite does little, but they come quickly
    { "feed", time = 5, feeds = 30 },          -- a dead man gives 30 health back
  },
  voice = {
    idle  = { "example-creatures:small_idle", 0.4, every = 6 },
    alert = "example-creatures:small_alarm",
    hurt  = "example-creatures:small_hurt",
    death = "example-creatures:small_death",
    feed  = { "example-creatures:crunch", 0.5 },
  },

  -- From wave 3 on every wave brings one to three packs:
  -- spawn = { waves = { 3, 999 }, count = { 1, 3 } },
}
