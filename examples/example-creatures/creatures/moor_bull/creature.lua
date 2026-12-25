-- Moor bull: armour in front, a charge you can see coming, and other colours for each army from the same sheet.
return {
  name = "Moor bull", plan = "beast", size = 88,

  -- The Axis bull is black. Horns and muzzle aren't named in the skin, so they stay as painted.
  skins = { black = { fur = "3f3b3d", plate = "8a6a3a" } },
  sides = { axis = "black" },

  body = {
    health = 900, speed = 65,
    armour = { front = 60, flank = 15 },       -- percent taken off a wound; from behind it has none
    trees = "push",
  },
  brain = "brute",
  moves = {
    { "strike", damage = { 40, 70 }, push = 30 },
    -- It paws the ground for `warn` seconds. If it hits nobody, it stands still for `recover_miss` seconds.
    { "charge", damage = { 60, 100 }, warn = 1.6, recover_miss = 3, use = { range = { 160, 500 }, every = 12 } },
  },
  voice = {
    idle   = { "example-creatures:large_rumble", 0.5, every = 15 },
    charge = "example-creatures:large_bellow",
    hurt   = { "example-creatures:large_hurt", every = 2 },
    death  = "example-creatures:large_death",
    strike = "example-creatures:headbutt",
  },

  -- From wave 12 on about one wave in four brings a bull:
  -- spawn = { waves = { 12, 999 }, chance = 0.25 },
}
