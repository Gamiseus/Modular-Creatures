-- Bog gunner: it carries and fires one of the game's machine guns. poses.lua keeps both hands on it.
return {
  name = "Bog gunner", plan = "upright", size = 40,
  parts = {
    arm      = { wide = 0.85 }, forearm = { wide = 0.85 },
    shoulder = { box = { 15, 14 } },
    head     = { color = "skin" },
    crest    = { on = "head", at = { 0, 1 }, turn = 180, box = { 6, 15 }, shape = "spike", color = "claw", order = 33, h = 22 },
  },
  roles = { shell = "5a6a4a", skin = "93a068", claw = "c98f3c" },

  hold = { gun = "mg42", at = "chest", x = -4, y = 12 },      -- the picture: which gun, and where its stock is
  weapons = { { gun = "mg42", burst = 7, every = 2.5 } },     -- the shots; the damage is the game's
  body = { health = 160, speed = 60, skill = 50 },
  brain = { "shooter", range = 450 },
  voice = {
    alert = { "example-creatures:medium_bark", pitch = 0.8 },
    hurt  = "example-creatures:medium_hurt",
    death = "example-creatures:medium_death",
  },

  -- From wave 9 on about every second wave brings one:
  -- spawn = { waves = { 9, 999 }, chance = 0.5 },
}
