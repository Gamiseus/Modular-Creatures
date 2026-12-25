-- Thornling: the young of the thorn nest, and how little a creature needs.
return {
  name = "Thornling", plan = "vermin", size = 24,
  parts = {
    tail  = false,
    thorn = { pair = true, on = "chest", at = { 3, -5 }, turn = 150, box = { 4, 11 }, shape = "spike", order = 21, h = 5 },
  },
  roles = { shell = "7d9048", skin = "a8a05c", claw = "e2d4a4" },
  body = { health = 25, speed = 90, blood = "7d9a3a" },
  brain = "swarm",
  moves = { "strike" },
  voice = { death = "example-creatures:crunch" },
}
