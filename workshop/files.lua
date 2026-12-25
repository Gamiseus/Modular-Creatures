-- Packs as plain folders: listing, reading and writing them, and the host that the rig asks for its files.
-- LOVE itself only opens its own folders. Its library can mount any other one, whatever letters the path has,
-- and then love.filesystem lists, reads and writes there like at home.
local fs, readable = love.filesystem, require("letters")
-- over: texts that aren't saved yet, by "pack:path"; the rig reads them in place of the files.
local Files = { packs = {}, messages = {}, over = {} }

local lib, alone
function Files.start(plain)
  if rawget(_G, "qm") then
    -- Inside QM Engine it opens the folders, and says which may be read and written.
    lib = { PHYSFS_mount = function(folder, place) return qm.mount(folder, place) and 1 or 0 end, PHYSFS_unmount = function(folder) return qm.unmount(folder) and 1 or 0 end,
      PHYSFS_setWriteDir = function(folder) return qm.write_to(folder) and 1 or 0 end }
    return
  end
  alone = require("alone")
  lib = not plain and alone.library() or nil
  if not lib then
    Files.limit = "This LOVE can't open folders by itself. Paths with letters like é or ż may not open, and the window may flicker while folders are listed."
  end
end

-- What only the program of its own needs: other programs. Inside QM Engine they are its business.
function Files.painters() return alone and alone.painters() or {} end
function Files.outside(path, program) return alone and alone.open(path, program) end
function Files.is_file(path) return alone ~= nil and alone.is_file(path) end

function Files.absolute(path)
  path = path:gsub("\\", "/")
  if not path:match("^%a:") and path:sub(1, 1) ~= "/" then path = fs.getWorkingDirectory():gsub("\\", "/") .. "/" .. path end
  repeat
    local n
    path, n = path:gsub("/%./", "/"):gsub("/[^/]+/%.%.%f[/%z]", "", 1)
  until n == 0
  path = path:gsub("/%.$", ""):gsub("^%l:", string.upper)
  return #path > 1 and path:gsub("/+$", "") or path
end

-- Where each folder is mounted. A second mount of the same one would do nothing and say it went well.
local mounts, at = 0, {}
local function mounted(folder)
  for _, p in ipairs(Files.packs) do if p.folder == folder then return p end end
  local p = { folder = folder }
  if lib then
    if not at[folder] then
      mounts = mounts + 1
      if lib.PHYSFS_mount(folder, "packs/" .. mounts, 1) == 0 then return nil end
      at[folder], p.passing = "packs/" .. mounts, true
    end
    p.at = at[folder]
  end
  return p
end
-- After a look at a folder that isn't a pack.
local function leave(p)
  if not p.passing then return end
  lib.PHYSFS_unmount(p.folder)
  at[p.folder] = nil
end

