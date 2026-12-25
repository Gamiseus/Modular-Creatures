-- The body at rest: the same handles and numbers as for a frame, written into rest.lua. While A.mode is "rest" these
-- functions stand in for those of the same name that change frames.
local Edit = require("edit")

return function(A)
  local Rest = {}

  local function base_of(name) return type(name) == "string" and A.Rig.parse(A.K.defs, name) or name end
  local function mark(p) return p.side == 1 and "L" or p.side == -1 and "R" or "" end

  -- The name that is written for a part: for both sides alike or for one, for its whole row or for the link.
  local function name_for(i, row, one)
    local p = A.K.parts[i]
    local pair = A.doc.names[p.base] and A.doc.names[p.base].pair
    return (A.K.defs[p.base] ~= nil and p.base or p.base .. mark(p)) .. (p.link and not row and p.link or "") .. (one and pair and mark(p) or ""), pair
  end

  local function first_link(i)
    local p = A.K.parts[i]
    for k, q in ipairs(A.K.parts) do if q.base == p.base and q.side == p.side and (q.link or 1) == 1 then return k end end
    return i
  end
  A.first_link = first_link

  function Rest.pick(i, limb)
    if not i then A.part, A.limb, A.row, A.one, A.name = nil, nil, false, false, nil return end
    local same = i == A.part and A.name
    A.part, A.limb = i, limb
    if same then return end
    A.row = A.K.parts[i].link ~= nil
    A.one = false
    -- a side that lies differently already is changed by itself
    A.one = A.K.defs[(name_for(i, true, true))] ~= nil and select(2, name_for(i)) or false
    A.name = name_for(i, A.row, A.one)
  end
  function Rest.pick_row()
    if not (A.part and A.K.parts[A.part].link) then return end
    A.row = not A.row
    A.name = name_for(A.part, A.row, A.one)
  end
  function A.pick_one(one) A.one = one A.name = name_for(A.part, A.row, one) end
  function A.is_pair(i) return select(2, name_for(i)) end

  -- A place of the body in the axes of a part, as `at` counts it.
  local function in_part(q, side, x, y)
    local l = A.lies[q]
    if not l then return side * x / A.rig.scale, y / A.rig.scale end
    local c, s = math.cos(l.angle), math.sin(l.angle)
    x, y = x - l.x, y - l.y
    return side * (x * c + y * s) / math.abs(l.sx), (y * c - x * s) / math.abs(l.sy)
  end
  local function hangs_at(i)
    i = first_link(i)
    local p, l = A.K.parts[i], A.lies[i]
    local x, y = in_part(p.parent, p.side == -1 and -1 or 1, l.x, l.y)
    return Edit.round("x", x), Edit.round("y", y)
  end

  function Rest.values(name)
    local v = Edit.rest(A.doc.names, A.K.defs, name)
    if type(v.at) == "table" then v.x, v.y = v.at[1], v.at[2] elseif v.at then v.x, v.y = hangs_at(A.part) end
    return v
  end
  function Rest.at_rest(key) if key == "x" or key == "y" then return 0 end return Edit.AT_REST[key] end

  -- What rest.lua says of a name, in the plan's and in the creature's.
  function A.said(name)
    local out = {}
    for _, file in ipairs({ A.doc.plan_rest, A.doc.own_rest }) do
      for k, v in pairs(Edit.rest(A.doc.names, Edit.defs({ file.sets }), name)) do out[k] = v end
    end
    if out.at then out.x, out.y = true, true end
    return out
  end

  function Rest.can_change()
    if A.playing then A.playing = nil A.show() end
    return true
  end

  local function sided(name)
    local n = A.doc.names[name]
    if not (n and n.pair) then return {} end
    return { name .. "L", name .. "R" }
  end
  local own_told
  local function put_for(name, key, v)
    local file = A.doc:rest_target(name, key, A.only, base_of)
    if file == A.doc.own_rest and A.doc.plan_rest and not A.only then own_told = file.path end
    A.doc:put_rest(file, name, key, v)
    -- what is said for one side alone would win over what is said for both
    for _, s in ipairs(sided(name)) do
      if type(A.K.defs[s]) == "table" and A.K.defs[s][key] ~= nil then A.doc:put_rest(file, s, key, v) end
    end
  end

  local function putter(snap)
    local v = Rest.values(A.name)
    local x, y = v.x or 0, v.y or 0
    return function(key, value)
      if key ~= "x" and key ~= "y" then return put_for(A.name, key, value) end
      if value == nil then return put_for(A.name, "at", nil) end
      if key == "x" then x = value else y = value end
      local at = { x, y }
      local p = A.K.parts[first_link(A.part)]
      if snap and p.parent > 0 then
        local up = A.lies[p.parent]
        local ex, ey = in_part(p.parent, p.side == -1 and -1 or 1, up.end_x, up.end_y)
        if math.abs(ex - x) < 1.2 and math.abs(ey - y) < 1.2 then at = "end" end
      end
      put_for(A.name, "at", at)
    end
  end

  -- One step: change(), then the body anew. What can't be shown is taken back.
  local function step(tag, change)
    if type(tag) == "table" then
      if not tag.stepped then A.doc:step(nil, A.now(), A.where()) tag.stepped = true end
    else A.doc:step(tag, A.now(), A.where()) end
    own_told = nil
    change()
    if A.refresh() then
      if own_told then A.say(("%s differs in this creature already, so only it is changed: %s"):format(A.name or "This part", own_told)) end
      return true
    end
    local why = A.notes[1] and A.notes[1].text
    A.doc:back()
    A.doc.redo = {}
    A.refresh()
    A.say(why or "That can't be done.", "bad")
  end

  function Rest.change(tag, how) step(tag, function() how(putter(type(tag) == "table")) end) end

  function Rest.try(how)
    local files, before = { A.doc.plan_rest, A.doc.own_rest }, {}
    for i = 1, 2 do if files[i] then before[i] = Edit.copy(files[i].sets) end end
    how(putter())
    A.refresh()
    return function()
      for i = 1, 2 do if files[i] then files[i].sets = before[i] end end
      A.refresh()
    end
  end

  -- The limb is turned so that its end comes to a place. How is asked of the rig, with a set that is there for a moment.
  function Rest.reach(tag, limb, x, y)
    local parts, sets = A.K.limbs[limb], (A.doc.own or A.doc.plan).sets
    local side = A.K.parts[parts[1]].side == -1 and -1 or 1
    local function angle(rig, i) return rig.pa[i] - (rig.pa[A.K.parts[i].parent] or 0) end
    sets.__reach = { every = 1, { [limb] = { to = { side * x / A.rig.scale, y / A.rig.scale } } } }
    A.refresh()
    local rig = A.Rig.new(A.id, A.look)
    A.Rig.dev.show(rig, "__reach", 1)
    sets.__reach = nil
    local now = A.Rig.new(A.id, A.look)
    step(tag, function()
      for _, i in ipairs(parts) do
        local name = name_for(i, true, A.one)
        local a = (angle(rig, i) - angle(now, i) + math.pi) % (2 * math.pi) - math.pi
        put_for(name, "turn", Edit.round("turn", (Rest.values(name).turn or 0) - side * math.deg(a)))
      end
    end)
  end

  -- What this side says for itself holds for both from now on.
  function Rest.other_side()
    if not A.part then A.say("Pick a part first.") return end
    if not A.one then A.say("Both sides change together here. Press \"This side\" to change one alone.") return end
    local own = A.K.defs[A.name]
    A.pick_one(false)
    step(nil, function() for key, v in pairs(type(own) == "table" and own or {}) do put_for(A.name, key, v) end end)
  end

  local function files() return { A.doc.own_rest, A.doc.plan_rest } end

  function Rest.forget_part()
    local found, added
    for _, file in ipairs(files()) do
      if not A.doc:defs(file, true)[base_of(A.name)] and file.sets[base_of(A.name)] then added = true
      else for _, name in ipairs({ A.name, unpack(sided(A.name)) }) do found = found or file.sets[name] ~= nil end end
    end
    if added then A.say(base_of(A.name) .. " was added here. \"Take away\" removes it.") return end
    if not found then A.say(A.name .. " lies as its file says.") return end
    step(nil, function()
      for _, file in ipairs(files()) do for _, name in ipairs({ A.name, unpack(sided(A.name)) }) do file.sets[name] = nil end end
    end)
  end

  -- Takes a part out. One that was added here goes with all that was added onto it, any other is written as false.
  function A.take_away()
    if not A.part then return end
    local p = A.K.parts[A.part]
    if p.parent == 0 then A.say("Everything hangs on " .. p.name .. ". It stays.", "bad") return end
    if p.link and not A.row then
      if p.link == 1 then A.row = true else
        local row = name_for(A.part, true, A.one)
        step(nil, function() put_for(row, "links", p.link - 1) end)
        A.say(("%s has %d links now."):format(row, p.link - 1))
        return
      end
    end
    local name = name_for(A.part, true, A.one)
    local file = A.doc:rest_target(name, nil, A.only, base_of)
    local gone = step(nil, function()
      local below, sets = A.doc:defs(file, true), file.sets
      local function out(n)
        local base = base_of(n)
        for other in pairs(Edit.copy(sets)) do if base_of(other) == base and (n == base or other == n) then sets[other] = nil end end
        if n ~= base or below[base] then sets[n] = false return end
        for other, d in pairs(Edit.copy(sets)) do if type(d) == "table" and d.on and base_of(d.on) == base and sets[other] then out(other) end end
      end
      out(name)
    end)
    if gone then
      A.pick(nil)
      A.say(name .. " is taken away, with what hung on it. Ctrl+Z brings it back.")
    end
  end

  function A.bring_back(name)
    for _, file in ipairs(files()) do
      if file.sets[name] == false then
        step(nil, function() file.sets[name] = nil end)
        A.say(name .. " is there again.")
        return
      end
    end
    for i = #A.doc.parts, 1, -1 do
      if A.doc.parts[i].sets[name] == false then A.say(("%s takes %s away. Change it there."):format(A.doc.parts[i].path, name), "bad") return end
    end
  end

  -- The file that changes of what is picked go to.
  function A.rest_file()
    if not A.name then return A.only and A.doc.own_rest or A.doc.plan_rest or A.doc.own_rest end
    return A.doc:rest_target(A.name, nil, A.only, base_of)
  end

  -- fn(name, index) for each part, both sides and all links of one together.
  function A.each_part(fn)
    local seen = {}
    for i in ipairs(A.K.parts) do
      local name = name_for(i, true, false)
      if not seen[name] then seen[name] = true fn(name, i) end
    end
  end

  -- The parts as a tree: { name, i, deep, note }, and those that were taken away: { name, gone = true }.
  function A.part_list()
    local kids, out, seen = {}, {}, {}
    for i, p in ipairs(A.K.parts) do
      local name = name_for(i, true, false)
      if not seen[name] then
        seen[name] = true
        local up = p.parent > 0 and name_for(p.parent, true, false) or ""
        kids[up] = kids[up] or {}
        table.insert(kids[up], { name = name, i = i, note = ({ [true] = "hidden", all = "hidden with all", above = "hidden above" })[A.K.rest[i].hide] or p.link and p.links .. " links" or A.is_pair(i) and "both sides" or nil })
      end
    end
    local function add(up, deep) for _, k in ipairs(kids[up] or {}) do k.deep = deep out[#out + 1] = k add(k.name, deep + 1) end end
    add("", 0)
    local gone = {}
    for name, d in pairs(A.K.defs) do if d == false then gone[#gone + 1] = name end end
    table.sort(gone)
    for _, name in ipairs(gone) do out[#out + 1] = { name = name, gone = true, deep = 0 } end
    return out
  end

  -- New parts ----------------------------------------------------------------------------------------------------------

  -- Width and length of a new part on a body 60 long.
  A.SHAPES = { { "plate", 18, 20 }, { "blob", 14, 14 }, { "head", 14, 16 }, { "limb", 6, 16 }, { "link", 8, 9 }, { "jaw", 8, 9 }, { "hand", 6, 7 },
    { "claw", 7, 14 }, { "blade", 7, 26 }, { "spike", 4, 12 }, { "wing", 16, 40 }, { "gun", 6, 24 }, { "eye", 4, 4 } }

  -- nil, or what is wrong with a new part.
  function A.part_wrong(o)
    if o.name == "" then return "Give the part a name, like \"horn\"." end
    if not o.name:match("^[%a_][%w_]*$") then return "A name has letters, digits and _ only, and begins with a letter." end
    if o.name:match("[%l%d_][LR]$") then return "Leave the L or R out and pick a side below." end
    if A.Rig.parse(A.K.defs, o.name) and A.K.defs[o.name] ~= false or A.K.defs[o.name .. "L"] or A.K.defs[o.name .. "R"] then return ("There is a part \"%s\" already."):format(o.name) end
    if A.K.limbs[o.name] or A.K.limbs[o.name .. "L"] then return ("A limb is called \"%s\" already."):format(o.name) end
  end

  -- o: name, on, side ("both" "L" "R" or "middle"), shape, links
  function A.add_part(o)
    local wrong = A.part_wrong(o)
    if wrong then A.say(wrong, "bad") return false end
    local up = A.K.index[o.on] or A.K.groups[o.on] and A.K.groups[o.on][1]
    local parent, paired = A.K.parts[up], A.is_pair(up)
    local k, box = A.K.size / A.K.scale / 60, nil
    for _, s in ipairs(A.SHAPES) do if s[1] == o.shape then box = { math.max(2, math.floor(s[2] * k + 0.5)), math.max(2, math.floor(s[3] * k + 0.5)) } end end
    local name, d = o.name, { on = o.on, at = "end", shape = o.shape, box = box, order = A.K.rest[up].order + 1, h = A.K.rest[up].h }
    if o.links > 1 then d.links = o.links end
    if paired then
      -- on a part with two sides it has two as well, unless it hangs on one of them
      if o.side ~= "both" then d.on = o.on .. o.side end
    elseif o.side ~= "middle" then
      d.at, d.turn = { Edit.round("x", parent.box[1] * 0.4), 0 }, 60
      if o.side == "both" then d.pair = true else name = name .. o.side end
    end
    local file = A.doc:rest_target(o.on, nil, A.only, base_of)
    if not step(nil, function() file.sets[name] = d end) then return false end
    A.pick(nil)
    A.pick(A.K.index[name] or A.K.groups[name] and A.K.groups[name][1])
    A.say(("%s is there, in %s. Drag its joint to where it belongs."):format(name, file.path), "good")
    return true
  end

  for name, rest in pairs(Rest) do
    local frame = A[name]
    A[name] = function(...)
      if A.mode == "rest" then return rest(...) end
      return frame(...)
    end
  end
end
