-- One creature or plan that is open: the files it is made of, from the plan it starts from up to its own,
-- what was changed in them, undoing it, and saving.
local File, Edit, InPlace = require("posefile"), require("edit"), require("inplace")
local Doc = {}
Doc.__index = Doc

local UNDO = 100
-- Doc.laid(defaults, creature) is the rig's; it is put here when the rig is read.
Doc.DEFAULTS = "creatures/defaults.lua"
local written = {}     -- what was saved from here, by file; anything else on the disk is kept as .bak first

-- A plan by its name, in the pack itself, then in Modular Creatures; "other:strider" in another pack.
function Doc.find_plan(files, pack, ref)
  local id, name = tostring(ref):match("^(.-):(.+)$")
  local where = id and { files.pack(id) } or { pack, files.packs[1] }
  for _, p in ipairs(where) do
    name = name or tostring(ref)
    if files.read(p, "plans/" .. name .. "/plan.lua") then return p, name end
  end
end

function Doc:read(pack, path)
  local text = self.files.read(pack, path)
  self.watch[#self.watch + 1] = { pack = pack, path = path, text = text }
  if not text then return nil end
  local t, err = File.load(text, path)
  if not t then self.broken[#self.broken + 1] = err end
  return t, text
end

-- A file that can be changed here. form: "poses", "rest", "sheet" or "rules" (creature.lua); `sets` is what it says.
function Doc:file(form, pack, path)
  local sets, text = self:read(pack, path)
  local l = { form = form, pack = pack, path = path, id = pack.id .. ":" .. path, sets = sets or {}, text = text, unread = not sets and self.files.read(pack, path) ~= nil }
  if form == "sheet" or form == "rules" then l.before = Edit.copy(l.sets) end
  l.mark = {}         -- the same as long as nobody else changes the file
  l.clean = Doc.text(l)
  self.all[#self.all + 1] = l
  return l
end

-- What the file has to say, without the notes at its top. Of a sheet the whole text.
function Doc.text(l, header)
  if l.form == "poses" then return File.dump(l.sets, header) end
  if l.form == "rest" then return File.dump_rest(l.sets, header) end
  if Edit.same(l.sets, l.before) then return l.text end
  if l.form == "rules" then
    -- after a step back from how it was written then, with the notes that a save took out meanwhile
    local from = l.back or { l.text, l.before }
    local text, why = InPlace.patch(from[1], from[2], l.sets, Edit.same, function(t) return (File.load(t, l.path)) end)
    l.stuck = why
    return text or l.text
  end
  return File.patch(l.text, l.before, l.sets, Edit.same)
end

-- The parts and the poses that a plan.lua or creature.lua holds itself, and the files beside it that go over them.
function Doc:layer(pack, folder, title, t)
  self.parts[#self.parts + 1] = { sets = type(t.parts) == "table" and t.parts or {}, path = folder .. title, fixed = true }
  local rest = self:file("rest", pack, folder .. "rest.lua")
  self.parts[#self.parts + 1] = rest
  if type(t.poses) == "table" then self.layers[#self.layers + 1] = { sets = t.poses, title = title, path = folder .. title, fixed = true } end
  local l = self:file("poses", pack, folder .. "poses.lua")
  self.layers[#self.layers + 1] = l
  return l, rest
end

function Doc:plan_layers(pack, name, deep)
  local folder = "plans/" .. name .. "/"
  local t = self:read(pack, folder .. "plan.lua")
  if not t then return nil end
  self:shared_sheets(pack, t.sheets)
  self:sheet(pack, folder)
  if type(t.like) == "string" and deep < 9 then
    local p, n = Doc.find_plan(self.files, pack, t.like)
    if p then self:plan_layers(p, n, deep + 1) end
  end
  return self:layer(pack, folder, "plan.lua", t)
end

-- The folders of paintings, in the order in which they are looked through; each once.
function Doc:sheet(pack, folder)
  for _, s in ipairs(self.sheets) do if s.pack == pack and s.folder == folder then return end end
  self.sheets[#self.sheets + 1] = { pack = pack, folder = folder }
end
-- Those that a plan or creature names: in its own pack, then in Modular Creatures.
function Doc:shared_sheets(pack, names)
  for _, sheet in ipairs(type(names) == "table" and names or {}) do
    local id, s = tostring(sheet):match("^(.-):(.+)$")
    local folder, at = "sheets/" .. (s or tostring(sheet)) .. "/", id and self.files.pack(id) or pack
    local first = self.files.packs[1]
    if not id and not self.files.read(pack, folder .. "parts.lua") and self.files.read(first, folder .. "parts.lua") then at = first end
    self:sheet(at, folder)
  end
end

-- What the pack lays under all its creatures ------------------------------------------------------------------------

-- Whether what stands at this place comes from the pack's defaults.lua: "poses", "slash".
function Doc:from_pack(...)
  local d, w = self.under, self.said
  if not d then return false end
  for _, key in ipairs({ ... }) do
    if type(d) ~= "table" or w ~= nil and type(w) ~= "table" then return false end
    d = d[key]
    if w then w = w[key] end
  end
  return d ~= nil and w == nil
end

-- The same for a key of a part, whose number alone is its turn.
function Doc:part_from_pack(name, key)
  local d = self.under and type(self.under.parts) == "table" and self.under.parts[name]
  if type(d) == "number" then return key == "turn" and self:from_pack("parts", name) end
  return self:from_pack("parts", name, key == "x" and "at" or key == "y" and "at" or key)
end

-- Every value that comes from there: { "body.frail = 0", ... }.
function Doc:pack_values()
  local out = {}
  local function add(d, w, at)
    local names = {}
    for key in pairs(d) do names[#names + 1] = key end
    table.sort(names, function(a, b) return tostring(a) < tostring(b) end)
    for _, key in ipairs(names) do
      local v, own = d[key], w and w[key]
      if type(v) == "table" and at ~= "poses." and #v == 0 and next(v) and (own == nil or type(own) == "table" and #own == 0) then add(v, own, at .. tostring(key) .. ".")
      elseif own == nil then out[#out + 1] = at == "poses." and "poses." .. tostring(key) or (at .. tostring(key)):gsub("^brain%.preset$", "brain") .. " = " .. File.value(v) end
    end
  end
  if self.under then add(self.under, self.said, "") end
  return out
end

-- The file in which a set stands.
function Doc:file_of(layer, name)
  return layer.fixed and layer.path:find("creature%.lua$") and self:from_pack("poses", name) and self.DEFAULTS or layer.path
end

-- What creature.lua says now, over what the pack lays under all of them.
function Doc:lay_rules()
  self.written = self.ruled.sets
  self.data = Doc.laid(self.defaults, self.written)
  self.said, self.under = Doc.laid(nil, self.written), self.defaults and Doc.laid(nil, self.defaults)
end

-- what: "creature" or "plan"
function Doc.open(files, pack, what, name)
  local doc = setmetatable({ files = files, pack = pack, what = what, name = name, all = {}, layers = {}, parts = {}, watch = {}, broken = {}, sheets = {}, damaged = {}, undo = {}, redo = {} }, Doc)
  if what == "plan" then
    doc.plan_name = pack.id .. ":" .. name
    doc.data = { name = name, plan = doc.plan_name }
    doc.plan, doc.plan_rest = doc:plan_layers(pack, name, 0)
  else
    local folder = "creatures/" .. name .. "/"
    doc.folder = folder
    local ruled = doc:file("rules", pack, folder .. "creature.lua")
    if ruled.text and not ruled.unread then
      doc.ruled, doc.written = ruled, ruled.sets
      ruled.locked = select(2, InPlace.can(ruled.text))
      doc.coded = files.read(pack, folder .. "rules.lua") ~= nil
    end
    doc.defaults = doc:read(pack, Doc.DEFAULTS)
    if doc.written then
      doc:lay_rules()
      doc:sheet(pack, folder)
      doc:shared_sheets(pack, doc.data.sheets)
      local p, n = Doc.find_plan(files, pack, doc.data.plan)
      if p then
        doc.plan_name = p.id .. ":" .. n
        doc.plan, doc.plan_rest = doc:plan_layers(p, n, 0)
      end
      doc.own, doc.own_rest = doc:layer(pack, folder, "creature.lua", doc.data)
    end
  end
  for _, s in ipairs(doc.sheets) do
    s.files = doc:pictures(s)
    if s.files:find("|parts.lua|", 1, true) then
      s.file = doc:file("sheet", s.pack, s.folder .. "parts.lua")
      if type(s.file.sets.pieces) ~= "table" then s.file = nil doc.all[#doc.all] = nil end
    end
    for f in s.files:gmatch("[^|]+%.png") do
      doc.watch[#doc.watch + 1] = { pack = s.pack, path = s.folder .. f, text = files.read(s.pack, s.folder .. f), picture = true }
      if files.damaged(s.pack, s.folder .. f) then doc.damaged[#doc.damaged + 1] = s.folder .. f .. ": " .. files.DAMAGED end
    end
  end
  return doc
end

-- The files of a sheet's folder that have to do with paintings, as "|parts.lua|parts.png|".
function Doc:pictures(s)
  local out = "|"
  for _, f in ipairs(self.files.list(s.pack, s.folder:sub(1, -2))) do if f:match("%.png$") or f == "parts.lua" then out = out .. f .. "|" end end
  return out
end

function Doc:sets()
  local out = {}
  for i, l in ipairs(self.layers) do out[i] = l.sets end
  return out
end

-- The layer a set is taken from, and how it is written there.
function Doc:source(name)
  local i, set = Edit.source(self:sets(), name)
  if i then return self.layers[i], set, i end
end

-- The sets as a file and those before it have them.
function Doc:sets_to(layer)
  local out = {}
  for i, l in ipairs(self.layers) do
    out[i] = l.sets
    if l == layer then break end
  end
  return out
end

-- Where a change of this set goes: into the creature when it has the set already or when only it is to change; also when
-- the set leans on one that the creature has itself, or its version would become everybody's.
function Doc:target(name, only)
  if self.own and (only or not self.plan) then return self.own end
  local from = self:source(name)
  if self.own and from then
    if from == self.own or from.path:match("creature%.lua$") then return self.own end
    if not Edit.same(self:expanded(name), Edit.expand(self.names, self:sets_to(self.plan), name)) then return self.own end
  end
  return self.plan
end

function Doc:expanded(name) return Edit.expand(self.names, self:sets(), name) end

-- How everything is now. `place` is where the change is made, to be shown again with it.
function Doc:picture(place)
  local s = { place = place, files = {}, texts = {} }
  for _, l in ipairs(self.all) do
    s.files[l.id] = Edit.copy(l.sets)
    if l.form == "rules" then s.texts[l.id] = { l.now, l.mark } end
  end
  return s
end

-- Remembers how things are. Several changes with the same tag in a row are one step.
function Doc:step(tag, now, place)
  if tag and tag == self.tag and now - self.tag_at < 1 then self.tag_at = now return end
  self.tag, self.tag_at = tag, now
  self.undo[#self.undo + 1] = self:picture(place)
  if #self.undo > UNDO then table.remove(self.undo, 1) end
  self.redo = {}
end

local function go(doc, from, to)
  -- a step that changed nothing, or only a file that isn't used any more, isn't one
  local s, differs
  repeat
    s, differs = table.remove(from), false
    for _, l in ipairs(s and doc.all or {}) do differs = differs or s.files[l.id] and not Edit.same(s.files[l.id], l.sets) end
  until differs or not s
  if not s then return nil end
  doc.tag = nil
  to[#to + 1] = doc:picture(s.place)
  for _, l in ipairs(doc.all) do
    l.sets = s.files[l.id] or l.sets
    local t = s.texts[l.id]
    l.back = t and t[1] and t[2] == l.mark and { t[1], Edit.copy(l.sets) } or nil
  end
  doc:touched()
  -- a creature.lua that got code in it meanwhile is shown as it is
  for _, l in ipairs(doc.all) do if l.stuck then l.sets, l.stuck = Edit.copy(l.before), nil end end
  return s.place or {}
end
function Doc:back() return go(self, self.undo, self.redo) end
function Doc:forward() return go(self, self.redo, self.undo) end

function Doc:touched()
  self.changed = false
  for _, l in ipairs(self.all) do
    l.now = Doc.text(l)
    l.dirty = l.now ~= l.clean
    self.changed = self.changed or l.dirty
  end
end

-- The body at rest -----------------------------------------------------------------------------------------------------

local function level(doc, file) for i, l in ipairs(doc.parts) do if l == file then return i end end end

function Doc:part_layers()
  local out = {}
  for i, l in ipairs(self.parts) do out[i] = l.sets end
  return out
end

-- Where a change of a part at rest goes: into the creature when only it is to change, when the plan doesn't know the
-- part, or when the creature's own files say this already and would win. base_of: from a name to the part it means.
function Doc:rest_target(name, key, only, base_of)
  if not self.own_rest or not self.plan_rest then return self.own_rest or self.plan_rest end
  if only then return self.own_rest end
  local base, at = base_of(name), level(self, self.plan_rest)
  if not Edit.defs(self:part_layers(), at)[base] then return self.own_rest end
  for i = at + 1, #self.parts do
    for other, d in pairs(self.parts[i].sets) do
      if type(other) == "string" and base_of(other) == base and (d == false or key == "turn" and type(d) == "number" or type(d) == "table" and d[key] ~= nil) then return self.own_rest end
    end
  end
  return self.plan_rest
end

function Doc:put_rest(file, name, key, v) Edit.put_rest(self.names, self:part_layers(), level(self, file), name, key, v) end

-- What a file and those before it make of the parts; `without`: those before it alone.
function Doc:defs(file, without) return Edit.defs(self:part_layers(), level(self, file) - (without and 1 or 0)) end

-- The set as it is written in the file that is changed, there to be changed. A set from somewhere else is copied
-- first; `frames` also writes out what leans on another set.
function Doc:own_set(name, only, frames)
  local target = self:target(name, only)
  local from, raw = self:source(name)
  if type(raw) ~= "table" then
    raw = { {} }
    target.sets[name] = raw
  elseif from ~= target then
    raw = (Edit.leans(raw) == name or frames and Edit.leans(raw)) and self:expanded(name) or Edit.copy(raw)
    target.sets[name] = raw
  elseif frames and Edit.leans(raw) then
    raw = self:expanded(name)
    target.sets[name] = raw
  end
  if frames and #raw == 0 then raw[1] = {} end
  return raw, target, from ~= target and from or nil
end

-- One frame there to be changed, written out if it started from another one.
function Doc:own_frame(name, only, i)
  local set, target, from = self:own_set(name, only, true)
  if type(set[i]) == "table" and set[i].from then set[i] = self:expanded(name)[i] end
  if type(set[i]) ~= "table" then set[i] = {} end
  return set[i], set, target, from
end

-- Frames of the same file that start from this set are written out before its frames are counted anew.
function Doc:loosen(name, target)
  local layers = self:sets_to(target)
  for other, set in pairs(target.sets) do
    if type(set) == "table" then
      local all
      for i, f in ipairs(set) do
        if type(f) == "table" and type(f.from) == "string" and f.from:match("^[^:]+") == name then
          all = all or Edit.expand(self.names, layers, other)
          if all and all[i] then set[i] = all[i] end
        end
      end
    end
  end
end

-- Saves every file that was changed. `anyway`: also over what another program wrote meanwhile.
function Doc:save(anyway)
  local done, lost = {}, nil
  local function stop(text)
    self:touched()
    return nil, (#done > 0 and "Saved " .. table.concat(done, " and ") .. ", but no more: " or "") .. text
  end
  for _, l in ipairs(self.all) do
    if l.dirty then
      local now = self.files.read(l.pack, l.path)
      if l.unread then return stop(l.path .. " can't be read, so nothing is written over it. Mend it first.") end
      if now ~= l.text and not anyway then return nil, "foreign", l.path end
      local key = l.pack.folder .. "/" .. l.path
      if now and now ~= written[key] then
        local ok, err = self.files.write(l.pack, l.path .. ".bak", self.files.read(l.pack, l.path, true))
        if not ok then return stop(l.path .. " isn't saved, since the old one can't be kept as .bak: " .. err) end
        if l.form ~= "rules" and (l.form ~= "sheet" or select(2, File.patch(l.text, l.before, l.sets, Edit.same))) then lost = lost or File.loses(now) end
      end
      local text = Doc.text(l, File.header(now or ""))
      local back, fault = File.load(text, l.path)
      if not back or Doc.text({ form = l.form, sets = back, before = back, text = l.now }) ~= l.now then return stop(l.path .. " isn't saved: it couldn't be read again. " .. tostring(fault or "")) end
      local ok, err = self.files.write(l.pack, l.path, text)
      if not ok then return stop(l.path .. " can't be saved: " .. err) end
      written[key] = text
      l.text, l.before, l.back = text, l.before and Edit.copy(l.sets) or nil, nil
      l.clean, l.dirty = Doc.text(l), false
      for _, w in ipairs(self.watch) do if w.pack == l.pack and w.path == l.path then w.text = text end end
      done[#done + 1] = l.path
    end
  end
  self:touched()
  return done, lost
end

local function finished(w, text)
  return not w.picture or (text or ""):sub(-12):find("IEND", 1, true) or not (text or ""):find("^\137PNG")
end

-- What other programs changed since the last look: a list of paths, and the pose files changed on both sides.
function Doc:look()
  local changed, both = {}, {}
  for _, w in ipairs(self.watch) do
    local text = self.files.read(w.pack, w.path)
    if text ~= w.text and finished(w, text) then
      w.text = text
      local mine
      for _, l in ipairs(self.all) do if l.dirty and not l.unread and l.pack == w.pack and l.path == w.path then mine = true end end
      table.insert(mine and both or changed, w.path)
    end
  end
  for _, s in ipairs(self.sheets) do
    local now = self:pictures(s)
    if now ~= s.files then
      s.files = now
      changed[#changed + 1] = s.folder
    end
  end
  return changed, both
end

function Doc:same_file(l) for _, o in ipairs(self.all) do if o.id == l.id then return o end end end

-- The same creature read again. Changes that aren't saved and the steps back are kept. nil and what is broken when that
-- can't be; third: a file with changes that aren't saved and that the creature doesn't use any more.
function Doc:again()
  local new = Doc.open(self.files, self.pack, self.what, self.name)
  if #new.broken > 0 or not new.data or #new.layers == 0 then return nil, new.broken end
  for _, l in ipairs(self.all) do if l.dirty and not new:same_file(l) then return nil, {}, l.path end end
  new.undo, new.redo = self.undo, self.redo
  for _, l in ipairs(new.all) do
    local old = self:same_file(l)
    if old and old.unread then
      -- It couldn't be read until now, so nothing of it was known here: what was made meanwhile comes on top.
      local function over(mine)
        local out = Edit.copy(l.sets)
        for name, v in pairs(mine) do out[name] = v end
        return out
      end
      for _, steps in ipairs({ self.undo, self.redo }) do
        for _, s in ipairs(steps) do if s.files[l.id] then s.files[l.id] = over(s.files[l.id]) end end
      end
      old.sets, old.text, old.clean, old.unread = over(old.sets), l.text, l.clean, false
    end
    if old and (old.dirty or old.text == l.text) then l.mark, l.back = old.mark, old.back end
    if old and old.dirty then l.sets, l.text, l.clean, l.unread, l.before = old.sets, old.text, old.clean, old.unread, old.before end
  end
  new:touched()
  return new
end

return Doc