-- Names in a folder of a pack, folders with "/" at the end.
function Files.list(p, folder)
  local names
  if folder ~= "" then folder = "/" .. folder end
  if p.at then
    names = {}
    for _, name in ipairs(fs.getDirectoryItems(p.at .. folder)) do
      local info = fs.getInfo(p.at .. folder .. "/" .. name)
      names[#names + 1] = info and info.type == "directory" and name .. "/" or name
    end
  else
    names = alone.list(p.folder .. folder)
  end
  table.sort(names)
  return names
end

-- raw: the bytes as they are. Else text comes as UTF-8, whatever it was saved in.
function Files.read(p, path, raw)
  local bytes
  if p.at then
    local full = p.at .. "/" .. path
    bytes = fs.getInfo(full, "file") and fs.read(full) or nil
  else
    bytes = alone.read(p.folder .. "/" .. path)
  end
  if raw or not bytes or not (path:find("%.lua$") or path:find("%.json$")) then return bytes end
  local text, good = readable(bytes)
  if not good then Files.host.warn(path .. ": it isn't saved as UTF-8, so letters like é may come out wrong. Save it as UTF-8 in your editor.") end
  return text
end

-- When a file was last written and how large it is; nil where that can't be told.
function Files.time(p, path)
  local info = p.at and fs.getInfo(p.at .. "/" .. path, "file")
  if info then return info.modtime, info.size end
end

local function put(p, path, bytes)
  local ok, err
  if lib then
    if lib.PHYSFS_setWriteDir(p.folder) == 0 then return nil, "the folder can't be written to" end
    local ran
    ran, ok, err = pcall(function()
      local folder = path:match("^(.*)/")
      if folder then fs.createDirectory(folder) end
      return fs.write(path, bytes)
    end)
    if not ran then ok, err = nil, ok end
    -- without a write folder LOVE goes back to its own at the next write
    lib.PHYSFS_setWriteDir(nil)
  else
    ok, err = alone.write(p.folder .. "/" .. path, bytes)
  end
  if ok and Files.read(p, path, true) ~= bytes then ok, err = nil, "only a part of it was written. Is the disk full?" end
  -- LOVE names the file once more before its reason
  err = tostring(err)
  return ok and true or nil, err:match("^Could not open file .* %((.-)%)$") or err
end
local function remove(p, path)
  if not lib then return alone.remove(p.folder .. "/" .. path) end
  if lib.PHYSFS_setWriteDir(p.folder) ~= 0 then pcall(fs.remove, path) end
  lib.PHYSFS_setWriteDir(nil)
end

-- Files of a folder, and the folders that are empty then.
function Files.remove(p, folder, list)
  local above = { [folder] = true }
  for _, path in ipairs(list) do
    remove(p, folder .. "/" .. path)
    local at = (folder .. "/" .. path):match("^(.*)/")
    while #at > #folder do above[at] = true at = at:match("^(.*)/") end
  end
  local names = {}
  for at in pairs(above) do names[#names + 1] = at end
  table.sort(names, function(a, b) return #a > #b end)
  for _, at in ipairs(names) do remove(p, at) end
end

-- Writes and reads it back: a full disk or a locked file is an error, never a silent half file. What was there before is
-- put back then.
function Files.write(p, path, bytes)
  local before = Files.read(p, path, true)
  local ok, err = put(p, path, bytes)
  if ok then return true end
  local now = Files.read(p, path, true)
  if now ~= before then
    if not before then remove(p, path)
    elseif not put(p, path, before) then
      local kept = "kept-" .. path:gsub("/", "-")
      err = err .. (err:find("[.?]$") and "" or ".") .. (fs.write(kept, before) and " The version before it is in " .. fs.getSaveDirectory() .. "/" .. kept or " The version before it couldn't be put back.")
    end
  end
  return nil, err
end

-- Any path, seen from where the program was started: `go` gets the nearest folder that is there and the way on from it.
local function outside(path, go)
  local folder, name = Files.absolute(path):match("^(.*)/([^/]+)$")
  local p = folder and mounted(folder)
  while folder and not p and lib do
    local up, last = folder:match("^(.*)/([^/]+)$")
    if not up then break end
    folder, name = up, last .. "/" .. name
    p = mounted(folder)
  end
  if not p then return nil, "there is no folder " .. tostring(folder) end
  local a, b = go(p, name)
  leave(p)
  return a, b
end
function Files.save(path, bytes) return outside(path, function(p, name) return Files.write(p, name, bytes) end) end
function Files.load(path) return (outside(path, Files.read)) end

function Files.empty(folder)
  folder = Files.absolute(folder)
  local p = mounted(folder)
  if not p then return false end
  local none = #Files.list(p, "") == 0
  leave(p)
  return none
end

-- Two folders with the same id: the one opened last counts, and the others are let go. Modular Creatures stays the first.
local function only(p)
  for i = #Files.packs, 2, -1 do if Files.packs[i] ~= p and Files.packs[i].id == p.id then table.remove(Files.packs, i) end end
  return p
end

-- A folder becomes a pack. The same folder twice is the same pack.
function Files.open(folder)
  folder = Files.absolute(folder)
  local p = mounted(folder)
  if not p then return nil, "There is no folder " .. folder end
  if p.id then return only(p) end
  local mod = Files.read(p, "mod.json")
  local found = mod or #Files.list(p, "creatures") + #Files.list(p, "plans") > 0
  if not found then
    leave(p)
    return nil, "No mod.json, no creatures and no plans, so this is no pack: " .. folder
  end
  p.passing = nil
  p.id = mod and mod:match('"id"%s*:%s*"([^"]+)"') or folder:match("[^/]+$")
  p.name = mod and mod:match('"name"%s*:%s*"(.-[^\\])"') or p.id
  p.name = p.name:gsub("\\u(%x%x%x%x)", function(code) return require("utf8").char(tonumber(code, 16)) end):gsub("\\(.)", "%1")
  Files.packs[#Files.packs + 1] = p
  return only(p)
end

function Files.pack(id)
  for i = #Files.packs, 1, -1 do if Files.packs[i].id == id then return Files.packs[i] end end
end

local function decoded(bytes, path)
  local ok, data = pcall(function() return love.image.newImageData(fs.newFileData(bytes, path)) end)
  return ok and data or nil
end

-- Whether a picture is there and can't be opened. guides.png is only for whoever paints, and nobody opens it.
Files.DAMAGED = "this picture is damaged. Save it as a PNG once more"
local looked = {}       -- by path: the bytes that were tried last, and what came of it
function Files.damaged(p, path)
  local bytes, key = Files.read(p, path), p.folder .. "/" .. path
  if not bytes or path:find("guides%.png$") then return false end
  if not looked[key] or looked[key][1] ~= bytes then looked[key] = { bytes, not decoded(bytes, path) } end
  return looked[key][2]
end

local host = {}
Files.host = host
function host.packs()
  local list = {}
  for i, p in ipairs(Files.packs) do list[i] = { id = p.id, name = p.name } end
  return list
end
function host.list(id, folder) local p = Files.pack(id) return p and Files.list(p, folder) or {} end
function host.read(id, path) local p = Files.pack(id) return Files.over[id .. ":" .. path] or p and Files.read(p, path) or nil end
function host.image_data(id, path)
  local bytes = host.read(id, path)
  return bytes and decoded(bytes, path)
end
function host.warn(text)
  if Files.messages[text] then return end
  Files.messages[text] = true
  Files.messages[#Files.messages + 1] = text
end
function host.option() end

return Files
