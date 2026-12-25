-- Club ogre: parts of its own (club, knob and horns), and one arm larger than the other. It picks men up and
-- throws them at the next one.
-- Nothing on it is painted. The plain shapes with a few well chosen colours are enough to play with.
return {
  name = "Club ogre", plan = "upright", size = 56,
  parts = {
    armR     = { size = 1.25 },                -- the right one only; forearm, hand and club grow with it
    shoulder = false,                          -- takes away a part of the plan
    head     = { color = "skin" },             -- the plan gives the head the colour of the chest
    club     = { on = "handR", at = { 0, 6 }, turn = 10, box = { 10, 34 }, shape = "limb", color = "6b4a2e", order = 29, h = 22 },
    knob     = { on = "club", at = "end", box = { 15, 15 }, shape = "blob", color = "7d5836", order = 30, h = 22 },
    horn     = { pair = true, on = "head", at = { 6, 0 }, turn = 70, box = { 5, 13 }, shape = "spike", order = 33, h = 22 },
  },
  roles = { shell = "5c6b52", skin = "a98563", claw = "e6dcc0" },

  body = { health = 1100, speed = 55, reach = 24, houses = "smash" },
  brain = "brute",
  moves = {
    { "strike", damage = { 40, 80 }, push = 60 },
    { "slam", radius = 80 },
    { "seize", use = { every = 12 } },
    { "throw", what = "held", far = 250 },   -- only while it holds somebody
  },
  voice = {
    idle  = { "example-creatures:large_rumble", 0.5, pitch = 1.2, every = 14 },
    alert = "example-creatures:large_roar",
    slam  = "example-creatures:earth_break",
    hurt  = { "example-creatures:medium_hurt", pitch = 0.7, every = 2 },
    death = { "example-creatures:medium_death", pitch = 0.7 },
  },

  -- From wave 20 on about one wave in five brings an ogre:
  -- spawn = { waves = { 20, 999 }, chance = 0.2 },
}
