-- Changes to poses as they are written: frames that name parts, sets that lean on other sets.
-- Nothing here draws or reads files.
local Edit = {}

local function copy(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do out[k] = copy(v) end
  return out
end
Edit.copy = copy

local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end
Edit.same = same

local REST = { turn = 0, x = 0, y = 0, long = 1, wide = 1, size = 1, bend = 0, straight = 0 }
Edit.REST = REST
local STEP = { turn = 1, x = 0.5, y = 0.5, bend = 1, h = 0.5, order = 1 }

-- To what the eye can tell apart: whole degrees, half pixels, hundredths of a stretch.
function Edit.round(key, v)
  local step = STEP[key] or 0.01
  v = math.floor(v / step + 0.5) * step
  if step < 0.1 then v = tonumber(("%.2f"):format(v)) end
  return v == 0 and 0 or v
end

-- `names` knows what a name in a frame stands for: { [name] = { side, pair, link, flip, other, general = { names that mean it too } } }
function Edit.names(K)
  local parts, limbs, names = K.parts, K.limbs, {}
  local function general(name, wider, info)
    names[name] = names[name] or { side = info.side, pair = info.pair, link = info.link, general = {} }
    for _, w in ipairs(wider) do if w ~= name then table.insert(names[name].general, w) end end
  end
  for _, p in ipairs(parts) do
    local mark = p.side == 1 and "L" or p.side == -1 and "R" or ""
    -- "armL" can be a part of its own, with no other side and no "arm"
    local wider, pair = { p.base }, p.side ~= 0 and (not K.groups or K.groups[p.base] ~= nil and K.groups[p.base .. mark] ~= nil and p.name ~= p.base)
    if not names[p.base] then general(p.base, {}, { side = 0, pair = pair }) end
    if p.link and p.link > 0 then
      local link = p.base .. p.link
      if pair then
        if not names[link] then general(link, { p.base }, { side = 0, pair = true, link = p.link }) end
        if not names[p.base .. mark] then general(p.base .. mark, { p.base }, { side = p.side }) end
        wider = { p.base, p.base .. mark, link }
      end
    end
    if not names[p.name] then general(p.name, wider, { side = p.side, link = p.link }) end
    names[p.name].flip = K.rest and K.rest[p.index or 0] and K.rest[p.index].flip
  end
  for name in pairs(limbs or {}) do
    local base, mark = name:match("^(.-)([LR])$")
    if base and limbs[base .. "L"] and limbs[base .. "R"] then
      names[base] = names[base] or { side = 0, pair = true, general = {} }
      names[name] = names[name] or { side = mark == "L" and 1 or -1, general = { base } }
    else
      names[name] = names[name] or { side = 0, general = {} }
    end
  end
  -- What is said of a group is said of each name in it: it stands right before that name, groups by the alphabet.
  local groups = {}
  for name in pairs(K.named or {}) do groups[#groups + 1] = name end
  table.sort(groups)
  for name, n in pairs(names) do
    local chain, last = n.general, #n.general + 1
    n.general = {}
    for i = 1, last do
      local own = chain[i] or name
      for _, group in ipairs(groups) do
        for _, m in ipairs(K.named[group]) do if m == own then table.insert(n.general, group) break end end
      end
      if i < last then table.insert(n.general, own) end
    end
  end
  for _, group in ipairs(groups) do
    local base, m = group:match("^(.-)[LR]$"), K.named[group]
    local sided = base and K.named[base] and true or false
    names[group] = { side = sided and (group:sub(-1) == "L" and 1 or -1) or 0, pair = false, general = sided and { base } or {}, members = m }
  end
  for name, n in pairs(names) do
    if n.side ~= 0 then
      local at = name:gsub(n.side == 1 and "L(%d*)$" or "R(%d*)$", (n.side == 1 and "R" or "L") .. "%1")
      n.other = names[at] and at or nil
    end
  end
  -- Whether a group turned round is a group again: "swaps" when its names have two sides, "middle" when none has.
  for _, group in ipairs(groups) do
    local g, there, sides, middles = names[group], {}, 0, 0
    for _, m in ipairs(names[g.other or group].members) do there[m] = true end
    for _, m in ipairs(g.members) do
      local n = names[m] or {}
      if n.other or n.pair then sides = sides + 1 elseif not n.flip then middles = middles + 1 end
      if not there[n.other or m] then sides = -1e3 end
    end
    g.turns = sides == #g.members and #names[g.other or group].members == sides and "swaps" or middles == #g.members and "middle" or nil
    g.pair = g.side == 0 and g.turns == "swaps"
  end
  return names
end

-- What the game would use of a frame's entry or of the head of a set: Edit.clean(t, "frame" or "set") leaves out what is
-- misspelt or of the wrong kind. The rig's own; it is put here when the rig is read.
function Edit.clean(t) return copy(t) end

-- A frame as the game reads it, `from` and `mirror` beside the names.
local function tidy(frame)
  local out = {}
  for name, entry in pairs(type(frame) == "table" and frame or {}) do
    if name == "from" or name == "mirror" then out[name] = entry
    elseif type(name) == "string" and type(entry) == "table" then out[name] = Edit.clean(entry, "frame")
    elseif type(name) == "string" and type(entry) == "number" then out[name] = entry end
  end
  return out
end

local function open(entry)
  if type(entry) == "number" then return { turn = entry } end
  return type(entry) == "table" and copy(entry) or {}
end

local function close(entry)
  if next(entry) == nil then return nil end
  if entry.turn and next(entry, next(entry)) == nil then return entry.turn end
  return entry
end

local function lay(under, over)
  local out = open(under)
  for k, v in pairs(open(over)) do out[k] = v end
  return out
end

-- What a frame says about a name, the wider names first and the nearest one on top.
function Edit.get(names, frame, name)
  local out = {}
  for _, wider in ipairs(names[name] and names[name].general or {}) do out = lay(out, frame[wider]) end
  return lay(out, frame[name])
end

-- The group that says a value of a name, that value, and whether it counts or a nearer name has its own. nil: none does.
function Edit.group(names, frame, name, key)
  local group, value, counts
  for _, w in ipairs(names[name] and names[name].general or {}) do
    local v = open(frame[w])[key]
    if v ~= nil then
      if names[w].members then group, value, counts = w, v, true else counts = false end
    end
  end
  if group then return group, value, counts and open(frame[name])[key] == nil end
end

-- One value of one name. nil, or what it is at rest anyway, takes it out of the frame; where a wider name says something
-- else, the value at rest is written. rest: that value, where it isn't the same for all parts.
function Edit.put(names, frame, name, key, v, rest)
  if rest == nil then rest = REST[key] end
  local entry, wider = open(frame[name]), {}
  for _, w in ipairs(names[name] and names[name].general or {}) do wider = lay(wider, frame[w]) end
  if v == nil and wider[key] ~= nil then v = rest end
  if wider[key] == nil and (same(v, rest) or v == false and rest == nil) or same(v, wider[key]) then v = nil end
  entry[key] = v
  frame[name] = close(entry)
end

-- The keys that groups say of a name.
local function grouped(names, frame, name, keys)
  for _, w in ipairs(names[name].general) do
    if names[w].members then for key in pairs(open(frame[w])) do keys[key] = true end end
  end
  return keys
end
-- Has a name mean `values` in spite of what its groups say; what isn't among them is as at rest.
local function settle(names, frame, name, values, keys, rest)
  local now, entry = Edit.get(names, frame, name), open(frame[name])
  for key in pairs(keys) do
    local v = values[key]
    if v == nil and rest then v = rest(key) end
    if v == nil then v = REST[key] end
    if v ~= nil and not same(now[key], v) then entry[key] = v end
  end
  frame[name] = close(entry)
end

-- Takes a name out of the frame. What was said for both sides stays said for the other one, and what a group says stays in
-- its line. rest(key): the value at rest.
function Edit.forget(names, frame, name, rest)
  local n, own = names[name], {}
  for _, wider in ipairs(n.general) do if not names[wider].members then own[#own + 1] = wider end end
  frame[name] = nil
  if n.other and #own == 1 and frame[own[1]] ~= nil then
    local kept = Edit.get(names, frame, n.other)
    frame[n.other], frame[own[1]] = close(lay(frame[own[1]], frame[n.other])), nil
    settle(names, frame, n.other, kept, grouped(names, frame, n.other, {}))
  end
  settle(names, frame, name, {}, grouped(names, frame, name, {}), rest)
end

-- The same for the other side. Both alike are written once, without a side.
function Edit.other_side(names, frame, name, rest)
  local n = names[name]
  if not (n and n.other) then return false end
  local values = Edit.get(names, frame, name)
  local keys = grouped(names, frame, n.other, grouped(names, frame, name, {}))
  local base = name:gsub("[LR](%d*)$", "%1")
  if names[base] and names[base].pair then
    frame[base] = close(lay(frame[base], frame[name]))
    frame[name], frame[n.other] = nil, nil
  else
    frame[n.other] = copy(frame[name])
  end
  settle(names, frame, name, values, keys, rest)
  settle(names, frame, n.other, values, keys, rest)
  return true
end

-- A frame with what it says of groups said of each name in them, as the game reads it.
local function spelled(names, frame)
  local groups, told, out = {}, {}, {}
  for name, entry in pairs(frame) do
    if names[name] and names[name].members then groups[#groups + 1] = name else out[name] = copy(entry) end
  end
  table.sort(groups)
  for _, group in ipairs(groups) do
    for _, m in ipairs(names[group].members) do told[m] = lay(told[m], frame[group]) end
  end
  for m, entry in pairs(told) do out[m] = close(lay(entry, out[m])) end
  return out
end
-- Lays a frame over another one. A group in it goes over what the names in it were told below, so there it is spelled out.
local function lay_frame(names, under, frame)
  for name in pairs(frame) do
    local members, clash = names[name] and names[name].members, false
    for _, m in ipairs(members or {}) do clash = clash or under[m] ~= nil end
    for other in pairs(members and under or {}) do clash = clash or other ~= name and names[other] and names[other].members ~= nil end
    if clash then frame = spelled(names, frame) break end
  end
  for name, entry in pairs(frame) do
    if name ~= "from" and name ~= "mirror" then under[name] = under[name] ~= nil and close(lay(under[name], entry)) or copy(entry) end
  end
end

local function turned(entry, flip)
  if type(entry) == "number" then return entry == 0 and 0 or -entry end
  local out = copy(entry)
  if type(out) ~= "table" then return out end
  local function negate(t, k) if type(t) == "table" and type(t[k]) == "number" and t[k] ~= 0 then t[k] = -t[k] end end
  for _, k in ipairs({ "turn", "x", "bend" }) do negate(out, k) end
  for i = 1, type(out.bends) == "table" and #out.bends or 0 do negate(out.bends, i) end
  negate(out.wave, 1)
  negate(out.to, 1)
  if out.bow then out.bow = out.bow == "out" and "in" or "out" end
  if out.art or out.flip ~= nil then
    if out.flip == nil then out.flip = flip end
    out.flip = not out.flip
  end
  return out
end

function Edit.mirrored(names, frame)
  local out = {}
  for name in pairs(frame) do
    if names[name] and names[name].members and not names[name].turns then frame = spelled(names, frame) break end
  end
  for name, entry in pairs(frame) do
    local n = names[name]
    if name == "from" or name == "mirror" then out[name] = entry
    elseif n and n.other then out[n.other] = copy(entry)
    elseif n and n.side ~= 0 then -- there is nothing on the other side that could take it
    elseif n and n.side == 0 and not n.pair then out[name] = turned(entry, n.flip)
    else out[name] = copy(entry) end
  end
  return out
end

-- The body at rest -----------------------------------------------------------------------------------------------------

local AT_REST = { turn = 0, long = 1, wide = 1, size = 1, bend = 0, straight = 0, order = 20, h = 4, alpha = 1, hide = false, flip = false, glow = false,
  links = 1, taper = 1, at = { 0, 0 } }
Edit.AT_REST = AT_REST
-- What a row says of these is about the row; a link has its own. The first link carries the row's turn and size.
local OF_ROW = { turn = true, size = true, bend = true, bends = true, wave = true, straight = true }

-- Tables of parts, one laid over the other as the game does it.
function Edit.defs(layers, top)
  local out = {}
  for i = 1, top or #layers do
    for name, d in pairs(layers[i]) do
      if type(name) == "string" and (not d or type(d) == "table" or type(d) == "number") then out[name] = d and (out[name] and lay(out[name], d) or open(d)) end
    end
  end
  return out
end

-- What is said about a name at rest, the wider names first.
function Edit.rest(names, defs, name)
  local out, n = {}, names[name]
  local function add(w)
    if not defs[w] then return end
    local d = open(defs[w])
    if n and n.link and not (names[w] and names[w].link) then
      for k in pairs(OF_ROW) do if not (n.link == 1 and (k == "turn" or k == "size")) then d[k] = nil end end
    end
    out = lay(out, d)
  end
  for _, wider in ipairs(n and n.general or {}) do add(wider) end
  add(name)
  return out
end

-- One value of one name in layer `top`. nil, or what it is without this layer, takes it out.
function Edit.put_rest(names, layers, top, name, key, v)
  local sets = layers[top]
  local entry = open(sets[name])
  entry[key] = nil
  sets[name] = close(entry)
  if v == nil then return end
  local now = Edit.rest(names, Edit.defs(layers, top), name)[key]
  if now == nil then now = AT_REST[key] end
  if not same(v, now) then
    entry[key] = v
    sets[name] = close(entry)
  end
end

-- Sets that lean on others, written out. `layers`: tables of sets, the nearest one last. All of this reads as the rig does.

-- The set of a name, looked for from layer `top` down: { set, name, level }. One that is `false` hides those below it;
-- what is no table isn't there.
local function find(layers, name, top)
  for l = top, 1, -1 do
    local set = layers[l][name]
    if set == false then return nil end
    if type(set) == "table" then return { set = set, name = name, level = l } end
  end
end

-- The name of the set this one leans on, or nil, and whether it is the other one's mirror image.
function Edit.leans(set)
  if type(set) ~= "table" then return nil end
  local mirror = type(set.mirror) == "string"
  return type(set.like) == "string" and set.like or mirror and set.mirror or nil, mirror
end

-- The set another one names. Its own name means the one below it.
local function named(layers, node, other) return find(layers, other, other == node.name and node.level - 1 or #layers) end
local function under(layers, node)
  local other = Edit.leans(node.set)
  return other and named(layers, node, other)
end

local DEEP = 20
local function count(layers, node, deep)
  local below = deep < DEEP and under(layers, node)
  return math.max(#node.set, below and count(layers, below, deep + 1) or 0)
end

-- One frame, with what it starts from.
local function frame_at(names, layers, node, f, deep)
  if deep > DEEP then return {} end
  local own, out = tidy(node.set[f]), nil
  if own.from then
    local other, k = tostring(own.from):match("^([^:]+):?(%d*)$")
    k = tonumber(k) or 1
    local to = other == node.name and k ~= f and node or other and named(layers, node, other)
    if to and k <= count(layers, to, 0) then
      out = frame_at(names, layers, to, k, deep + 1)
      if own.mirror then out = Edit.mirrored(names, out) end
    end
  else
    local to, _, mirror = under(layers, node), Edit.leans(node.set)
    if to and f <= count(layers, to, 0) then
      out = frame_at(names, layers, to, f, deep + 1)
      if mirror then out = Edit.mirrored(names, out) end
    end
  end
  out = out or {}
  lay_frame(names, out, own)
  if own.mirror and not own.from then out = Edit.mirrored(names, out) end
  return out
end

-- Everything a set says beside its frames.
local function head(names, layers, node, deep)
  local below, out = deep < DEEP and under(layers, node), {}
  if below then
    out = head(names, layers, below, deep + 1)
    local with = names[out.with or ""]
    if select(2, Edit.leans(node.set)) then out.with = with and with.other or out.with end
  end
  local own = Edit.clean(node.set, "set")
  if own.every or own.step or own.times then out.every, out.step, out.times = nil, nil, nil end
  for k, v in pairs(own) do if type(k) == "string" and k ~= "like" and k ~= "mirror" then out[k] = copy(v) end end
  return out
end

-- A set with every frame written out, or nil. `top`: the layer to look from, the last one if unset.
function Edit.expand(names, layers, name, top)
  local node = find(layers, name, top or #layers)
  if not node then return nil end
  local out = head(names, layers, node, 0)
  for f = 1, count(layers, node, 0) do out[f] = frame_at(names, layers, node, f, 0) end
  return out
end

-- The layer a set is taken from and how it is written there: level, set. `false` is a set that was taken out.
function Edit.source(layers, name)
  for l = #layers, 1, -1 do
    local set = layers[l][name]
    if set == false or type(set) == "table" then return l, set end
  end
end

-- A sheet's painting -----------------------------------------------------------------------------------------------------

local function plain(v) return type(v) == "number" and v == v and math.abs(v) < 1e6 end
local function point(v) return type(v) == "table" and plain(v[1]) and plain(v[2]) and v or nil end

-- What can be used of an entry of parts.lua, or nil: { x, y, w, h } or { image }, and at, to, spine where they are written.
-- `spine` is the entry's own list, so its points can be moved.
function Edit.painting(e)
  if type(e) ~= "table" then return nil end
  local p = {}
  if e.image ~= nil then
    if type(e.image) ~= "string" then return nil end
    p.image, p.at, p.to = e.image, point(e.at), point(e.to)
  else
    for i = 1, 4 do if not plain(e[i]) then return nil end end
    if e[3] < 1 or e[4] < 1 or e[3] > 16384 or e[4] > 16384 then return nil end
    p.x, p.y, p.w, p.h, p.at, p.to = e[1], e[2], e[3], e[4], point({ e[5], e[6] }), point({ e[7], e[8] })
  end
  local line = type(e.spine) == "table" and #e.spine > 1
  for i = 1, line and #e.spine or 0 do line = line and point(e.spine[i]) ~= nil end
  p.spine = line and e.spine or nil
  return p
end

-- Painted pixels to one of the plan; 2 where nothing usable is written.
function Edit.art(v)
  v = tonumber(v)
  return plain(v) and v > 0 and v or 2
end

-- Frames in and out; what counts frames moves along.
local COUNTS = { "hit", "warn", "act", "after" }
local function shift(set, from, by)
  local function one(v) return (type(v) == "number" and v >= from) and math.max(1, v + by) or v end
  for _, k in ipairs(COUNTS) do
    if type(set[k]) == "table" then for i, v in ipairs(set[k]) do set[k][i] = one(v) end else set[k] = one(set[k]) end
  end
end

function Edit.insert(set, at, frame)
  table.insert(set, at, frame)
  if type(set.times) == "table" then table.insert(set.times, at, set.times[at - 1] or set.times[1] or 0.1) end
  shift(set, at, 1)
end

function Edit.remove(set, at)
  if #set < 2 then return false end
  table.remove(set, at)
  if type(set.times) == "table" then table.remove(set.times, at) end
  for _, k in ipairs(COUNTS) do
    if type(set[k]) == "table" then
      for i = #set[k], 1, -1 do if set[k][i] == at then table.remove(set[k], i) end end
      if #set[k] == 0 then set[k] = nil elseif #set[k] == 1 then set[k] = set[k][1] end
    elseif set[k] == at then set[k] = nil end
  end
  shift(set, at + 1, -1)
  return true
end

-- A frame is the hit or isn't. Several hits are a list.
function Edit.hit(set, at)
  local hits, found = {}, false
  for _, v in ipairs(type(set.hit) == "table" and set.hit or { set.hit }) do
    if v == at then found = true elseif type(v) == "number" then hits[#hits + 1] = v end
  end
  if not found then hits[#hits + 1] = at end
  table.sort(hits)
  set.hit = #hits > 1 and hits or hits[1]
end

-- Seconds of one frame.
function Edit.time(set, i)
  if type(set.times) == "table" then return set.times[i] or set.times[#set.times] end
  return set.times
end

function Edit.set_time(set, i, v)
  local t = {}
  for k = 1, #set do t[k] = tonumber(Edit.time(set, k)) or 0.1 end
  t[i] = v
  local alike = true
  for k = 2, #t do alike = alike and t[k] == t[1] end
  set.times = alike and t[1] or t
end

return Edit
