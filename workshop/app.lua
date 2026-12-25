-- The window: what is open, what is picked, and everything that can be done to it.
local Files, File, Edit, Doc, UI = require("files"), require("posefile"), require("edit"), require("doc"), require("ui")
local lg = require("screen")

-- mode: "poses", "rest" (the body at rest), "paint" (the joints of the paintings) or "rules" (how it lives)
local A = { mode = "poses", set = "idle", frame = 1, only = false, speed = 1, over = "idle", thumbs = {}, notes = {}, agreed = {} }
local View = require("view")(A)
local Panels = require("panels")(A, View)
A.View, A.panels = View, Panels

local function now() return A.clock or love.timer.getTime() end
A.now = now

function A.held(key)
  if A.keys then return A.keys[key] or false end
  if key == "ctrl" then return love.keyboard.isDown("lctrl", "rctrl", "lgui", "rgui") end
  return love.keyboard.isDown("l" .. key, "r" .. key)
end

-- tone: "good", "bad" or nil
function A.say(text, tone) A.message = { text = text, tone = tone, at = now() } end

-- Reading ------------------------------------------------------------------------------------------------------------

-- The rig, read from the mod's own folder.
function A.load_rig()
  local own = Files.packs[1]
  local function load_file(name)
    local bytes = assert(Files.read(own, "rig/" .. name .. ".lua"), "rig/" .. name .. ".lua is missing beside the workshop")
    return assert(loadstring(bytes, "@rig/" .. name .. ".lua"))()
  end
  A.Rig = load_file("init")(Files.host, load_file)
  A.Rig.dev.keep = true
  Doc.laid = A.Rig.laid
  File.load = A.Rig.read_data
  local function nobody() end
  function Edit.clean(t, kind) return A.Rig.clean(t, A.Rig.KEYS[kind], nobody, "", "") end
  local bytes = assert(Files.read(own, "lua/keys.lua"), "lua/keys.lua is missing beside the workshop")
  A.version = (Files.read(own, "mod.json") or ""):match('"version"%s*:%s*"([^"]+)"') or "0"
  A.rule_keys = A.Rig.read_keys(assert(loadstring(bytes, "@lua/keys.lua"))())
  return A.Rig
end

local function kind_id(doc) return doc.pack.id .. ":" .. doc.name .. (doc.what == "plan" and " (plan)" or "") end

-- Hands the rig what is changed and not saved, and asks it for the creature. Only what differs from the last time.
local WHAT = { plan_rest = "plan_rest", own_rest = "rest", plan = "plan_poses", own = "poses" }
local function compile(doc)
  local id = kind_id(doc)
  local facts = true
  for _, l in ipairs(doc.all) do
    local over = l.form == "sheet" and l.dirty and l.now or nil
    if Files.over[l.id] ~= over then
      Files.over[l.id], doc.fed = over, nil
      A.Rig.dev.forget()
    end
  end
  if doc.ruled and doc.ruled_fed ~= doc.ruled.now then
    doc:lay_rules()
    doc.ruled_fed, doc.fed, doc.rules = doc.ruled.now, nil, nil
  end
  if not doc.fed then
    doc.fed = {}
    facts, doc.messages = A.Rig.kind(id, doc.data, doc.folder and doc.folder:sub(1, -2))
  end
  for _, which in ipairs({ "plan_rest", "own_rest", "plan", "own" }) do
    local l = doc[which]
    if facts and l and doc.fed[which] ~= l.now then
      doc.fed[which] = l.now
      facts, doc.messages = A.Rig.dev.replace(id, WHAT[which], l.sets)
    end
  end
  if not doc.rules and doc.folder then
    -- what the rules say of it stays the same until its files are read again
    local all, say = A.Rig.messages()
    -- with every key filled in, as the game has it
    doc.lives = A.Rig.check_rules(facts and A.Rig.kinds[id], doc.folder:sub(1, -2), doc.written, doc.defaults, A.rule_keys, say) or doc.lives
    doc.rules = all
  end
  return facts and A.Rig.kinds[id], doc.messages
end

-- The rig reads the files themselves again and forgets the creature.
local function let_go(doc)
  local id = kind_id(doc)
  if A.Rig.kinds[id] then
    for which, what in pairs(WHAT) do if doc[which] then A.Rig.dev.replace(id, what, nil) end end
  end
  A.Rig.kinds[id] = nil
  if next(Files.over) then Files.over = {} A.Rig.dev.forget() end
end

