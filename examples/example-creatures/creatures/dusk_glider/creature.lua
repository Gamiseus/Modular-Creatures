-- Dusk glider: it flies long distances, dives on its prey, and falls to the ground when it is shot in the air.
return {
  name = "Dusk glider", plan = "flyer", size = 72,
  parts = {
    wing    = { long = 1.25, wide = 0.9 },
    wingtip = { long = 1.3, wide = 0.8 },
    jaw     = { shape = "jaw", box = { 8, 10 } },
    tail    = { links = 7, taper = 0.3 },
    fan     = false,
  },
  roles = { shell = "6b5468", skin = "b0764e", claw = "ead9b0" },

  -- With the plan "flyer" it takes off and lands. flies = "always" would never let it land, flies = "low" only hover.
  body = { health = 130, speed = 130, height = 110 },
  brain = { "hunter", flee_at = 0.3 },
  moves = {
    "strike",
    { "dive", use = { range = { 0, 350 }, every = 7 } },
  },
  voice = {
    alert    = "example-creatures:flyer_cry",
    dive     = { "example-creatures:flyer_cry", pitch = 1.2 },
    take_off = "example-creatures:wing_flight",
    hurt     = { "example-creatures:flyer_cry", 0.7, pitch = 1.4 },
    death    = { "example-creatures:flyer_cry", pitch = 0.7 },
  },

  -- From wave 10 on every wave brings one to three, out of the sky:
  -- spawn = { waves = { 10, 999 }, count = { 1, 3 }, arrive = "sky" },
}
