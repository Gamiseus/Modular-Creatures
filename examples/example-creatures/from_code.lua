-- How a mod calls in creatures from its own code. The code is commented out, so nothing happens yet.
-- Take the dashes off one block to try it. qm.toml loads this file.

-- battle_start also comes when a saved battle goes on. missionTime counts the seconds of the battle: above 0 it has begun
-- before, and everybody is there already.

-- Three striders for the enemy at the start of each battle. They come as a pack with a leader.
-- QM.Events.on("battle_start", function()
--   if player.missionTime > 0 then return end
--   Creatures.spawn("example-creatures:marsh_strider", 1100, 360, { n = 3, side = "axis", skin = "rust" })
-- end, "example-creatures")

-- A bull of your own that takes orders like a soldier. In the Campaign it comes along to the next mission by itself, so
-- another one is only called in when it is dead.
-- QM.Events.on("battle_start", function()
--   if player.missionTime > 0 or #Creatures.list("example-creatures:moor_bull", "allied") > 0 then return end
--   Creatures.spawn("example-creatures:moor_bull", 300, 360, { side = "allied", control = true })
-- end, "example-creatures")

-- In Classic, one enemy soldier in five is replaced by one of these.
-- Creatures.muster("example-creatures", { kinds = { "example-creatures:trench_rats", "example-creatures:ditch_spider" }, share = 0.2 })

-- A line in the log for every creature that dies.
-- Creatures.on("died", function(soldier, killer)
--   print(soldier.name .. " was killed by " .. (killer and killer.name or "nobody"))
-- end, "example-creatures")
