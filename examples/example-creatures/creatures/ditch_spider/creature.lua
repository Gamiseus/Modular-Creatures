-- Ditch spider: eight legs, tunnels, and sticky spit.
return {
  name = "Ditch spider", plan = "crawler", size = 58,
  parts = {
    thigh4 = { hide = false }, shin4 = { hide = false },      -- the plan has a fourth pair of legs, hidden
    hips   = { box = { 31, 36 } },
    mark   = { on = "hips", at = { 0, 17 }, box = { 11, 15 }, shape = "blob", color = "claw", order = 19.5, h = 9 },
    feeler = false,
  },
  roles = { shell = "5e5766", skin = "8a7f90", claw = "c2552f" },

  body = { health = 180, speed = 95, blood = "8fae3c", wire = "ignore" },
  brain = { "hunter", flank = 1 },
  moves = {
    { "strike", damage = { 15, 30 } },
    -- `gives` slows whoever is hit, `leaves` whoever walks through the puddle.
    { "spit", damage = { 5, 10 }, color = "c9c4ae", gives = { slow = 0.5, seconds = 4 },
      leaves = { color = "8a8672", radius = 28, seconds = 15, gives = { slow = 0.5, seconds = 1 } }, use = { range = { 100, 350 }, every = 6 } },
    -- `tunnel` and `surface` follow `burrow` by themselves. They are listed to change their usual numbers.
    { "burrow", use = { range = { 250, 700 }, every = 25 } },
    { "tunnel", trace = true },
    { "surface", warn = 2.5, caption = "The ground cracks" },
  },
  voice = {
    idle    = { "example-creatures:insect_click", 0.5, every = 7 },
    alert   = "example-creatures:insect_chitter",
    spit    = "example-creatures:splat",
    burrow  = "example-creatures:earth_break",
    surface = "example-creatures:earth_rumble",
    death   = { "example-creatures:insect_chitter", pitch = 0.6 },
  },

  -- From wave 8 on every wave brings one or two, up out of the ground:
  -- spawn = { waves = { 8, 999 }, count = { 1, 2 }, arrive = "ground" },
}
