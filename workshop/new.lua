-- New packs, creatures and plans: the first files of each, short enough to be read and changed by hand.
local Files, Doc = require("files"), require("doc")
local New = {}

-- "Moor cat" as a name for a folder or an id: "moor_cat".
function New.slug(name, dash)
  return (name:lower():gsub("[^%w]+", dash or "_"):gsub("^[_-]+", ""):gsub("[_-]+$", ""))
end

local function quoted(text) return '"' .. text:gsub('[\\"]', "\\%0"):gsub("%c", " ") .. '"' end

-- `folder` is the pack's own. Gives it, or nil, what is wrong and with which path.
function New.pack(folder, id, name, author)
  folder = Files.absolute(folder)
  if name:match("^%s*$") then return nil, "The pack needs a name." end
  if not id:match("^[a-z0-9][a-z0-9_-]*$") then return nil, 'An id has small letters, digits, _ and - only, like "my-beasts".' end
  if not folder:match("[^/]/[^/]+$") then return nil, "Say in which folder the pack is made." end
  if folder:gsub("^%a:", ""):find('[:*?"<>|]') then return nil, 'A path has none of : * ? " < > | in it. Does the old one still stand before the new one?', folder end
  if Files.load(folder .. "/mod.json") then return nil, "There is a mod already. Open that one, or take another id:", folder end
  local above = folder:match("^(.*)/")
  if Files.load(above .. "/mod.json") then return nil, "This folder is a mod itself, and a pack can't lie in another. Choose the folder around it:", above end
  local json = ([[{
  "$schema": "https://gamiseus.github.io/schemas/mod.schema.json",
  "schema_version": 1,
  "id": %s,
  "name": %s,
  "version": "0.1.0",
  "authors": [%s],
  "description": %s,
  "game_version": ">=1.0",
  "relationships": { "requires": { "modular-creatures": "*" } }
}
]]):format(quoted(id), quoted(name), quoted(author and author:match("%S") and author or "Your name"), quoted("Creatures for Modular Creatures."))
  local toml = '#:schema https://gamiseus.github.io/schemas/qm.schema.json\n\n[manifest]\nversion = "0.1.0"\n'
  local ok, err = Files.save(folder .. "/mod.json", json)
  if ok then ok, err = Files.save(folder .. "/qm.toml", toml) end
  if not ok then return nil, "It can't be made: " .. err .. ".", folder end
  return folder
end

local function folder_for(pack, kind, name)
  local folder = New.slug(name)
  if folder == "" then return nil, "The name needs a letter from a to z or a digit, for its folder." end
  local path = kind .. "s/" .. folder .. "/" .. kind .. ".lua"
  if Files.read(pack, path) then return nil, ("There is a %s in %ss/%s already."):format(kind, kind, folder) end
  return folder, path
end

-- Gives the creature's folder name.
function New.creature(pack, name, plan, size)
  local folder, path = folder_for(pack, "creature", name)
  if not folder then return nil, path end
  if not plan or not Doc.find_plan(Files, pack, plan) then return nil, plan and ('There is no plan "%s".'):format(plan) or "Pick a plan first." end
  local text = ("return {\n  name = %s, plan = %s,%s\n  body = { speed = 85 },\n  brain = \"hunter\",\n  moves = { \"strike\" },\n}\n")
    :format(quoted(name), quoted(plan), size and (" size = %g,"):format(size) or "")
  local ok, err = Files.write(pack, path, text)
  if not ok then return nil, "It can't be written: " .. err .. ".", path end
  return folder
end

-- like: the plan it starts from, or nil for a single body to hang parts on.
function New.plan(pack, name, like)
  local folder, path = folder_for(pack, "plan", name)
  if not folder then return nil, path end
  if like then
    local at, found = Doc.find_plan(Files, pack, like)
    if not at then return nil, ('There is no plan "%s".'):format(like) end
    -- of the same name in another pack
    if found == folder then like = at.id .. ":" .. found end
  end
  local text = like and ("return { like = %s }\n"):format(quoted(like))
    or 'return {\n  size = 60,\n  parts = {\n    body = { shape = "plate", box = { 20, 30 }, h = 8 },\n  },\n}\n'
  local ok, err = Files.write(pack, path, text)
  if not ok then return nil, "It can't be written: " .. err .. ".", path end
  return folder
end

-- Every plan a creature of this pack can name: its own, then those of Modular Creatures. { name, pack }
function New.plans(pack)
  local out, seen = {}, {}
  for _, p in ipairs(pack == Files.packs[1] and { pack } or { pack, Files.packs[1] }) do
    for _, name in ipairs(Files.list(p, "plans")) do
      name = name:match("^(.*)/$")
      if name and not seen[name] and Files.read(p, "plans/" .. name .. "/plan.lua") then
        seen[name] = true
        out[#out + 1] = { name = name, pack = p }
      end
    end
  end
  return out
end

-- A blank sheet of what is open, into a folder. Gives the files it wrote, or nil and what is wrong.
function New.template(app, folder, art, force)
  for _, name in ipairs(force and {} or { "parts.png", "parts.lua" }) do
    if Files.load(folder .. "/" .. name) then return nil, folder .. "/" .. name .. " is there already." end
  end
  local parts, guides, text = app.Rig.dev.template(app.id, art)
  local done = {}
  -- parts.lua last: once it is there the pictures are looked for
  for _, f in ipairs({ { "parts.png", parts }, { "guides.png", guides }, { "parts.lua", text } }) do
    local path = folder .. "/" .. f[1]
    local ok, err = Files.save(path, type(f[2]) == "string" and f[2] or f[2]:encode("png"):getString())
    if not ok then return nil, path .. " can't be written: " .. err end
    done[#done + 1] = path
  end
  return done
end

return New
