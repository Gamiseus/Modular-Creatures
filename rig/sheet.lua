-- Paintings: reads parts.lua and parts.png, finds the painting of a part, and keeps all of them on a few large pages.
return function(Rig)
  local host = Rig.host
  local min, max, floor, ceil, abs, sin, cos, rad = math.min, math.max, math.floor, math.ceil, math.abs, math.sin, math.cos, math.rad
  local sqrt, atan2, pi = math.sqrt, math.atan2, math.pi
  local FACING = { down = 0, right = 90, up = 180, left = -90 }

  -- ---------------------------------------------------------------- the files
  local sheets, said = {}, {}
  local before = {}          -- the sheets as they were before Rig.dev.forget
  local function warn(text)
    text = Rig.shown(text)
    if said[text] then return end
    said[text] = true
    if host.warn then host.warn(text) end
  end
  local function hex(text) return Rig.hex(text) end      -- kind.lua is loaded after this file

  -- Width and height of a PNG by its first bytes, so a creature is compiled without opening its pictures.
  local function png_size(bytes)
    if not bytes or #bytes < 24 or bytes:sub(1, 8) ~= "\137PNG\r\n\26\n" then return end
    local function number(at) local a, b, c, d = bytes:byte(at, at + 3) return ((a * 256 + b) * 256 + c) * 256 + d end
    return number(17), number(21)
  end
  local function finite(v) return type(v) == "number" and abs(v) < 1e6 end
  local function point(v) return type(v) == "table" and finite(v[1]) and finite(v[2]) end
  -- Two numbers side by side in a box, or neither.
  local function joint(e, k) return e[k] == nil and e[k + 1] == nil or finite(e[k]) and finite(e[k + 1]) end
  -- What a sheet and one of its paintings can say.
  local SHEET = { art = "art", facing = "facing", grey = "role", roles = "table", mask = "table", pieces = "table" }
  local PIECE = { art = true, facing = true, image = true, at = true, to = true, spine = true }
  local function strangers(t, known, where, warn)
    for k in pairs(t) do
      if type(k) == "string" and not known[k] then warn(('%s: "%s" is not a setting.%s'):format(where, k, Rig.nearest(k, known))) end
    end
  end
  -- t without those of `kinds` that don't fit, which are named.
  local function fitting(t, kinds, where, warn)
    local new = {}
    for k, v in pairs(t) do
      local fits, needs = true, nil
      if kinds[k] then fits, needs = Rig.fits(kinds[k], v) end
      if fits then new[k] = v else warn(("%s: %s needs %s"):format(where, k, needs)) end
    end
    return new
  end
  -- { image = "claw.png", at = { x, y }, to = { x, y } } as a box that is the whole picture.
  local function loose(pack, folder, e)
    local image = folder .. "/" .. e.image
    local w, h = png_size(host.read(pack, image))
    local at, to = point(e.at) and e.at or {}, point(e.to) and e.to or {}
    for _, key in ipairs({ "at", "to" }) do
      if e[key] ~= nil and not point(e[key]) then warn(("%s:%s/parts.lua: %s: %s needs a joint in painted pixels, { x, y }"):format(pack, folder, e.image, key)) end
    end
    local real = w and Rig.spelled(pack, folder, e.image)
    if real then warn(("%s:%s/parts.lua: "):format(pack, folder) .. Rig.CAPITALS:format("picture", e.image, real)) end
    return w and { 0, 0, w, h, at[1], at[2], to[1], to[2], image = image, spine = e.spine, facing = e.facing, art = e.art }
  end

  local function read(pack, folder)
    -- A file that is wrong all through isn't told of box by box.
    local all, left = warn, 40
    local function warn(text)
      left = left - 1
      if left >= 0 then all(text) elseif left == -1 then all(pack .. ":" .. folder .. "/parts.lua: there is more that is wrong") end
    end
    local path = folder .. "/parts.lua"
    local where = pack .. ":" .. path
    local t, err, missing = Rig.data(pack, path)
    if t and type(t.pieces) ~= "table" then t, err = nil, path .. ": it needs pieces = { ... }" end
    if not t then
      if not missing then warn(pack .. ":" .. err) end
      return false, not missing
    end
    t = fitting(t, SHEET, where, warn)
    strangers(t, SHEET, where, warn)
    local sheet = { pack = pack, folder = folder, where = where, art = t.art, facing = t.facing, grey = t.grey, roles = t.roles and {}, mask = t.mask, pieces = {}, images = {}, painted = {} }
    for role, color in pairs(t.roles or {}) do
      if type(role) == "string" and hex(color) then sheet.roles[role] = color
      else warn(('%s: roles.%s needs a name and a colour such as "8c2f24"'):format(where, tostring(role))) end
    end
    local pw, ph = png_size(host.read(pack, folder .. "/parts.png"))
    for name, e in pairs(t.pieces) do
      if type(e) == "table" then strangers(e, PIECE, where .. ": " .. tostring(name), warn) end
      local image = type(e) == "table" and e.image
      if image then
        e = type(image) == "string" and loose(pack, folder, e)
        if not e then warn(("%s: %s: there is no PNG %s"):format(where, tostring(name), tostring(image))) end
      end
      local good = type(e) == "table"
      for k = 1, 4 do good = good and finite(e[k]) end
      good = good and e[3] >= 1 and e[4] >= 1 and joint(e, 5) and joint(e, 7)
      if type(name) ~= "string" then
        warn(("%s: %s is no name for a painting: pieces = { claw = { ... } }"):format(where, tostring(name)))
        good = false
      elseif not good and not image then
        warn(where .. ": " .. name .. " needs { x, y, width, height, joint x, joint y }, and the far joint after them or not at all")
      end
      if good then
        e = fitting(e, { art = "art", facing = "facing" }, where .. ": " .. name, warn)
        local spine = type(e.spine) == "table" and #e.spine > 1
        for _, p in ipairs(spine and e.spine or {}) do spine = spine and point(p) end
        if e.spine and not spine then
          warn(where .. ": " .. name .. ": spine needs points from the joint to the tip, { { 12, 4 }, { 20, 18 }, { 18, 40 } }")
          e.spine = nil
        end
      end
      if good and not image and pw and (e[1] < 0 or e[2] < 0 or e[1] + e[3] > pw or e[2] + e[4] > ph) then
        warn(("%s: %s goes beyond the edge of parts.png, which is %d x %d"):format(where, name, pw, ph))
        good = e[3] <= pw and e[4] <= ph
      end
      if good then sheet.pieces[name] = e end
    end
    return sheet
  end
  local function sheet_of(place)
    local pack, folder = place[1] or place.pack, place[2] or place.folder
    local key = pack .. ":" .. folder
    if sheets[key] == nil then
      local sheet, broken = read(pack, folder)
      -- A file that can't be read any more leaves what there was.
      local was = before[key]
      if broken and was then sheet = was elseif sheet and was then sheet.old = was.images end
      sheets[key], before[key] = sheet, nil
    end
    return sheets[key]
  end

  -- A picture by its path, or one beside it: claw.png, claw@red.png. False when there is none.
  local function picture(sheet, path, beside)
    if sheet.game then return sheet.images[path] end
    if beside then
      local stem, ending = path:match("^(.*)(%.[^./]*)$")
      path = (stem or path) .. "@" .. beside .. (ending or "")
    end
    local image = sheet.images[path]
    if image == nil then
      local ok, found = pcall(host.image_data, sheet.pack, path)
      if not ok then warn(sheet.pack .. ":" .. path .. " can't be read: " .. tostring(found)) end
      image = ok and found or false
      local there = not image and host.read(sheet.pack, path) ~= nil
      sheet.images[path] = image or there and sheet.old and sheet.old[path] or false
      if ok and not image and not beside then warn(sheet.pack .. ":" .. path .. (there and ": this picture is damaged. Save it as a PNG once more" or ": there is no such picture")) end
    end
    return sheet.images[path]
  end

  -- The game's own picture of a gun, "top_m1", as a painting of a sheet of its own. One that isn't there yet is asked for again.
  local function gun(name)
    local tag = name and name:match("^top_(.+)$")
    if not tag or not host.gun then return end
    local game = sheets.game
    if not game then game = { game = true, pieces = {}, images = {}, painted = {} } sheets.game = game end
    if not game.pieces[name] then
      local ok, data = pcall(host.gun, tag)
      if not ok then warn(name .. " can't be read: " .. tostring(data)) end
      if not ok or not data then return end
      local W, H = data:getDimensions()
      local x0, y0, x1, y1, row0, row1 = W, H, -1, -1, 0, 0
      for y = 0, H - 1 do
        for x = 0, W - 1 do
          local _, _, _, a = data:getPixel(x, y)
          if a > .02 then
            if y > y1 then y1, row0 = y, x end
            x0, x1, y0, row1 = min(x0, x), max(x1, x), min(y0, y), x
          end
        end
      end
      if x1 < 0 then return end
      -- It hangs by its stock and its far joint is the muzzle, both on the line of the barrel.
      local w, h, barrel = x1 - x0 + 1, y1 - y0 + 1, (row0 + row1 + 1) / 2 - x0
      game.pieces[name], game.images[name] = { x0, y0, w, h, barrel, min(w / 2, h / 4), barrel, h, image = name, facing = "down" }, data
    end
    return game, name, 1
  end

  -- Every name a painting of this part can have on a sheet, the exact one first: name, the side it was painted for, whether a pose asked for it.
  local function names(part, art)
    local out, base = {}, part.art or part.base
    local own, other = part.side == -1 and "R" or "L", part.side == -1 and "L" or "R"
    local hand = part.side == -1 and -1 or 1
    for _, stem in ipairs(not art and { base } or art:sub(1, 1) == "@" and { base .. art, base } or { base .. "@" .. art, art, base }) do
      local asked = stem ~= base
      local function add(name, hand) out[#out + 1] = { name, hand, asked } end
      for _, name in ipairs(part.link and { stem .. part.link, stem } or { stem }) do
        if part.side ~= 0 then add(name .. own, hand) end
        add(name, 1)
        if part.side ~= 0 then add(name .. other, -hand) end
      end
    end
    return out
  end
  local function find(K, i, art)
    local list = names(K.parts[i], art)
    -- A pose's painting on any sheet comes before the usual one on the first.
    for from = art and 1 or 2, 2 do
      for _, place in ipairs(K.sheets) do
        local sheet = sheet_of(place)
        if sheet then
          for _, n in ipairs(list) do
            if sheet.pieces[n[1]] and (from == 2 or n[3]) then return sheet, n[1], n[2] end
          end
        end
      end
    end
    local game, name, hand = gun(art)
    if not game then game, name, hand = gun(K.parts[i].art) end
    return game, name, hand
  end

  -- The box and joints of a painting, turned so that it faces down. In painted pixels.
  local function entry(K, sheet, name, shape)
    local e = sheet.pieces[name]
    -- A gun of the game's is as large as in a soldier's hands, whoever holds it.
    local art = sheet.game and K.scale or e.art or sheet.art or K.look and K.look.art or 2
    local w, h = e[3], e[4]
    local facing = e.facing or sheet.facing or K.look and K.look.facing or "down"
    local turn = rad(FACING[facing] or tonumber(facing) or 0)
    local c, s = cos(turn), sin(turn)
    local W, H = ceil(abs(w * c) + abs(h * s) - .001), ceil(abs(w * s) + abs(h * c) - .001)
    local function point(x, y) x, y = x - w / 2, y - h / 2 return x * c - y * s + W / 2, x * s + y * c + H / 2 end
    local ax, ay, fx, fy = Rig.shape_joints(shape, W / art, H / art)
    ax, ay, fx, fy = ax * art, ay * art, fx * art, fy * art
    if e[5] and e[6] then ax, ay = point(e[5], e[6]) end
    local spine
    if e.spine then
      spine = { 0, 0 }
      for _, p in ipairs(e.spine) do
        local x, y = point(p[1], p[2])
        x, y = (x - ax) / art, (y - ay) / art
        if abs(x - spine[#spine - 1]) + abs(y - spine[#spine]) > .5 then spine[#spine + 1], spine[#spine + 2] = x, y end
      end
      fx, fy = spine[#spine - 1] * art + ax, spine[#spine] * art + ay
    end
    if e[7] and e[8] then
      fx, fy = point(e[7], e[8])
      if spine and abs(fx - ax - spine[#spine - 1] * art) + abs(fy - ay - spine[#spine] * art) > 1 then spine[#spine + 1], spine[#spine + 2] = (fx - ax) / art, (fy - ay) / art end
    end
    return { image = e.image, x = e[1], y = e[2], w = w, h = h, W = W, H = H, turn = turn, art = art, ax = ax, ay = ay, fx = fx, fy = fy, spine = spine }
  end

  -- For part i, in pixels of the plan from its joint, always as if it were the left one.
  function Rig.layout(K, i, art)
    local part = K.parts[i]
    local sheet, name, hand = find(K, i, art)
    if not sheet then
      local w, l = part.box[1], part.box[2]
      local ax, ay, fx, fy = Rig.shape_joints(part.shape, w, l)
      return { ex = fx - ax, ey = fy - ay, x0 = -ax, y0 = -ay, x1 = w - ax, y1 = l - ay, standin = true }
    end
    local e = entry(K, sheet, name, part.shape)
    local out = { ex = (e.fx - e.ax) / e.art * hand, ey = (e.fy - e.ay) / e.art, x0 = -e.ax / e.art, y0 = -e.ay / e.art, x1 = (e.W - e.ax) / e.art, y1 = (e.H - e.ay) / e.art, spine = e.spine, standin = false }
    if hand == -1 then
      out.x0, out.x1 = -out.x1, -out.x0
      if e.spine then for k = 1, #e.spine, 2 do e.spine[k] = -e.spine[k] end end
    end
    return out
  end

  local function along(spine, sx, sy, way)
    local last = #spine
    for k = 3, last, 2 do
      local x, y = spine[k - 2] * sx, spine[k - 1] * sy
      local dx, dy = spine[k] * sx - x, spine[k + 1] * sy - y
      local d = sqrt(dx * dx + dy * dy)
      if way <= d or k == last - 1 then local t = d > 0 and way / d or 0 return x + dx * t, y + dy * t end
      way = way - d
    end
  end
  -- The middle line of a painting, stretched and cut into n equal steps: { n = n, x0, y0, a0, x1, y1, a1, ... }, a the turn
  -- of the line there against straight down. Without a spine it runs straight down to (0, ey). Fills `out`.
  function Rig.middle(spine, ey, sx, sy, n, out)
    out = out or {}
    out.n = n
    if not spine then
      for j = 0, n do out[j * 3 + 1], out[j * 3 + 2], out[j * 3 + 3] = 0, ey * sy * j / n, 0 end
      return out
    end
    local whole, last = 0, #spine
    for k = 3, last, 2 do whole = whole + sqrt(((spine[k] - spine[k - 2]) * sx) ^ 2 + ((spine[k + 1] - spine[k - 1]) * sy) ^ 2) end
    -- The turn at a step is the mean of the pieces before and after it.
    local px, py = along(spine, sx, sy, 0)
    local before = 0
    out[1], out[2] = px, py
    for j = 1, n do
      local x, y = along(spine, sx, sy, whole * j / n)
      local a = atan2(px - x, y - py)
      a = a - floor((a - before) / (2 * pi) + .5) * 2 * pi
      out[j * 3 + 1], out[j * 3 + 2], out[j * 3 + 3] = x, y, a
      px, py, before = x, y, a
    end
    local first, last_a = out[6], out[n * 3 + 3]
    out[3] = n > 1 and first - (out[9] - first) / 2 or first
    local tip = n > 1 and last_a + (last_a - out[n * 3]) / 2 or last_a
    for j = 1, n - 1 do out[j * 3 + 3] = (out[j * 3 + 3] + out[j * 3 + 6]) / 2 end
    out[n * 3 + 3] = tip
    return out
  end

  -- ---------------------------------------------------------------- the pages
  local MARGIN = 8           -- free pixels round a painting, so nothing bleeds in when it is drawn small
  local pages, density, wiped = {}, 3, -1000
  local standins, made = {}, setmetatable({}, { __mode = "k" })      -- what of the plain shapes and of each creature is on the pages
  Rig.painted = 1            -- goes up when everything on the pages is painted anew

  local function wipe()
    -- Whatever still points to a page keeps it in memory.
    pages, standins, made = {}, {}, setmetatable({}, { __mode = "k" })
    for _, sheet in pairs(sheets) do if sheet then sheet.painted = {} end end
    Rig.painted = Rig.painted + 1
  end
  local function room(w, h)
    for _, page in ipairs(pages) do
      if page.x + w > page.size and page.y + page.row + h <= page.size then page.x, page.y, page.row = 0, page.y + page.row, 0 end
      if page.x + w <= page.size and page.y + h <= page.size then
        local x, y = page.x, page.y
        page.x, page.row = x + w, max(page.row, h)
        return page, x, y
      end
    end
  end
  -- Puts a picture on a page. shortcut: when four pages are full all is thrown away and painted again as it is needed; keep what is in use if battles ever hold that many looks.
  local function place(data)
    local w, h = data:getWidth() + MARGIN * 2, data:getHeight() + MARGIN * 2
    local page, x, y = room(w, h)
    if not page then
      if #pages == 4 then
        local now = love.timer.getTime()
        if now - wiped < 60 then density = max(.25, density / 2) end
        wiped = now
        wipe()
      end
      local size = #pages == 0 and 2048 or 4096
      size = min(size, love.graphics.getSystemLimits().texturesize)
      page = { size = size, data = love.image.newImageData(size, size), x = 0, y = 0, row = 0 }
      page.image = love.graphics.newImage(page.data, { mipmaps = true })
      page.image:setMipmapFilter("linear", .6)
      pages[#pages + 1] = page
      page, x, y = room(w, h)
    end
    x, y = x + MARGIN, y + MARGIN
    page.data:paste(data, x, y)
    page.image:replacePixels(data, 1, 1, x, y, false)
    page.last, page.last_x, page.last_y = data, x, y
    return { page = page, x = x, y = y, w = data:getWidth(), h = data:getHeight(), quad = love.graphics.newQuad(x, y, data:getWidth(), data:getHeight(), page.size, page.size) }
  end
  -- The smaller copies of the pages are made once for all that was painted since.
  function Rig.settle_pages()
    for i = 1, #pages do
      local page = pages[i]
      if page.last then
        page.image:replacePixels(page.last, 1, 1, page.last_x, page.last_y, true)
        page.last = nil
      end
    end
  end

  -- The box e, at x0, y0 of a picture, turned and shrunk, its colours multiplied by their alpha. Second: whether there was any paint.
  local function cut(source, e, share, x0, y0)
    local W, H = max(1, ceil(e.W * share)), max(1, ceil(e.H * share))
    local sw, sh = source:getDimensions()
    local c, s = cos(e.turn), sin(e.turn)
    local out, any = love.image.newImageData(W, H), false
    local exact = share == 1 and abs(c * s) < .001
    local steps = exact and 1 or min(32, ceil(1 / share) + 1)
    out:mapPixel(function(ix, iy)
      local r, g, b, a = 0, 0, 0, 0
      for j = 0, steps * steps - 1 do
        local x = (ix + (j % steps + .5) / steps) * e.W / W - e.W / 2
        local y = (iy + (floor(j / steps) + .5) / steps) * e.H / H - e.H / 2
        local px, py = floor(x * c + y * s + e.w / 2), floor(y * c - x * s + e.h / 2)
        if px >= 0 and py >= 0 and px < e.w and py < e.h then
          px, py = px + x0, py + y0
          if px >= 0 and py >= 0 and px < sw and py < sh then
            local pr, pg, pb, pa = source:getPixel(px, py)
            r, g, b, a = r + pr * pa, g + pg * pa, b + pb * pa, a + pa
          end
        end
      end
      if a > 0 then any = true end
      local n = steps * steps
      return r / n, g / n, b / n, a / n
    end)
    return out, any
  end

  -- ---------------------------------------------------------------- colours
  -- Oklab: L is how light a colour is, a and b are its hue, and equal steps look equally far apart.
  local LINEAR = {}
  for i = 0, 255 do local c = i / 255 LINEAR[i] = c <= .04045 and c / 12.92 or ((c + .055) / 1.055) ^ 2.4 end
  local function lab(r, g, b)
    r, g, b = LINEAR[floor(r * 255 + .5)], LINEAR[floor(g * 255 + .5)], LINEAR[floor(b * 255 + .5)]
    local l = (.4122214708 * r + .5363325363 * g + .0514459929 * b) ^ (1 / 3)
    local m = (.2119034982 * r + .6806995451 * g + .1073969566 * b) ^ (1 / 3)
    local s = (.0883024619 * r + .2817188376 * g + .6299787005 * b) ^ (1 / 3)
    return .2104542553 * l + .793617785 * m - .0040720468 * s, 1.9779984951 * l - 2.428592205 * m + .4505937099 * s, .0259040371 * l + .7827717662 * m - .808675766 * s
  end
  local function channel(c)
    if c <= 0 then return 0 elseif c >= 1 then return 1 end
    return c <= .0031308 and c * 12.92 or 1.055 * c ^ (1 / 2.4) - .055
  end
  local function rgb(L, a, b)
    local l, m, s = L + .3963377774 * a + .2158037573 * b, L - .1055613458 * a - .0638541728 * b, L - .0894841775 * a - 1.291485548 * b
    l, m, s = l * l * l, m * m * m, s * s * s
    return channel(4.0767416621 * l - 3.3077115913 * m + .2309699292 * s), channel(-1.2684380046 * l + 2.6097574011 * m - .3413193965 * s), channel(-.0041960863 * l - .7034186147 * m + 1.707614701 * s)
  end
  local function numbers(color) return tonumber(color:sub(1, 2), 16) / 255, tonumber(color:sub(3, 4), 16) / 255, tonumber(color:sub(5, 6), 16) / 255 end

  function Rig.skin(K, look)
    local skin = look and (look.skin or look.side and K.look.sides and K.look.sides[look.side])
    return type(skin) == "string" and skin or ""
  end
  local function roles(K, skin)
    local own = K.look.skins and K.look.skins[skin]
    if type(own) ~= "table" then return K.look.roles or {} end
    return setmetatable({}, { __index = function(_, role) return own[role] or K.look.roles and K.look.roles[role] end })
  end

  -- The colours the sheets of a creature ask for go into `used`; those they name and nobody has are said. known: those of
  -- the creature and its skins.
  function Rig.sheet_colors(K, used, known, say)
    for _, place in ipairs(K.sheets) do
      local sheet = sheet_of(place)
      if sheet then
        local grey, painted = sheet.grey, sheet.roles or K.look.roles or {}
        if grey == nil then grey = K.look.grey end
        local file = (place.pack == K.pack and "" or place.pack .. ":") .. place.folder .. "/parts.lua"
        for role in pairs((sheet.roles or not sheet.mask and not grey) and painted or {}) do used[role] = true end
        if sheet.grey then used[sheet.grey] = true end
        if sheet.grey and not known[sheet.grey] and not painted[sheet.grey] then
          say("warning", file, ('"grey": there is no colour "%s" in roles.%s'):format(sheet.grey, Rig.nearest(sheet.grey, known)))
        end
        for area = 1, 6 do
          local role = sheet.mask and sheet.mask[area]
          if role then
            used[role] = true
            if grey and not known[role] and not painted[role] then
              say("warning", file, ('"mask": there is no colour "%s" in roles.%s'):format(tostring(role), Rig.nearest(tostring(role), known)))
            elseif not grey and not hex(painted[role]) then
              say("warning", file, ('roles needs the colour "%s" is painted in, for the mask'):format(tostring(role)))
            end
          end
        end
      end
    end
  end

  -- What becomes of the colours of a sheet on this creature, by area of the mask when it has one, and a name for it. Each is
  -- { L, a, b as painted, what is added to them, the light below which it is outline }, on a grey sheet { r, g, b }.
  -- Nil when everything stays as painted.
  local function changes(K, sheet, skin)
    if sheet.game then return nil, "" end
    local mine, list, key, changed = roles(K, skin), {}, "", false
    local grey = sheet.grey
    if grey == nil then grey = K.look.grey end
    if grey then
      list.grey = true
      for area = 0, sheet.mask and 6 or 0 do
        local role = area == 0 and grey or sheet.mask and sheet.mask[area]
        local color = hex(mine[role]) or sheet.roles and hex(sheet.roles[role]) or "ffffff"
        list[area], key, changed = { numbers(color) }, key .. " " .. color, changed or color ~= "ffffff"
      end
      return changed and list or nil, changed and key or ""
    end
    -- A sheet that doesn't say how it is painted is painted in the colours of the creature.
    local painted, names = sheet.roles or K.look.roles or {}, sheet.mask
    if not names then
      names = {}
      for role in pairs(painted) do names[#names + 1] = role end
      table.sort(names)
    end
    list.n = sheet.mask and 6 or #names
    for area = 1, list.n do
      local old = hex(painted[names[area]])
      if old then
        local new = hex(mine[names[area]]) or old
        local L, a, b = lab(numbers(old))
        local L2, a2, b2 = lab(numbers(new))
        list[area] = { L, a, b, L2 - L, a2 - a, b2 - b, min(.25, L * .6) }
        key, changed = key .. " " .. area .. old .. ">" .. new, changed or new:lower() ~= old:lower()
      end
    end
    return changed and list or nil, changed and key or ""
  end

  -- Which area a colour of the mask means, 1 to 6, or 0. Where two run into each other the stronger one counts.
  local function area_of(r, g, b, a)
    if a < .02 or max(r, g, b) < .3 or min(r, g, b) > .7 then return 0 end
    if r > .7 and g > .7 then return 4 elseif g > .7 and b > .7 then return 5 elseif r > .7 and b > .7 then return 6 end
    return r >= g and r >= b and 1 or g >= b and 2 or 3
  end

  -- What role c does to a colour. What lies between the outline and the painted colour goes as far along as it is light and
  -- colourful, so the outline stays dark and nothing of the old colour is left beside it.
  local function shift(c, L, a, b)
    local t = max(0, min(1, (L - c[7]) / max(.02, c[1] - c[7])))
    local strong = c[2] * c[2] + c[3] * c[3]
    local f = strong > .001 and max(0, min(1.3, (a * c[2] + b * c[3]) / strong)) or t
    return c[4] * t, c[5] * f, c[6] * f
  end
  -- A colour moved by the roles it is near to in hue: whole up to .14, less and less up to .2.
  local function moved(list, r, g, b)
    local L, A, B = lab(r, g, b)
    local dL, dA, dB, all, nearest = 0, 0, 0, 0, 1
    for i = 1, list.n do
      local c = list[i]
      if c then
        -- A shadow is weaker in colour as well as darker: compared as if both were equally light.
        local k = min(3, c[1] / max(L, .01))
        local far = (A * k - c[2]) ^ 2 + (B * k - c[3]) ^ 2
        nearest = min(nearest, far)
        -- How light it is only decides between roles of one hue.
        local weight = 1 / (far + .003 * (L - c[1]) ^ 2 + 1e-4) ^ 2
        local x, y, z = shift(c, L, A, B)
        dL, dA, dB, all = dL + x * weight, dA + y * weight, dB + z * weight, all + weight
      end
    end
    local share = max(0, min(1, (.2 - sqrt(nearest)) / .06))
    if share == 0 then return r, g, b end
    return rgb(L + dL / all * share, A + dA / all * share, B + dB / all * share)
  end

  -- The box of a painting in its new colours.
  local function dyed(sheet, source, e, list)
    local out = love.image.newImageData(e.w, e.h)
    out:paste(source, 0, 0, e.x, e.y, e.w, e.h)
    local mask = sheet.mask and (e.image and picture(sheet, e.image, "mask") or not e.image and picture(sheet, sheet.folder .. "/mask.png"))
    local mw, mh = 0, 0
    if mask then mw, mh = mask:getDimensions() end
    local known = {}
    out:mapPixel(function(x, y, r, g, b, a)
      if a == 0 then return 0, 0, 0, 0 end
      local area = 0
      if mask then
        x, y = x + e.x, y + e.y
        if x >= 0 and y >= 0 and x < mw and y < mh then area = area_of(mask:getPixel(x, y)) end
      end
      if list.grey then
        local light, c = max(r, g, b), list[area] or list[0]
        return light * c[1], light * c[2], light * c[3], a
      end
      if mask and not list[area] then return r, g, b, a end
      -- Paint has the same colours again and again.
      local key = ((area * 256 + floor(r * 255 + .5)) * 256 + floor(g * 255 + .5)) * 256 + floor(b * 255 + .5)
      local new = known[key]
      if not new then
        if mask then
          local L, A, B = lab(r, g, b)
          local dL, dA, dB = shift(list[area], L, A, B)
          r, g, b = rgb(L + dL, A + dA, B + dB)
        else r, g, b = moved(list, r, g, b) end
        new = floor(r * 255 + .5) * 65536 + floor(g * 255 + .5) * 256 + floor(b * 255 + .5)
        known[key] = new
      end
      return floor(new / 65536) / 255, floor(new / 256) % 256 / 255, new % 256 / 255, a
    end)
    return out
  end

  local function standin(shape, w, l, K, skin, color)
    color = Rig.shape_color(shape, color, roles(K, skin))
    -- One outline for every size of creature, as thick as the game draws a soldier's.
    local ink = 1.1 / K.scale
    local px = min(density * K.scale, 600 / max(w, l))
    local key = shape .. " " .. w .. " " .. l .. " " .. color .. " " .. px .. " " .. ink
    local p = standins[key]
    if not p or p.painted ~= Rig.painted then
      p = place((cut(Rig.shape_picture(shape, w, l, px, color, ink), { w = ceil(w * px), h = ceil(l * px), W = ceil(w * px), H = ceil(l * px), turn = 0 }, 1, 0, 0)))
      p.painted, p.px = Rig.painted, px
      standins[key] = p
    end
    return p
  end

  -- The picture of a painting on a page and its pixels for one pixel of the plan, or false when the box is empty.
  local function painting(K, sheet, name, e, skin)
    -- In steps, so creatures of nearly one size share a copy.
    local wanted = min(1, density * K.scale / e.art, 1024 / max(e.W, e.H))
    local share = 1
    while share * .75 >= wanted do share = share * .75 end
    if share * max(e.W, e.H) > 1024 then share = share * .75 end
    local path = e.image or sheet.folder .. "/parts.png"
    -- What is painted for this skin stays as it is.
    local own = skin ~= "" and picture(sheet, path, skin)
    local list, colors
    if not own then list, colors = changes(K, sheet, skin) end
    local key = name .. " " .. share .. (own and "@" .. skin or colors)
    local p = sheet.painted[key]
    if p == nil then
      local data, any
      if own then data, any = cut(own, e, share, e.x, e.y) end
      if not any then
        if own then list = changes(K, sheet, skin) end
        local source = picture(sheet, path)
        if source and list then data, any = cut(dyed(sheet, source, e, list), e, share, 0, 0)
        elseif source then data, any = cut(source, e, share, e.x, e.y) end
      end
      p = any and place(data)
      sheet.painted[key] = p or false
    end
    return p, share
  end

  local function shelf(K, skin)
    local all = made[K]
    if not all or all.painted ~= Rig.painted then all = { painted = Rig.painted } made[K] = all end
    local mine = all[skin]
    if not mine then mine = {} all[skin] = mine end
    return mine
  end
  -- Whether anything of this creature in this skin is on the pages already.
  function Rig.has_look(K, look) return next(shelf(K, Rig.skin(K, look))) ~= nil end

  -- The painting of part i, or its stand-in. px: its pixels for one pixel of the plan. hand: the side it was painted for.
  function Rig.piece(K, look, i, art)
    local skin = Rig.skin(K, look)
    local mine = shelf(K, skin)
    local by = mine[art or ""]
    if not by then by = {} mine[art or ""] = by end
    local piece = by[i]
    if piece then return piece end
    local part = K.parts[i]
    local side = part.side == -1 and -1 or 1
    local sheet, name, hand = find(K, i, art)
    local p, px, share, ax, ay, spine, length
    if sheet then
      local e = entry(K, sheet, name, part.shape)
      p, share = painting(K, sheet, name, e, skin)
      px = e.art * share
      ax, ay, spine, length = e.ax / e.art, e.ay / e.art, e.spine, (e.fy - e.ay) / e.art
      if not p then p = standin(part.shape, e.W / e.art, e.H / e.art, K, skin, part.color) name, px = nil end
    else
      local fx, fy
      ax, ay, fx, fy = Rig.shape_joints(part.shape, part.box[1], part.box[2])
      p, hand, length = standin(part.shape, part.box[1], part.box[2], K, skin, part.color), 1, fy - ay
    end
    px = px or p.px
    piece = { page = p.page, quad = p.quad, x = p.x, y = p.y, w = p.w, h = p.h, ox = ax * px, oy = ay * px, px = px, hand = hand, mirror = hand ~= side, spine = spine, length = length, name = name, share = share, shared = p }
    -- What was put on a new page after a wipe belongs to the new shelf.
    mine = shelf(K, skin)
    mine[art or ""] = mine[art or ""] or {}
    mine[art or ""][i] = piece
    return piece
  end
  local GROUND = { water = "pool", deep = "shade" }
  function Rig.mound(ground)
    return (standin(GROUND[ground] or "mound", 26, 26, { scale = 1, look = {} }, ""))
  end

  -- How wide the dark outline of a picture on a page is, going inwards from its edge along 64 lines; nil when there is none.
  local function outline(p)
    local data, light, runs = p.page.data, 0, {}
    -- How light the paint is without its lines: the mean of what is lighter than the mean.
    for _ = 1, 2 do
      local sum, paint = 0, 0
      for y = 0, p.h - 1, 2 do
        for x = 0, p.w - 1, 2 do
          local r, g, b, a = data:getPixel(p.x + x, p.y + y)
          if a > .5 and r + g + b >= light * a then sum, paint = sum + r + g + b, paint + a end
        end
      end
      light = sum / max(paint, 1)
    end
    local dark = light * .45
    for k = 0, 63 do
      local along, back, share = k % 4 < 2, k % 2 == 1, (floor(k / 4) + .5) / 16
      local long, run = along and p.w or p.h, 0
      for t = 0, long - 1 do
        local u = back and long - 1 - t or t
        local r, g, b, a = data:getPixel(p.x + (along and u or floor(p.w * share)), p.y + (along and floor(p.h * share) or u))
        if a > .5 then
          if r + g + b >= dark * a then break end
          run = run + 1
        elseif run > 0 then break end
      end
      runs[k + 1] = run
    end
    table.sort(runs)
    local wide, agree = runs[32], 0
    for k = 1, 64 do if abs(runs[k] - wide) <= 1 then agree = agree + 1 end end
    return wide > 0 and agree >= 32 and wide + 1 or nil
  end
  -- A painting with its outline eaten away, or false when it has none.
  function Rig.inside(K, piece)
    local shared, line = piece.shared, K.look.line
    if line == false then return false end
    local wide = type(line) == "number" and piece.name and line * piece.share or "measured"
    if shared[wide] == nil then
      local w, reach = piece, wide
      if wide == "measured" then reach = outline(piece) end
      shared[wide] = false
      if reach then
        local source, out = w.page.data, love.image.newImageData(w.w, w.h)
        out:paste(source, 0, 0, w.x, w.y, w.w, w.h)
        out:mapPixel(function(x, y, r, g, b, a)
          local least = a
          for k = 0, 15 do
            if least <= 0 then return 0, 0, 0, 0 end
            local px, py = floor(x + .5 + cos(k * pi / 8) * reach), floor(y + .5 + sin(k * pi / 8) * reach)
            if px < 0 or py < 0 or px >= w.w or py >= w.h then return 0, 0, 0, 0 end
            local _, _, _, other = source:getPixel(w.x + px, w.y + py)
            least = min(least, other)
          end
          return r * least, g * least, b * least, a * least
        end)
        shared[wide] = place(out)
      end
    end
    local p = shared[wide]
    if not p then return false end
    local inner = piece.inner
    if not inner then
      inner = {}
      for key, value in pairs(piece) do inner[key] = value end
      inner.page, inner.quad, inner.x, inner.y, inner.edges = p.page, p.quad, p.x, p.y, nil
      piece.inner = inner
    end
    return inner
  end

  -- Paints whatever a look can show, until `stop`. True when all of it is there.
  local function paint_look(K, look, stop)
    local function one(i, art)
      local piece = Rig.piece(K, look, i, art)
      if K.look.joined and art ~= "@glow" then Rig.inside(K, piece) end
      return love.timer.getTime() < stop
    end
    for i, part in ipairs(K.parts) do
      if not one(i) or part.glow and not one(i, "@glow") then return false end
    end
    for _, set in pairs(K.sets) do
      for _, side in ipairs({ set, set.other }) do
        for _, frame in ipairs(side.frames) do
          for i, part in pairs(frame) do
            if type(i) == "number" and (part.art and not one(i, part.art) or part.glow ~= 0 and not one(i, "@glow")) then return false end
          end
        end
      end
    end
    return true
  end
  -- Paints the looks of a list of { id, look } before they are needed, about 4 ms at a time but one painting at least. Call it
  -- until it gives true.
  local begun
  function Rig.ready(list)
    begun = begun or Rig.painted
    local stop = love.timer.getTime() + .004
    for _, entry in ipairs(list) do
      local K = Rig.kinds[entry[1]]
      if K and not paint_look(K, entry[2], stop) then
        -- More looks than the pages hold: painting on would only throw out the first ones again.
        if Rig.painted < begun + 2 then return false end
        stop = math.huge
        break
      end
    end
    if love.timer.getTime() >= stop then return false end
    Rig.mound() Rig.mound("water") Rig.mound("deep")
    Rig.settle_pages()
    begun = nil
    return true
  end

  -- Forgets every file and painting, so they are read anew.
  function Rig.dev.forget()
    wipe()
    for key, sheet in pairs(sheets) do before[key] = sheet end
    sheets, said = {}, {}
  end
  -- Opens every picture a creature is painted from, so that what is wrong with one is said now.
  function Rig.dev.pictures(K)
    for _, place in ipairs(K.sheets) do
      local sheet = sheet_of(place)
      for _, e in pairs(sheet and sheet.pieces or {}) do picture(sheet, e.image or sheet.folder .. "/parts.png") end
    end
  end
end
