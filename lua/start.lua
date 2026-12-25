-- The table Creatures. Loads the other files, finds the packs and their creatures, and starts in two steps:
-- before the game's own love.load, which already reads a save, and after it.
local C = rawget(_G, "Creatures") or {}
_G.Creatures = C
C.MOD = "modular-creatures"

local function file(name) return require("modular_creatures/" .. name) end

-- How files are reached. ------------------------------------------------------------------------
local host = {}
C.host = host
local packs = {}           -- the ids of the mods in the game

function host.packs()
  local own, out = nil, {}
  for _, m in ipairs(QM.Files.mods()) do
    if m.id == C.MOD then own, C.version = m, m.version else out[#out + 1] = { id = m.id, name = m.name } end
  end
  table.insert(out, 1, { id = C.MOD, name = own and own.name or "Modular Creatures" })
  for _, m in ipairs(out) do packs[m.id] = true end
  return out
end
function host.list(pack, folder) return QM.Files.list(pack, folder) end
--- What lies in a pack's folder of creatures, as one text.
function host.names(pack) return table.concat(host.list(pack, "creatures"), "\n") end
-- What the creatures were read from, by "pack:path". With host.keeps, for lua/trial.lua, what stood there, false when there
-- was no such file; else only true.
host.files, host.keeps = {}, false
function host.read(pack, path)
  local text = QM.Files.read(pack, path)
  host.files[pack .. ":" .. path] = not host.keeps or text or false
  return text
end
function host.image_data(pack, path)
  local key = pack .. ":" .. path
  if host.files[key] == nil then host.files[key] = true end
  return QM.Files.image_data(pack, path)
end
local pictures = {}
--- A picture beside a creature's files, "print.png", or false.
function host.picture(kind, name)
  if not kind.folder then return false end
  local path = kind.folder .. "/" .. name
  local key = kind.pack .. ":" .. path
  if pictures[key] == nil then
    local data = host.image_data(kind.pack, path)
    pictures[key] = data and love.graphics.newImage(data) or false
  end
  return pictures[key]
end
local said, told = {}, {}  -- the lines in the log by what they are about; the same in their order, { pack, text, key }
--- A line in the log, once. key: what it is about, for a line whose words differ each time.
function host.warn(text, key)
  key = key or text
  if said[key] then return end
  said[key] = true
  local pack = text:match("^([%w_%-]+)[:/]")
  pack = packs[pack] and pack or C.MOD
  told[#told + 1] = { pack = pack, text = text, key = key }
  QM.Log.warn("Creatures", text, pack)
end
--- What the log says of a pack, or of all of them.
function host.told(pack)
  local out = {}
  for _, line in ipairs(told) do if not pack or line.pack == pack then out[#out + 1] = line.text end end
  return out
end
-- 'code.lua, line 3' for Lua's '=[qm example_mod/code "code.lua"]:3'.
local function plainly(text) return (tostring(text):gsub('=?%[qm [^"%]]*"([^"]+)"%]:(%d+)', "%1, line %2")) end
--- A function of somebody else's stopped with err. what: which, and what comes of it.
function host.failed(what, err) host.warn(what .. ": " .. plainly(err), what) end
--- A call of somebody else's that can't be done: said once for each place it comes from. In text %s stands for value.
function host.call(name, text, value)
  local at
  for level = 2, 12 do
    at = QM.Log.where(level)
    if not (at and at:find("modular_creatures", 1, true)) then break end
  end
  local pack = at and QM.Log.mod_at(at)
  text = text:gsub("%%s", function() return C.Keys.shown(value) end)
  if not text:find("[%.%?]$") then text = text .. "." end
  host.warn(("%sCreatures.%s: %s%s"):format(pack and pack .. ": " or "", name, text, at and " Called in " .. plainly(at) .. "." or ""))
  return false
end
--- ' Did you mean "claw"?', or "" when nothing is near or the names can't be compared yet.
function host.nearest(name, names) return C.Rig and C.Rig.nearest(tostring(name), names) or "" end
--- Whether creatures can be made by now; else the call is told that it is too early.
function host.ready(name)
  return C.finished or host.call(name, "it is too early. Creatures are there from the first menu on, so call it in an event such as battle_start")
end
--- Whether s is a creature that lives. What is no soldier at all is a mistake; a man or a dead one is only not one.
function host.creature(name, s)
  if type(s) ~= "table" then return host.call(name, "the first value is a soldier, not %s", s) end
  return s.creature ~= nil and C.Field.live(s)
end
function host.number(name, what, v)
  if type(v) == "number" and v == v and math.abs(v) < 1e9 then return true end
  return host.call(name, what .. " is a number, not %s", v)
end
function host.place(name, x, y) return host.number(name, "x", x) and host.number(name, "y", y) end
local waits = {}
--- fn runs when everything is loaded, at the next frame.
function host.later(fn) waits[#waits + 1] = fn end
--- Every gun there is: the game's, and those that mods bring with [[weapons]].
function host.guns()
  local out = {}
  for _, t in ipairs({ Weapons.definitions, QM.Weapons.defs }) do for name in pairs(t) do out[name] = true end end
  return out
end
local made = {}
function host.has_gun(name)
  if Weapons.definitions[name] ~= nil or QM.Weapons.defs[name] ~= nil then return true end
  -- One of a faction.toml is in no list, but the game can make it. Out of a name it doesn't know it makes another gun.
  if type(name) == "string" and not made[name] then
    local gun = {}
    made[name] = pcall(weaponCreator, gun, name) and gun.tag == name or nil
  end
  return made[name] == true
end
function host.option(pack, id)
  local t = QM.settings and QM.settings[pack]
  if t then return t[id] end
end
--- The picture of a gun from above, as the game shows it now, so another mod's comes too. nil: there is none.
function host.gun(name)
  local image = rawget(_G, "top_" .. name)
  if type(image) ~= "userdata" or not image:typeOf("Texture") or image == C.Field.empty then
    local path = "sprites/top_" .. name .. ".png"
    return love.filesystem.getInfo(path) and love.image.newImageData(path) or nil
  end
  local g = love.graphics
  local canvas = g.newCanvas(image:getDimensions())
  g.push("all")
  g.reset()
  g.setCanvas(canvas)
  g.setBlendMode("replace", "premultiplied")
  g.draw(image)
  g.pop()
  local data = canvas:newImageData()
  canvas:release()
  return data
end

-- The table that code of a pack returns, rules.lua, which runs with the game's own globals; nil when there is none, and why
-- when it can't be read.
local function code(pack, path)
  local text = host.read(pack, path)
  if not text then return nil end
  local function wrong(why)
    local line, what = tostring(why):match("^[^\n]-:(%d+): (.*)$")
    return nil, path .. (line and ", line " .. line .. ": " .. what or ": " .. tostring(why))
  end
  if text:byte(1) == 27 then return wrong("it is compiled Lua, not a text file") end
  local chunk, err = loadstring(text, "@" .. pack .. "/" .. path)
  if not chunk then return wrong(err .. ". Often a comma, a bracket or a quote is missing there or just before") end
  local ok, t = pcall(chunk)
  if not ok then return wrong(t) end
  if type(t) ~= "table" then return wrong("it has to return a table") end
  return t
end

-- Creatures. ------------------------------------------------------------------------------------
C.kinds = {}               -- by id: every key filled in, options and changes of other mods applied
local sources = {}         -- by id: as written, { raw, pack, folder, layers, hooks, facts, option }
local renamed = {}         -- an old id, the new one
local waiting = {}         -- defined before the packs were read
local changes = {}         -- Creatures.tune: { which, keys, owner }
local fresh = {}           -- creatures whose names haven't been looked up yet
local started = false
local again, seen = false, {}   -- in Creatures.reload; the creatures it has read
local gone = {}            -- those whose files are no longer there

local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end
  return out
end
-- Lays one table over another: keys one by one, a list as a whole.
local function lay(base, over)
  for k, v in pairs(over) do
    if type(v) == "table" and type(base[k]) == "table" and #v == 0 and #base[k] == 0 then lay(base[k], v)
    else base[k] = copy(v) end
  end
  return base
end
-- brain = "hunter" and { "hunter", nerve = 50 } become { preset = "hunter", nerve = 50 }.
local function plain_brain(t)
  if type(t.brain) == "string" then t.brain = { preset = t.brain }
  elseif type(t.brain) == "table" and t.brain[1] then t.brain.preset, t.brain[1] = t.brain[1], nil end
  return t
end

-- { option = "id", values = { ... }, default = ... } becomes the value the player set.
local function options(v, pack, seen)
  if type(v) ~= "table" then return v end
  if type(v.option) == "string" then
    seen.option = true
    local set = host.option(pack, v.option)
    if v.values and set ~= nil then set = v.values[set] end
    if set == nil then set = v.default end
    return copy(set)
  end
  local out = {}
  for k, x in pairs(v) do out[k] = options(x, pack, seen) end
  return out
end

local function picks(which, id, kind)
  if type(which) == "function" then return which(id, kind) end
  return which == id or which:sub(-1) == "*" and id:sub(1, #which - 1) == which:sub(1, -2)
end
-- Whether a change is meant for that creature. A function that fails is left out.
local function meant(c, id, kind)
  if c.failed then return false end
  local ok, yes = pcall(picks, c.which, id, kind)
  if ok then return yes end
  c.failed = true
  host.failed(("Creatures.tune, called by %s: its function failed and is left out"):format(tostring(c.owner)), yes)
end

-- { times = 0.8 } or { add = 5 } on a number, or on each of a range.
local function scaled(v, by)
  if type(v) == "number" then return v * (by.times or 1) + (by.add or 0) end
  if type(v) ~= "table" or type(v[1]) ~= "number" then return v end
  local out = {}
  for i, n in ipairs(v) do out[i] = scaled(n, by) end
  return out
end
local function change(t, keys)
  for k, v in pairs(keys) do
    if type(v) == "table" and (v.times or v.add) and type(v.times or 1) == "number" and type(v.add or 0) == "number" then
      t[k] = scaled(t[k], v)
    elseif type(v) == "table" and type(t[k]) == "table" and #v == 0 then change(t[k], v)
    else t[k] = copy(v) end
  end
end

-- What is wrong with a creature, with the file it stands in: once for it and all its forms. What a plan or the pack's
-- defaults say wrong is said for the first creature that has it, and without that one's name.
local function wrong(id, text, section, key)
  local src = sources[id]
  for _, c in ipairs(src.applied or {}) do
    local own = c.keys[section]
    if own ~= nil and (key == nil or type(own) == "table" and own[key] ~= nil) then
      return host.warn(("%s, changed by %s with Creatures.tune: %s"):format(id, tostring(c.owner), text))
    end
  end
  local file = src.folder and C.Rig.source_of(src.layers, section, key)
  if file == C.Rig.DEFAULTS then return host.warn(src.pack .. ": " .. file .. ": " .. text) end
  host.warn(id .. ": " .. (file and file .. ": " or "") .. text, id:match("^[^/]+") .. text)
end
local function picture_wrong(id, m)
  local src = sources[id]
  if not src.folder and m.file == id .. "/creature.lua" then host.warn(id .. ": " .. m.text)
  elseif m.file:find(":", 1, true) then host.warn(tostring(m))
  else host.warn((src.folder and m.file:sub(1, #src.folder + 1) == src.folder .. "/" and id or src.pack) .. ": " .. tostring(m)) end
end

-- Functions from rules.lua go on the moves they name.
local function hook_up(id, kind, hooks, whole)
  for name, t in pairs(hooks or {}) do
    local found
    for _, m in ipairs(kind.moves) do if m.id == name and type(t) == "table" then found = true lay(m, t) end end
    if not found and whole then wrong(id, ('rules.lua has functions for "%s", and it has no such move.'):format(tostring(name)), "moves") end
  end
end

local function build(id)
  local src = sources[id]
  src.applied = nil
  -- What hangs on a setting may be a short form as well, brain = "hunter".
  local kind = plain_brain(options(src.raw, src.pack, src))
  kind.id, kind.pack, kind.folder = id, src.pack, src.folder
  C.Keys.moves(kind)
  hook_up(id, kind, src.hooks, not id:find("/", 1, true))
  if not src.facts then
    local facts, messages = C.Rig.kind(id, copy(kind), src.folder)
    for _, m in ipairs(messages) do
      picture_wrong(id, m)
      if again and C.kinds[id] and m.level == "error" then facts = nil end
    end
    if not facts then error("its body can't be put together. The lines before this one say why", 0) end
    src.facts = facts
  end
  kind.facts = src.facts
  local said = copy(kind.brain) or {}         -- numbers of its brain that somebody gave: another temperament leaves them
  C.Keys.fill(kind)
  src.applied = {}
  for _, c in ipairs(changes) do
    if meant(c, id, kind) then
      src.applied[#src.applied + 1], c.picked = c, true
      local keys = plain_brain(copy(c.keys))
      local moves = keys.moves
      keys.moves = nil
      local temper = type(keys.brain) == "table" and keys.brain.preset ~= kind.brain.preset and C.Keys.temper[keys.brain.preset]
      for key, v in pairs(temper or {}) do if said[key] == nil then kind.brain[key] = v end end
      for key, v in pairs(type(keys.brain) == "table" and keys.brain or {}) do said[key] = v end
      change(kind, keys)
      if keys.body then C.Keys.refill_moves(kind) end
      for name, m in pairs(moves or {}) do
        -- One it hasn't got is new when its type is said.
        if not kind.moves[name] and type(m) == "table" and type(m.type) == "string" then
          kind.moves[name] = { id = name, type = m.type }
          table.insert(kind.moves, kind.moves[name])
        end
        if kind.moves[name] then
          c.moved[name] = true
          if type(m) == "table" then C.Keys.said(kind.moves[name], m) end
        else moves[name] = nil end
      end
      if moves then change(kind.moves, moves) end
      if keys.weapons or keys.seats or moves then C.Keys.fill_seats(kind) C.Keys.fill_moves(kind) end
    end
  end
  C.Keys.limit(kind)
  C.kinds[id] = kind
  C.Field.weapon_pictures(kind)
end

-- A name that is no setting, or no option, does nothing, so it is said.
local function misspelt(id)
  local src = sources[id]
  C.Rig.no_option(src.pack, src.raw, function(text, section, key) wrong(id, text, section, key) end)
  C.Rig.unknown(options(src.raw, src.pack, {}), C.Keys, function(text, section, key) wrong(id, text, section, key) end)
end

-- What there is by name, for Keys.names.
local function set_of(...)
  local out = {}
  for _, t in ipairs({ ... }) do for name in pairs(t) do out[name] = true end end
  return out
end
local EXPLOSIONS, MODES = {}, { campaign = true, mazocore = true }
for name in ("arty atGrenade atMine b17 bangalore boat bofor bomb brest contact fake faust flak fleig goliath grey howitzer hvy leuchtGrenade medAP mine mortar pak "
  .. "panther pantherWP precision puma pz rifleGrenade rocket shrek snap stuart stug stuka tiger tnt v1"):gmatch("%S+") do EXPLOSIONS[name .. "Explosion"] = true end
EXPLOSIONS.faustExplosion2 = true
local world = { names = {} }
function world.pack(id)
  if packs[id] then return true end
  for _, src in pairs(sources) do if src.pack == id then return true end end
  return false
end
function world.creature(id) return C.renamed(id) ~= nil end
function world.names.creature(kind)
  local out = set_of(C.kinds)
  for id in pairs(C.kinds) do
    local pack, name, form = id:match("^([^:]+):([^/]+)/?(.*)$")
    if pack == kind.pack then out[name] = true end
    if form ~= "" and id:match("^[^/]+") == kind.id:match("^[^/]+") then out[form] = true end
  end
  return out
end
function world.sound(name) return QM.Sounds.lines[name] ~= nil or QM.Sounds.find(name) ~= nil end
function world.names.sound()
  local out = set_of(QM.Sounds.lines)
  for _, sound in ipairs(QM.Sounds.catalogue()) do out[sound.name] = true end
  return out
end
function world.explosion(name) return QM.Explosions.defs[name] ~= nil or EXPLOSIONS[name] ~= nil end
function world.names.explosion() return set_of(QM.Explosions.defs, EXPLOSIONS) end
function world.buff(name) return QM.Buffs.get(name) ~= nil end
function world.names.buff() return set_of(QM.Buffs.defs, QM.Buffs.GAME) end
function world.ordnance(name) return QM.Ordnance.byId[name] ~= nil end
function world.names.ordnance() return QM.Ordnance.byId end
world.gun, world.names.gun = host.has_gun, host.guns
local gun_keys
function world.names.gun_key()
  if not gun_keys then
    local gun = {}
    weaponCreator(gun, "k98")
    gun_keys = set_of(gun)
    for _, one in pairs(Weapons.definitions) do for key in pairs(one) do gun_keys[key] = true end end
  end
  return gun_keys
end
function world.gun_key(name) return world.names.gun_key()[name] == true end
local function icon(v) return type(v) == "userdata" and v.typeOf and v:typeOf("Texture") end
function world.icon(name) return icon(rawget(_G, name)) == true end
function world.names.icon()
  local out = {}
  for name, v in pairs(_G) do if icon(v) then out[name] = true end end
  return out
end
for _, name in pairs(QM.Mode.SUBGAMES) do MODES[name] = true end
function world.mode(name) return MODES[name] ~= nil or name:find("^event:") ~= nil end
world.names.mode = MODES
function world.held(name)
  return type(rawget(_G, "top_" .. name)) == "userdata" or love.filesystem.getInfo("sprites/top_" .. name .. ".png") ~= nil
end
world.names.held = world.names.gun

-- Once everything is loaded: sounds, explosions and buffs come later than the creatures do.
local function look_up()
  local ids = {}
  for id in pairs(fresh) do ids[#ids + 1] = id end
  -- A creature before its forms.
  table.sort(ids)
  for _, id in ipairs(ids) do
    fresh[id] = nil
    if C.kinds[id] then C.Keys.names(C.kinds[id], world) end
  end
  while waits[1] do table.remove(waits, 1)() end
end

-- Why a creature from code can't be copied, for one who reads the log.
local function unreadable(err) return tostring(err):find("stack overflow", 1, true) and "a table in it holds itself" or tostring(err) end

-- One that can't be read again stays the one it was, with its forms.
local function stays(id, why)
  for other in pairs(sources) do if other:match("^[^/]+") == id then seen[other] = true end end
  host.warn(id .. " stays as it was: " .. why)
  return false
end

-- src: { raw, pack, folder, layers, hooks }. layers: where its keys were written, { file, table }, the uppermost first.
local function add(id, src)
  local before, body, from = sources[id], C.Rig.kinds[id], C.Rig.sources[id]
  if before and not again and not id:find("/", 1, true) then host.warn(id .. " is there twice; the later one counts") end
  sources[id] = src
  local raw, was = src.raw, C.kinds[id]
  local ok, err = pcall(function()
    build(id)
    misspelt(id)
    for _, old in ipairs(type(raw.was) == "table" and raw.was or { raw.was }) do renamed[old] = id end
  end)
  if not ok then
    sources[id], C.kinds[id], C.Rig.kinds[id], C.Rig.sources[id] = before, was, body, from
    if again and was then return stays(id, tostring(err)) end
    host.warn(id .. " is left out: " .. tostring(err))
    return false
  end
  fresh[id], seen[id] = true, true
  -- A form is a creature of its own, "<id>/<form>": the creature with the form's keys laid over it.
  for name, form in pairs(type(raw.forms) == "table" and raw.forms or {}) do
    if type(form) == "table" then
      local t = lay(copy(raw), plain_brain(copy(form)))
      t.forms, t.was = nil, nil
      add(id .. "/" .. name, { raw = t, pack = src.pack, folder = src.folder, layers = src.layers, hooks = src.hooks })
    end
  end
  return true
end

local function read_creature(pack, name, defaults)
  local folder, id = "creatures/" .. name, pack .. ":" .. name
  local raw, err = C.Rig.data(pack, folder .. "/creature.lua")
  local was = again and sources[id]
  if was and not was.folder then return end   -- code has put its own in its place
  if not raw and was then return stays(id, err) end
  if not raw then return host.warn(id .. " is left out: " .. err) end
  local rules, wrong_in = code(pack, folder .. "/rules.lua")
  if wrong_in and was then return stays(id, wrong_in) end
  if wrong_in then host.warn(("%s: %s. The creature lives without this file."):format(pack, wrong_in)) end
  local hooks = rules and rules.moves
  if rules then rules.moves = nil end
  if hooks ~= nil and type(hooks) ~= "table" then
    host.warn(id .. ": " .. folder .. "/rules.lua: \"moves\" needs a table, { strike = { when = function(s, foe) ... end } }.")
    hooks = nil
  end
  local src = { pack = pack, folder = folder, hooks = hooks, layers = {} }
  src.raw = lay(plain_brain(copy(defaults or {})), plain_brain(raw))
  if rules then
    lay(src.raw, plain_brain(rules))
    src.layers[1] = { folder .. "/rules.lua", rules }
  end
  table.insert(src.layers, { folder .. "/creature.lua", raw })
  if defaults then table.insert(src.layers, { C.Rig.DEFAULTS, plain_brain(defaults) }) end
  add(id, src)
end
-- only: the folders of those that are read, { wolf = true }; nil: all.
local function read_pack(pack, only)
  if not only then host.files[pack .. ":creatures/"] = not host.keeps or host.names(pack) end
  host.read_at = os.date("%H:%M:%S")
  local defaults, err, missing = C.Rig.data(pack, C.Rig.DEFAULTS)
  if not defaults and not missing and again then
    host.warn(("%s: %s. Its creatures stay as they were."):format(pack, err))
    return false
  end
  if not defaults and not missing then host.warn(("%s: %s. Its creatures go without it."):format(pack, err)) end
  for _, name in ipairs(host.list(pack, "creatures")) do
    local folder = name:match("^(.+)/$")
    local ok, why = pcall(function() if folder and (not only or only[folder]) then read_creature(pack, folder, defaults) end end)
    if not ok then host.warn(("%s:%s is left out: %s"):format(pack, folder, unreadable(why))) end
  end
end

--- A creature from code instead of a file. id: "<mod id>:<name>".
function C.define(id, raw)
  if type(id) ~= "string" or not id:find("^[^:/]+:[^:/]+$") then return host.call("define", 'the first value is an id, "example_mod:name", not %s', id) end
  if type(raw) ~= "table" then return host.call("define", 'the second value is what a creature.lua returns, { plan = "beast" }, not %s', raw) end
  if not started then waiting[#waiting + 1] = { id, raw } return true end
  local ok, done = pcall(function() return add(id, { raw = plain_brain(copy(raw)), pack = id:match("^[^:]+") }) end)
  if not ok then host.warn(id .. " is left out: " .. unreadable(done)) end
  if not (ok and done) then return false end
  if C.finished then
    C.uncoat(player)
    C.Field.new_numbers()
  end
  return true
end

local function read_again(pack, only, same_paintings)
  local files, coded = {}, {}
  for id, src in pairs(sources) do
    if src.pack == pack and src.folder then files[#files + 1] = (not only or only[id:match("^[^:]+:([^/]+)")]) and id or nil
    elseif src.pack == pack and not only and not id:find("/", 1, true) then coded[#coded + 1] = id end
  end
  for i = #told, 1, -1 do
    local text = told[i].text
    -- "pack:wolf/form: ...", "pack: creatures/wolf/rules.lua ...", and of its paintings "pack:creatures/wolf/parts.lua ..."
    local name = text:match(same_paintings and "^[^:]+: creatures/([^/]+)/" or "^[^:]+: ?creatures/([^/]+)/") or text:match("^[^:]+:([^/:%s]+)")
    if told[i].pack == pack and (not only or only[name]) then said[table.remove(told, i).key] = nil end
  end
  if read_pack(pack, only) == false then return end
  -- What code has defined keeps its table, on plans and paintings that may be new.
  for _, id in ipairs(coded) do add(id, { raw = sources[id].raw, pack = pack }) end
  for _, id in ipairs(files) do gone[id] = not seen[id] or nil end
  for id in pairs(seen) do C.Rig.dev.pictures(C.Rig.kinds[id]) end
end
-- One whose files are gone stays while any of them lives.
local function clear_gone()
  local alive = {}
  for _, s in ipairs(C.list()) do
    alive[s.creature.kind] = true
    for _, m in ipairs(C.Field.body(s).members or {}) do alive[m.id] = true end
  end
  for id in pairs(gone) do
    if not alive[id] then
      gone[id], fresh[id], sources[id], C.kinds[id], C.Rig.kinds[id], C.Rig.sources[id] = nil, nil, nil, nil, nil, nil
      for old, new in pairs(renamed) do if new == id then renamed[old] = nil end end
    end
  end
end
--- Reads the creatures of a pack, or of all packs, from their files again while the game runs. What is wrong with them: a list
--- of texts, empty when all is well.
-- For lua/trial.lua, which knows what has changed: only as for read_pack, and whether no painting did.
function C.reload(pack, only, same_paintings)
  if not host.ready("reload") then return false end
  if pack ~= nil and not packs[pack] then return host.call("reload", "there is no mod %s in the game." .. host.nearest(pack, packs), pack) end
  if not same_paintings then C.Rig.dev.forget() end
  pictures, again = {}, true
  for _, p in ipairs(host.packs()) do
    seen = {}
    if not pack or p.id == pack then read_again(p.id, only, same_paintings) end
  end
  again = false
  C.uncoat(player)
  C.Field.new_numbers()
  C.Hosts.repaint()
  clear_gone()
  look_up()
  return host.told(pack)
end

-- What a change says that nobody has.
local function look_through(c)
  local by = ("Creatures.tune, called by %s: "):format(tostring(c.owner))
  C.Rig.unknown({ body = c.keys.body, brain = plain_brain(copy({ brain = c.keys.brain })).brain, spawn = c.keys.spawn }, C.Keys, function(text) host.warn(by .. text) end)
  if not c.picked and type(c.which) == "string" then
    -- A creature of a mod that isn't in the game is nobody's mistake.
    if world.pack(c.which:match("^[^:]+")) then host.warn(('%sthere is no creature "%s".%s'):format(by, c.which, C.Rig.nearest(c.which, C.kinds))) end
  elseif c.picked then
    for name in pairs(c.keys.moves or {}) do
      if not c.moved[name] then host.warn(('%snone of these creatures has a move "%s".'):format(by, tostring(name))) end
    end
  end
end

local TUNED = { body = true, brain = true, moves = true, spawn = true, voice = true, weapons = true, seats = true, bodies = true, sides = true, name = true }
--- Other values for the rules of some creatures: which is an id, "example_mod:*" or a function (id, kind).
--- The same owner's next call for the same ones takes the place of the last; keys nil ends it. False when it can't be.
function C.tune(which, keys, owner)
  if type(which) ~= "string" and type(which) ~= "function" then return host.call("tune", 'the first value is an id, "example_mod:*" or a function, not %s', which) end
  if keys ~= nil and type(keys) ~= "table" then return host.call("tune", "the second value is a table, { body = { speed = 90 } }, not %s", keys) end
  for name, t in pairs(keys or {}) do
    if not TUNED[name] then return host.call("tune", '"' .. tostring(name) .. '" can\'t be changed, only body, brain, moves and the other rules') end
    if name ~= "brain" and name ~= "name" and type(t) ~= "table" then return host.call("tune", '"' .. name .. '" needs a table, not %s', t) end
  end
  if keys and keys.moves and #keys.moves > 0 then return host.call("tune", "moves go by their names, moves = { strike = { damage = 30 } }") end
  for i = #changes, 1, -1 do
    if changes[i].which == which and changes[i].owner == owner then table.remove(changes, i) end
  end
  if keys then
    local c = { which = which, keys = keys, owner = owner, moved = {} }
    changes[#changes + 1] = c
    host.later(function() look_through(c) end)
  end
  C.refresh(true)
  return true
end

-- Works the rules out again: all of them, or those that hang on a setting of the player's.
function C.refresh(all)
  if not started then return end
  for id, src in pairs(sources) do
    if all or src.option then
      local ok, err = pcall(build, id)
      if not ok then host.warn(id .. " keeps its values: " .. tostring(err)) end
    end
  end
  if C.finished then C.Field.new_numbers() end
end

function C.renamed(id) if id ~= nil then return C.kinds[id] and id or renamed[id] end end
--- What is known of a creature: its keys with every default, and facts.
function C.kind(id) if id ~= nil then return C.kinds[id] end end

local EVENTS = {}
for name in ("spawned woke hurt burning part_lost part_back died left arrived leader_lost move_start warning move_contact move_end fed changed linked unlinked taken"):gmatch("%S+") do EVENTS[name] = true end
--- A handler for an event of the creatures: spawned, hurt, died ...
function C.on(name, fn, owner)
  if type(name) ~= "string" then return host.call("on", 'the first value is an event, "died", not %s', name) end
  if type(fn) ~= "function" then return host.call("on", "the second value is a function, not %s", fn) end
  if not EVENTS[name] then
    host.call("on", 'there is no event "' .. name .. '".' .. host.nearest(name, EVENTS))
  end
  return QM.Events.on("creatures:" .. name, fn, owner)
end
function C.emit(name, ...) return QM.Events.emit("creatures:" .. tostring(name), ...) end

for _, name in ipairs({ "keys", "body", "brain", "moves", "links", "hosts", "field", "trial" }) do file("lua/" .. name)(C) end

function C.Keys.say(kind, text, section, key)
  if sources[kind.id] then wrong(kind.id, text, section, key) else host.warn(kind.id .. ": " .. text) end
end

_G.CREATURES_BOOT = {
  start = function()
    C.Rig = file("rig/init")(host, function(name) return file("rig/" .. name) end)
    C.Rig.own_names(world, function(kind) return C.Rig.kinds[kind.id] end)
    for _, pack in ipairs(host.packs()) do read_pack(pack.id) end
    started = true
    for _, w in ipairs(waiting) do C.define(w[1], w[2]) end
    C.Field.start()
  end,
  finish = function()
    C.finished = true
    -- LuaJIT's own limits are too small for a battle of creatures: it would throw its compiled code away many times a
    -- second and run several times slower. PerfKit has a setting for the same.
    if next(C.kinds) and not rawget(_G, "PerfKit") then
      pcall(function() require("jit.opt").start("maxtrace=20000", "maxmcode=32768") end)
    end
    C.Field.finish()
    local tick = QM.Events.tick
    function QM.Events.tick(...)
      if waits[1] or next(fresh) then look_up() end
      if next(gone) then clear_gone() end
      return tick(...)
    end
  end,
  click = function() return false end,
}
