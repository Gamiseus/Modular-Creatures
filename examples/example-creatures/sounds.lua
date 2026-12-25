-- Gives the files in sounds/ the names that the voices use. hiss_1.ogg, hiss_2.ogg and hiss_3.ogg become one sound,
-- "example-creatures:hiss", and the game picks one of the three each time. Put hiss_4.ogg beside them and it is in.
local ID = "example-creatures"
local sounds = {}
for _, file in ipairs(QM.Files.list(ID, "sounds")) do
  local name = file:match("^(.+)_%d+%.ogg$")
  if name then
    sounds[name] = sounds[name] or {}
    table.insert(sounds[name], { path = QM.Files.path(ID, "sounds/" .. file) })
  end
end
for name, files in pairs(sounds) do QM.Sounds.line(ID .. ":" .. name, { files = files }) end
