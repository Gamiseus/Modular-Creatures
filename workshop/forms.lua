-- The windows in which something new is made: a pack, a creature, a plan, a part.
local UI, New, Files, Doc, Words = require("ui"), require("new"), require("files"), require("doc"), require("rulewords")
local lg = require("screen")
local C, floor, max, min = UI.C, math.floor, math.max, math.min

return function(A, View)
  -- Small moving pictures of plans ------------------------------------------------------------------------------------

  local function card(plan, ref)
    local id = A.pack.id .. ":" .. (plan.pack == A.pack and plan.name or plan.pack.id .. "/" .. plan.name) .. " (picture)"
    local facts = A.Rig.kind(id, { plan = ref })
    if not facts then return { name = plan.name, ref = ref } end
    local K, rig = A.Rig.kinds[id], A.Rig.new(id, { seed = 1 })
    A.Rig.kinds[id], A.Rig.sources[id] = nil, nil
    rig.id, rig.light = nil, 0
    local want = A.Rig.want()
    A.Rig.step(rig, 0, want)
    local _, x0, y0, x1, y1 = A.Rig.bounds(rig, true)
    return { name = plan.name, ref = ref, K = K, rig = rig, want = want, x = (x0 + x1) / 2, y = (y0 + y1) / 2, w = x1 - x0, h = y1 - y0 }
  end

  -- They walk, stand a while, and walk on.
  function A.play_cards(dt)
    A.form.clock = (A.form.clock or 0) + dt
    for _, c in ipairs(A.form.cards) do
      if c.rig then
        if A.form.clock % 5 < 3.4 then c.want.y = c.want.y + c.K.speed * min(dt, 0.1) end
        A.Rig.step(c.rig, min(dt, 0.1), c.want)
      end
    end
  end

  -- A walking body in the middle of a box, z screen pixels to one of the game.
  local function walker(c, x, y, w, h, z)
    lg.setScissor(x, y, w, h)
    lg.push()
    lg.translate(floor(x + w / 2), floor(y + h / 2))
    lg.scale(z)
    lg.translate(-c.rig.x - c.x, -c.rig.y - c.y)
    View.body(c.rig, z)
    lg.pop()
    lg.setScissor()
  end

  -- Opening a form ----------------------------------------------------------------------------------------------------

  function A.new_form(kind, folder)
    A.menu, A.news, A.message = nil, nil, nil
    if (kind == "creature" or kind == "plan") and not A.pack then kind = "pack" end
    local f = { kind = kind, name = "" }
    A.form = f
    if kind == "pack" then
      local last = A.recent[1] and A.recent[1]:match("^(.*)/[^/]+$") or love.filesystem.getUserDirectory():gsub("\\", "/"):gsub("/+$", "")
      f.parent, f.id, f.author = folder and Files.absolute(folder) or last, "", ""
    elseif kind == "move" then f.find = ""
    elseif kind == "copy" or kind == "rename" then f.name = tostring(A.doc.data.name or A.doc.name)
    elseif kind == "part" then
      f.on = A.part and A.K.parts[A.part] or A.K.parts[A.K.core]
      f.on = A.K.defs[f.on.base] and f.on.base or f.on.name
      f.shape, f.links = "spike", 1
      f.side = A.is_pair(A.K.index[f.on] or A.K.groups[f.on][1]) and "both" or "middle"
    else
      f.cards, UI.scroll.cards = {}, nil
      for _, plan in ipairs(New.plans(A.pack)) do f.cards[#f.cards + 1] = card(plan, plan.name) end
      if kind == "plan" then table.insert(f.cards, 1, { name = "From nothing" }) end
      f.pick = 1
      if A.doc and A.doc.plan_name then for i, c in ipairs(f.cards) do if A.doc.plan_name:match(":(.+)$") == c.ref then f.pick = i end end end
    end
    A.ask_name()
  end

  -- The name is what is typed first.
  function A.ask_name()
    local f = A.form
    if f.kind == "move" then
      local function find(t) f.find = t UI.scroll.moves = 0 end
      UI.focus = { id = "field Find", text = f.find, live = find, done = find }
      return
    end
    local function set(t) f.name = t end
    UI.focus = { id = "field Name", text = f.name, live = set, done = set, all = f.name ~= "" or nil }
  end

  local function made(what, name, text)
    A.form = nil
    A.list = A.contents(A.pack)
    if A.on_made then A.on_made() end
    if A.open(A.pack, what, name) then A.say(text, "good") end
  end

  -- A pack's id, and the folder of its own that it gets by it.
  local function pack_folder(f)
    local id = f.id ~= "" and f.id or New.slug(f.name, "-")
    return id, Files.absolute(f.parent:gsub("^%s+", ""):gsub("%s+$", "") .. "/" .. id)
  end

  local MAKE = {}
  for kind, name in pairs({ copy = "copy_creature", rename = "rename_creature" }) do
    MAKE[kind] = function(f)
      local ok, why = A[name]((f.name:match("^%s*(.-)%s*$")))
      if ok then A.form = nil else f.wrong = why end
    end
  end
  function MAKE.pack(f)
    local id, folder = pack_folder(f)
    local made, err, path = New.pack(folder, id, f.name, f.author)
    if not made then f.wrong, f.wrong_path = err, path return end
    A.form = nil
    A.open_pack(folder)
    A.say("The pack is in " .. folder .. ". Make its first creature.", "good")
  end
  function MAKE.creature(f)
    local c = f.cards[f.pick]
    local name, err, path = New.creature(A.pack, f.name, c and c.ref, f.size)
    if not name then f.wrong, f.wrong_path = err, path return end
    made("creature", name, ("Made creatures/%s/creature.lua. \"At rest\" changes its body, the sets how it moves."):format(name))
  end
  function MAKE.plan(f)
    local name, err, path = New.plan(A.pack, f.name, f.cards[f.pick].ref)
    if not name then f.wrong, f.wrong_path = err, path return end
    made("plan", name, ("Made plans/%s/plan.lua. \"At rest\" adds parts to it and moves them."):format(name))
    A.go("rest")
  end
  function MAKE.move(f)
    local pick = f.pick or f.first
    f.pick = nil
    if not pick then f.wrong = "No move is about that." return end
    if A.add_move(pick) then A.form = nil else f.wrong = A.message and A.message.text end
  end
  function MAKE.part(f)
    if A.add_part(f) then A.form = nil else f.wrong = A.message.text end
  end

  -- Drawing ------------------------------------------------------------------------------------------------------------

  local function cards(f, x, y, w, h)
    -- three beside one another, fewer where there is little room
    local cols = max(1, min(3, floor(w / 100)))
    local each, tall = floor((w - 10) / cols), floor(h / 3)
    local rows = math.ceil(#f.cards / cols)
    local most = max(0, rows * tall - h)
    -- at first the chosen one is in sight
    local s = min(UI.scroll.cards or max(0, floor((f.pick - 1) / cols) - 2) * tall, most)
    UI.scroll.cards = s
    local function wheel(d) UI.scroll.cards = max(0, min(most, s - d * 50)) end
    UI.place({ x = x, y = y, w = w, h = h, wheel = wheel })
    for i, c in ipairs(f.cards) do
      local cx, cy = x + (i - 1) % cols * each, y + floor((i - 1) / cols) * tall - s
      local top, bottom = max(cy, y), min(cy + tall - 6, y + h)
      if bottom > top then
        UI.clip(y, h)
        local over = UI.place({ x = cx, y = cy, w = each - 6, h = tall - 6, label = "plan card " .. c.name, keep = true, wheel = wheel, click = function() f.pick, f.wrong = i, nil end })
        UI.clip()
        lg.setScissor(x, y, w, h)
        UI.color(View.GROUNDS[View.ground][2])
        lg.rectangle("fill", cx, cy, each - 6, tall - 6, 3)
        lg.setScissor()
        if c.rig then
          lg.setScissor(cx, top, each - 6, bottom - top)
          lg.push()
          local z = min((each - 14) / c.w, (tall - 34) / c.h) / 1.15
          lg.translate(floor(cx + (each - 6) / 2), floor(cy + (tall - 24) / 2))
          lg.scale(z)
          lg.translate(-c.rig.x - c.x, -c.rig.y - c.y)
          View.body(c.rig, z)
          lg.pop()
        end
        lg.setScissor(x, y, w, h)
        if not c.ref then
          local image = A.shape_picture("plate")
          lg.setColor(1, 1, 1)
          lg.draw(image, floor(cx + (each - 6 - image:getWidth()) / 2), floor(cy + (tall - 24 - image:getHeight()) / 2))
        end
        UI.color(C.panel, 0.8)
        lg.rectangle("fill", cx, cy + tall - 26, each - 6, 20)
        UI.text(c.name, cx + 6, cy + tall - 24, each - 18, c.rig and C.text or C.dim)
        UI.color(f.pick == i and C.set or over and C.dim or C.line)
        lg.setLineWidth(f.pick == i and 2 or 1)
        lg.rectangle("line", cx + 1, cy + 1, each - 8, tall - 8, 3)
        lg.setLineWidth(1)
        lg.setScissor()
      end
    end
    if most > 0 then
      UI.color(C.line)
      lg.rectangle("fill", x + w - 5, y + s / (rows * tall) * h, 4, h * h / (rows * tall), 2)
    end
  end

  local DRAW = {}

  function DRAW.pack(f, x, y, w)
    local id, folder = pack_folder(f)
    y = UI.field("Name", x, y, w, { value = f.name, set = function(t) f.name, f.wrong = t, nil end })
    y = UI.field("Id", x, y, w, { value = id, tip = "What other mods and saved games call it. It should never change", set = function(t) f.id, f.wrong = t, nil end })
    y = UI.field("Goes into", x, y, w, { value = f.parent, tip = "The folder around it. The pack gets a folder of its own in there, named by its id. You can drop a folder on the window", set = function(t) f.parent, f.wrong = t, nil end })
    if id ~= "" then
      UI.text("This is made:", x + 70, y - 2, 80, C.dim, nil, UI.small)
      UI.text(UI.middle(folder .. "/", w - 150, UI.small), x + 150, y - 2, nil, C.set, nil, UI.small)
    else UI.text("Give it a name, and its own folder is made in there.", x + 70, y - 2, w - 70, C.dim, nil, UI.small) end
    y = y + 20
    y = UI.field("By", x, y, w, { value = f.author, tip = "Your name, for the list of mods", set = function(t) f.author = t end })
    UI.text("A mod of its own for your creatures. Drop its folder onto the QuarterMaster launcher to play with it.", x, y + 6, w, C.dim, nil, UI.small)
  end

  local function about_folder(f, kind, x, y, w)
    local slug = New.slug(f.name)
    UI.text(slug ~= "" and ("%s/%ss/%s/"):format(A.pack.name, kind, slug) or "", x + 70, y - 2, w - 70, C.dim, nil, UI.small)
    return y + 16
  end

  function DRAW.creature(f, x, y, w, h)
    local left = min(300, floor(w * 0.45))
    local top = y
    y = UI.field("Name", x, y, left, { value = f.name, set = function(t) f.name, f.wrong = t, nil end })
    y = about_folder(f, "creature", x, y, left)
    local c = f.cards[f.pick]
    if c and c.K then
      local size = f.size or c.K.size
      local function set(v) f.size = max(4, min(600, floor(v + 0.5))) end
      y = UI.number("Size, nose to tail", x, y, left, { id = "size", name = "size", value = size, step = 1, changed = f.size ~= nil, unit = " px", set = set, clear = function() f.size = nil end,
        tip = "Pixels of the game; a soldier is 36 long with his rifle. Drag the body below as well" })
      local bh = top + h - y - 6
      -- while the size is dragged the scale stays, or nothing would seem to grow
      if not UI.held then f.zoom = min(bh / (c.h * size / c.K.size + 26), (left - 20) / (c.w * size / c.K.size + 42), 5) end
      local z, k = f.zoom, size / c.K.size
      -- the soldier stands beside it, 24 pixels wide
      local wide = floor(left - 28 * z)
      local cx, cy = x + wide / 2, y + 4 + bh / 2
      UI.place({ x = x, y = y + 4, w = left, h = bh, label = "size picture", tip = "Drag up or down, away from its middle, to make it larger",
        move = function(_, my, _, fy)
          local d = UI.held
          d.size = d.size or size
          set(d.size * max(0.1, math.abs(my - cy) / max(12, math.abs(fy - cy))))
        end, click = function() end })
      UI.color(View.GROUNDS[View.ground][2])
      lg.rectangle("fill", x, y + 4, left, bh, 3)
      walker(c, x, y + 4, wide, bh, z * k)
      lg.setScissor(x, y + 4, left, bh)
      View.man(x + left - 16 * z, cy, z)
      UI.color(C.set)
      for s = -1, 1, 2 do
        local ly = cy + s * c.h * k * z / 2
        lg.line(cx - 30, ly, cx + 30, ly)
      end
      lg.setScissor()
    end
    UI.text("Its plan", x + left + 20, top + 4, 200, C.dim)
    if #f.cards == 0 then UI.text("There is no plan yet. Make one first.", x + left + 20, top + 30, w - left - 20, C.set) end
    cards(f, x + left + 20, top + 26, w - left - 20, h - 26)
  end

  function DRAW.plan(f, x, y, w, h)
    local top = y
    y = UI.field("Name", x, y, 300, { value = f.name, set = function(t) f.name, f.wrong = t, nil end })
    y = about_folder(f, "plan", x, y, 300)
    UI.color(C.dim)
    lg.printf("A plan is a body with its poses. Many creatures can share it. One that starts from another plan has all its parts and sets, and changes along with it.", x, y + 8, 290)
    UI.text("It starts from", x + 320, top + 4, 200, C.dim)
    cards(f, x + 320, top + 26, w - 320, h - 26)
  end

  function A.shape_picture(name)
    A.shapes = A.shapes or {}
    if not A.shapes[name] then
      for _, s in ipairs(A.SHAPES) do
        if s[1] == name then A.shapes[name] = lg.newImage(A.Rig.shape_picture(name, s[2], s[3], 3, A.Rig.shape_color(name, nil, nil), 1)) end
      end
    end
    return A.shapes[name]
  end

  function DRAW.part(f, x, y, w, h)
    -- its file can have been changed outside meanwhile, and the part be gone
    if not (A.K.index[f.on] or A.K.groups[f.on]) then f.on = A.K.parts[A.K.core].name end
    local left = 250
    local top = y
    y = UI.field("Name", x, y, left, { value = f.name, set = function(t) f.name, f.wrong = t, nil end })
    local pair = A.is_pair(A.K.index[f.on] or A.K.groups[f.on][1])
    UI.text("Hangs on", x, y + 4, 70, C.dim)
    local rows, seen = {}, {}
    for _, p in ipairs(A.K.parts) do
      local name = A.K.defs[p.base] and p.base or p.name
      if not seen[name] then
        seen[name] = true
        rows[#rows + 1] = { text = name, on = f.on == name, name = "on " .. name, click = function()
          f.on, f.wrong = name, nil
          local both = A.is_pair(A.K.index[name] or A.K.groups[name][1])
          if both and f.side == "middle" then f.side = "both" end
        end }
      end
    end
    UI.list("hangs on", x + 70, y, left - 70, top + h - y - 6, rows)

    local rx, rw = x + left + 20, w - left - 20
    y = top
    local function side(s) return { on = f.side == s, name = "side " .. s, off = s == "middle" and pair, click = function() f.side = s end } end
    y = UI.row(rx, y, rw, { { "In the middle", side("middle") }, { "Both sides", side("both") }, { "Left", side("L") }, { "Right", side("R") } })
    y = UI.number("Links, one hanging on the other", rx, y, rw, { id = "links", name = "links", value = f.links, step = 1, changed = f.links > 1, set = function(v) f.links = max(1, min(40, floor(v + 0.5))) end, clear = function() f.links = 1 end,
      tip = "More than 1 for a tail or a tentacle" }) + 4
    local each, tall = floor(rw / 5), 92
    for i, s in ipairs(A.SHAPES) do
      local sx, sy = rx + (i - 1) % 5 * each, y + floor((i - 1) / 5) * tall
      local over = UI.place({ x = sx, y = sy, w = each - 6, h = tall - 6, label = "shape " .. s[1], keep = true, tip = "What stands in for it until it is painted", click = function() f.shape = s[1] end })
      UI.color(View.GROUNDS[View.ground][2])
      lg.rectangle("fill", sx, sy, each - 6, tall - 6, 3)
      local image = A.shape_picture(s[1])
      local iw, ih = image:getDimensions()
      local z = min(1, (each - 16) / iw, (tall - 32) / ih)
      lg.setColor(1, 1, 1)
      lg.draw(image, floor(sx + (each - 6) / 2), floor(sy + (tall - 26) / 2 + 2), 0, z, z, iw / 2, ih / 2)
      UI.text(s[1], sx, sy + tall - 23, each - 6, nil, "center", UI.small)
      UI.color(f.shape == s[1] and C.set or over and C.dim or C.line)
      lg.setLineWidth(f.shape == s[1] and 2 or 1)
      lg.rectangle("line", sx + 1, sy + 1, each - 8, tall - 8, 3)
      lg.setLineWidth(1)
    end
  end

  local function another(f, x, y, w)
    y = UI.field("Name", x, y, w, { value = f.name, set = function(t) f.name, f.wrong = t, nil end })
    y = about_folder(f, "creature", x, y, w)
    if f.kind == "rename" then UI.text("Its folder is renamed as well. Saved battles still find it.", x + 70, y + 2, w - 70, C.dim, nil, UI.small) end
  end
  DRAW.copy, DRAW.rename = another, another

  -- All moves there are, by what they are for.
  function DRAW.move(f, x, y, w, h)
    local bottom = y + h
    y = UI.field("Find", x, y, w, { value = f.find, tip = "A word of its name or of what it does", set = function(t) f.find = t UI.scroll.moves = 0 end })
    local rows, look = {}, f.find:lower()
    f.first = nil
    for _, g in ipairs(Words.MOVES) do
      local head
      for _, m in ipairs(g[2]) do
        if look == "" or (g[1] .. " " .. m[1] .. " " .. m[2]):lower():find(look, 1, true) then
          if not head then head = true rows[#rows + 1] = { text = g[1]:upper(), head = true } end
          f.first = f.first or m[1]
          rows[#rows + 1] = { text = m[1], right = m[2], name = "move " .. m[1], click = function() f.pick = m[1] f.make() end }
        end
      end
    end
    if #rows == 0 then UI.text("No move is about that.", x, y + 4, w, C.dim) return end
    UI.list("moves", x, y, w, bottom - y, rows)
  end

  local SIZE = { copy = { 560, 190, "Copy the creature" }, rename = { 560, 190, "Rename the creature" }, move = { 640, 560, "Add a move" }, pack = { 620, 290, "A new pack" }, creature = { 960, 560, "A new creature" }, plan = { 960, 560, "A new plan" }, part = { 760, 430, "A new part" } }
  function A.draw_form(w, h, sheet)
    local f = A.form
    f.make = function() f.wrong_path = nil MAKE[f.kind](f) if f.wrong and f.name == "" and f.kind ~= "move" then A.ask_name() end end
    local s = SIZE[f.kind]
    local fw, fh = min(w - 40, s[1]), min(h - 40, s[2])
    local x, y = sheet(w, h, fw, fh, s[3])
    DRAW[f.kind](f, x + 18, y + 46, fw - 36, fh - 100)
    local by = y + fh - 38
    if f.wrong then
      -- the reason, on two lines when it is long, and then the path
      local _, lines = UI.font:getWrap(UI.readable(f.wrong), fw - 230)
      if #lines > 2 then lines = { lines[1], UI.fit(table.concat(lines, " ", 2), fw - 230) } end
      if f.wrong_path then lines[#lines + 1] = UI.middle(f.wrong_path, fw - 230) end
      for i, text in ipairs(lines) do UI.text(text, x + 18, by + 4 + (i - #lines) * 16 + (#lines > 1 and 4 or 0), nil, C.bad) end
    end
    if f.kind ~= "move" then UI.button(f.kind == "copy" and "Copy it" or f.kind == "rename" and "Rename it" or "Make it", x + fw - 188, by, 90, { name = "Make it", on = true, click = f.make }) end
    UI.button("Cancel", x + fw - 92, by, 74, { click = function() A.form = nil end })
  end
end
