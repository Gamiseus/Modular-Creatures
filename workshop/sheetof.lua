-- One sheet for several creatures: every painting they ask for, once. A sheet that is there already grows by what it lacks.
local Files, File, Edit = require("files"), require("posefile"), require("edit")
local lg, letters = love.graphics, require("letters")
local function readable(text) return (letters(text)) end
local max, ceil, floor = math.max, math.ceil, math.floor

local GAP, NAME = 14, 18          -- free pixels right of a box and above it, where its name stands

-- The creatures a list of names means: { K, ... }, or nil and what is wrong.
local function creatures(app, pack, wanted)
  local all, there = {}, {}
  for _, c in ipairs(app.contents(pack)) do if c.what == "creature" then all[#all + 1] = c.name there[c.name] = true end end
  local names = {}
  if wanted == "all" then names = all else for name in wanted:gmatch("[^,%s]+") do names[#names + 1] = name end end
  if #names == 0 then return nil, pack.name .. " has no creatures yet." end
  local defaults = app.Rig.data(pack.id, app.Rig.DEFAULTS)
  local out = {}
  for _, name in ipairs(names) do
    if not there[name] then return nil, ('There is no creature "%s". There is: %s'):format(name, table.concat(all, ", ")) end
    local folder = "creatures/" .. name
    local t, err = app.Rig.data(pack.id, folder .. "/creature.lua")
    local K, messages
    if t then K, messages = app.Rig.compile(pack.id .. ":" .. name, app.Rig.laid(defaults, t), folder) end
    if not K then
      local m = messages and messages[1]
      return nil, m and m.file .. ": " .. m.text or err
    end
    out[#out + 1] = K
  end
  return out
end

-- Every name a sheet can have the painting of a part under, as the rig looks for them.
local function has(pieces, part, stem)
  for _, name in ipairs(part.link and { stem .. part.link, stem } or { stem }) do
    for _, side in ipairs(part.side ~= 0 and { "L", "", "R" } or { "" }) do
      if pieces[name .. side] ~= nil then return name .. side end
    end
  end
end

-- What the creatures ask for: { [name] = { part, K, size } }, size being how much larger than its box it is drawn, and the names in order.
local function asked(app, kinds, pieces, folder)
  local want, small, elsewhere, shapes = {}, {}, {}, {}
  for _, K in ipairs(kinds) do
    local rig = app.Rig.bare(K)
    app.Rig.pose_rest(rig)
    local own = K.sheets[1] and K.pack .. ":" .. K.sheets[1].folder ~= folder and app.Rig.data(K.sheets[1].pack, K.sheets[1].folder .. "/parts.lua")
    own = own and type(own.pieces) == "table" and own.pieces or {}
    local function ask(i, art)
      local part = K.parts[i]
      -- the game's own guns are painted already
      if part.art:find("^top_") or art and art:find("^top_") then return end
      local stem = art and part.art .. (art:sub(1, 1) == "@" and "" or "@") .. art or part.art
      if has(own, part, stem) or art and has(own, part, art) then elsewhere[K.name] = true return end
      K.asks = true
      shapes[stem] = shapes[stem] or {}
      shapes[stem][part.shape] = shapes[stem][part.shape] or K.folder:match("[^/]+$")
      local size = math.sqrt(math.abs(rig.sx[i] * rig.sy[i]))
      local there = has(pieces, part, stem) or art and has(pieces, part, art)
      if there then
        local art_there = type(pieces[there]) == "table" and pieces[there].art
        if not small[there] or small[there].size < size then small[there] = { size = size, K = K, art = art_there } end
        return
      end
      local w = want[stem]
      if not w or part.box[1] * part.box[2] * size ^ 2 > w.part.box[1] * w.part.box[2] * w.size ^ 2 then want[stem] = { part = part, K = K, size = size } end
    end
    for i in ipairs(K.parts) do if not K.still[i].hide then ask(i) end end
    for _, set in pairs(K.sets) do
      for _, frame in ipairs(set.frames) do
        for i in ipairs(K.parts) do if frame[i] and not frame[i].hide then ask(i, frame[i].art) end end
      end
    end
  end
  local names = {}
  for name in pairs(want) do names[#names + 1] = name end
  table.sort(names)
  return want, names, small, elsewhere, shapes
end

local function same_pixels(from, W, H)
  local out = love.image.newImageData(W, H, from and from:getFormat() or "rgba8")
  if from then out:paste(from, 0, 0) end
  return out
end

-- Gives the files it wrote and lines to tell, or nil and what is wrong.
return function(app, pack, wanted, folder, art, force)
  local Rig = app.Rig
  local kinds, err = creatures(app, pack, wanted)
  if not kinds then return nil, err end

  local text, picture = Files.load(folder .. "/parts.lua"), Files.load(folder .. "/parts.png")
  local before, old
  if force then before = nil
  elseif text then
    before, err = File.load(text, "parts.lua")
    if not before then return nil, folder .. "/" .. err end
    if type(before.pieces) ~= "table" then return nil, folder .. "/parts.lua has no pieces = { ... }" end
    if picture then
      local ok, data = pcall(function() return love.image.newImageData(love.filesystem.newFileData(picture, "parts.png")) end)
      if not ok then return nil, folder .. "/parts.png can't be read as a picture, so nothing was changed." end
      old = data
    end
  elseif picture then return nil, folder .. "/parts.png is there already without a parts.lua. Add --force to write over it." end

  local now = before and Edit.copy(before) or { art = art, pieces = {} }
  local usual = Edit.art(now.art)
  local where = folder:sub(1, #pack.folder + 1) == pack.folder .. "/" and folder:sub(#pack.folder + 2)
  local want, names, small, elsewhere, shapes = asked(app, kinds, now.pieces, where and pack.id .. ":" .. where)

  -- New boxes go below everything that is there.
  local W, top = old and old:getWidth() or 512, old and old:getHeight() or 0
  -- the boxes of a list of entries that can be used
  local function boxes(entries)
    local out = {}
    for name, e in pairs(entries) do
      local p = type(name) == "string" and Edit.painting(e)
      if p and p.x then out[name] = p end
    end
    return out
  end
  for _, e in pairs(boxes(now.pieces)) do W, top = max(W, e.x + e.w), max(top, e.y + e.h) end
  local font = lg.newFont(12)
  local list = {}
  for _, name in ipairs(names) do
    local w = want[name]
    local box, shape = w.part.box, w.part.shape
    -- never coarser than the sheet; larger in halves
    local dense = max(usual, ceil(art * w.size * 2 - 0.01) / 2)
    local f = { name = name, w = ceil(box[1] * dense - 0.001), h = ceil(box[2] * dense - 0.001), art = dense, part = w.part, K = w.K, size = w.size }
    local ax, ay, fx, fy = Rig.shape_joints(shape, box[1], box[2])
    f.joints = { ax * dense, ay * dense, fx * dense, fy * dense }
    list[#list + 1] = f
    W = max(W, f.w + 20, font:getWidth(readable(name)) + 20)
  end
  -- High ones first, so the rows close up.
  table.sort(list, function(a, b) if a.h ~= b.h then return a.h > b.h end return a.name < b.name end)
  local x, y, row = 10, top + 10 + NAME, 0
  for _, f in ipairs(list) do
    local cell = max(f.w, font:getWidth(readable(f.name))) + GAP
    if x > 10 and x + cell - GAP + 10 > W then x, y, row = 10, y + row + GAP + NAME, 0 end
    f.x, f.y = x, y
    x, row = x + cell, max(row, f.h)
    local e = { f.x, f.y, f.w, f.h }
    for i, v in ipairs(f.joints) do e[4 + i] = floor(v * 10 + 0.5) / 10 end
    if f.art ~= usual then e.art = f.art end
    now.pieces[f.name] = e
  end
  local H = #list > 0 and y + row + 10 or top
  local most = lg.getSystemLimits().texturesize
  if W > most or H > most then return nil, ("The sheet would be %d x %d pixels, and %d is the most here. Make two sheets, or a smaller --art."):format(W, H, most) end
  if H == 0 then return nil, "These creatures ask for no painting that isn't on a sheet of their own." end

  -- Names and joints of all of them, old and new, on a picture to lay over the sheet.
  local function frames(which)
    lg.setFont(font)
    lg.setLineWidth(1)
    local all = boxes(now.pieces)
    for name in pairs(which) do
      local e = all[name]
      if e then
        local label = readable(name)
        lg.setColor(0.5, 0.5, 0.5)
        lg.rectangle("line", e.x - 0.5, e.y - 0.5, e.w + 1, e.h + 1)
        -- above its box, or in it where another one is in the way
        local ny, long, room = max(0, e.y - NAME), font:getWidth(label), 1e9
        for _, o in pairs(all) do
          if o ~= e then
            if o.x < e.x + long and o.x + o.w > e.x and o.y < e.y and o.y + o.h > ny + 2 then ny = e.y + 1 end
            -- small enough to end before the name of the next box
            if o.x > e.x and o.y < e.y + e.h and o.y + o.h > e.y then room = math.min(room, o.x - e.x - 3) end
          end
        end
        local k = math.min(1, room / long)
        lg.print(label, e.x, ny + (1 - k) * 12, 0, k, k)
      end
    end
  end
  local new = {}
  for _, f in ipairs(list) do new[f.name] = now.pieces[f.name] end

  local guides = Rig.dev.picture(W, H, 0, 0, 0, 0, function()
    frames(now.pieces)
    local function cross(cx, cy, r, g, b)
      lg.setColor(r, g, b)
      lg.line(cx - 4, cy, cx + 4, cy)
      lg.line(cx, cy - 4, cx, cy + 4)
    end
    for _, e in pairs(boxes(now.pieces)) do
      local ex, ey, line = e.x, e.y, e.spine and {}
      lg.setColor(0.2, 0.45, 1)
      if line then
        for _, p in ipairs(e.spine) do line[#line + 1] = ex + p[1] line[#line + 1] = ey + p[2] end
        lg.line(line)
      else
        local cx, cy, l = ex + e.w / 2, ey + e.h / 2, math.min(12, e.h / 3)
        lg.line(cx, cy - l, cx, cy + l)
        lg.line(cx - 3, cy + l - 4, cx, cy + l, cx + 3, cy + l - 4)
      end
      if e.to then cross(ex + e.to[1], ey + e.to[2], 1, 0.6, 0.1) end
      if e.at then cross(ex + e.at[1], ey + e.at[2], 1, 0.1, 0.1) end
    end
  end)

  local files, notes = {}, {}
  if #list > 0 then
    local sheet = same_pixels(old, W, H)
    local fresh = Rig.dev.picture(W, H, 0, 0, 0, 0, function() frames(new) end)
    if H > top then sheet:paste(fresh, 0, top, 0, top, W, H - top) end
    for _, f in ipairs(list) do
      local color = Rig.shape_color(f.part.shape, f.part.color, f.K.look.roles)
      sheet:paste(Rig.shape_picture(f.part.shape, f.w / f.art, f.h / f.art, f.art, color, 1.1 / f.size), f.x, f.y)
    end
    local written
    if before then written = File.patch(text, before, now, Edit.same)
    else
      written = File.dump_sheet(now, "-- The paintings on parts.png, for several creatures. Each: { x, y, width, height, joint x, joint y, far joint x, far joint y }.\n"
        .. "-- The joints are counted from the upper left corner of the box: where the part hangs, and where the next one hangs on it.\n"
        .. "-- art: painted pixels for one pixel of the plan, of the sheet and of a painting that differs. Everything faces down.\n")
    end
    -- what was there is kept beside it, the picture first: a parts.lua without its boxes painted would be worse than the other way round
    if picture then files[#files + 1] = { "parts.png.bak", picture } end
    if text then files[#files + 1] = { "parts.lua.bak", text } end
    files[#files + 1] = { "parts.png", sheet:encode("png"):getString() }
    files[#files + 1] = { "parts.lua", written }
  end
  files[#files + 1] = { "guides.png", guides:encode("png"):getString() }
  local done = {}
  for _, f in ipairs(files) do
    local ok, wrong = Files.save(folder .. "/" .. f[1], f[2])
    if not ok then return nil, folder .. "/" .. f[1] .. " can't be written: " .. wrong end
    done[#done + 1] = folder .. "/" .. f[1]
  end

  local kept = 0
  for _ in pairs(before and before.pieces or {}) do kept = kept + 1 end
  notes[1] = #list == 0 and "Nothing is missing on it." or ("%d new%s: %s"):format(#list, kept > 0 and (", %d kept as they were"):format(kept) or "", table.concat(names, ", "))
  local coarse = {}
  for name, s in pairs(small) do
    local dense = s.art and Edit.art(s.art) or usual
    if art * s.size > dense * 1.3 then coarse[#coarse + 1] = ("%s (art %g, %s draws it for %g)"):format(name, dense, s.K.name, ceil(art * s.size * 2) / 2) end
  end
  table.sort(coarse)
  if #coarse > 0 then notes[#notes + 1] = "Painted smaller than they are drawn: " .. table.concat(coarse, ", ") end
  local differ = {}
  for name, by in pairs(shapes) do
    if next(by, next(by)) then
      local all = {}
      for shape, who in pairs(by) do all[#all + 1] = ("%s in %s"):format(shape, who) end
      table.sort(all)
      differ[#differ + 1] = name .. " (" .. table.concat(all, ", ") .. ")"
    end
  end
  table.sort(differ)
  if #differ > 0 then notes[#notes + 1] = "One painting, but not one shape: " .. table.concat(differ, "; ") .. '. Where they should look different, give the part a painting of its own: art = "name"' end
  local own = {}
  for name in pairs(elsewhere) do own[#own + 1] = name end
  table.sort(own)
  if #own > 0 then notes[#notes + 1] = "Paintings on a sheet of their own were left out: " .. table.concat(own, ", ") end
  local short = where and where:match("^sheets/([^/]+)$")
  if short then
    local lacking = {}
    for _, K in ipairs(kinds) do
      local uses
      for _, s in ipairs(K.sheets) do uses = uses or s.pack == pack.id and s.folder == where end
      if K.asks and not uses then lacking[#lacking + 1] = K.folder:match("[^/]+$") end
    end
    if #lacking > 0 then notes[#notes + 1] = ('To wear it these creatures need sheets = { "%s" }: %s'):format(short, table.concat(lacking, ", ")) end
  end
  return done, notes
end
