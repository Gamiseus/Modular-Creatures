-- The paintings of what is open, each with its joints and its middle line, which can be dragged. Saved into parts.lua.
local UI, Edit, Files, New = require("ui"), require("edit"), require("files"), require("new")
local lg = require("screen")
local C, floor, max, min = UI.C, math.floor, math.max, math.min

return function(A, View)
  local HANG, FAR, LINE = { 1, 0.25, 0.2 }, { 1, 0.65, 0.15 }, { 0.35, 0.65, 1 }

  local function same_point(a, b) return a and b and a[1] == b[1] and a[2] == b[2] end

  -- A picture of a sheet's folder, as it is painted; nil when there is none.
  local function picture(sheet, path)
    A.pictures = A.pictures or {}
    local key = sheet.pack.id .. ":" .. sheet.folder .. path
    if A.pictures[key] == nil then
      local data = Files.host.image_data(sheet.pack.id, sheet.folder .. path)
      A.pictures[key] = data and lg.newImage(data) or false
      if data then A.pictures[key]:setFilter("linear", "nearest") end
    end
    return A.pictures[key] or nil
  end
  -- e: what Edit.painting makes of an entry
  local function image_of(sheet, e)
    if e.image then return picture(sheet, e.image) end
    return A.skin and picture(sheet, "parts@" .. A.skin .. ".png") or picture(sheet, "parts.png")
  end

  -- The box of a painting on its picture: x, y, w, h.
  local function box_of(sheet, name)
    local e = Edit.painting(sheet.file.sets.pieces[name])
    if not e then return nil end
    if e.image then
      local image = image_of(sheet, e)
      if not image then return nil end
      return 0, 0, image:getWidth(), image:getHeight()
    end
    return e.x, e.y, e.w, e.h
  end

  -- The part a painting is for: "claw_longL@open" is for the part whose art is "claw_long".
  local function part_of(name)
    local stem = name:gsub("@.*$", "")
    local tries = { stem, (stem:gsub("[LR]$", "")) }
    tries[3] = tries[2]:gsub("%d+$", "")
    for _, t in ipairs(tries) do for _, p in ipairs(A.K.parts) do if p.art == t then return p end end end
  end

  -- Where the joints are, in painted pixels inside the box, and whether the file says so.
  local function joints(sheet, name)
    local raw = sheet.file.sets.pieces[name]
    local e, _, _, w, h = Edit.painting(raw), box_of(sheet, name)
    if not w then w, h = 1, 1 end
    local art = Edit.art(raw.art or sheet.file.sets.art or A.K.look.art)
    local p = part_of(name)
    local ax, ay, fx, fy = A.Rig.shape_joints(p and p.shape or "limb", w / art, h / art)
    local at, to, line = e.at, e.to, e.spine
    return at or { ax * art, ay * art }, to or line and line[#line] or { fx * art, fy * art }, line, at and true or false, to and true or false
  end
  A.joints = joints

  -- Writes them the way this painting is written: by number, or by name for a picture of its own.
  local function put_joint(sheet, name, which, v)
    local e = sheet.file.sets.pieces[name]
    local at, to, line = joints(sheet, name)
    -- the ends of the middle line go with the joints they lie on
    if line and which == "at" and same_point(line[1], at) then line[1] = { v[1], v[2] } end
    if line and which == "to" and same_point(line[#line], to) then line[#line] = { v[1], v[2] } end
    if e.image then e[which] = v return end
    if which == "to" then e[5], e[6], e[7], e[8] = at[1], at[2], v[1], v[2] else e[5], e[6] = v[1], v[2] end
  end

  local function inside(v, w, h) return { max(0, min(w, floor(v[1] * 2 + 0.5) / 2)), max(0, min(h, floor(v[2] * 2 + 0.5) / 2)) } end

  -- Changes a painting's numbers in one step. The body follows when `finish` is called.
  function A.paint_step(change)
    A.doc:step(nil, A.now(), A.where())
    change()
    A.refresh()
  end

  function A.set_joint(which, v)
    local p = A.piece
    local _, _, w, h = box_of(p.sheet, p.name)
    if not w then return end
    A.paint_step(function() put_joint(p.sheet, p.name, which, inside(v, w, h)) end)
  end

  -- A point more in the middle line, where it fits between two others; the line begins with the two joints.
  local function add_point(sheet, name, x, y)
    A.paint_step(function()
      local e = sheet.file.sets.pieces[name]
      local at, to, line = joints(sheet, name)
      if not line then line = { { at[1], at[2] }, { to[1], to[2] } } e.spine = line end
      local best, least = 1, 1e9
      for i = 1, #line - 1 do
        local a, b = line[i], line[i + 1]
        local dx, dy = b[1] - a[1], b[2] - a[2]
        local t = max(0, min(1, ((x - a[1]) * dx + (y - a[2]) * dy) / max(dx * dx + dy * dy, 1e-6)))
        local d = (x - a[1] - t * dx) ^ 2 + (y - a[2] - t * dy) ^ 2
        if d < least then best, least = i, d end
      end
      table.insert(line, best + 1, { x, y })
    end)
  end
  local function drop_point(sheet, name, i)
    A.paint_step(function()
      local e = sheet.file.sets.pieces[name]
      table.remove(e.spine, i)
      if #e.spine < 3 then e.spine = nil end
    end)
  end

  -- The sheets in the order in which they are looked through.
  local function sheets()
    local out = {}
    for _, place in ipairs(A.K.sheets) do
      for _, s in ipairs(A.doc.sheets) do
        if s.file and s.pack.id == place.pack and s.folder == place.folder .. "/" then out[#out + 1] = s end
      end
    end
    return out
  end

  -- Where everything is at a zoom: cards, headings and the height of all.
  local function lay_out(list, z, w)
    local cards, heads, y = {}, {}, 0
    for _, s in ipairs(list) do
      heads[#heads + 1] = { s = s, y = y }
      y = y + 22
      local names = {}
      for name in pairs(s.file.sets.pieces) do if type(name) == "string" and box_of(s, name) then names[#names + 1] = name end end
      table.sort(names)
      local x, row = 0, 0
      for _, name in ipairs(names) do
        local _, _, bw, bh = box_of(s, name)
        local cw, ch = max(bw * z, min(w, UI.width(name, UI.small))) + 22, bh * z + 38
        if x + cw > w and x > 0 then x, y, row = 0, y + row, 0 end
        cards[#cards + 1] = { s = s, name = name, x = x, y = y, w = cw, h = ch, bw = bw, bh = bh }
        x, row = x + cw, max(row, ch)
      end
      y = y + row + 6
    end
    return cards, heads, y
  end

  local function handle(x, y, color, hollow, over)
    local r = over and 6 or 5
    lg.setColor(0, 0, 0, 0.85)
    lg.circle("fill", x, y, r + 1.5)
    UI.color(color)
    lg.circle(hollow and "line" or "fill", x, y, r)
  end

  local function card(c, x, y, z, wheel)
    local s, name = c.s, c.name
    local e = Edit.painting(s.file.sets.pieces[name])
    local bx, by = x + 8, y + 24
    local picked = A.piece and A.piece.sheet.folder == s.folder and A.piece.sheet.pack == s.pack and A.piece.name == name
    local function here(mx, my) return inside({ (mx - bx) / z, (my - by) / z }, c.bw, c.bh) end
    local function pick() A.piece = { sheet = s, name = name } end
    UI.place({ x = x, y = y, w = c.w, h = c.h, label = "painting " .. name, tip = "Red is where it hangs, orange where the next part hangs on it. A right click puts a point into the middle line. Ctrl and wheel: larger", wheel = wheel,
      click = function(button, mx, my) pick() if button == 2 then local p = here(mx, my) add_point(s, name, p[1], p[2]) end end })
    if picked then UI.color(C.raised) lg.rectangle("fill", x, y, c.w - 4, c.h - 4, 3) end
    UI.text(name, x + 8, y + 5, c.w - 14, part_of(name) and C.text or C.set, nil, UI.small)
    UI.color(View.GROUNDS[View.ground][2])
    lg.rectangle("fill", bx, by, c.bw * z, c.bh * z)
    local image = image_of(s, e)
    if image then
      local qx, qy, qw, qh = box_of(s, name)
      lg.setColor(1, 1, 1)
      lg.draw(image, lg.newQuad(qx, qy, qw, qh, image:getDimensions()), bx, by, 0, z, z)
    end
    UI.color(picked and C.set or C.line)
    lg.rectangle("line", bx - 0.5, by - 0.5, c.bw * z + 1, c.bh * z + 1)

    local at, to, line, at_said, to_said = joints(s, name)
    local function point(label, v, color, hollow, tip, move, click)
      local px, py = bx + v[1] * z, by + v[2] * z
      local over = UI.place({ x = px - 8, y = py - 8, w = 16, h = 16, label = label .. " " .. name, tip = tip, move = move and function(mx, my, fx, fy)
        local d = UI.held
        if not d.stepped then d.stepped, d.v = true, { v[1], v[2] } A.doc:step(nil, A.now(), A.where()) pick() end
        move(inside({ d.v[1] + (mx - fx) / z, d.v[2] + (my - fy) / z }, c.bw, c.bh))
      end, done = A.refresh, click = click or pick, wheel = wheel })
      handle(px, py, color, hollow, over)
    end
    if line then
      local points = {}
      for _, v in ipairs(line) do points[#points + 1], points[#points + 2] = bx + v[1] * z, by + v[2] * z end
      lg.setLineWidth(3)
      lg.setColor(0, 0, 0, 0.6)
      lg.line(points)
      lg.setLineWidth(1.5)
      UI.color(LINE)
      lg.line(points)
      lg.setLineWidth(1)
      for i, v in ipairs(line) do
        if not (i == 1 and same_point(v, at)) and not (i == #line and same_point(v, to)) then
          point("line" .. i, v, LINE, false, "A point of the middle line. A right click takes it out", function(p) line[i][1], line[i][2] = p[1], p[2] end,
            function(button) pick() if button == 2 then drop_point(s, name, i) end end)
        end
      end
    end
    point("far", to, FAR, not to_said, "Where the next part hangs on " .. name .. (to_said and "" or ". Not written yet, so it is worked out from the shape"), function(p) put_joint(s, name, "to", p) end)
    point("joint", at, HANG, not at_said, "Where " .. name .. " hangs" .. (at_said and "" or ". Not written yet, so it is worked out from the shape"), function(p) put_joint(s, name, "at", p) end)
  end

  -- Whether a sheet is one picture, and not only pictures of single parts.
  function A.has_picture(sheet)
    if sheet.picture == nil then sheet.picture = Files.read(sheet.pack, sheet.folder .. "parts.png", true) ~= nil end
    return sheet.picture
  end
  -- A file of the pack in the paint program that was picked. Inside QM Engine that one opens it (plugin.lua).
  -- A.painter: its name; "" for whatever Windows has; nil while nobody was asked.
  function A.open_outside(path)
    if not A.painter then return A.choose_painter(path) end
    if not Files.outside(A.pack.folder .. "/" .. path, A.painter_path) then A.say(A.painter .. " can't be started. Pick another program.", "bad") end
  end
  function A.choose_painter(path)
    local options = Files.painters()
    if A.painter_path and A.painter_path ~= "" then
      local there
      for _, o in ipairs(options) do there = there or o[1] == A.painter_path end
      if not there then table.insert(options, 1, { A.painter_path, A.painter }) end
    end
    options[#options + 1] = { "", "The computer's own choice", nil, "often only a viewer" }
    options[#options + 1] = { "?", "Another one: type where it is..." }
    local function pick(program)
      if program == "?" then return UI.ask("painter", function(typed) if typed ~= "" then pick((typed:gsub('^"(.*)"$', "%1"))) end end) end
      if program ~= "" and not Files.is_file(program) then return A.say("There is no program " .. program, "bad") end
      A.set_painter(program, true)
      if path then A.open_outside(path) end
    end
    UI.open = { x = UI.x - 130, y = UI.y + 12, w = 260, value = A.painter_path, set = pick, find = "", options = options, prompt = "What do you paint with?" }
  end
  function A.set_painter(program, keep)
    A.painter_path, A.painter = program, program == "" and "" or nil
    for _, o in ipairs(Files.painters()) do if o[1] == program then A.painter = o[2] end end
    A.painter = A.painter or program:match("([^/\\]+)%.%w+$") or program:match("[^/\\]+$") or program
    if keep and not A.quiet then love.filesystem.write("painter.txt", program) end
  end

  -- The folder a sheet of its own would lie in.
  function A.sheet_folder() return A.doc.folder or "plans/" .. A.doc.name .. "/" end
  function A.has_sheet()
    for _, s in ipairs(A.doc.sheets) do if s.pack == A.pack and s.folder == A.sheet_folder() then return s.file ~= nil end end
  end
  function A.write_template()
    local done, err = New.template(A, A.pack.folder .. "/" .. A.sheet_folder():sub(1, -2), 2)
    if not done then A.say(err, "bad") return end
    A.look_again()
    A.go("paint")
    A.say(("Paint over parts.png in %s. It is read again whenever you save it."):format(A.sheet_folder()), "good")
  end

  local SCROLL = "paintings"
  function A.draw_paintings(x, y, w, h)
    UI.color({ 0.16, 0.165, 0.16 })
    lg.rectangle("fill", x, y, w, h)
    local list = sheets()
    if not A.has_sheet() then
      UI.button("Write a sheet to paint on", x + w - 208, y + 8, 200, { on = #list == 0, tip = "parts.png with a plain shape for each part, guides.png and parts.lua, into " .. A.sheet_folder(), click = A.write_template })
    end
    if #list == 0 then
      UI.text("Nothing is painted yet.", x, y + h / 2 - 34, w, nil, "center", UI.big)
      UI.text("\"Write a sheet to paint on\" makes a parts.png with a plain shape for each part.", x + 20, y + h / 2 - 6, w - 40, C.dim, "center")
      UI.text("Paint over it in any program.", x + 20, y + h / 2 + 14, w - 40, C.dim, "center")
      return
    end
    -- the buttons of the view, and that for a sheet, stand above
    local over = lg.inside and A.has_sheet() and 8 or 40
    local top, room = y + over, h - over - 4
    local cards, heads, height
    local zooms = { 8, 6, 5, 4, 3, 2.5, 2, 1.5 }
    if A.paint_fixed or UI.held and A.paint_zoom then zooms = { A.paint_fixed or A.paint_zoom } end
    for _, z in ipairs(zooms) do
      A.paint_zoom = z
      cards, heads, height = lay_out(list, z, w - 24)
      if height <= room then break end
    end
    local most = max(0, height - room)
    local s = min(UI.scroll[SCROLL] or 0, most)
    UI.scroll[SCROLL] = s
    local function wheel(d)
      if A.held("ctrl") then A.paint_fixed = max(1, min(16, A.paint_zoom * (d > 0 and 1.25 or 0.8)))
      else UI.scroll[SCROLL] = max(0, min(most, s - d * 50)) end
    end
    UI.place({ x = x, y = top, w = w, h = room, wheel = wheel, click = function() A.piece = nil end })
    lg.setScissor(x, top, w, room)
    UI.clip(top, room)
    for _, head in ipairs(heads) do
      local own = head.s.pack == A.pack and head.s.folder == A.sheet_folder()
      UI.text(head.s.folder .. "parts.lua" .. (own and "" or "   others may use this sheet too"), x + 12, top + head.y - s + 3, w - 30, C.dim, nil, UI.small)
    end
    for _, c in ipairs(cards) do
      local cy = top + c.y - s
      if cy < top + room and cy + c.h > top then card(c, x + 8 + c.x, cy, A.paint_zoom, wheel) end
    end
    UI.clip()
    lg.setScissor()
    if most > 0 then
      UI.color(C.line)
      lg.rectangle("fill", x + w - 6, top + s / height * room, 4, room * room / height, 2)
    end
  end
end