local LEVEL = { error = 1, warning = 2 }
function A.collect(messages)
  A.notes = {}
  for _, text in ipairs(A.doc and A.doc.broken or {}) do A.notes[#A.notes + 1] = { level = "error", text = text } end
  local said = {}
  for _, list in ipairs({ messages or {}, A.doc and A.doc.rules or {} }) do
    for _, m in ipairs(list) do
      local text = m.file and m.file .. ": " .. m.text or m.text
      if not said[text] then said[text] = true A.notes[#A.notes + 1] = { level = m.level, text = text } end
    end
  end
  for _, list in ipairs({ A.doc and A.doc.damaged or {}, Files.messages }) do
    for _, text in ipairs(list) do
      -- the rig puts the id of the pack before a path
      if A.doc and text:sub(1, #A.doc.pack.id + 1) == A.doc.pack.id .. ":" then text = text:sub(#A.doc.pack.id + 2) end
      if not said[text] then said[text] = true A.notes[#A.notes + 1] = { level = "warning", text = text } end
    end
  end
  if Files.limit then A.notes[#A.notes + 1] = { level = "warning", text = Files.limit } end
  table.sort(A.notes, function(a, b) return (LEVEL[a.level] or 3) < (LEVEL[b.level] or 3) end)
end

-- After every change: the body, its frames and its neighbours are made anew.
function A.refresh()
  local doc = A.doc
  doc:touched()
  local K, messages = compile(doc)
  A.collect(messages)
  if not K then return false end
  local old = A.K
  K.name = UI.readable(K.name)
  A.K, A.id = K, kind_id(doc)
  doc.names = Edit.names(K)
  A.look = { seed = 1, skin = A.skin }
  -- no two creatures are quite alike; the one here has exactly the size it says
  A.look.size = K.scale / A.Rig.new(A.id, A.look).scale
  A.falls = A.Rig.sets(A.id)
  A.raw = doc:expanded(A.set)
  A.shown = A.falls[A.set] or A.set
  local set = K.sets[A.shown] or K.sets.strike
  A.count = set.n
  A.frame = math.max(1, math.min(A.frame, A.count))
  if A.part then
    local was = old and old.parts[A.part]
    A.part = was and (K.index[was.name] or A.row and K.groups[A.name] and K.groups[A.name][1])
    if not A.part then A.pick(nil) end
  end
  A.show()
  A.thumbs_old = true
  if A.playing then A.play(true) end
  return true
end

-- A frame of a set; without one the body at rest.
local function body(frame, set)
  local rig = A.Rig.new(A.id, A.look)
  if frame then A.Rig.dev.show(rig, set or A.set, frame) end
  rig.light = 0
  return rig
end
A.body = body

function A.show()
  A.rig = body(A.mode == "poses" and A.frame or A.mode == "rules" and 1 or nil, A.mode == "rules" and "idle" or nil)
  A.lies = A.Rig.dev.parts(A.rig)
  A.before, A.after = nil, nil
  if A.mode ~= "poses" then return end
  local loops = A.raw and (A.raw.every or A.raw.step)
  local n = A.count
  A.before = n > 1 and (A.frame > 1 and body(A.frame - 1) or loops and body(n)) or nil
  A.after = n > 2 and (A.frame < n and body(A.frame + 1) or loops and body(1)) or nil
  if n == 2 and A.frame == 1 and not loops then A.after = body(2) end
end

-- Whether a file lies outside the pack that is open.
function A.outside(file) return file.pack ~= A.doc.pack end
-- "Only this creature" is on by itself where the plan belongs to another pack.
local function only_by_itself() A.only = A.doc.own ~= nil and A.outside(A.doc.plan) end
function A.switch_only()
  A.only = not A.only
  if not A.only and A.outside(A.doc.plan) then A.say(("From now on changes go into the plan itself, in %s and not in your pack."):format(A.doc.plan.pack.name), "bad") end
end

-- what: "creature" or "plan"
function A.open(pack, what, name)
  Files.messages = {}
  -- what another creature showed may have been changed since
  A.Rig.dev.forget()
  A.pictures = nil
  local doc = Doc.open(Files, pack, what, name)
  if not doc.plan then
    A.say((doc.broken[1] or ('%s names a plan that isn\'t there: "%s"'):format(doc.folder .. "creature.lua", tostring(doc.data and doc.data.plan))), "bad")
    return false
  end
  local old = { A.doc, A.set, A.frame, A.only }
  if A.doc then let_go(A.doc) end
  A.doc, A.skin, A.part, A.name, A.limb, A.row, A.playing, A.lost = doc, nil, nil, nil, nil, nil, nil, nil
  -- whoever goes from one creature's rules to another's wants to see those
  A.mode, A.piece, A.set, A.frame, A.move, A.weapon = A.mode == "rules" and doc.ruled and "rules" or "poses", nil, "idle", 1, nil, nil
  only_by_itself()
  if not A.refresh() then
    A.say(A.notes[1] and A.notes[1].text or name .. " can't be shown", "bad")
    A.doc, A.set, A.frame, A.only = old[1], old[2], old[3], old[4]
    if A.doc then A.doc.fed = nil A.refresh() end
    return false
  end
  A.pack, A.fit_next, A.message = pack, true, nil
  if not A.quiet then love.filesystem.write("last.txt", pack.folder .. "\n" .. name) end
  love.window.setTitle(A.K.name .. " - Modular Creatures workshop")
  return true
end

-- The names in a pack: creatures, then plans.
function A.contents(pack)
  local out = {}
  for _, what in ipairs({ "creature", "plan" }) do
    for _, name in ipairs(Files.list(pack, what .. "s")) do
      name = name:match("^(.*)/$")
      if name and Files.read(pack, what .. "s/" .. name .. "/" .. what .. ".lua") then out[#out + 1] = { what = what, name = name } end
    end
  end
  return out
end

local function remember(folder)
  local list = { folder }
  for _, f in ipairs(A.recent) do if f ~= folder and #list < 8 then list[#list + 1] = f end end
  A.recent = list
  if not A.quiet then love.filesystem.write("packs.txt", table.concat(list, "\n")) end
end

function A.open_pack(folder, name)
  local pack, err = Files.open(folder)
  if not pack then A.say(err, "bad") return false end
  if A.doc then let_go(A.doc) end
  A.doc, A.rig, A.K, A.playing, A.lost, A.message = nil, nil, nil, nil, nil, nil
  A.opened = pack ~= Files.packs[1] and pack.folder or nil
  A.pack, A.list = pack, A.contents(pack)
  -- the one that is asked for, else the first that can be shown
  local why
  for _, asked in ipairs({ true, false }) do
    for _, c in ipairs(A.list) do
      if (c.name == name) == asked then
        if A.open(pack, c.what, c.name) then
          if why then A.message = why end
          return true
        end
        why = why or A.message
      end
    end
  end
  A.collect()
  A.say(pack.name .. " has no creatures and no plans yet.")
  A.message = why or A.message
  return true
end

-- Something was changed by another program: read what it wrote, keep what was changed here.
function A.look_again()
  local doc = A.doc
  if not A.pack or View.drag or UI.held then return end
  A.list = A.contents(A.pack)
  -- a file that waited for its changes to be saved or undone
  if doc and doc.waits and not doc.changed then return A.read_again(doc.waits) end
  if not doc then
    if A.list[1] and not A.form then A.open(A.pack, A.list[1].what, A.list[1].name) end
    return
  end
  local said = A.message
  A.renew_pictures()
  local made = A.message ~= said and A.message
  local changed, both = doc:look()
  if #both > 0 then
    A.lost = both[1]
    A.say(both[1] .. " was changed by another program, and here as well. Save to keep yours, or read theirs.", "bad")
  end
  if #changed == 0 then return end
  A.read_again(changed[1])
  -- where a picture came from says more than that it was read again
  if made and A.message and A.message.tone ~= "bad" then A.message = made end
end

function A.read_again(what)
  Files.messages = {}
  A.Rig.dev.forget()
  A.pictures = nil
  local new, broken, owed = A.doc:again()
  if owed then
    A.doc.waits, A.doc.broken = what, { "Not used any more, but you have unsaved changes in it: " .. owed }
    A.collect(A.doc.messages)
    A.say(A.doc.broken[1], "bad")
    return
  end
  if not new then
    -- the last good version stays on the screen
    A.doc.waits, A.doc.broken = nil, broken
    A.collect()
    A.say(broken[1] or A.doc.name .. " is gone. Its files were moved or deleted.", "bad")
    return
  end
  local same = true
  for _, l in ipairs(new.all) do
    local was = A.doc:same_file(l)
    same = same and (not was or Edit.same(l.sets, was.sets))
  end
  if not same then A.doc:step(nil, now(), A.where()) new.undo, new.redo = A.doc.undo, A.doc.redo end
  local old = A.doc
  if old.plan_name ~= new.plan_name then let_go(old) end
  A.doc = new
  if A.piece then
    local was = A.piece.sheet
    for _, s in ipairs(new.sheets) do if s.pack == was.pack and s.folder == was.folder and s.file then A.piece.sheet = s end end
    if A.piece.sheet == was then A.piece = nil end
  end
  if A.refresh() then
    if old.plan_name ~= new.plan_name then only_by_itself() end
    if what then A.say("Read again: " .. what) end
  else
    A.say(A.notes[1] and A.notes[1].text or "It can't be shown any more", "bad")
    new.undo, old.watch, old.sheets = old.undo, new.watch, new.sheets
    local notes = A.notes
    A.doc, old.fed = old, nil
    A.refresh()
    A.notes = notes
  end
end

function A.take_theirs()
  local doc, lost, broken = A.doc, A.lost, A.doc.broken
  A.lost = nil
  for _, l in ipairs(doc.all) do l.dirty = false end
  A.read_again()
  -- theirs can't be read: yours stay
  if A.doc == doc then doc:touched() A.lost, doc.broken = lost, broken A.collect(doc.messages) return end
  A.say("Read from the files. Ctrl+Z brings yours back.")
end

-- Picking ------------------------------------------------------------------------------------------------------------

-- A.name is the name that is written into the frame: the part's own, or its whole row's.
function A.pick(i, limb)
  A.part, A.limb, A.row = i, limb, false
  A.name = i and A.K.parts[i].name or nil
end

function A.pick_row()
  local p = A.part and A.K.parts[A.part]
  if not (p and p.link) then return end
  A.row = not A.row
  A.name = A.row and p.base .. (p.side == 1 and "L" or p.side == -1 and "R" or "") or p.name
end

function A.limb_of(i)
  for name, limb in pairs(A.K.limbs) do
    if name:match("[LR]$") or not A.K.limbs[name .. "L"] then
      for _, k in ipairs(limb) do if k == i then return name, limb end end
    end
  end
end

-- What the game shows for a set nobody made, in a few words.
function A.shows(name)
  local shown = A.falls[name]
  local made = shown and A.K.sets[shown] and A.K.sets[shown].made
  if shown == "jump" then return "a small jump" end
  if made == "rest" then return shown == name and "stands still" or "shows " .. shown end
  if made and shown == name then return made .. (name == "stand" and " backwards" or " mirrored") end
  return "shows " .. tostring(shown)
end

-- From frames to the body at rest or to the paintings, and back.
function A.go(mode)
  if mode == A.mode then return end
  local part = A.part
  A.pick(nil)
  A.mode, A.playing, A.paint_fixed, A.fit_next = mode, nil, nil, true
  if part and mode ~= "paint" then A.pick(part) end
  A.refresh()
end

function A.choose(set, frame)
  A.go("poses")
  A.set, A.frame = set, frame or 1
  if A.playing then A.playing = nil A.refresh() A.play(true) else A.refresh() end
end

function A.step_frame(by)
  A.frame = (A.frame - 1 + by) % A.count + 1
  A.show()
end

-- The file that changes go to now; nil when there is none yet.
function A.target()
  if A.mode == "poses" then return A.doc:target(A.set, A.only) end
  if A.mode == "rest" then return A.rest_file() end
  if A.mode == "rules" then return A.doc.ruled end
  return A.piece and A.piece.sheet.file
end

-- Changing -----------------------------------------------------------------------------------------------------------

function A.where() return { mode = A.mode, set = A.set, frame = A.frame, section = A.section, move = A.move, weapon = A.weapon } end

function A.frame_now() return A.raw and A.raw[A.frame] or {} end
function A.values(name) return Edit.get(A.doc.names, A.frame_now(), name) end

-- A set nobody made can't be changed; it is made first.
function A.can_change()
  if A.playing then A.playing = nil A.show() end
  if A.raw then return true end
  A.say(('There is no set "%s" yet. Press "Make this set" first.'):format(A.set), "bad")
  return false
end

local function told(target, from)
  if from then A.say(("%s was copied into %s and changed there."):format(A.set, target.path)) end
end

-- Changes the frame shown. tag: a drag (one step for all of it), a text (quick changes of a kind are one step) or nil.
function A.edit(tag, change)
  if not A.can_change() then return end
  if type(tag) == "table" then
    if not tag.stepped then A.doc:step(nil, now(), A.where()) tag.stepped = true end
  else A.doc:step(tag, now(), A.where()) end
  local frame, set, target, from = A.doc:own_frame(A.set, A.only, A.frame)
  change(frame, set, target)
  told(target, from)
  A.refresh()
end

function A.change(tag, how)
  A.edit(tag, function(frame) how(function(key, v) Edit.put(A.doc.names, frame, A.name, key, v, A.at_rest(key)) end) end)
end

-- The same without a trace: what it returns puts everything back.
function A.try(how)
  local set = Edit.copy(A.raw)
  local layer = A.doc.own or A.doc.plan
  local before = layer.sets[A.set]
  set[A.frame] = set[A.frame] or {}
  layer.sets[A.set] = set
  how(function(key, v) Edit.put(A.doc.names, set[A.frame], A.name, key, v, A.at_rest(key)) end, set[A.frame])
  A.refresh()
  return function() layer.sets[A.set] = before A.refresh() end
end

-- Changes the set as a whole: its times, its marks, its frames.
function A.edit_set(tag, change)
  if not A.can_change() then return end
  A.doc:step(tag, now(), A.where())
  local set, target, from = A.doc:own_set(A.set, A.only, true)
  change(set, target)
  told(target, from)
  A.refresh()
end

-- The end of a limb goes to a place of the body, as "to" or as turns of its parts.
function A.reach(tag, limb, x, y, way)
  local K, names = A.K, A.doc.names
  local parts = K.limbs[limb]
  local side = K.parts[parts[1]].side == -1 and -1 or 1
  local to = { Edit.round("x", side * x / A.rig.scale), Edit.round("y", y / A.rig.scale) }
  if way == "to" then
    A.edit(tag, function(frame)
      -- what the parts were turned by is in the place already
      if not Edit.get(names, frame, limb).to then for _, i in ipairs(parts) do Edit.put(names, frame, K.parts[i].name, "turn", nil) end end
      Edit.put(names, frame, limb, "to", to)
    end)
    return
  end
  local function angles()
    local out = {}
    for n, i in ipairs(parts) do out[n] = A.rig.pa[i] - (A.rig.pa[K.parts[i].parent] or 0) end
    return out
  end
  local function clean(frame)
    for _, i in ipairs(parts) do Edit.put(names, frame, K.parts[i].name, "turn", nil) end
    Edit.put(names, frame, limb, "to", nil)
    Edit.put(names, frame, limb, "bow", nil)
  end
  local back = A.try(function(_, frame) clean(frame) end)
  local rest = angles()
  back()
  back = A.try(function(_, frame) clean(frame) Edit.put(names, frame, limb, "to", to) end)
  local reached = angles()
  back()
  A.edit(tag, function(frame)
    clean(frame)
    for n, i in ipairs(parts) do
      local a = (reached[n] - rest[n] + math.pi) % (2 * math.pi) - math.pi
      Edit.put(names, frame, K.parts[i].name, "turn", Edit.round("turn", -side * math.deg(a)))
    end
  end)
end

local function there(place, nothing)
  if not place then A.say(nothing) return end
  A.go(place.mode or "poses")
  A.set, A.frame, A.section, A.move, A.weapon = place.set or A.set, place.frame or A.frame, place.section or A.section, place.move, place.weapon
  A.refresh()
end
function A.undo() there(A.doc and A.doc:back(), "There is nothing to undo.") end
function A.redo() there(A.doc and A.doc:forward(), "Nothing was undone that could be done again.") end

-- Before the first save into a folder of another pack: what that does. True when nothing has to be asked.
local function may_save(after)
  for _, l in ipairs(A.doc.all) do
    local folder = l.path:match("^(.*)/")
    local place = l.pack.folder .. "/" .. folder
    if l.dirty and A.outside(l) and lg.inside then
      A.say(("%s belongs to %s, and only the open mod can be changed here. Undo, light \"Only this creature\" and do it again."):format(l.path, l.pack.name), "bad")
      return false
    end
    if l.dirty and A.outside(l) and not A.agreed[place] then
      local what, name = folder:match("^(%a+)/(.+)$")
      local plan = what == "plans" and l.form ~= "sheet"
      A.modal = { text = "Save into " .. l.pack.name .. "?", more = (plan and ('You changed the plan "%s" itself. It belongs to %s and isn\'t in your pack.\nIf you save it, every creature with this plan changes. Whoever gets your pack doesn\'t get the change.\n\nTo change this creature alone, don\'t save: undo, light "Only this creature" and do it again.')
        or 'You changed the paintings in %s. They belong to %s and aren\'t in your pack.\nIf you save them, every creature that uses them changes. Whoever gets your pack doesn\'t get the change.'):format(plan and name or folder, l.pack.name), buttons = {
        { "Don't save", function() A.say("Nothing was saved.") end },
        { "Save into " .. l.pack.name, function() A.agreed[place] = true if A.save(after) and after then after() end end },
      } }
      return false
    end
  end
  return true
end

-- True when everything is saved. When something has to be asked first, `after` runs once it is.
function A.save(after)
  if not A.doc then return false end
  if not A.doc.changed then A.say("Nothing was changed since the last save.") return true end
  if not may_save(after) then return false end
  local done, why, path = A.doc:save(A.lost ~= nil)
  if not done then
    if why == "foreign" then
      A.lost = path
      A.say(path .. " was changed by another program meanwhile. Save again to put yours in its place, or read theirs.", "bad")
    else A.say(why, "bad") end
    return false
  end
  A.lost = nil
  local text = "Saved " .. table.concat(done, " and ")
  if why then
    text = text .. (why == "notes" and ". The notes in the middle of it are only in " or ". The code that worked its numbers out is only in ") .. done[1] .. ".bak now."
  end
  A.say(text, "good")
  return true
end

-- Runs `go`, after asking what to do with changes that aren't saved.
function A.leave(go)
  if not (A.doc and A.doc.changed) then return go() end
  A.modal = { text = A.K.name .. " has changes that aren't saved.", buttons = {
    { "Save them", function() if A.save(go) then go() end end },
    { "Drop them", go },
    { "Stay here", function() end },
  } }
end

-- Sets and frames ----------------------------------------------------------------------------------------------------

function A.new_set(name)
  name = name:match("^%s*(.-)%s*$")
  if name == "" then return end
  if not name:match("^[%a_][%w_]*$") then A.say("The name of a set has letters, numbers and _ only.", "bad") return end
  local layers = A.doc:sets()
  if select(2, A.doc:source(name)) then A.choose(name) return end
  A.doc:step(nil, now(), A.where())
  local shown = A.Rig.sets(A.id)[name]
  local target = A.doc:target(name, A.only)
  A.go("poses")
  -- it begins as what was shown in its place
  local made = shown and A.K.sets[shown] and A.K.sets[shown].made
  local set = made and shown == name and name ~= "stand" and A.doc:source(made) and { mirror = made } or shown and Edit.expand(A.doc.names, layers, shown)
  if not set then
    local loops = name == "idle" or name:find("^walk") or name:find("^run")
    set = { every = name == "idle" and 0.8 or nil, step = loops and name ~= "idle" and 12 or nil, times = not loops and 0.12 or nil, hit = not loops and 1 or nil, {} }
    if name:find("^dead") or name == "hurt" then set.hit = nil end
  end
  target.sets[name] = set
  A.set, A.frame, A.playing = name, 1, nil
  A.refresh()
  A.reveal = true
  A.say(('New set "%s" in %s'):format(name, target.path) .. (set.mirror and ", the mirror image of " .. set.mirror or shown and shown ~= "jump" and shown ~= name and ", beginning as " .. shown or ""), "good")
end

function A.delete_set()
  local layer = A.doc:source(A.set)
  if not layer then return end
  if layer.fixed then A.say(("%s stands in %s. Take it out there."):format(A.set, A.doc:file_of(layer, A.set)), "bad") return end
  if layer ~= A.doc.own and layer ~= A.doc.plan then A.say(("%s belongs to %s. Open that plan to delete it."):format(A.set, layer.path), "bad") return end
  if A.only and layer ~= A.doc.own then A.say(("%s belongs to the plan, and only this creature is changed now."):format(A.set), "bad") return end
  A.doc:step(nil, now(), A.where())
  layer.sets[A.set] = nil
  A.playing = nil
  A.refresh()
  A.say(("Deleted %s from %s. Ctrl+Z brings it back."):format(A.set, layer.path))
end

-- The plan's set becomes the creature's own.
function A.take_over()
  if not A.doc.own then return end
  A.doc:step(nil, now(), A.where())
  local _, target = A.doc:own_set(A.set, true)
  A.refresh()
  A.say(("%s is this creature's own now, in %s"):format(A.set, target.path), "good")
end

local function frames(change)
  A.edit_set(nil, function(set, target)
    A.doc:loosen(A.set, target)
    change(set)
  end)
end

-- also: what else changes with it, in the same step.
function A.add_frame(frame, also)
  if A.raw and #A.raw >= 9 then A.say("A set has nine frames at most.", "bad") return end
  frames(function(set)
    Edit.insert(set, A.frame + 1, Edit.copy(frame or set[A.frame] or {}))
    A.frame = A.frame + 1
    if also then also(set) end
  end)
end

function A.remove_frame()
  if A.raw and #A.raw < 2 then A.say("The last frame of a set stays. Delete the set instead.", "bad") return end
  frames(function(set) Edit.remove(set, A.frame) end)
end

function A.mark(key)
  A.edit_set(nil, function(set)
    if key == "hit" then Edit.hit(set, A.frame) else set[key] = set[key] ~= A.frame and A.frame or nil end
  end)
end

function A.other_side()
  if not A.part then A.say("Pick a part first.") return end
  local names, limb = A.doc.names, A.limb_of(A.part)
  if not names[A.name].other then A.say(A.name .. " has no other side. Shift+M turns the whole frame round.") return end
  A.edit(nil, function(frame)
    -- a limb that reaches carries its parts along
    if limb and names[limb].other and Edit.get(names, frame, limb).to and A.K.index[limb] == nil then Edit.other_side(names, frame, limb) end
    Edit.other_side(names, frame, A.name, A.at_rest)
  end)
end

function A.turn_round()
  A.edit(nil, function(frame, set)
    local new = Edit.mirrored(A.doc.names, frame)
    set[A.frame] = new
  end)
end

-- Paintings that a pose can ask for: "head@open" on a sheet is "open".
function A.paintings()
  local p, found, out = A.K.parts[A.part], {}, {}
  for _, s in ipairs(A.doc.sheets) do
    local text = Files.read(s.pack, s.folder .. "parts.lua")
    local t = text and File.load(text, "parts.lua")
    for name in pairs(t and type(t.pieces) == "table" and t.pieces or {}) do
      local art = tostring(name):match("^" .. p.art:gsub("%p", "%%%0") .. "@(.-)[LR]?$")
      if art and not found[art] then found[art] = true out[#out + 1] = art end
    end
  end
  table.sort(out)
  return out
end

function A.next_painting()
  if not A.part then return end
  if A.mode == "rest" then A.say("Which painting a part has at rest is said in creature.lua or plan.lua: art = \"name\".") return end
  local list, art = A.paintings(), A.values(A.name).art
  if #list == 0 then
    local p = A.K.parts[A.part]
    A.say(('No other painting of %s. Name one "%s@open" in parts.lua to have it here.'):format(p.name, p.art))
    return
  end
  local at = 0
  for i, name in ipairs(list) do if name == art then at = i end end
  A.change(nil, function(put) put("art", list[at + 1]) end)
end

-- What a value is when no frame says anything.
function A.at_rest(key)
  local r = A.K.rest[A.part]
  if key == "order" or key == "h" then return r[key] end
  -- "above": it hangs on something that is hidden with all on it, and isn't hidden itself
  if key == "hide" then return r.hide ~= "above" and r.hide or false end
  if key == "flip" or key == "under" then return r[key] or false end
  if key == "art" then return A.K.parts[A.part].art end
  if key == "wave" then return { 0, 1, 0 } elseif key == "bends" then return { 0 } end
  if key == "alpha" or key == "glow" then return A.K.parts[A.part][key] end
  return Edit.REST[key]
end

function A.flag(key)
  if not A.part or not A.can_change() then return end
  local v = A.values(A.name)[key]
  if v == nil then v = A.at_rest(key) end
  v = not v or v == 0
  A.change(nil, function(put) put(key, v) end)
end

-- Shown, hidden alone (true), hidden with everything that hangs on it ("all"), and shown again.
function A.hidden()
  local v = A.values(A.name).hide
  if v == nil then v = A.at_rest("hide") end
  return v
end
function A.hide()
  if not A.part or not A.can_change() then return end
  local v, new = A.hidden(), false
  if not v then new = true elseif v ~= "all" then new = "all" end
  A.change(nil, function(put) put("hide", new) end)
end
-- The part above this one that is hidden with everything on it, or nil.
function A.hidden_by(i)
  local up = A.K.parts[i].parent
  while up > 0 do
    if A.rig.rec[up].hide == "all" then return A.K.parts[up].name end
    up = A.K.parts[up].parent
  end
end

function A.layer(by)
  if not A.part then A.say("Pick a part first.") return end
  if not A.can_change() then return end
  local v = (A.values(A.name).order or A.at_rest("order")) + by
  if A.mode == "poses" and v == A.at_rest("order") then v = nil end
  A.change("layer " .. A.name, function(put) put("order", v) end)
end

function A.forget_part()
  A.edit(nil, function(frame)
    local limb = A.limb_of(A.part)
    if limb and Edit.get(A.doc.names, frame, limb).to then frame[limb] = nil end
    Edit.forget(A.doc.names, frame, A.name, A.at_rest)
  end)
end

-- Named and still at rest: an action holds it there and it doesn't walk on.
function A.hold_still()
  A.edit(nil, function(frame) if frame[A.name] == nil then frame[A.name] = 0 elseif frame[A.name] == 0 then frame[A.name] = nil end end)
end

require("play")(A)
require("motion")(A)
require("atrest")(A)
require("rules")(A, View)
require("whole")(A)
require("forms")(A, View)
require("paintings")(A, View)
require("layered")(A)

-- What isn't saved is written beside the workshop's own settings when it has to stop. The folder, or nil when that was nothing.
function A.rescue()
  local kept
  if A.doc and A.doc.changed then
    pcall(function()
      for i, l in ipairs(A.doc.all) do
        if l.dirty then kept = love.filesystem.write("rescued-" .. i .. ".lua", "-- " .. l.path .. "\n" .. l.now) or kept end
      end
    end)
  end
  return kept and love.filesystem.getSaveDirectory() or nil
end

-- LOVE's calls -------------------------------------------------------------------------------------------------------

local KEYS = {
  ["["] = function() A.layer(-1) end, ["]"] = function() A.layer(1) end,
  h = function() A.hide() end, a = function() A.next_painting() end,
  m = function() if A.held("shift") then A.turn_round() else A.other_side() end end,
  insert = function() A.add_frame() end, delete = function() A.remove_frame() end,
  t = function() A.mark("hit") end, space = function() A.play() end,
  l = function() A.go_live(not A.live) end, k = function() A.keep() end,
  left = function() A.step_frame(-1) end, right = function() A.step_frame(1) end,
  escape = function() if A.playing then A.playing = nil A.show() else A.pick(nil) end end,
  home = function() View.fit() end,
}
local CTRL = {
  f = function() A.find() end, ["="] = function() A.letters(0.1) end, ["-"] = function() A.letters(-0.1) end, ["0"] = function() A.letters() end,
  ["kp+"] = function() A.letters(0.1) end, ["kp-"] = function() A.letters(-0.1) end,
  z = function() A.undo() end, y = function() A.redo() end, s = function() A.save() end,
  c = function() if A.raw then A.copied = Edit.copy(A.frame_now()) A.say("Copied frame " .. A.frame .. " of " .. A.set) end end,
  v = function() if A.copied then A.add_frame(A.copied) else A.say("No frame was copied yet.") end end,
}

-- Keys that are about frames, and mean nothing for the body at rest.
local OF_FRAMES = { l = true, k = true, insert = true, delete = true, t = true, space = true, left = true, right = true, c = true, v = true }

function A.keypressed(key)
  if key == "f1" then A.help = not A.help return end
  if A.modal then
    if key == "escape" then A.modal = nil elseif key == "return" then local go = A.modal.buttons[1][2] A.modal = nil go() end
    return
  end
  if A.help or A.menu or A.news or A.reading then
    if key == "escape" then A.help, A.menu, A.news, A.reading = nil, nil, nil, nil return end
  end
  if A.form and key == "escape" and not UI.open then A.form, UI.focus = nil, nil return end
  -- where a name is all there is to say, it is made with it
  if A.form and (key == "return" or key == "kpenter") and (A.form.kind == "move" or A.form.kind == "copy" or A.form.kind == "rename") then A.form.make() return end
  if key == "s" and A.held("ctrl") and not A.form then A.enter() end
  if UI.key(key, A.held("ctrl")) then return end
  if A.form then
    if key == "return" or key == "kpenter" then A.form.make() end
    return
  end
  if not A.doc then return end
  if A.mode == "rules" and not A.held("ctrl") and key ~= "escape" and key ~= "space" then return end
  if A.mode ~= "poses" and not (A.mode == "rules" and key == "space") and (OF_FRAMES[key] or key == "m" and A.held("shift")) then A.say("There are no frames here. Click a set to change its frames.") return end
  if A.mode == "paint" and not A.held("ctrl") and key ~= "escape" then return end
  local go = A.held("ctrl") and CTRL[key] or not A.held("ctrl") and KEYS[key]
  if go then go() end
end

-- What is typed into a field and not entered yet counts.
function A.enter()
  local f = UI.focus
  UI.focus = nil
  if f and not f.fresh and f.id ~= "new set" then f.done(f.text) end
end

function A.keys_do(key) CTRL[key]() end

function A.textinput(text) UI.typed(text) end

function A.mousepressed(x, y, button)
  UI.x, UI.y = x, y
  local h = UI.at(x, y)
  if UI.focus and not (h and h.keep) then
    A.enter()
    h = UI.at(x, y)
  end
  if A.menu and not (h and h.menu) then A.menu = nil return end
  if h then
    if (h.drag or h.move) and button == 1 then UI.held = { place = h, x = x, y = y, last = 0 }
    elseif h.click then h.click(button, x, y) end
    return
  end
  View.press(x, y, button)
end

function A.mousemoved(x, y)
  UI.x, UI.y = x, y
  if UI.held and UI.held.place.move then
    UI.held.moved = UI.held.moved or math.abs(x - UI.held.x) + math.abs(y - UI.held.y) > 3
    if UI.held.moved then UI.held.place.move(x, y, UI.held.x, UI.held.y) end
    return
  end
  if UI.held then
    local steps = math.floor((x - UI.held.x) / 4 + 0.5)
    if steps ~= UI.held.last then
      -- the field was drawn anew since: the one with the same name knows today's value
      for _, h in ipairs(UI.hot) do if h.label == UI.held.place.label and h.drag then h.drag(steps - UI.held.last) break end end
      UI.held.last, UI.held.moved = steps, true
    end
    return
  end
  View.moved(x, y)
end

function A.mousereleased(x, y)
  UI.x, UI.y = x, y
  local held = UI.held
  UI.held = nil
  if held then
    if held.moved then if held.place.done then held.place.done() end
    elseif held.place.click then held.place.click(1, x, y) end
    return
  end
  View.release()
end

function A.wheelmoved(_, dy)
  if dy == 0 then return end
  local h = UI.at(UI.x, UI.y)
  if h then if h.wheel then h.wheel(dy > 0 and 1 or -1) end return end
  if A.rig and not A.modal and not A.form and A.mode ~= "paint" then View.wheel(dy > 0 and 1 or -1, UI.x, UI.y) end
end

-- A folder dropped on the window is opened. An empty one can become a pack.
function A.directorydropped(path)
  if A.form and A.form.kind == "pack" then A.form.parent, A.form.wrong = Files.absolute(path), nil return end
  A.leave(function() if Files.empty(path) then A.new_form("pack", path) else A.open_pack(path) end end)
end
function A.filedropped() A.say("Drop the folder of a pack here, not a file.", "bad") end

function A.quit()
  if not A.form then A.enter() end
  if A.sure or not (A.doc and A.doc.changed) then return false end
  A.leave(function() A.sure = true love.event.quit() end)
  return true
end

local looked = 0
function A.update(dt)
  if now() - looked > 0.5 then looked = now() A.look_again() end
  if A.playing then A.play_on(dt) end
  if A.form and A.form.cards then A.play_cards(dt) end
end

-- Letters of another size: 1 is the usual, and the window's own scale to begin with. Kept for the next time.
function A.letters(by)
  if lg.inside then return A.say("The letters are as large as QM Engine's. Change them in its settings.") end
  lg.wanted = by and math.max(0.8, math.min(3, math.floor(lg.letters * 10 + 0.5) / 10 + by)) or A.usual_letters or 1
  if not A.quiet then love.filesystem.write("letters.txt", tostring(lg.wanted)) end
  A.letters_changed = true
end

function A.draw()
  if lg.begin() then
    UI.start(Files.load)
    A.thumbs_old = true
    if View.canvas then View.canvas:release() View.canvas = nil end
  end
  if A.letters_changed then
    A.letters_changed = nil
    A.say(("Letters at %d%%%s"):format(lg.letters * 100 + 0.5, lg.wanted > lg.letters + 0.03 and ". The window is too small for larger ones" or ""))
  end
  local ground = UI.C.ground or { 0.09, 0.095, 0.09 }
  lg.clear(ground[1], ground[2], ground[3])
  UI.begin(UI.x, UI.y)
  Panels.draw()
  -- only what could be drawn is what the next start begins with
  if A.opened then remember(A.opened) A.opened = nil end
  lg.finish()
end

function A.start(options)
  A.recent, A.quiet = {}, options.quiet
  if not A.quiet then
    A.usual_letters = _G.WINDOW_SCALE or 1
    lg.wanted = tonumber(love.filesystem.read("letters.txt") or "") or A.usual_letters
  end
  UI.start(Files.load)
  love.keyboard.setKeyRepeat(true)
  local first
  if not options.quiet then
    local text = love.filesystem.read("packs.txt") or ""
    for folder in text:gmatch("[^\r\n]+") do A.recent[#A.recent + 1] = folder end
    -- An empty first line stands there until a pack was drawn once: the start before this one ended too early for that.
    first = not text:find("^[\r\n]") and A.recent[1] or nil
    if text ~= "" and not text:find("^[\r\n]") then love.filesystem.write("packs.txt", "\n" .. text) end
  end
  A.load_rig()
  local painter = not options.quiet and love.filesystem.read("painter.txt")
  if painter and (painter == "" or Files.is_file(painter)) then A.set_painter(painter) end
  local folder = options.pack or first
  -- what was open in it at the end of the last time
  local at, last = ((not options.quiet and love.filesystem.read("last.txt")) or ""):match("^([^\n]+)\n(.+)$")
  if not (folder and at == Files.absolute(folder)) then last = nil end
  if not (folder and A.open_pack(folder, options.creature or options.plan or last)) then
    local why = folder and A.message
    A.open_pack(Files.packs[1].folder)
    if why then A.message = why end
  end
end

return A
