-- What stands round the body: the bar at the top, lists on the left, numbers on the right, frames below.
local UI, File, Edit, Files = require("ui"), require("posefile"), require("edit"), require("files")
local lg = require("screen")
local C, floor = UI.C, math.floor

return function(A, View)
  local P = {}
  local TOP, LEFT, RIGHT, BOTTOM, STATUS = 38, 226, 268, 146, 24
  local RULES = 348         -- the right side while the rules are open
  if lg.inside then TOP, LEFT, RIGHT, STATUS, RULES = 0, 0, 0, 0, 0 end

  local function heading(text, x, y, w)
    UI.text(text, x, y + 3, w, C.dim, nil, UI.small)
    return y + 20
  end
  local function line(x, y, w) UI.color(C.line) lg.rectangle("fill", x, y, w, 1) end

  -- The top bar ------------------------------------------------------------------------------------------------------

  local function top(w)
    UI.panel(0, 0, w, TOP - 1)
    UI.button((A.pack and A.pack.name or "Open a pack") .. "  v", 8, 7, 156, { name = "pack", tip = "Packs used last, and how to open another", h = 24, click = function() A.menu = not A.menu and { x = 8, y = TOP } or nil end })
    UI.button("New", 168, 7, 48, { on = A.news, tip = "A new creature, plan or pack", h = 24, click = function() A.news = not A.news end })
    if not A.doc then return end
    UI.text(A.K.name, 226, 9, 140, nil, nil, UI.big)
    local x = 372
    local own = A.doc.own
    if own and A.mode ~= "rules" then
      UI.button("Only this creature", x, 7, 136, { on = A.only, h = 24, click = A.switch_only,
        tip = A.only and "On: changes go into this creature alone" or "Off: changes go into the plan" .. (A.outside(A.doc.plan) and " in " .. A.doc.plan.pack.name or "") .. ", to every creature that has it" })
      x = x + 144
    end
    local target = A.target()
    local right = w - 8
    local function button(label, width, o) right = right - width o.h = 24 UI.button(label, right, 7, width, o) right = right - 6 end
    button("Find", 46, { tip = "Goes to any creature, set, part, move or rule by its name (Ctrl+F)", click = A.find })
    button("Keys", 50, { on = A.help, tip = "Everything the mouse and the keys do (F1)", click = function() A.help = not A.help end })
    local bad = 0
    for _, n in ipairs(A.notes) do if n.level == "error" then bad = bad + 1 end end
    button(#A.notes == 0 and "No messages" or #A.notes == 1 and "1 message" or #A.notes .. " messages", 100, { name = "messages", on = A.reading, color = bad > 0 and C.bad or #A.notes > 0 and C.set or C.dim,
      tip = "What isn't right in the files of this creature", click = function() A.reading = not A.reading end })
    if A.lost then button("Read theirs", 88, { color = C.bad, tip = "Drop what was changed here and read " .. A.lost .. " again", click = A.take_theirs }) end
    button("Save", 56, { on = A.doc.changed, tip = "Write what was changed (Ctrl+S)", click = function() A.save() end })
    button("Redo", 50, { off = #A.doc.redo == 0, tip = "Does again what was undone (Ctrl+Y), " .. #A.doc.redo .. " to go", click = A.redo })
    button("Undo", 50, { off = #A.doc.undo == 0, tip = "One step back (Ctrl+Z), " .. #A.doc.undo .. " to go", click = A.undo })
    local width = right - x
    if not target then UI.text(A.doc.changed and "not saved" or "saved", x, 12, width, A.doc.changed and C.set or C.good, nil, UI.small) return end
    -- as many words as there is room for
    local outside, words = A.outside(target), { "Changes go to ", "" }
    if outside then words = { "Changes go OUTSIDE your pack, into " .. target.pack.name .. ": ", "Changes go OUTSIDE your pack: ", "OUTSIDE your pack: ", "Not your pack: " }
    elseif target == own or target == A.doc.own_rest or target == A.doc.ruled then words = { "Changes go to this creature: ", "This creature: " }
    elseif own and target.form ~= "sheet" then words = { "Changes go to the plan, for all that have it: ", "Changes go to the plan: ", "The plan: " } end
    local at = 1
    while at < #words and UI.width(words[at] .. target.path, UI.small) > width do at = at + 1 end
    local text = words[at] .. UI.middle(target.path, width - UI.width(words[at], UI.small), UI.small)
    if outside then
      UI.color({ 0.55, 0.13, 0.10 })
      lg.rectangle("fill", x - 4, 3, UI.width(text, UI.small) + 8, 16, 3)
    end
    UI.text(text, x, 4, nil, nil, nil, UI.small)
    local other
    for _, l in ipairs(A.doc.all) do if l.dirty and l ~= target then other = l.path end end
    UI.text(target.dirty and "not saved" or other and "saved, but not " .. other or "saved", x, 19, width, A.doc.changed and C.set or C.good, nil, UI.small)
  end

  -- Left: creatures, plans, sets ----------------------------------------------------------------------------------------

  local function left(h)
    UI.panel(0, TOP, LEFT - 1, h - TOP - STATUS)
    local y, rows = TOP + 6, {}
    local last
    -- QM Engine's own list has them
    for _, c in ipairs(not lg.inside and A.list or {}) do
      if c.what ~= last then rows[#rows + 1] = { text = c.what == "plan" and "PLANS" or "CREATURES", head = true } last = c.what end
      rows[#rows + 1] = { text = c.name, on = A.doc and A.doc.what == c.what and A.doc.name == c.name, name = c.what .. " " .. c.name,
        tip = c.what == "plan" and "A plan by itself, with the parts and sets its creatures share" or "creatures/" .. c.name .. ". Right click: copy, rename or delete it",
        click = function(b, mx, my)
          local open = A.doc and A.doc.what == c.what and A.doc.name == c.name
          if not open then A.leave(function() A.open(A.pack, c.what, c.name) end) end
          if b == 2 and c.what == "creature" and A.doc and A.doc.ruled and A.doc.name == c.name then A.creature_menu(mx, my) end
        end }
    end
    local space = h - STATUS - y - 32
    local first = math.min(#rows * 21, floor(space * 0.38))
    if A.doc and A.listed ~= A.id .. first then
      A.listed = A.id .. first
      for i, r in ipairs(rows) do if r.on then UI.reveal("creatures", i, first) end end
    end
    UI.list("creatures", 6, y, LEFT - 13, first, rows)
    y = y + first + 6
    if not A.doc then return end
    if not lg.inside then line(8, y, LEFT - 17) end
    y = y + 4

    rows = {}
    local at
    local function add(name, made)
      local layer = A.doc:source(name)
      local raw = layer and layer.sets[name]
      local note
      if made then
        local other, mirror = Edit.leans(raw)
        note = other and (mirror and "mirror of " or "like ") .. other or nil
        if A.doc.own and (layer == A.doc.own or layer.fixed) then local whose = A.doc:file_of(layer, name) == A.doc.DEFAULTS and "the pack's" or "own" note = note and whose .. ", " .. note or whose end
      else
        note = A.shows(name)
      end
      rows[#rows + 1] = { text = name, right = note, on = A.mode == "poses" and A.set == name, dim = not made, name = "set " .. name, click = function() A.choose(name) end,
        tip = made and "In " .. A.doc:file_of(layer, name) or "Nobody made this set. In its place the game shows this: " .. A.shows(name) }
      if A.set == name and A.mode == "poses" then at = #rows end
    end
    local all, made = {}, {}
    for _, l in ipairs(A.doc:sets()) do for name in pairs(l) do if type(name) == "string" and select(2, A.doc:source(name)) then made[name] = true end end end
    for name in pairs(A.falls) do if not made[name] then all[name] = true end end
    if not made[A.set] then all[A.set] = true end
    rows[1] = { text = "BODY", head = true }
    rows[2] = { text = "At rest", on = A.mode == "rest" and not A.part, name = "at rest", tip = "The body before any set moves it. Add parts or take them away here.", click = function() A.go("rest") A.pick(nil) end }
    if lg.inside then rows = A.mode == "rest" and { { text = "PARTS", head = true } } or A.mode == "rules" and { { text = "RULES", head = true } } or {} end
    if A.mode == "rest" then
      for _, p in ipairs(A.part_list()) do
        rows[#rows + 1] = { text = p.name, deep = p.deep + 1, dim = p.gone, right = p.gone and "taken away" or p.note, name = "part " .. p.name, on = p.i and A.part and A.K.parts[A.part].base == A.K.parts[p.i].base,
          tip = p.gone and "Click to bring it back" or nil, click = function() if p.gone then A.bring_back(p.name) else A.pick(nil) A.pick(p.i) end end }
      end
    end
    if not lg.inside then rows[#rows + 1] = { text = "Paintings", on = A.mode == "paint", name = "paintings", tip = "What is painted, with its joints", click = function() A.go("paint") end } end
    if A.doc.ruled then
      if not lg.inside then rows[#rows + 1] = { text = "Rules", on = A.mode == "rules" and not A.section, name = "rules", tip = "How it lives and fights: health, brain, moves, guns, voice, and when it comes", click = function() A.open_rules() end } end
      if A.mode == "rules" then for _, r in ipairs(A.rule_list()) do rows[#rows + 1] = r end end
    end
    rows[#rows + 1] = { text = "SETS", head = true }
    for _, name in ipairs(File.names(made)) do add(name, true) end
    rows[#rows + 1] = { text = "NOT MADE", head = true }
    for _, name in ipairs(File.names(all)) do add(name, false) end
    -- under a heading of their own
    if lg.inside then for _, r in ipairs(rows) do r.deep = r.deep and r.deep > 1 and r.deep - 1 or nil end end
    local height = h - STATUS - y - 34
    if A.reveal and at then UI.reveal("sets", at, height) A.reveal = nil end
    UI.list("sets", 6, y, LEFT - 13, height, rows)
    y = h - STATUS - 29
    if lg.inside then
      UI.field("New set", 8, y, LEFT - 17, { value = "", tip = "A set of any name. A creature's move asks for it with verb = \"name\"", set = A.new_set })
      UI.row(8, y + 30, LEFT - 17, { { "Delete set", { off = not A.raw or A.mode ~= "poses", tip = "Take this set out of its file", click = A.delete_set } } })
    elseif UI.focus and UI.focus.id == "new set" then
      UI.color(C.field)
      lg.rectangle("fill", 8, y, LEFT - 17, UI.ROW, 3)
      UI.color(C.on)
      lg.rectangle("line", 8, y, LEFT - 17, UI.ROW, 3)
      UI.text("Name:", 14, y + 4)
      UI.edited(58, y + 4, LEFT - 74)
      UI.place({ x = 8, y = y, w = LEFT - 17, h = UI.ROW, keep = true })
    else
      UI.row(8, y, LEFT - 17, {
        { "New set", { tip = "A set of any name. A creature's move asks for it with verb = \"name\"", click = function() UI.ask("new set", A.new_set) end } },
        { "Delete set", { off = not A.raw or A.mode ~= "poses", tip = "Take this set out of its file", click = A.delete_set } },
      })
    end
  end

  -- Right: the set, the part -------------------------------------------------------------------------------------------

  local function pairs_of(x, y, w, fields)
    local half, rest = floor((w - 8) / 2), {}
    -- one with words beside it has a line of its own
    for _, f in ipairs(fields) do
      f.box = f.box or 62
      if f.beside then y = UI.number(f[1], x, y, w, f) else rest[#rest + 1] = f end
    end
    fields = rest
    for i = 1, #fields, 2 do
      for k = 0, 1 do
        local f = fields[i + k]
        if f then UI.number(f[1], x + k * (half + 8), y, half, f) end
      end
      y = y + UI.ROW + 2
    end
    return y
  end

  local function set_panel(x, y, w)
    local raw, name = A.raw, A.set
    UI.text(name, x, y, w * 0.6, nil, nil, UI.big)
    if not raw then
      UI.text("nobody made it", x + w * 0.5, y + 4, w * 0.5, C.set, "right", UI.small)
      y = y + 24
      UI.text("What you see: " .. A.shows(name), x, y, w, C.dim)
      y = y + 22
      UI.button("Make this set", x, y, w, { tip = "Begins with what is shown now", click = function() A.new_set(name) end })
      return y + UI.ROW + 6
    end
    local layer, as_written = A.doc:source(name)
    local from = layer == A.doc.own and "this creature's own" or layer.fixed and "in " .. A.doc:file_of(layer, name):match("[^/]+$") or layer == A.doc.plan and (A.doc.own and "the plan's" or "") or "from " .. layer.path
    UI.text(from, x + w * 0.45, y + 4, w * 0.55, C.dim, "right", UI.small)
    y = y + 24
    local other, mirror = Edit.leans(as_written)
    if other then
      UI.text((mirror and "Mirror image of " .. other or other == name and "Like the plan's" or "Like " .. other) .. ", until you change it", x, y, w, C.set, nil, UI.small)
      y = y + 18
    end

    local kind = raw.step and "step" or raw.every and "every" or "times"
    local function to(key, v) return { on = kind == key, file = key, tip = key == "every" and "The frames go round, each for so many seconds: standing, sleeping" or key == "step" and "The frames go round with the way it walks, so feet don't slide" or "It plays once: blows, being hit, dying",
      click = function() if kind ~= key then A.edit_set(nil, function(set) set.every, set.step, set.times = nil, nil, nil set[key] = v end) end end } end
    y = UI.row(x, y, w, { { "Loops", to("every", 0.5) }, { "Walks", to("step", 12) }, { "Once", to("times", 0.12) } })
    local fields = {}
    if kind == "every" then
      fields[1] = { "Seconds", file = "every", box = 54, value = raw.every, step = 0.05, changed = true, tip = "Seconds for each frame", set = function(v) A.edit_set("every", function(set) set.every = math.max(0.05, Edit.round("times", v)) end) end }
    elseif kind == "step" then
      fields[1] = { "Pixels", file = "step", value = raw.step, step = 0.5, changed = true, tip = "Pixels of way for each frame. Set it so that a foot stays on one square of the grid", set = function(v) A.edit_set("step", function(set) set.step = math.max(1, Edit.round("x", v)) end) end }
    else
      fields[1] = { "Seconds", file = "times", box = 54, value = Edit.time(raw, A.frame) or 0.12, step = 0.01, changed = true, tip = "Seconds of this frame", set = function(v) A.edit_set("time " .. A.frame, function(set) Edit.set_time(set, A.frame, math.max(0.01, Edit.round("times", v))) end) end }
    end
    fields[2] = { "Flow", file = "smooth", value = raw.smooth, step = 0.02, changed = raw.smooth, tip = "Seconds in which a frame flows into the next. Unset it jumps, as in the game",
      clear = function() A.edit_set("smooth", function(set) set.smooth = nil end) end, set = function(v) A.edit_set("smooth", function(set) v = Edit.round("times", v) set.smooth = v > 0 and v or nil end) end }
    y = pairs_of(x, y, w, fields)
    if kind == "times" and name ~= "hurt" and not name:find("^dead") then
      local function mark(key, tip)
        local v = raw[key]
        local on = v == A.frame
        if type(v) == "table" then for _, k in ipairs(v) do on = on or k == A.frame end end
        return { on = on, file = key, tip = tip, click = function() A.mark(key) end }
      end
      y = UI.row(x, y, w, { { "Warns", mark("warn", "From this frame on the warning is shown, for long moves") }, { "Acts", mark("act", "From this frame on it moves: the jump, the charge") },
        { "Hit", mark("hit", "The blow lands with this frame (T). Several frames can be hits") }, { "After", mark("after", "From this frame on it recovers") } })
      local limb = A.part and (A.limb_of(A.part) or A.K.parts[A.part].name)
      y = UI.row(x, y, w, {
        { "Strikes with " .. (raw.with or "..."), { name = "with", file = "with", tip = limb and "Click: " .. limb .. ". Right click: nothing said" or "Pick a part or limb, then click here", color = raw.with and C.set or C.dim, click = function(button)
          if button == 2 then A.edit_set(nil, function(set) set.with = nil end) elseif limb then A.edit_set(nil, function(set) set.with = limb end) else A.say("Pick the part that strikes first.") end
        end } },
      })
    end
    if A.doc.own then
      if layer ~= A.doc.own and not layer.fixed then
        y = UI.row(x, y, w, { { "Take it over from the plan", { tip = "This creature gets its own copy, and the plan stays as it is", click = A.take_over } } })
      elseif layer == A.doc.own and A.doc.plan.sets[name] ~= nil then
        y = UI.row(x, y, w, { { "Back to the plan's", { tip = "Throws this creature's own set away", click = A.delete_set } } })
      end
    end
    return y
  end

  local function rest_panel(x, y, w)
    UI.text("At rest", x, y, w * 0.5, nil, nil, UI.big)
    UI.text("every set follows", x + w * 0.45, y + 4, w * 0.55, C.dim, "right", UI.small)
    return UI.row(x, y + 24, w, {
      { "Add a part", { tip = "A horn, a tail, another pair of arms", click = function() A.new_form("part") end } },
      { "Take away", { off = not A.part, tip = "This part, with what hangs on it", click = A.take_away } },
    })
  end

  local function paint_panel(x, y, w)
    UI.text("Paintings", x, y, w, nil, nil, UI.big)
    y = y + 28
    for _, l in ipairs({ { { 1, 0.25, 0.2 }, "where the part hangs", "Red: " }, { { 1, 0.65, 0.15 }, "where the next part hangs on it", "Orange: " }, { { 0.35, 0.65, 1 }, "its middle line, for bending", "Blue: " } }) do
      UI.color(l[1])
      lg.circle("fill", x + 7, y + 9, 5)
      UI.text((lg.inside and l[3] or "") .. l[2], x + 20, y + 1, w - 20, C.dim)
      y = y + 20
    end
    UI.text("A ring isn't written yet: it is worked out.", x, y + 4, w, C.dim, nil, UI.small)
    UI.text("Right click: a point more, or one less.", x, y + 20, w, C.dim, nil, UI.small)
    y = y + 46
    -- The sheets that can be painted from here, each in the file with its layers when there is one.
    local own = {}
    for _, s in ipairs(A.doc.sheets) do if s.pack == A.pack and s.file and A.has_picture(s) then own[#own + 1] = s end end
    for _, s in ipairs(own) do
      local path = A.paint_file(s)
      y = UI.row(x, y, w, { { "Paint " .. (#own > 1 and path or path:match("[^/]+$")) .. ((A.painter or "") ~= "" and path:find("%.png$") and " in " .. A.painter or ""), { name = "open " .. s.folder,
        tip = "What you save there is seen here at once. To keep layers, save it beside parts.png as parts.kra, parts.ora, parts.psd or parts.aseprite: from then on parts.png is made from that file whenever you save it", click = function() A.open_outside(path) end } } }) + 4
    end
    if #own > 0 and UI.focus and UI.focus.id == "painter" then
      UI.color(C.field)
      lg.rectangle("fill", x, y, w, UI.ROW, 3)
      UI.edited(x + 6, y + 4, w - 12)
      UI.place({ x = x, y = y, w = w, h = UI.ROW, keep = true })
      y = y + UI.ROW + 4
    elseif #own > 0 then
      y = UI.row(x, y, w, { { "Another paint program...", { name = "painter", tip = "Which program pictures open in", click = function() A.choose_painter() end } } }) + 4
    end
    line(x - 2, y, w + 4)
    y = y + 8
    local p = A.piece
    if not (p and p.sheet.file and Edit.painting(p.sheet.file.sets.pieces[p.name])) then
      UI.text("Click a painting for its numbers.", x, y, w, C.dim)
      return
    end
    UI.text(p.name, x, y, w, nil, nil, UI.big)
    y = y + 26
    local at, to, _, at_said, to_said = A.joints(p.sheet, p.name)
    local function number(label, which, v, i, said)
      return { label, id = which .. i, name = which .. i, value = v[i], step = 0.5, changed = said, tip = "Painted pixels from the upper left corner of its box", set = function(n)
        local new = { v[1], v[2] }
        new[i] = n
        A.set_joint(which, new)
      end }
    end
    y = pairs_of(x, y, w, { number("Joint x", "at", at, 1, at_said), number("Joint y", "at", at, 2, at_said), number("End x", "to", to, 1, to_said), number("End y", "to", to, 2, to_said) })
    UI.text("Below: every set with these joints.", x, y + 4, w, C.dim, nil, UI.small)
  end

  local function part_panel(x, y, w)
    local K, p = A.K, A.part and A.K.parts[A.part]
    if not p then
      UI.text("Click a part to change it.", x, y + 4, w, C.dim)
      local values = A.doc:pack_values()
      if #values == 0 then return end
      y = y + 34
      UI.text("The pack's, in creatures/defaults.lua:", x, y, w, C.dim, nil, UI.small)
      for i, text in ipairs(values) do
        y = y + 17
        if y > lg.getHeight() - STATUS - 40 and i < #values then UI.text(("and %d more"):format(#values - i + 1), x, y, w, C.dim, nil, UI.small) break end
        UI.text(text, x + 8, y, w - 8, C.text, nil, UI.small)
      end
      return
    end
    local rest = A.mode == "rest"
    local said = rest and A.said(A.name)
    local pack_keys = {}
    local values = A.values(A.name)
    local hangs = K.parts[p.parent]
    if A.row then hangs = K.parts[K.parts[A.first_link(A.part)].parent] end
    UI.text(A.name, x, y, w * 0.5, nil, nil, UI.big)
    UI.text(hangs and "hangs on " .. hangs.name or "the body itself", x + w * 0.45, y + 4, w * 0.55, C.dim, "right", UI.small)
    y = y + 24
    if p.link then
      y = UI.row(x, y, w, { { "This link", { on = not A.row, click = function() if A.row then A.pick_row() end end } }, { "The whole row", { on = A.row, tip = "Bends and waves are for the row", click = function() if not A.row then A.pick_row() end end } } })
    end

    if rest and A.is_pair(A.part) then
      y = UI.row(x, y, w, { { "Both sides", { on = not A.one, click = function() A.pick_one(false) end } }, { "This side", { on = A.one, tip = "Changes the one you clicked and leaves the other", click = function() A.pick_one(true) end } } })
    end

    -- What a group says of this part stands beside its value, also when the part has its own.
    local from = {}
    local function group_of(key, i)
      if rest then return end
      local group, v, counts = Edit.group(A.doc.names, A.frame_now(), A.name, key)
      if not group then return end
      return counts and "from " .. group or group .. ": " .. UI.shown(i and v[i] or v), counts, group
    end
    -- For buttons there is no room beside them: they are named in the last line.
    local function button_of(key, label)
      local _, counts, group = group_of(key)
      if counts then from[#from + 1] = "From " .. group .. ": " .. label end
    end

    local function field(label, key, step, tip, unit)
      local v = values[key]
      local beside, counts = group_of(key)
      return { label, id = key, name = key, file = key, step = step, value = v == nil and A.at_rest(key) or v, changed = v ~= nil, unit = unit, tip = tip .. ". Wheel, drag, or click and type; right click: as at rest",
        said = said, beside = beside, counts = counts,
        clear = function() if A.can_change() then A.change(nil, function(put) put(key, nil) end) end end,
        set = function(n)
          if not A.can_change() then return end
          if Edit.REST[key] == 1 then n = math.max(0.05, n) elseif key == "alpha" then n = math.max(0, math.min(1, n)) end
          n = Edit.round(key, n)
          if not rest and n == A.at_rest(key) and Edit.REST[key] == nil then n = nil end
          A.change(key .. " " .. A.name, function(put) put(key, n) end)
        end }
    end
    local fields = {
      field("Turn", "turn", 1, "Degrees from its rest. To its left, or outwards on a side", "°"), field("Bend", "bend", 1, "Degrees from root to tip. Ctrl and drag does it too", "°"),
      field("Aside", "x", 0.5, "Pixels to its left, or outwards on a side"), field("Ahead", "y", 0.5, "Pixels forward"),
      field("Long", "long", 0.05, "Times its length. Alt and drag does it too"), field("Wide", "wide", 0.05, "Times its width"),
      field("Size", "size", 0.05, "Times its size, with all that hangs on it"), field("Layer", "order", 1, "Higher is nearer to the eye. [ and ] do it too"),
      field("Height", "h", 0.5, "Pixels above the ground. It moves the shadow"), field("Seen", "alpha", 0.05, "1 is solid, 0 is gone"),
    }
    if rest then
      fields[3].file, fields[4].file = "at", "at"
      fields[1][1], fields[1].tip = "Turn", "Degrees. 0 hangs down the picture; to its left, or outwards on a side, is more"
      fields[10] = field("Links", "links", 1, "How many hang on one another in a row")
      if p.link then fields[11] = field("Taper", "taper", 0.05, "The size of the last link, the first being 1") end
      -- bright is what was changed here; a right click takes that back
      for _, f in ipairs(fields) do
        f.changed = said[f.id] ~= nil
        for _, n in ipairs(f.changed and {} or { A.name, unpack(A.doc.names[A.name].general) }) do
          if A.doc:part_from_pack(n, f.id) then f.pack = true pack_keys[#pack_keys + 1] = f[1]:lower() break end
        end
        f.tip = f.tip:gsub("%. Wheel, drag.*$", "") .. (f.pack and ". From creatures/defaults.lua, for the whole pack" or f.changed and ". Changed here; a right click takes that back" or ". Wheel, drag, or click and type")
      end
    end
    local layout = A.Rig.layout(K, A.part, A.rig.art[A.part])
    if layout.spine then fields[#fields + 1] = field("Straight", "straight", 0.05, "1 takes the painted curve out") end
    y = pairs_of(x, y, w, fields)

    if p.link and A.row or values.wave then
      local wave = values.wave or {}
      local function part(label, i, step, tip)
        local beside, counts = group_of("wave", i)
        return { label, id = "wave" .. i, file = "wave", beside = beside, counts = counts, value = wave[i], step = step, changed = wave[i] ~= nil, tip = tip, clear = function() if A.can_change() then A.change(nil, function(put) put("wave", nil) end) end end,
          set = function(v)
            if not A.can_change() then return end
            local new = { wave[1] or 0, wave[2] or 1, wave[3] or 0 }
            new[i] = Edit.round(i == 1 and "turn" or "long", v)
            A.change("wave" .. i, function(put) put("wave", (new[1] ~= 0 or i > 1) and new or nil) end)
          end }
      end
      y = pairs_of(x, y, w, { part("Wave", 1, 1, "Degrees a snake's wave swings to each side"), part("Count", 2, 0.25, "How many waves lie along the row"),
        part("Shift", 3, 0.05, "How far the wave has gone: 0, 0.25, 0.5 and 0.75 are four frames of a snake") })
    end

    local limb, list = A.limb_of(A.part)
    if limb and #list <= 3 and not rest then
      local said = Edit.get(A.doc.names, A.frame_now(), limb)
      local to = said.to
      local function place(label, i)
        return { label, id = "to" .. i, name = label, file = "to", value = to and to[i], step = 0.5, changed = to ~= nil, tip = "Where the end of " .. limb .. " is held, from the middle of the body. Drag its square end instead",
          clear = function() A.edit(nil, function(frame) Edit.put(A.doc.names, frame, limb, "to", nil) Edit.put(A.doc.names, frame, limb, "bow", nil) end) end,
          set = function(v)
            if not A.can_change() then return end
            if not to then A.say("Drag the square at the end of " .. limb .. " to have it reach for a place.") return end
            local new = { to[1], to[2] }
            new[i] = Edit.round("x", v)
            A.edit("to " .. limb, function(frame) Edit.put(A.doc.names, frame, limb, "to", new) end)
          end }
      end
      y = pairs_of(x, y, w, { place("To side", 1), place("To front", 2) })
      if to and #list > 1 then
        local bow = said.bow
        y = UI.row(x, y, w, { { "Knee: " .. (bow or "as at rest"), { name = "knee", file = "bow", tip = "Which way the joint in the middle goes", click = function()
          local new = bow == nil and "out" or bow == "out" and "in" or nil
          A.edit(nil, function(frame) Edit.put(A.doc.names, frame, limb, "bow", new) end)
        end } } })
      end
    end

    local function flag(key, tip)
      local v = values[key]
      if v == nil then v = A.at_rest(key) end
      return { on = v and v ~= 0, file = key, tip = tip, click = function() A.flag(key) end }
    end
    local hidden, by = A.hidden(), A.hidden_by(A.part)
    UI.button(hidden == "all" and "Hidden with all" or hidden and "Hidden alone" or by and "Hidden above" or "Shown", x, y, 112, { name = "hide", file = "hide", on = hidden and true, click = A.hide,
      tip = not hidden and by and by .. " is hidden with everything that hangs on it, so this part is too" or "Goes round (H): shown, hidden alone, hidden with everything that hangs on it" })
    y = UI.row(x + 116, y, w - 116, { { "Flipped", flag("flip", "Mirrored in itself") }, { "Glows", flag("glow", "Lit, also at night") } })
    if rest then
      if #pack_keys > 0 then UI.text("From creatures/defaults.lua: " .. table.concat(pack_keys, ", "), x, y + UI.ROW + 8, w, C.dim, nil, UI.small) end
      return UI.row(x, y, w, {
        { "Reset this part", { tip = "Takes back everything that was changed here on " .. A.name .. ", so that it lies as plan.lua and creature.lua say", click = A.forget_part } },
        { "Same on both", { off = not A.one, tip = "The other side becomes like this one (M)", click = A.other_side } },
      })
    end
    y = UI.row(x, y, w, { { "Painting: " .. (values.art and values.art ~= p.art and values.art or "the usual"), { name = "painting", file = "art", tip = "The next painting of this part on its sheet (A)", click = A.next_painting } } })
    local named, grouped = A.frame_now()[A.name] ~= nil, false
    for _, wider in ipairs(A.doc.names[A.name].general) do grouped = grouped or A.doc.names[wider].members and A.frame_now()[wider] ~= nil end
    y = UI.row(x, y, w, {
      { "Other side", { off = not (A.doc.names[A.name] and A.doc.names[A.name].other), tip = "The same for the part on the other side (M)", click = A.other_side } },
      { "As at rest", { tip = "Takes this part out of the frame", click = function() if A.can_change() then A.forget_part() end end } },
      { "Hold still", { on = A.frame_now()[A.name] == 0, off = named and A.frame_now()[A.name] ~= 0 or not named and grouped, tip = "In a blow: this part stops walking and stays at rest", click = function() if A.can_change() then A.hold_still() end end } },
    })
    for _, b in ipairs({ { "hide", "hidden" }, { "flip", "flipped" }, { "glow", "glows" }, { "art", "painting" } }) do button_of(b[1], b[2]) end
    for i, text in ipairs(from) do UI.text(text, x + 2, y + (i - 1) * 15, w, C.set, nil, UI.small) end
    return y
  end

  local function right(x, h)
    UI.panel(x, TOP, lg.getWidth() - x, h - TOP - STATUS)
    if not A.doc then return end
    local w = RIGHT - 20
    if A.mode == "rules" then A.draw_rules(x + 10, TOP + 8, RULES - 18, h - TOP - STATUS - 14) return end
    if A.mode == "paint" then paint_panel(x + 10, TOP + 8, w) return end
    local y = (A.mode == "rest" and rest_panel or set_panel)(x + 10, TOP + 8, w)
    line(x + 8, y + 3, RIGHT - 16)
    part_panel(x + 10, y + 10, w)
  end

  -- Below: the frames -------------------------------------------------------------------------------------------------

  local function thumb(i, w, h, set, frame)
    local t = A.thumbs[i]
    if t and t.canvas:getWidth() == w and t.canvas:getHeight() == h and not A.thumbs_old then return t.canvas end
    if not t or t.canvas:getWidth() ~= w or t.canvas:getHeight() ~= h then
      if t then t.canvas:release() end
      t = { canvas = lg.newCanvas(w, h) }
      A.thumbs[i] = t
    end
    local rig = A.body(frame or i, set)
    local z = math.min(w / (View.wide * 2 - 22), h / (View.tall + 8))
    local m = View.own_middle or { 0, 0 }
    lg.push("all")
    lg.reset()
    lg.setCanvas(t.canvas)
    UI.color(View.GROUNDS[View.ground][2])
    lg.clear(View.GROUNDS[View.ground][2])
    lg.translate(w / 2 - m[1] * z, h / 2 - m[2] * z)
    lg.scale(z)
    View.body(rig, z)
    lg.pop()
    return t.canvas
  end

  -- With the body at rest or the paintings above, one frame of every set: what a change does to each of them.
  local function strip(x, y, w)
    local names = {}
    for _, name in ipairs(File.names(A.K.sets)) do if not A.K.sets[name].made then names[#names + 1] = name end end
    UI.text(#names > 0 and "One frame of every set. Click one to change its frames." or "No sets yet. Click one on the left, under \"Not made\", to make it.", x + 10, y + 9, w - 20, C.dim)
    local h = BOTTOM - 42
    local tw = math.max(62, math.min(104, floor((w - 16) / math.max(1, #names)) - 6))
    local most = math.max(0, #names * (tw + 6) - w + 10)
    local s = math.min(UI.scroll.strip or 0, most)
    UI.scroll.strip = s
    lg.setScissor(x, y, w, BOTTOM)
    for i, name in ipairs(names) do
      local set, tx, ty = A.K.sets[name], x + 8 + (i - 1) * (tw + 6) - s, y + 36
      local frame = set.hit and set.hit[1] or name:find("^dead") and set.n or 1
      local canvas = thumb(i, tw, h - 18, name, frame)
      local over = UI.place({ x = tx, y = ty, w = tw, h = h, label = "strip " .. name, tip = name .. ", frame " .. frame, click = function() A.choose(name, frame) end, wheel = function(d) UI.scroll.strip = math.max(0, math.min(most, s - d * 60)) end })
      lg.setColor(1, 1, 1)
      lg.draw(canvas, tx, ty)
      UI.color(over and C.set or C.line)
      lg.rectangle("line", tx, ty, tw, h - 18)
      UI.text(name, tx + 1, ty + h - 15, tw - 2, nil, nil, UI.small)
    end
    lg.setScissor()
    if most > 0 then UI.color(C.line) lg.rectangle("fill", x + 8 + s / (most + w) * (w - 16), y + BOTTOM - 4, (w - 16) * w / (most + w), 3, 1) end
    A.thumbs_old = false
  end

  local SPEEDS = { 0.1, 0.25, 0.5, 1 }
  local function bottom(x, y, w)
    UI.panel(x, y, w, BOTTOM)
    if not A.doc then return end
    if A.mode ~= "poses" then strip(x, y, w) return end
    local bx = x + 8
    local function button(label, width, o) UI.button(label, bx, y + 6, width, o) bx = bx + width + 4 end
    local live = A.playing and A.playing.live and A.playing
    button(live and (live.held and "Go on" or "Pause") or A.playing and "Stop" or "Play", 56, { on = A.playing ~= nil and not (live and live.held), tip = live and "Stops it where it is, and lets it go on (Space). Esc ends it" or "At the game's speed (Space)", click = function() A.play() end })
    button("Speed " .. A.speed, 74, { name = "speed", tip = "1 is the game's. Slower shows more", click = function(b)
      local at = 4
      for i, s in ipairs(SPEEDS) do if s == A.speed then at = i end end
      A.speed = SPEEDS[(at - 1 + (b == 2 and 1 or -1)) % #SPEEDS + 1]
    end })
    button("Live", 40, { on = A.live, tip = "Live (cursed) mode: it moves from frame to frame without a stop (L). The game itself still jumps", click = function() A.go_live(not A.live) end })
    if A.over_set() and not A.live then button("Over " .. A.over, 86, { name = "over", tip = "What the body does under the blow: stands or walks", click = function() A.over = A.over == "idle" and "walk" or "idle" if A.playing then A.play(true) end end }) end
    if live then button("Keep as a frame", 118, { off = not A.raw, tip = "What you see becomes a frame between these two, to be changed like any other (K)", click = A.keep }) else
    bx = x + w - 8 - 280
    button("Copy", 50, { tip = "Copy this frame (Ctrl+C)", off = not A.raw, click = function() A.keys_do("c") end })
    button("Paste", 50, { tip = "The copied frame after this one (Ctrl+V)", off = not (A.copied and A.raw), click = function() A.keys_do("v") end })
    button("Turn round", 84, { tip = "Left and right of this frame change places (Shift+M)", off = not A.raw, click = A.turn_round })
    button("+", 40, { name = "add frame", tip = "A frame more, a copy of this one (Insert)", off = not A.raw or A.count >= 9, click = function() A.add_frame() end })
    button("-", 40, { name = "remove frame", tip = "Take this frame out (Delete)", off = not A.raw or A.count < 2, click = A.remove_frame })
    end

    local h = BOTTOM - 42
    local tw = math.min(104, floor((w - 16) / math.max(1, A.count)) - 6)
    local ty = y + 36
    for i = 1, A.count do
      local tx = x + 8 + (i - 1) * (tw + 6)
      local canvas = thumb(i, tw, h - 18)
      local shown = A.playing and A.playing.frame or not A.playing and A.frame
      local over = UI.place({ x = tx, y = ty, w = tw, h = h, label = "frame " .. i, tip = "Frame " .. i .. ". Left and right arrow go from frame to frame", click = function() if A.playing then A.playing = nil end A.frame = i A.show() end })
      lg.setColor(1, 1, 1)
      lg.draw(canvas, tx, ty)
      UI.color(shown == i and C.set or over and C.dim or C.line)
      lg.setLineWidth(shown == i and 2 or 1)
      lg.rectangle("line", tx, ty, tw, h - 18)
      lg.setLineWidth(1)
      local raw = A.raw or {}
      local hit = raw.hit == i
      if type(raw.hit) == "table" then for _, k in ipairs(raw.hit) do hit = hit or k == i end end
      if hit then
        UI.color(C.bad)
        lg.rectangle("fill", tx, ty, 28, 15)
        UI.text("HIT", tx + 4, ty + 1, 24, { 0.1, 0.05, 0.04 }, nil, UI.small)
      end
      local marks = (raw.warn == i and "warns " or "") .. (raw.act == i and "acts " or "") .. (raw.after == i and "after " or "")
      local time = raw.times and UI.shown(Edit.time(raw, i)) .. " s" or raw.step and UI.shown(raw.step) .. " px" or raw.every and UI.shown(raw.every) .. " s" or ""
      local label = i .. (marks ~= "" and " " .. marks or "")
      local rest = tw - UI.width(label, UI.small) - 5
      UI.text(label, tx + 1, ty + h - 15, tw, C.text, nil, UI.small)
      if rest > UI.width(time, UI.small) then UI.text(time, tx + 1, ty + h - 15, tw - 2, C.dim, "right", UI.small) end
    end
    if A.live then
      -- The way over the frames, and where on it the body is.
      local function to(mx)
        local at = math.max(0, math.min(A.count - 0.001, (mx - x - 8) / (tw + 6)))
        A.scrub(floor(at) + 1, math.min(1, at % 1 * (tw + 6) / tw))
      end
      local over = UI.place({ x = x + 8, y = y + 28, w = A.count * (tw + 6) - 6, h = 8, label = "way", tip = "Drag along here to put it anywhere between two frames", click = function(_, mx) to(mx) end, move = to })
      UI.color(over and C.dim or C.line)
      lg.rectangle("fill", x + 8, y + 31, A.count * (tw + 6) - 6, 2)
      local i, u = live and live.i or A.frame, live and live.u or 0
      local hx = floor(x + 8 + (i - 1) * (tw + 6) + u * tw)
      UI.color(C.set)
      lg.rectangle("fill", hx - 1, y + 29, 2, h - 11)
      lg.rectangle("fill", hx - 4, y + 28, 8, 6, 2)
    end
    A.thumbs_old = false
  end

  -- Over the body ------------------------------------------------------------------------------------------------------

  local function tools(x, y, w, h)
    local low = h - 42
    local bx = x + 8
    if lg.inside then y, low = y - 30, low + 30 else
    local function button(label, width, o) UI.button(label, bx, y + 8, width, o) bx = bx + width + 4 end
    button(View.GROUNDS[View.ground][1], 56, { name = "ground", tip = "Another ground: grass, light, dark", click = function() View.ground = View.ground % #View.GROUNDS + 1 A.thumbs_old = true end })
    if A.mode == "poses" then button("Shades", 60, { on = View.ghosts, tip = "The frame before in blue, the one after in red", click = function() View.ghosts = not View.ghosts end }) end
    if A.mode ~= "paint" then
    if A.mode ~= "rules" then button("Joints", 56, { on = View.joints, tip = "Every joint and what hangs on it", click = function() View.joints = not View.joints end }) end
    button("Soldier", 60, { on = View.soldier, tip = "A soldier beside it, as big as in the game", click = function() View.soldier = not View.soldier end })
    button("Fit", 36, { tip = "The whole body in the middle (Home). Ctrl and wheel zooms, dragging the ground moves it", click = View.fit })
    end
    local skins = A.skins()
    if #skins > 0 then
      button("Skin: " .. (A.skin or "usual"), 110, { name = "skin", tip = "The next skin", click = function()
        local at = 0
        for i, s in ipairs(skins) do if s == A.skin then at = i end end
        A.skin = skins[at + 1]
        A.refresh()
      end })
    end
    end
    local broken = A.doc.broken[1]
    if broken then
      UI.color({ 0.42, 0.10, 0.08 }, 0.95)
      lg.rectangle("fill", x, y + low, w, 42)
      UI.text(broken, x + 12, y + low + 4, w - 24)
      local unread
      for _, l in ipairs(A.doc.all) do unread = unread or l.unread end
      UI.text(A.doc.waits and "Save them or undo them. Then " .. A.doc.waits .. " is read again." or unread and "What it says is missing here until it is mended. Nothing is written over it." or "What you see is the last version that could be read. The file is read again as soon as it changes.", x + 12, y + low + 22, w - 24, { 1, 0.8, 0.75 }, nil, UI.small)
    end
    local live = A.playing and A.playing.live and A.playing
    if live then
      local text = live.held and "Live (cursed): stopped here. K keeps it as a frame, Space goes on, Esc ends it" or "Live (cursed): Space stops it anywhere, K keeps what you see as a frame"
      UI.color(C.panel, 0.85)
      lg.rectangle("fill", x + 8, y + h - 32, math.min(w - 16, UI.width(text, UI.font) + 16), 24, 3)
      UI.text(text, x + 16, y + h - 28, w - 32, live.held and C.set or C.dim)
    end
    if A.raw or A.mode ~= "poses" then return end
    local text = ('No set "%s". What you see: %s'):format(A.set, A.shows(A.set))
    UI.color(C.panel, 0.85)
    lg.rectangle("fill", x + 8, y + 38, math.min(w - 16, UI.width(text, UI.font) + 16), 24, 3)
    UI.text(text, x + 16, y + 42, w - 32, C.set)
  end

  local HELP = {
    { "Drag a part", "turns it about its joint" }, { "Shift and drag", "moves it" }, { "Alt and drag", "stretches it, along or across" }, { "Ctrl and drag", "bends it, or the whole tail" },
    { "Drag a square", "the leg reaches for the place; other limbs are turned to it" }, { "Alt and drag a square", "turns the leg to the place; other limbs reach for it" },
    { "Wheel", "turns the picked part by 1 degree, with Shift by 5" }, { "Ctrl and wheel", "nearer and further" }, { "Drag the ground", "moves the picture. Home: all of it" },
    { "At rest", "the same for the body itself; drag the ring to move a joint" }, {},
    { "[  ]", "a layer down, up" }, { "H   A", "hides the part, then all that hangs on it too; its next painting" }, { "M   Shift+M", "the same for the other side; the whole frame turned round" }, {},
    { "Left  Right", "the frame before, the frame after" }, { "Insert  Delete", "a frame more, one less" }, { "Ctrl+C  Ctrl+V", "copies a frame, puts it in after this one" }, { "T", "this frame is the hit" }, {},
    { "Space", "plays and stops" }, { "L   K", "Live (cursed) mode: it moves between the frames; what you see becomes a frame" }, { "Ctrl+Z  Ctrl+Y", "undoes, does it again" }, { "Ctrl+S", "saves" }, { "Tab", "the next field" }, { "Ctrl+F", "goes to any creature, set, part, move or rule by its name" }, { "Ctrl+Plus  Ctrl+Minus", "larger and smaller letters, Ctrl+0 as usual" }, { "Escape", "stops, or picks nothing" },
  }

  local function sheet(w, h, width, height, title, close)
    lg.setColor(0, 0, 0, 0.55)
    lg.rectangle("fill", 0, 0, w, h)
    UI.place({ x = 0, y = 0, w = w, h = h, click = close })
    local x, y = floor((w - width) / 2), floor((h - height) / 2)
    UI.panel(x, y, width, height)
    UI.color(C.line)
    lg.rectangle("line", x, y, width, height)
    UI.text(title, x + 18, y + 14, width - 36, nil, nil, UI.big)
    return x, y
  end

  local NEWS = { { "creature", "A creature", "An animal or monster, made from a plan" }, { "plan", "A plan", "A body and its poses, from nothing or from another plan" }, { "pack", "A pack", "A mod of your own for creatures" } }
  local function overlays(w, h)
    if A.news then
      local x, y, width = 168, TOP, 360
      UI.place({ x = 0, y = 0, w = w, h = h, click = function() A.news = nil end })
      UI.panel(x, y, width, #NEWS * 42 + 10)
      UI.color(C.line)
      lg.rectangle("line", x, y, width, #NEWS * 42 + 10)
      for i, n in ipairs(NEWS) do
        local ny = y + 5 + (i - 1) * 42
        local over = UI.place({ x = x + 4, y = ny, w = width - 8, h = 40, label = "new " .. n[1], click = function() A.news = nil A.leave(function() A.new_form(n[1]) end) end })
        if over then UI.color(C.over) lg.rectangle("fill", x + 4, ny, width - 8, 40, 3) end
        UI.text(n[2], x + 12, ny + 4, width - 24)
        UI.text(n[3], x + 12, ny + 21, width - 24, C.dim, nil, UI.small)
      end
    end
    if A.form then A.draw_form(w, h, sheet) end
    if A.menu then
      local rows = {}
      for _, folder in ipairs(A.recent) do rows[#rows + 1] = { folder:match("[^/]+$") or folder, folder } end
      rows[#rows + 1] = { "Modular Creatures", Files.packs[1].folder }
      local width, height = 470, #rows * 40 + 62
      UI.panel(A.menu.x, A.menu.y, width, height)
      UI.hot[#UI.hot].menu = true
      UI.color(C.line)
      lg.rectangle("line", A.menu.x, A.menu.y, width, height)
      local y = A.menu.y + 6
      for _, r in ipairs(rows) do
        local over = UI.place({ x = A.menu.x + 4, y = y, w = width - 8, h = 38, menu = true, label = "pack " .. r[1], click = function() A.menu = nil A.leave(function() A.open_pack(r[2]) end) end })
        if over then UI.color(C.over) lg.rectangle("fill", A.menu.x + 4, y, width - 8, 38, 3) end
        UI.text(r[1], A.menu.x + 12, y + 3, width - 24)
        UI.text(r[2], A.menu.x + 12, y + 20, width - 24, C.dim, nil, UI.small)
        y = y + 40
      end
      line(A.menu.x + 8, y + 2, width - 16)
      UI.text("To open another pack, drop its folder on this window.", A.menu.x + 12, y + 10, width - 24, C.set)
      UI.text("From a command line: " .. (love.filesystem.isFused() and "workshop-cmd" or "love workshop") .. " --pack <folder>", A.menu.x + 12, y + 28, width - 24, C.dim, nil, UI.small)
    end
    if A.reading then
      local font, wrapped, lines = UI.font, {}, 0
      for i, n in ipairs(A.notes) do
        local _, l = font:getWrap(UI.readable(n.text), 640)
        wrapped[i], lines = l, lines + #l
      end
      local x, y = sheet(w, h, 700, math.min(h - 80, math.max(1, lines) * 17 + #A.notes * 8 + 84), "Messages", function() A.reading = nil end)
      y = y + 46
      if #A.notes == 0 then UI.text("No messages. Every file of this creature was understood.", x + 18, y, 640, C.good) end
      for i, l in ipairs(wrapped) do
        if y > h - 90 then UI.text("... and more. The command line shows all: --check", x + 18, y, 640, C.dim) break end
        for _, text in ipairs(l) do UI.text(text, x + 30, y, nil, A.notes[i].level == "error" and C.bad or C.text) y = y + 17 end
        UI.color(A.notes[i].level == "error" and C.bad or C.set)
        lg.rectangle("fill", x + 18, y - #l * 17 + 4, 5, #l * 17 - 6)
        y = y + 8
      end
    end
    if A.help then
      local x, y = sheet(w, h, 640, #HELP * 21 + 60, "Mouse and keys", function() A.help = nil end)
      y = y + 46
      for _, l in ipairs(HELP) do
        if l[1] then UI.text(l[1], x + 18, y, 170, C.set) UI.text(l[2], x + 196, y, 430) end
        y = y + (l[1] and 21 or 10)
      end
    end
    if A.modal then
      local lines = {}
      if A.modal.more then lines = select(2, UI.font:getWrap(UI.readable(A.modal.more), 484)) end
      local width, tall = A.modal.more and 520 or 440, 120 + #lines * 17
      local x, y = sheet(w, h, width, tall, A.modal.text)
      for i, text in ipairs(lines) do UI.text(text, x + 18, y + 32 + i * 17, nil, C.text) end
      local buttons = {}
      for i, b in ipairs(A.modal.buttons) do buttons[i] = { b[1], { on = i == 1, click = function() A.modal = nil b[2]() end } } end
      UI.row(x + 18, y + tall - 48, width - 36, buttons)
    end
  end

  local function status(w, h)
    UI.panel(0, h - STATUS, w, STATUS)
    line(0, h - STATUS, w)
    local m = A.message
    local age = m and (A.clock or love.timer.getTime()) - m.at or 99
    if m and (age < 5 or m.tone == "bad" and age < 20) and not (UI.tip and age > 1.5) then
      UI.text(m.text, 10, h - STATUS + 5, w - 20, m.tone and C[m.tone] or C.text)
    elseif UI.tip then UI.text(UI.tip, 10, h - STATUS + 5, w - 20, C.dim)
    elseif A.doc then UI.text(P.hint(), 10, h - STATUS + 5, w - 20, C.dim) end
  end

  -- What the mouse does where things stand now.
  function P.hint()
    if not A.doc then return "" end
    return A.mode == "rules" and (lg.inside and "Click a value to type it, drag its name to change it. Its arrow takes it out." or "Click a value to type it, drag it sideways to change it, right click to take it out of the file.") .. (A.playing and " Space stops the move." or "") or A.playing and (A.playing.held and "Space goes on, Esc ends it." or "Space stops.") or A.mode == "paint" and "Drag a dot to where the joint is painted." or A.mode == "rest" and A.part and "Drag the ring to hang it elsewhere. Drag turns, Alt stretches, Ctrl bends, all sets follow." or A.part and "Drag turns, Shift moves, Alt stretches, Ctrl bends. The wheel turns by a degree." or "Click a part, or drag it. F1 shows all keys."
  end

  -- For QM Engine: the bar above the view.
  local function bar()
    if not A.doc then return end
    local function tab(label, mode, tip, click) return { label, { name = "show " .. mode, on = A.mode == mode, tip = tip, click = click } } end
    local tabs = { tab("Poses", "poses", "Its sets, frame by frame", function() A.choose(A.set) end), tab("At rest", "rest", "The body before any set moves it. Parts are added and taken away here", function() A.go("rest") A.pick(nil) end),
      tab("Paintings", "paint", "What is painted, with its joints", function() A.go("paint") end) }
    if A.doc.ruled then tabs[4] = tab("Rules", "rules", "How it lives and fights: health, brain, moves, guns, voice, and when it comes", function() A.open_rules() end) end
    UI.row(0, 0, 200, tabs)
    line(0, 1, 1)
    local grounds, skins = {}, { { "", "Usual skin" } }
    for i, g in ipairs(View.GROUNDS) do grounds[i] = { tostring(i), g[1] } end
    UI.choice("", 0, 2, 200, { name = "ground", value = tostring(View.ground), options = grounds, tip = "The ground it stands on", set = function(i) View.ground, A.thumbs_old = tonumber(i), true end })
    for _, name in ipairs(A.skins()) do skins[#skins + 1] = { name, name } end
    if #skins > 1 then UI.choice("", 0, 3, 200, { name = "skin", value = A.skin or "", options = skins, tip = "Its skin", set = function(name) A.skin = name ~= "" and name or nil A.refresh() end }) end
    line(0, 4, 1)
    local buttons = { { "Find", { tip = "Goes to any creature, set, part, move or rule by its name (Ctrl+F)", click = A.find } }, { "Keys", { on = A.help, tip = "Everything the mouse and the keys do (F1)", click = function() A.help = not A.help end } } }
    if A.mode ~= "paint" then table.insert(buttons, 1, { "Fit", { tip = "The whole body in the middle (Home). Ctrl and wheel zooms, dragging the ground moves it", click = View.fit } }) end
    UI.row(0, 5, 200, buttons)
    line(0, 6, 1)
    -- last, so that a narrow bar breaks before them
    local function check(label, key, tip) UI.check(label, { on = View[key], tip = tip, set = function(on) View[key] = on end }) end
    if A.mode == "poses" then check("Shades", "ghosts", "The frame before in blue, the one after in red") end
    if A.mode == "poses" or A.mode == "rest" then check("Joints", "joints", "Every joint and what hangs on it") end
    if A.mode ~= "paint" then check("Soldier", "soldier", "A soldier beside it, as big as in the game") end
  end

  -- Where changes go, above the numbers.
  local function head()
    if not A.doc then return end
    local own, target = A.doc.own, A.target()
    if target then
      local outside = A.outside(target)
      UI.text(outside and ("Not a file of this mod, so it can't be saved here: %s, %s"):format(target.pack.name, target.path) or (target == own or target == A.doc.own_rest or target == A.doc.ruled) and "Changes go to this creature: " .. target.path
        or own and target.form ~= "sheet" and "Changes go to the plan, for all that have it: " .. target.path or "Changes go to " .. target.path, 0, 0, nil, outside and C.bad or C.dim)
    end
    -- a plan of another mod can't be changed from here
    if own and A.mode ~= "rules" and not A.outside(A.doc.plan) then
      UI.check("Only this creature", { on = A.only, set = A.switch_only, tip = A.only and "Changes go into this creature alone" or "Changes go into the plan, to every creature that has it" })
    end
    if A.lost then UI.row(0, 30, 200, { { "Read theirs", { tip = "Drop what was changed here and read " .. A.lost .. " again", click = A.take_theirs } } }) end
    line(0, 60, 1)
  end
  function P.describe(name) if name == "top" then bar() elseif name == "side" then left(600) else head() right(0, 600) end end

  function P.draw()
    local w, h = lg.getDimensions()
    local side = A.doc and A.mode == "rules" and RULES or RIGHT
    local vx, vy, vw, vh = LEFT, TOP, w - LEFT - side, h - TOP - STATUS - (A.doc and BOTTOM or 0)
    View.draw(vx, vy, vw, vh)
    if A.doc then tools(vx, vy, vw, vh)
    else
      local mine = A.pack and A.pack ~= Files.packs[1]
      UI.text(mine and (#A.list == 0 and A.pack.name .. " has no creatures yet." or "Nothing in " .. A.pack.name .. " can be shown yet.") or "Drop the folder of a pack on this window.", vx, vy + vh / 2 - 54, vw, nil, "center", UI.big)
      UI.text(mine and (#A.list == 0 and "Make its first creature, or a plan of your own." or "The line at the bottom says why. It is tried again as soon as you mend it.") or "It is a mod with creatures/ or plans/ in it. Or make a new one.", vx, vy + vh / 2 - 26, vw, { 0.86, 0.87, 0.80 }, "center")
      UI.row(vx + vw / 2 - 150, vy + vh / 2 + 4, 300, mine and { { "New creature", { on = true, click = function() A.new_form("creature") end } }, { "New plan", { click = function() A.new_form("plan") end } } }
        or { { "New pack", { on = true, click = function() A.new_form("pack") end } } })
    end
    if A.doc then bottom(LEFT, h - STATUS - BOTTOM, vw) end
    if not lg.inside then
      left(h)
      right(w - side, h)
      top(w)
      status(w, h)
    end
    overlays(w, h)
    UI.draw_open(w, h)
  end

  return P
end
