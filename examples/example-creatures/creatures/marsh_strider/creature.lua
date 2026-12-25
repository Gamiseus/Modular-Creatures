-- Marsh strider: start with this one. It has a painted sheet, a part the plan lacks, two skins, voices and most of the usual keys.
return {
  name = "Marsh strider",
  plan = "runner",                  -- the body and its poses, from Modular Creatures
  size = 72,                        -- nose to tail in the game's pixels; a man is 20 wide

  -- A painted part is as long and wide as its painting. Only what differs from the plan stands here.
  parts = {
    tail  = { links = 9 },          -- the last link has a painting of its own, tail9
    crest = { on = "head", at = { 0, 1 }, turn = 180, order = 31, h = 13 },
  },

  -- Other colours for the names under `roles` in parts.lua. Code picks one with { skin = "rust" }.
  skins = {
    rust = { back = "8a4a34", legs = "c9a878", crest = "e0b23c" },
    ash  = { back = "6e7480", legs = "a89a8c", crest = "3f6f9e" },
  },

  body = {
    health = 240,
    speed = 110,
    water = "swim",
    parts = { { id = "tail", health = 60, speed = 0.7 } },      -- a tail can be shot off; then it runs at 70 percent
  },
  brain = { "hunter", flank = 0.6, flee_at = 0.15 },            -- comes from the side, and flees when it is nearly dead
  moves = {
    { "strike", damage = { 12, 28 }, bleed = 3 },
    { "leap", use = { range = { 80, 260 }, every = 8 } },
    { "roar", use = { every = 30 } },
  },

  -- By occasion, or by the name of a move. sounds.lua gives the files in sounds/ these names.
  voice = {
    idle   = { "example-creatures:medium_growl", 0.5, every = 12 },
    alert  = "example-creatures:medium_bark",
    hurt   = "example-creatures:medium_hurt",
    death  = "example-creatures:medium_death",
    strike = { "example-creatures:whoosh", 0.6 },
    roar   = { "example-creatures:medium_growl", pitch = 0.8 },
  },

  -- Take the dashes off the next line, and from wave 5 on about one wave in three brings two to four of them.
  -- spawn = { side = "axis", waves = { 5, 999 }, count = { 2, 4 }, chance = 0.33 },
}
