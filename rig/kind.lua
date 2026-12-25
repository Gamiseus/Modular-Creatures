-- Loads data files and compiles a creature: its plan, its own changes, its paintings' joints, its facts.
return function(Rig)
  local host = Rig.host
  Rig.kinds = {}      -- [id] = the compiled creature
  Rig.sources = {}    -- [id] = { table, folder }, to compile it again

  -- Files ------------------------------------------------------------------------------------------------------------

  local function copy(t)
    local new = {}
    for k, v in pairs(t) do new[k] = v end
    return new
  end
  Rig.copy = copy

  local files = {}    -- [pack:path] = a table that stands in for the file (Rig.dev.replace)

  -- What a data file may take: instructions, KB of memory, letters one string.rep makes, tables within tables, values in all.
  local WORK, MEMORY, LETTERS, DEEP, VALUES = 2e6, 65536, 1e5, 20, 200000

  -- Whether the table t can be walked through: what is wrong with it, or nil. One table in two places counts twice, as for whoever copies it.
  local function unfit(t)
    local inside, left = {}, VALUES
    local function look(v, deep)
      if inside[v] then return "a table holds itself" end
      if deep > DEEP then return ("tables lie more than %d deep in one another"):format(DEEP) end
      inside[v] = true
      for k, x in pairs(v) do
        left = left - 1
        if left < 0 then return ("it holds more than %d values"):format(VALUES) end
        if type(k) == "table" or type(k) == "function" then return ("a %s stands where a name belongs"):format(type(k)) end
        local wrong = type(x) == "table" and look(x, deep + 1)
        if wrong then return wrong end
      end
      inside[v] = nil
    end
    return look(t, 1)
  end

  -- The table that `text`, a data file, returns; or nil and a message with `path` and the line. The file can only calculate, and it is
  -- stopped when it never ends or grows without end. What comes back holds no rings, so it can be copied and walked through.
  -- shortcut: a search pattern made to take for ever isn't stopped; leave find, match, gmatch and gsub out if one ever turns up.
  function Rig.read_data(text, path)
    local function message(err)
      local line, what = tostring(err):match("^data:(%d+): (.*)$")
      return line and path .. ", line " .. line .. ": " .. what or path .. ": " .. tostring(err)
    end
    text = text:gsub("^\239\187\191", "")
    if text:byte(1) == 27 then return nil, path .. ": it is compiled Lua, not a text file" end
    local strings = copy(string)
    function strings.rep(s, n, between)
      if type(n) == "number" and (#tostring(s) + #tostring(between or "")) * n > LETTERS then error("string.rep makes a text that is too long", 2) end
      return string.rep(s, n, between)
    end
    local env = { math = copy(math), string = strings, table = copy(table), pairs = pairs, ipairs = ipairs, type = type,
      tostring = tostring, tonumber = tonumber, select = select, unpack = unpack }
    local chunk, err = load(text, "=data", "t", env)
    if not chunk then return nil, message(err) .. ". Often a comma, a bracket or a quote is missing there or just before" end

    -- Compiled code calls no hook.
    jit.off(chunk, true)
    local hook, mask, every = debug.gethook()
    local count, most, work = collectgarbage, collectgarbage("count") + MEMORY, 0
    -- ("x"):rep() finds its functions through what all strings share.
    local shared = getmetatable("")
    local index = shared.__index
    shared.__index = strings
    debug.sethook(function()
      work = work + 1
      local wrong = work > WORK and "it never comes to an end" or count("count") > most and "it grows without end"
      if wrong then
        -- Once: the hook is still there on the way out.
        work, most = -math.huge, math.huge
        error(wrong, 2)
      end
    end, "", 1)
    local ok, value = pcall(chunk)
    debug.sethook(hook, mask, every)
    shared.__index = index

    if not ok then return nil, message(value) end
    if type(value) ~= "table" then return nil, path .. ": it has to return a table" end
    local wrong = unfit(value)
    if wrong then return nil, path .. ": " .. wrong end
    return value
  end

  -- The table a data file of a pack returns; or nil, a message with file and line, and true when there is no such file.
  function Rig.data(pack, path)
    if files[pack .. ":" .. path] then return files[pack .. ":" .. path] end
    local bytes = host.read(pack, path)
    if not bytes then return nil, path .. ": there is no such file", true end
    return Rig.read_data(bytes, path)
  end

  -- How `name`, a file or folder in `folder`, is really written when only its capital letters differ, else nil. Windows finds
  -- it all the same, no other system does.
  function Rig.spelled(pack, folder, name)
    local real = {}
    for step in name:gmatch("[^/]+") do
      local found = step
      for _, entry in ipairs(host.list(pack, folder) or {}) do
        entry = entry:gsub("/$", "")
        if entry == step then found = step break end
        if entry:lower() == step:lower() then found = entry end
      end
      real[#real + 1], folder = found, folder .. "/" .. found
    end
    real = table.concat(real, "/")
    return real ~= name and real or nil
  end
  Rig.CAPITALS = 'the %s "%s" is written "%s". Only Windows finds it in other letters.'

  -- Messages ---------------------------------------------------------------------------------------------------------

  local MESSAGE = { __tostring = function(m) return m.file .. ": " .. m.text end }

  -- What a file says, fit to be shown: not too long, no control characters, and only whole letters of UTF-8, or a font throws.
  function Rig.shown(text)
    if #text > 400 then text = text:sub(1, 300) .. " ... " .. text:sub(-80) end
    text = text:gsub("%c", " ")
    local rest = text:gsub("[\194-\223][\128-\191]", ""):gsub("[\224-\239][\128-\191][\128-\191]", ""):gsub("[\240-\244][\128-\191][\128-\191][\128-\191]", "")
    return rest:find("[\128-\255]") and text:gsub("[\128-\255]", "?") or text
  end

  -- A list of { level, file, text }; each is said once, and after 200 it is enough.
  function Rig.messages()
    local list, said = {}, {}
    return list, function(level, file, text)
      -- What Rig.data says begins with the path as well.
      local path = file:match("^[^:]+:(.+)$") or file
      if text:sub(1, #path) == path then text = text:sub(#path + 1):gsub("^[,:] ", "") end
      file, text = Rig.shown(file), Rig.shown(text)
      if said[file .. text] or #list > 200 and level ~= "error" then return end
      said[file .. text] = true
      if #list == 200 then text = "There is more that is wrong. Mend what is named here first." end
      list[#list + 1] = setmetatable({ level = level, file = file, text = text }, MESSAGE)
    end
  end

  -- How many letters are wrong, missing, too many or the wrong way round.
  local function distance(a, b)
    local above, row = {}, {}
    for j = 0, #b do row[j] = j end
    for i = 1, #a do
      local now = { [0] = i }
      for j = 1, #b do
        local cost = a:byte(i) == b:byte(j) and row[j - 1] or 1 + math.min(row[j - 1], row[j], now[j - 1])
        if i > 1 and j > 1 and a:byte(i) == b:byte(j - 1) and a:byte(i - 1) == b:byte(j) then cost = math.min(cost, above[j - 2] + 1) end
        now[j] = cost
      end
      above, row = row, now
    end
    return row[#b]
  end

  -- ' Did you mean "claw"?' for the nearest of `names` (a set), or "" when none is near.
  function Rig.nearest(name, names)
    if #name > 60 then return "" end
    local best, least
    for other in pairs(names) do
      if type(other) == "string" and #other <= 60 then
        local d = distance(name:lower(), other:lower())
        if not least or d < least or (d == least and other < best) then best, least = other, d end
      end
    end
    -- The mod's id before the name is the same for all of them and says nothing about likeness.
    return best and least <= math.max(2, #name:match("[^:]*$") / 3) and (' Did you mean "%s"?'):format(best) or ""
  end

  -- Keys -------------------------------------------------------------------------------------------------------------

  local function number(v) return type(v) == "number" and v == v and math.abs(v) < 1e6 end
  local function numbers(v)
    if type(v) ~= "table" or #v == 0 then return false end
    for i = 1, #v do if not number(v[i]) then return false end end
    return true
  end
  local function pair(v) return type(v) == "table" and number(v[1]) and number(v[2]) end
  local SHAPES = {}
  for name in ("plate blob eye head limb link jaw hand gun wing blade claw spike"):gmatch("%a+") do SHAPES[name] = true end
  local TYPES = {
    shape = { function(v) return SHAPES[v] end, "one of plate, blob, eye, head, limb, link, jaw, hand, gun, wing, blade, claw, spike" },
    number = { number, "a number" },
    positive = { function(v) return number(v) and v > 0 end, "a number above 0" },
    count = { function(v) return number(v) and v >= 1 and v % 1 == 0 end, "a whole number, 1 or more" },
    text = { function(v) return type(v) == "string" end, "a name in quotes" },
    flag = { function(v) return type(v) == "boolean" end, "true or false" },
    hide = { function(v) return type(v) == "boolean" or v == "all" end, 'true, false or "all"' },
    table = { function(v) return type(v) == "table" end, "a table" },
    any = { function() return true end },
    place = { function(v) return v == "end" or pair(v) end, 'two numbers, { x, y }, or "end"' },
    pair = { pair, "two numbers, { x, y }" },
    box = { function(v) return pair(v) and v[1] > 0 and v[2] > 0 and v[1] <= 2000 and v[2] <= 2000 end, "two numbers above 0 and up to 2000, { width, length }" },
    numbers = { numbers, "a list of numbers" },
    times = { function(v)
      if not numbers(v) then return number(v) and v > 0 end
      for _, seconds in ipairs(v) do if seconds <= 0 then return false end end
      return true
    end, "a number of seconds, or a list with one for each frame" },
    frames = { function(v) return number(v) or numbers(v) end, "the number of a frame, or a list of them" },
    off = { function(v) return v == false or type(v) == "table" end, "a table, or false" },
    light = { function(v) return type(v) == "boolean" or number(v) and v >= 0 end, "true, false or how strong it shines, a number" },
    -- A colour of its own or the name of a role; which roles there are is known later.
    paint = { function(v) return type(v) == "string" end, 'a colour such as "8c2f24", or the name of one in roles' },
    role = { function(v) return v == false or type(v) == "string" end, "the name of one in roles, or false" },
    art = { function(v) return number(v) and v >= 0.05 and v <= 64 end, "a number from 0.05 to 64, painted pixels to one of the plan" },
    facing = { function(v) return v == "none" or v == "down" or v == "up" or v == "left" or v == "right" or number(v) end, '"down", "up", "left", "right", "none" or a number of degrees' },
    line = { function(v) return v == false or number(v) and v > 0 end, "a number of painted pixels, or false" },
    length = { function(v) return number(v) and v >= 1 and v <= 5000 end, "a number of pixels from 1 to 5000" },
    share = { function(v) return number(v) and v >= 0 and v <= 0.9 end, "a number from 0 to 0.9" },
    bow = { function(v) return v == "out" or v == "in" end, '"out" or "in"' },
  }

  local PART = { on = "text", at = "place", pair = "flag", turn = "number", long = "positive", wide = "positive", size = "positive",
    order = "number", h = "number", links = "count", taper = "positive", slices = "count", bend = "number", bends = "numbers",
    wave = "numbers", straight = "number", art = "text", box = "box", shape = "shape", color = "paint", hide = "hide", core = "flag",
    glow = "light", alpha = "number", shadow = "flag", recoil = "number", flip = "flag", under = "flag" }
  local LOOK = { skins = "table", roles = "table", sides = "table", individuals = "off", grey = "role", art = "art", line = "line", facing = "facing", joined = "table" }
  local PLAN = { name = "text", like = "text", size = "length", sheets = "table", parts = "table", limbs = "table", groups = "table", sockets = "table", attacks = "table",
    poses = "table", aims = "off", aim_rate = "positive", run_from = "positive", flinch = "number", smooth = "number" }
  for k, v in pairs(LOOK) do PLAN[k] = v end
  Rig.KEYS = { part = PART, plan = PLAN }
  -- The most there can be of what is made that many times.
  local MOST = { links = 40, slices = 64 }

  -- Whether v is of a kind above; what it has to be.
  function Rig.fits(kind, v) return TYPES[kind][1](v), TYPES[kind][2] end
  -- The six digits of a colour, or nil.
  function Rig.hex(v) return type(v) == "string" and v:match("^#?(%x%x%x%x%x%x)$") or nil end

  -- A copy of t with the keys that `known` knows and whose values fit; the others are named.
  function Rig.clean(t, known, say, file, where)
    local new = {}
    for k, v in pairs(t) do
      local kind = known[k]
      if type(k) == "number" and known[1] then new[k] = v
      elseif not kind then
        say("warning", file, ('"%s%s" is not a setting.%s'):format(where, tostring(k), Rig.nearest(tostring(k), known)))
      elseif not TYPES[kind][1](v) then
        say("warning", file, ('"%s%s" needs %s.'):format(where, k, TYPES[kind][2]))
      elseif MOST[k] and v > MOST[k] then
        say("warning", file, ('"%s%s" is %d, and %d is the most.'):format(where, k, v, MOST[k]))
        new[k] = MOST[k]
      else new[k] = v end
    end
    return new
  end
  local clean = Rig.clean

  -- Parts ------------------------------------------------------------------------------------------------------------

  -- Shape and box of a part that names none, by its name.
  local BY_NAME = {
    { "head", "head", 14, 16 }, { "jaw", "jaw", 8, 9 }, { "eye", "eye", 4, 4 }, { "wing", "wing", 16, 40 }, { "gun", "gun", 6, 24 },
    { "turret", "plate", 14, 16 }, { "hand", "hand", 6, 7 }, { "claw", "claw", 7, 20 }, { "foot", "claw", 7, 9 }, { "blade", "blade", 7, 26 },
    { "scythe", "blade", 7, 26 }, { "horn", "spike", 4, 11 }, { "spike", "spike", 4, 11 }, { "spine", "spike", 4, 11 }, { "tooth", "spike", 3, 6 },
    { "tail", "link", 8, 9 }, { "neck", "link", 8, 9 }, { "tentacle", "link", 6, 9 }, { "chest", "plate", 22, 28 }, { "body", "plate", 22, 28 },
    { "trunk", "plate", 22, 28 }, { "hip", "plate", 18, 18 }, { "belly", "plate", 20, 22 }, { "shin", "limb", 5, 17 }, { "thigh", "limb", 7, 16 },
    { "arm", "limb", 6, 15 }, { "leg", "limb", 6, 18 },
  }
  -- "tentacle3L" gives "tentacle3", "L"; a name whose last capital isn't a side gives itself.
  local function side_of(name)
    local stem, side = name:match("^(.*[%l%d_])([LR])$")
    return stem or name, side
  end
  Rig.side_of = side_of

  -- What `name` means: the base in `defs`, a side or nil, a link's number or nil. Nil when there is no such part.
  local function parse(defs, name)
    local stem, side = side_of(name)
    -- "arm12" is link 2 of "arm1" or link 12 of "arm": the longest name that has so many links, else the longest there is.
    local row, link
    for n = 1, #stem:match("%d*$") do
      local base, k = stem:sub(1, -n - 1), tonumber(stem:sub(-n))
      local d = defs[base]
      if type(d) == "table" and (d.links or 1) > 1 and d.links >= k and k > 0 then
        -- What is said of one link by its name is no part of its own.
        local own = type(defs[name]) == "table" and defs[name].on or type(defs[stem]) == "table" and defs[stem].on
        if not own then return base, side, k end
      end
      if d ~= nil and not row then row, link = base, k end
    end
    if defs[name] ~= nil and (stem == name or type(defs[stem]) ~= "table") then return name end
    if side and defs[stem] ~= nil then return stem, side end
    if row then return row, side, link end
  end
  Rig.parse = parse

  local function lay_over(into, over)
    for k, v in pairs(over) do into[k] = v end
    return into
  end

  -- The parts of K from the raw ones of plan and creature: sides, links, who hangs on whom.
  local function expand(K, defs, files_of, say)
    local parts, groups, rows, busy = {}, {}, {}, {}
    K.parts, K.index, K.groups, K.defs, K.rest = parts, {}, groups, defs, {}

    local function group(name, level, i, link)
      local g = groups[name]
      if not g then g = { level = level, link = link } groups[name] = g end
      g[#g + 1] = i
    end

    local function emit(base)
      if rows[base] then return rows[base] end
      local def, file = defs[base], files_of[base]
      if type(def) ~= "table" then return nil end
      if busy[base] then
        say("warning", file, ('part "%s" hangs on itself, over "%s". It hangs on nothing now.'):format(base, tostring(def.on)))
        return nil, true
      end
      busy[base] = true
      local on, on_side, on_link, above
      if def.on then
        on, on_side, on_link = parse(defs, def.on)
        if not on then
          say("warning", file, ('part "%s" hangs on "%s", which isn\'t there.%s'):format(base, def.on, Rig.nearest(def.on, defs)))
        elseif defs[on] == false then
          rows[base] = {}
          return rows[base]
        else
          local ring
          above, ring = emit(on)
          if ring then above = nil end
        end
      end
      local own_side = select(2, side_of(base))
      local sides
      if def.pair or (def.pair == nil and above and above.paired and not on_side) then sides = { "L", "R" }
      else sides = { on_side or own_side or (above and (above.paired and "L" or above.side)) or "" } end
      local paired = #sides == 2
      local row = { paired = paired, side = sides[1] }
      rows[base] = row

      for _, side in ipairs(sides) do
        local suffix = paired and side or ""
        local d = copy(def)
        local mine
        if paired then mine = defs[base .. side] end
        if type(mine) == "table" then lay_over(d, mine) end
        local up
        if above and above.paired then up = above[on_side or side] or nil elseif above then up = above[above.side] end
        if mine ~= false and not (above and not up) then
          local links, list = d.links or 1, {}
          row[side] = list
          for k = 1, links do
            local one = links > 1 and copy(d) or d
            local special = {}
            if links > 1 then
              for _, key in ipairs({ base .. k, paired and base .. k .. side or nil }) do
                if defs[key] == false then special = nil break end
                if type(defs[key]) == "table" then lay_over(special, defs[key]) end
              end
              if not special then break end
              lay_over(one, special)
            end
            local box, shape
            for _, guess in ipairs(BY_NAME) do
              if base:lower():find(guess[1], 1, true) then shape, box = guess[2], { guess[3], guess[4] } break end
            end
            local i = #parts + 1
            local parent = k > 1 and list[k - 1] or 0
            local at = k > 1 and "end" or one.at or { 0, 0 }
            if k == 1 and up then
              parent = on_link and up[on_link] or (at == "end" and up[#up] or up[1]) or 0
            end
            local p = {
              index = i, name = base .. (links > 1 and k or "") .. suffix, base = own_side and side_of(base) or base,
              side = side == "L" and 1 or side == "R" and -1 or 0, link = links > 1 and k or nil, parent = parent,
              art = one.art or (own_side and side_of(base) or base), box = one.box or box or { 12, 14 }, shape = one.shape or shape or "blob", color = one.color,
              core = one.core == nil and def.on == nil or one.core == true, glow = one.glow or false, alpha = one.alpha or 1,
              shadow = one.shadow ~= false, recoil = one.recoil or 0, slices = one.slices,
              tip = at == "end" and parent > 0, ax = at ~= "end" and at[1] or 0, ay = at ~= "end" and at[2] or 0, links = links,
            }
            parts[i], K.index[p.name], list[k] = p, i, i
            group(base, 1, i)
            if paired then group(base .. side, 2, i) end
            if links > 1 then
              group(base .. k, 3, i, true)
              if paired then group(base .. k .. side, 4, i, true) end
            end
            -- At rest a row's turn and size belong to its first link, its curve to the whole row.
            local taper = d.taper or 1
            local function thick(n) return links > 1 and 1 + (taper - 1) * (n - 1) / (links - 1) or 1 end
            local r = { order = one.order or 20, h = one.h or 4, hide = one.hide or false, flip = one.flip or false, under = one.under or false, long = one.long or 1, wide = one.wide or 1,
              turn = (k == 1 or links == 1) and one.turn or special.turn or 0,
              size = k == 1 and (one.size or 1) or thick(k) / thick(k - 1) * (special.size or 1) }
            local curve = links > 1 and special or one
            r.bend, r.bends, r.wave, r.straight = curve.bend, curve.bends, curve.wave, curve.straight
            if links > 1 then r.turn = r.turn + Rig.row_turn(d, k, links) end
            K.rest[i] = r
            p.order, p.h = r.order, r.h * K.scale
          end
          for k, i in ipairs(list) do parts[i].opposite = list[#list + 1 - k] end
        end
      end
      busy[base] = nil
      return row
    end

    local names = {}
    for name in pairs(defs) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
      if parse(defs, name) == name then emit(name) end
    end
    -- Same `order`: by name, links by their number.
    local rank = {}
    for i = 1, #parts do rank[i] = i end
    table.sort(rank, function(a, b)
      local p, q = parts[a], parts[b]
      if p.base ~= q.base then return p.base < q.base end
      if (p.link or 0) ~= (q.link or 0) then return (p.link or 0) < (q.link or 0) end
      return p.name < q.name
    end)
    for n, i in ipairs(rank) do parts[i].rank = n end
    -- What hangs on a part that is hidden with all on it is hidden at rest too, but not by itself: "above".
    local away = {}
    for i, p in ipairs(parts) do
      local r = K.rest[i]
      away[i] = r.hide == "all" or away[p.parent]
      if away[i] and not r.hide then r.hide = "above" end
    end
    -- The other way round for a row whose links lie under one another.
    for _, p in ipairs(parts) do p.under_rank = parts[p.opposite].rank end
  end

  -- Plans ------------------------------------------------------------------------------------------------------------

  -- Where "strider" or "other-mod:strider" lies in folder `kind`: pack and name. In the pack itself, then in Modular Creatures.
  local function find(pack, kind, name, file)
    local other, rest = name:match("^([^:]+):(.+)$")
    if other then return other, rest, host.read(other, kind .. "/" .. rest .. "/" .. file) ~= nil or files[other .. ":" .. kind .. "/" .. rest .. "/" .. file] ~= nil end
    local own = host.packs()[1]
    for _, p in ipairs({ pack, own and own.id }) do
      local path = kind .. "/" .. name .. "/" .. file
      if files[p .. ":" .. path] or host.read(p, path) then return p, name, true end
    end
    return pack, name, false
  end

  -- Every plan or sheet folder that can be named from this pack.
  local function folders(pack, kind)
    local names, own = {}, host.packs()[1]
    for _, p in ipairs({ pack, own and own.id }) do
      for _, entry in ipairs(host.list(p, kind) or {}) do
        if entry:sub(-1) == "/" then names[entry:sub(1, -2)] = true end
      end
    end
    return names
  end

  -- The plan and those it is like, the oldest first: { pack, folder, name, plan }.
  local function plans(pack, name, say, file)
    local chain, seen, home = {}, {}, pack
    while name do
      local at, short, there = find(pack, "plans", name, "plan.lua")
      if not there then
        say("error", file, ('there is no plan "%s".%s'):format(name, Rig.nearest(name, folders(pack, "plans"))))
        return nil
      end
      local real = Rig.spelled(at, "plans", short)
      if real then
        say("warning", file, Rig.CAPITALS:format("plan", short, real))
        short = real
      end
      if seen[at .. ":" .. short] then
        say("error", file, ('plan "%s" is like itself. Take out its "like".'):format(name))
        return nil
      end
      seen[at .. ":" .. short] = true
      local folder = "plans/" .. short
      local plan, err = Rig.data(at, folder .. "/plan.lua")
      -- In messages a file of another pack has that pack's name before it.
      local from = (at == home and "" or at .. ":") .. folder
      file = from .. "/plan.lua"
      if not plan then
        say("error", file, err)
        return nil
      end
      plan = clean(plan, PLAN, say, file, "")
      table.insert(chain, 1, { pack = at, folder = folder, from = from, name = short, plan = plan })
      pack, name = at, plan.like
    end
    return chain
  end

  -- Sockets ----------------------------------------------------------------------------------------------------------

  -- What stands in for a socket nobody made: names tried in turn. "front" and "rear" are the edges of the trunk.
  local NEAR = {
    mouth = { "jaw", "head", "front" }, muzzle = { "gun", "turret", "mouth" }, grip = { "gun", "hand", "claw", "mouth" },
    fore = { "grip" }, birth = { "rear" }, crown = { "head", "centre" }, tip = { "tail", "rear" }, tail = { "rear" },
    seat = { "back" }, back = { "centre" }, feet = { "centre" },
  }

  -- A socket is { part = index, x, y }, in that part's axes and the plan's pixels; with `tip` it is at its end.
  local function seek(K, name)
    local stem, side = side_of(name)
    local found = K.sockets[name] or K.sockets[stem] or not side and (K.sockets[name .. "1"] or K.sockets[name .. "L"])
    for _, other in ipairs(NEAR[name] or {}) do found = found or seek(K, other) end
    local row = name:match("^(.*%a)%d+$")
    return found or row and seek(K, row) or nil
  end
  -- Whether somebody made a socket of that name, or there is one that stands in for it.
  function Rig.has_socket(K, name)
    local found = seek(K, name)
    return NEAR[name] ~= nil or name == "centre" or found ~= nil and found ~= K.sockets.centre
  end
  function Rig.socket_names(K)
    local names = copy(NEAR)
    for name in pairs(K.sockets) do if Rig.has_socket(K, name) then names[name] = true end end
    return names
  end
  function Rig.find_socket(K, name)
    if not K.sockets[name] then K.sockets[name] = seek(K, name) or K.sockets.centre end
    return K.sockets[name]
  end

  local function sockets(K, layers, say)
    local all = {}
    local function tip(i) return { part = i, K.joints[i].ex, K.joints[i].ey, tip = true } end
    for i, p in ipairs(K.parts) do all[p.name] = tip(i) end
    for name, g in pairs(K.groups) do
      -- A row's name is its tip, a group's that of its first part.
      if K.named[name] then all[name] = tip(g[1])
      elseif not all[name] and not g.link and K.parts[g[1]].link then all[name] = tip(g[#g]) end
    end
    for name, limb in pairs(K.limbs) do all[name] = all[name] or tip(limb[#limb]) end
    for _, layer in ipairs(layers) do
      for name, s in pairs(layer.sockets or {}) do
        if type(name) ~= "string" then say("warning", layer.file, ('"sockets.%s" needs a name: sockets = { mouth = { on = "head" } }.'):format(tostring(name)))
        elseif s == false then all[name] = nil
        elseif type(s) ~= "table" then say("warning", layer.file, ('"sockets.%s" needs a table, { on = "head", at = { 0, 5 } }.'):format(name))
        else
          s = clean(s, { on = "text", at = "place" }, say, layer.file, "sockets." .. name .. ".")
          local at = s.at or { 0, 0 }
          local g = K.index[s.on] and { K.index[s.on] } or K.groups[s.on]
          if not g then
            if not (s.on and parse(K.defs, s.on)) then
              say("warning", layer.file, ('socket "%s" is on "%s", which isn\'t there.%s'):format(name, tostring(s.on), Rig.nearest(tostring(s.on), K.index)))
            end
          else
            local function place(i) return at == "end" and tip(i) or { part = i, at[1], at[2] } end
            all[name] = place(at == "end" and g[#g] or g[1])
            for _, i in ipairs(#g > 1 and not K.parts[g[1]].link and g or {}) do
              all[name .. (K.parts[i].side == 1 and "L" or "R")] = place(i)
            end
          end
        end
      end
    end
    K.sockets = all
  end

  -- Compiling --------------------------------------------------------------------------------------------------------

  local function limbs(K, layers, say)
    K.limbs = {}
    local made = {}
    for _, layer in ipairs(layers) do
      for name, list in pairs(layer.limbs or {}) do
        if type(name) ~= "string" then say("warning", layer.file, ('"limbs.%s" needs a name: limbs = { leg = { "thigh", "shin" } }.'):format(tostring(name)))
        elseif list == false then made[name] = nil
        elseif type(list) == "string" or type(list) == "table" and #list > 0 then made[name] = { type(list) == "string" and { list } or list, layer.file }
        else say("warning", layer.file, ('"limbs.%s" needs a list of parts, { "thigh", "shin" }.'):format(name)) end
      end
    end
    for name, m in pairs(made) do
      local list, file = m[1], m[2]
      for _, side in ipairs({ "", "L", "R" }) do
        local limb, both = {}, false
        for _, part in ipairs(list) do
          part = tostring(part)
          if side == "" and not parse(K.defs, part) then
            say("warning", file, ('limb "%s": there is no part "%s".%s'):format(name, part, Rig.nearest(part, K.defs)))
          end
          local one = K.index[part .. side]
          local g = one and { one } or K.groups[part .. side]
          if g and (g.level or 0) < 2 and side == "" and K.parts[g[1]].side ~= K.parts[g[#g]].side then g, both = nil, true end
          for _, i in ipairs(g or {}) do limb[#limb + 1] = i end
        end
        if #limb > 0 and not both then K.limbs[name .. side] = limb end
      end
    end
  end

  -- Names for several parts. K.named[name] lists the parts by name, for poses; K.groups[name] has their numbers, as for a pair or a row.
  local function groups(K, layers, say)
    K.named = {}
    local made = {}
    for _, layer in ipairs(layers) do
      for name, list in pairs(layer.groups or {}) do
        if type(name) == "string" and (list == false or type(list) == "table") then made[name] = list and { list, layer.file } or nil
        else say("warning", layer.file, ('"groups.%s" needs a list of parts, { "vent1", "vent2" }.'):format(tostring(name))) end
      end
    end
    for name, m in pairs(made) do
      local list, file = m[1], m[2]
      if parse(K.defs, name) or K.limbs[name] or K.limbs[name .. "L"] or K.limbs[name .. "R"] then
        say("warning", file, ('"groups.%s": there is a part or limb with this name, and that one counts. Give the group another name.'):format(name))
      else
        for _, side in ipairs(side_of(name) == name and { "", "L", "R" } or { "" }) do
          local names, numbers = {}, { level = 0 }
          for _, part in ipairs(list) do
            part = tostring(part)
            local own = select(2, side_of(part))
            if not parse(K.defs, part) then
              say("warning", file, ('"groups.%s": there is no part "%s".%s'):format(name, part, Rig.nearest(part, K.defs)))
            elseif side == "" or not own or own == side then
              local one = (side == "" or own) and part or part .. side
              local g = K.index[one] and { K.index[one] } or K.groups[one] or {}
              if side == "" or #g > 0 then names[#names + 1] = one end
              for _, i in ipairs(g) do numbers[#numbers + 1] = i end
            end
          end
          if side == "" or not parse(K.defs, name .. side) then
            K.named[name .. side] = names
            if #numbers > 0 then K.groups[name .. side] = numbers end
          end
        end
      end
    end
    local joined_in
    for _, layer in ipairs(layers) do if layer.joined then joined_in = layer.file end end
    local joined = {}
    for _, name in ipairs(K.look.joined or {}) do
      if type(name) == "string" then joined[#joined + 1] = name end
      if type(name) ~= "string" then say("warning", joined_in, 'joined: it needs the names of limbs or groups, { "leg", "tail" }.')
      elseif not (K.limbs[name] or K.limbs[name .. "L"] or K.limbs[name .. "R"] or K.named[name]) then
        local names = copy(K.named)
        for limb in pairs(K.limbs) do names[limb], names[side_of(limb)] = true, true end
        say("warning", joined_in, ('joined: there is no limb or group "%s".%s'):format(name, Rig.nearest(name, names)))
      end
    end
    K.look.joined = K.look.joined and joined
  end

  -- How far a body can reach at most in a frame, or at rest, in the plan's pixels.
  local function extent(K, frame)
    local size, far, most = {}, {}, 0
    for i, p in ipairs(K.parts) do
      local r, g = frame and frame[i] or K.still[i], K.joints[i]
      local v, up = r.v, p.parent
      local above = up > 0 and (frame and frame[up] or K.still[up]).v
      size[i] = (up > 0 and size[up] or 1) * v[6]
      local wide, long = math.max(-g.x0, g.x1, math.abs(g.ex)) * v[5], math.max(-g.y0, g.y1, math.abs(g.ey)) * v[4]
      far[i] = (up > 0 and far[up] or 0) + (math.abs(v[2]) + math.abs(v[3]) + math.abs(p.ax) * (above and above[5] or 1) + math.abs(p.ay) * (above and above[4] or 1)) * (up > 0 and size[up] or 1)
        + (wide + long) * size[i]
      most = math.max(most, far[i])
    end
    return most
  end
  local FAR = 50000

  -- Numbers that multiply beyond what can be drawn: true when it is so at rest; a frame like that shows the body at rest.
  local function too_far(K, say)
    if not (extent(K) * K.scale < FAR) then return true end
    local names, wrong = {}, {}
    for name in pairs(K.sets) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
      local set = K.sets[name]
      for _, side in ipairs({ set, set.other }) do
        for f, frame in ipairs(side.frames) do
          if not (extent(K, frame) * K.scale < FAR) then
            side.frames[f] = {}
            if side == set and not set.made then
              if not wrong[set.file] then wrong[set.file] = {} end
              table.insert(wrong[set.file], name .. ":" .. f)
            end
          end
        end
      end
    end
    for file, frames in pairs(wrong) do
      say("warning", file, ("%s: %s parts are too far away or too large. The body at rest is shown."):format(frames[1], #frames > 1 and ("its and those of %d more frames, the"):format(#frames - 1) or "its"))
    end
  end

  local function facts(K, t)
    local rig = Rig.bare(K)
    Rig.pose_rest(rig)
    local x0, y0, x1, y1, tall = 1e9, 1e9, -1e9, -1e9, 0
    for i, p in ipairs(K.parts) do
      local g = K.joints[i]
      tall = math.max(tall, p.h)
      if p.core then
        local c, s = math.cos(rig.pa[i]), math.sin(rig.pa[i])
        for _, x in ipairs({ g.x0 * rig.sx[i], g.x1 * rig.sx[i] }) do
          for _, y in ipairs({ g.y0 * rig.sy[i], g.y1 * rig.sy[i] }) do
            local mx, my = rig.px[i] + x * c - y * s, rig.py[i] + x * s + y * c
            x0, x1, y0, y1 = math.min(x0, mx), math.max(x1, mx), math.min(y0, my), math.max(y1, my)
          end
        end
      end
    end
    if x1 < x0 then x0, x1, y0, y1 = -5, 5, -5, 5 end
    local own = type(t.body) == "table" and t.body or {}
    local function fact(key, value) return number(own[key]) and own[key] or value end
    local w, l = x1 - x0, y1 - y0
    local weight = math.max(0.05, math.min(1000, fact("weight", (K.size / 36) ^ 2)))
    local names = {}
    for name in pairs(K.limbs) do names[#names + 1] = name end
    table.sort(names)
    K.facts = { r = fact("r", w / 2), length = fact("length", l > 1.9 * w and l or 0), tall = fact("tall", tall + 12), weight = weight,
      T = weight ^ 0.22, heads = #K.heads, limbs = names, seats = type(t.seats) == "table" and #t.seats or 0, plan = K.plan }
    -- The edges of the trunk, from the first part's joint.
    local root = K.core
    local function edge(y) return { part = root, ((x0 + x1) / 2 - rig.px[root]) / rig.sx[root], (y - rig.py[root]) / rig.sy[root] } end
    K.sockets.front, K.sockets.rear = K.sockets.front or edge(y1), K.sockets.rear or edge(y0)
    K.sockets.centre = K.sockets.centre or edge((y0 + y1) / 2)
  end

  -- Gives the creature, or nil when it can't live; why is said.
  -- A skin is colours, or pictures painted for it: parts@red.png, claw@red.png.
  local function painted_for(K, skin)
    for _, s in ipairs(K.sheets) do
      if host.read(s.pack, s.folder .. "/parts@" .. skin .. ".png") then return true end
      local t = Rig.data(s.pack, s.folder .. "/parts.lua")
      for _, e in pairs(t and type(t.pieces) == "table" and t.pieces or {}) do
        local stem = type(e) == "table" and type(e.image) == "string" and e.image:match("^(.*)%.[^./]*$")
        if stem and host.read(s.pack, s.folder .. "/" .. stem .. "@" .. skin .. ".png") then return true end
      end
    end
    return false
  end
  local painted = setmetatable({}, { __mode = "k" })      -- by creature and skin: a wave asks for the same one many times
  function Rig.has_skin(K, skin)
    if K.look.skins and K.look.skins[skin] then return true end
    local known = painted[K] or {}
    painted[K] = known
    if known[skin] == nil then known[skin] = painted_for(K, skin) end
    return known[skin]
  end

  local function compile(id, t, folder, say)
    local file = (folder or id) .. "/creature.lua"
    local pack = id:match("^([^:]+):") or id
    if type(t.plan) ~= "string" then
      say("error", file, 'it needs a plan: plan = "strider".')
      return nil
    end
    local chain = plans(pack, t.plan, say, file)
    if not chain then return nil end

    -- The creature's own keys that a plan has too. What the rules read is theirs to check.
    local own = {}
    for k in pairs(PLAN) do own[k] = t[k] end
    own.like = nil
    own = clean(own, PLAN, say, file, "")
    local layers = {}
    for _, c in ipairs(chain) do
      c.plan.file, layers[#layers + 1] = c.from .. "/plan.lua", c.plan
    end
    own.file, layers[#layers + 1] = file, own

    local function last(key)
      for i = #layers, 1, -1 do if layers[i][key] ~= nil then return layers[i][key] end end
    end

    local plan = chain[#chain]
    local K = { id = id, pack = pack, folder = folder, name = own.name or id, plan = plan.pack .. ":" .. plan.name }
    local plan_size
    for i = #chain, 1, -1 do plan_size = plan_size or chain[i].plan.size end
    if not plan_size then
      say("warning", plan.from .. "/plan.lua", '"size" is missing: how long the body is from nose to tail. 60 is taken.')
      plan_size = 60
    end
    K.size = own.size or plan_size
    K.scale = K.size / plan_size
    K.look = {}
    for k in pairs(LOOK) do K.look[k] = last(k) end
    -- Colours and skins are joined name by name, a skin role by role; false takes one out.
    local said_in = {}
    for _, key in ipairs({ "roles", "sides", "skins" }) do
      local all
      for _, layer in ipairs(layers) do
        -- What fits of a table of colours, over those there were.
        local function colors(new, into, where)
          for role, color in pairs(new) do
            if type(role) ~= "string" then say("warning", layer.file, ('"%s%s" needs a name: %sshell = "8c2f24".'):format(where, tostring(role), where))
            elseif color == false then into[role] = nil
            elseif Rig.hex(color) then into[role] = color
            else say("warning", layer.file, ('"%s%s" needs a colour such as "8c2f24", or false.'):format(where, role)) end
          end
          return into
        end
        if key == "roles" and layer.roles then all = colors(layer.roles, all or {}, "roles.") end
        for name, v in pairs(key ~= "roles" and layer[key] or {}) do
          all = all or {}
          if type(name) ~= "string" then say("warning", layer.file, ('"%s.%s" needs a name.'):format(key, tostring(name)))
          elseif v == false then all[name] = nil
          elseif key == "skins" and type(v) == "table" then all[name] = colors(v, copy(all[name] or {}), "skins." .. name .. ".")
          elseif key == "sides" and type(v) == "string" then all[name], said_in[name] = v, layer.file
          else say("warning", layer.file, ('"%s.%s" needs %s, or false.'):format(key, name, key == "skins" and 'a table, { shell = "8c2f24" }' or 'the name of a skin, "red"')) end
        end
      end
      K.look[key] = all or K.look[key]
    end
    if K.look.individuals == nil then K.look.individuals = { size = 0.06, light = 0.05 }
    elseif K.look.individuals then
      local from
      for _, layer in ipairs(layers) do if layer.individuals then from = layer.file end end
      K.look.individuals = clean(K.look.individuals, { size = "share", light = "share" }, say, from, "individuals.")
    end

    -- Its own, then those it names; the same for each plan, but there the named ones come first.
    K.sheets = {}
    local listed = {}
    local function sheet(at, where)
      if listed[at .. ":" .. where] then return end
      listed[at .. ":" .. where] = true
      K.sheets[#K.sheets + 1] = { pack = at, folder = where }
    end
    local function named_sheets(names, from, said_in)
      for _, name in ipairs(names or {}) do
        local at, short, there = find(from, "sheets", tostring(name), "parts.lua")
        local real = there and Rig.spelled(at, "sheets", short)
        if real then say("warning", said_in, Rig.CAPITALS:format("sheet", short, real)) end
        if there then sheet(at, "sheets/" .. (real or short))
        else say("warning", said_in, ('there is no sheet "%s".%s'):format(tostring(name), Rig.nearest(tostring(name), folders(from, "sheets")))) end
      end
    end
    if folder then sheet(pack, folder) end
    named_sheets(own.sheets, pack, file)
    for i = #chain, 1, -1 do
      named_sheets(chain[i].plan.sheets, chain[i].pack, chain[i].plan.file)
      sheet(chain[i].pack, chain[i].folder)
    end

    for side, skin in pairs(K.look.sides or {}) do
      if not Rig.has_skin(K, skin) then
        say("warning", said_in[side], ('"sides.%s": there is no skin "%s".%s'):format(side, skin, Rig.nearest(skin, K.look.skins or {})))
      end
    end

    local defs, files_of, colored_in = {}, {}, {}
    local used = { shell = true, skin = true, claw = true }      -- colours that somebody asks for; the plain shapes ask for these
    -- first: the parts here are the first there are, so they need not say what they hang on.
    local function lay_parts(raw, file, first)
      local names = {}
      for name in pairs(raw) do names[#names + 1] = name end
      table.sort(names, function(a, b) return tostring(a) < tostring(b) end)
      for _, name in ipairs(names) do
        local d = raw[name]
        if type(d) == "number" then d = { turn = d } end
        if type(name) ~= "string" or (type(d) ~= "table" and d ~= false) then
          say("warning", file, ('"parts.%s" needs a table, or false.'):format(tostring(name)))
        else
          if d then d = clean(d, PART, say, file, "parts." .. name .. ".") end
          if not first and not parse(defs, name) and not (d and (d.on or side_of(name) ~= name and raw[side_of(name)])) then
            say("warning", file, ('there is no part "%s".%s A new part says what it hangs on: on = "...".'):format(name, Rig.nearest(name, defs)))
          else
            defs[name] = d and type(defs[name]) == "table" and lay_over(copy(defs[name]), d) or d
            files_of[name] = files_of[name] or file
            if d and d.color then colored_in[name], used[d.color] = file, true end
          end
        end
      end
    end
    -- rest.lua beside a plan or a creature holds what was changed with the mouse, over the parts written there.
    local function lay_rest(at, where, from)
      local raw, err, missing = Rig.data(at, where .. "/rest.lua")
      if raw then lay_parts(raw, from .. "/rest.lua")
      elseif not missing then say("error", from .. "/rest.lua", err) end
    end
    for n, c in ipairs(chain) do
      lay_parts(c.plan.parts or {}, c.plan.file, n == 1)
      lay_rest(c.pack, c.folder, c.from)
    end
    lay_parts(own.parts or {}, file)
    -- A gun of the game's in its hands is a part like any other.
    if t.hold and type(t.hold) ~= "table" then say("warning", file, '"hold" needs a table, { gun = "m1", at = "chest", x = -4, y = 18 }.')
    elseif t.hold and defs.gun == nil then
      local h, HOLD = {}, { at = "text", gun = "text", x = "number", y = "number" }
      for key in pairs(t.hold) do
        if not HOLD[key] then say("warning", file, ('"hold.%s" is not a setting.%s'):format(tostring(key), Rig.nearest(tostring(key), HOLD))) end
      end
      for key, kind in pairs(HOLD) do
        local v = t.hold[key]
        if v == nil or Rig.fits(kind, v) then h[key] = v
        else say("warning", file, ('"hold.%s" needs %s.'):format(key, key == "at" and 'the name of a part, "chest"; its place there is x and y' or key == "gun" and 'the name of a gun, "m1"' or "a number")) end
      end
      if t.hold.at ~= nil and not h.at then h.at = defs.chest and "chest" or nil end
      defs.gun = { on = h.at, at = { h.x or 0, h.y or 0 }, art = h.gun and "top_" .. h.gun, order = 27, h = 12, shape = "gun", recoil = 3 }
      files_of.gun = file
    end
    if folder then lay_rest(pack, folder, folder) end
    -- Colours of parts are roles of this creature, of one of its skins, or of the plain shapes.
    local known = { shell = true, skin = true, claw = true }
    for _, colors in pairs(K.look.skins or {}) do lay_over(known, colors) end
    lay_over(known, K.look.roles or {})
    for name, d in pairs(defs) do
      if d and d.color and not known[d.color] and not Rig.hex(d.color) then
        say("warning", colored_in[name], ('"parts.%s.color": there is no colour "%s" in roles.%s'):format(name, d.color, Rig.nearest(d.color, known)))
      end
    end
    local grey_in
    for _, layer in ipairs(layers) do if layer.grey ~= nil then grey_in = layer.file end end
    if K.look.grey then
      used[K.look.grey] = true
      if not known[K.look.grey] then say("warning", grey_in, ('"grey": there is no colour "%s" in roles.%s'):format(K.look.grey, Rig.nearest(K.look.grey, known))) end
    end
    Rig.sheet_colors(K, used, known, say)
    for _, layer in ipairs(layers) do
      local function unused(colors, where)
        for role in pairs(colors) do
          if type(role) == "string" and not used[role] then
            say("warning", layer.file, ('"%s.%s": no part and no sheet asks for this colour.%s'):format(where, role, Rig.nearest(role, used)))
          end
        end
      end
      unused(layer.roles or {}, "roles")
      for name, colors in pairs(layer.skins or {}) do if type(colors) == "table" then unused(colors, "skins." .. tostring(name)) end end
      for side in pairs(layer.sides or {}) do
        if type(side) == "string" and side ~= "axis" and side ~= "allied" then
          say("warning", layer.file, ('"sides.%s" is no side. The sides are axis and allied.'):format(side))
        end
      end
    end
    expand(K, defs, files_of, say)
    if #K.parts == 0 then
      say("error", plan.from .. "/plan.lua", "the plan has no parts.")
      return nil
    elseif #K.parts > 128 then
      say("error", file, ("%d parts, 128 is the most for one body. Use fewer links."):format(#K.parts))
      return nil
    end
    for i, p in ipairs(K.parts) do
      if p.core and p.parent == 0 and not K.core then K.core = i end
    end
    K.core = K.core or 1

    limbs(K, layers, say)
    groups(K, layers, say)
    K.heads = {}
    for i, p in ipairs(K.parts) do if p.base:find("^head") then K.heads[#K.heads + 1] = i end end
    K.aims = {}
    for _, layer in ipairs(layers) do
      if layer.aims == false then K.aims = {} end
      for name, most in pairs(layer.aims or {}) do
        local g = K.index[name] and { K.index[name] } or K.groups[name]
        if not g and not parse(K.defs, tostring(name)) and not K.named[name] then
          say("warning", layer.file, ('"aims.%s": there is no such part.%s'):format(tostring(name), Rig.nearest(tostring(name), K.index)))
        end
        if most ~= false and not number(most) then say("warning", layer.file, ('"aims.%s" needs a number of degrees, or false.'):format(tostring(name)))
        else for _, i in ipairs(g or {}) do K.aims[i] = most and most > 0 and math.rad(most) or nil end end
      end
    end
    K.aim_rate = math.rad(last("aim_rate") or 360)
    K.aiming, K.losing = {}, {}
    for i in pairs(K.aims) do K.aiming[#K.aiming + 1] = i end
    table.sort(K.aiming)
    K.speed = type(t.body) == "table" and number(t.body.speed) and t.body.speed or 85
    K.run_from = last("run_from") or 1.3
    K.flinch, K.smooth = last("flinch") or 2, last("smooth") or 0

    -- The sets, each with the one it was laid over.
    local raw = {}
    local function poses(sets, from)
      for name, set in pairs(sets) do
        if type(name) ~= "string" then say("warning", from, "a set without a name. Write what it is for: idle = { ... }.")
        elseif set == false then
          if not raw[name] then say("warning", from, ('there is no set "%s" to take out.%s'):format(name, Rig.nearest(name, raw))) end
          raw[name] = nil
        elseif type(set) ~= "table" then say("warning", from, ('set "%s" needs a table of frames.'):format(tostring(name)))
        else raw[name] = { set = set, file = from, below = raw[name] } end
      end
    end
    for n, layer in ipairs(layers) do
      if layer.poses then poses(layer.poses, layer.file) end
      local at, where = pack, folder
      local from = folder
      if n < #layers then at, where, from = chain[n].pack, chain[n].folder, chain[n].from end
      if where then
        local sets, err, missing = Rig.data(at, where .. "/poses.lua")
        if sets then poses(sets, from .. "/poses.lua")
        elseif not missing then say("error", from .. "/poses.lua", err) end
      end
    end
    K.sockets = {}
    Rig.compile_poses(K, raw, say)
    if too_far(K, say) then
      say("error", file, "its parts are too far away or too large to be drawn. Look at size, long, wide and at.")
      return nil
    end
    sockets(K, layers, say)
    facts(K, t)

    -- Blows, and which part kicks with which weapon.
    K.attacks = {}
    local attacks_file = file
    for _, layer in ipairs(layers) do if layer.attacks then attacks_file = layer.file end end
    for _, a in ipairs(last("attacks") or {}) do
      local verb, with = a, nil
      if type(a) == "table" then verb, with = a[1], a.with end
      if type(verb) ~= "string" or not Rig.has_set(K, verb) then
        say("warning", attacks_file, ('"attacks": there is no set "%s".%s'):format(tostring(verb), Rig.nearest(tostring(verb), Rig.set_names(K))))
      else
        if with and not (K.index[with] or K.limbs[with] or K.groups[with]) then
          if not parse(K.defs, tostring(with)) and not K.named[with] then say("warning", attacks_file, ('"attacks": "%s" strikes with "%s", which isn\'t there.%s'):format(verb, tostring(with), Rig.nearest(tostring(with), K.index))) end
          with = nil
        end
        K.attacks[#K.attacks + 1] = { verb, with }
      end
    end
    if #K.attacks == 0 then
      for _, verb in ipairs(Rig.BLOWS) do
        if K.sets[verb] and not K.sets[verb].made then K.attacks[#K.attacks + 1] = { verb } end
      end
      K.attacks[1] = K.attacks[1] or { "strike" }
    end
    K.kicks = {}
    local kicking = {}
    for i, p in ipairs(K.parts) do if p.recoil ~= 0 then kicking[#kicking + 1] = i end end
    for n = 1, #kicking > 0 and 8 or 0 do
      local w = type(t.weapons) == "table" and t.weapons[n]
      local socket = type(w) == "table" and type(w.socket) == "string" and Rig.find_socket(K, w.socket)
      K.kicks[n] = socket and socket.part or kicking[n]
    end
    -- The set each weapon shows when it fires: its own, the one for all, or none.
    K.fires = {}
    local function written(name) return K.sets[name] and not K.sets[name].made and K.sets[name].times and K.sets[name].hit and K.sets[name] end
    for n = 1, 8 do K.fires[n] = written("fire" .. n) or written("fire") or false end
    return K
  end

  -- The compiled creature, or nil, and a list of messages. Nothing a pack can hold stops the game.
  function Rig.compile(id, t, folder)
    local messages, say = Rig.messages()
    local ok, K = pcall(compile, id, t, folder, say)
    if not ok then
      say("error", (folder or id) .. "/creature.lua", "it can't be read: " .. tostring(K))
      K = nil
    end
    return K, messages
  end

  -- Compiles a creature and keeps it: its facts and the messages. Nil and the messages when it can't live at all.
  function Rig.kind(id, t, folder)
    local K, messages = Rig.compile(id, t, folder)
    if not K then return nil, messages end
    Rig.kinds[id], Rig.sources[id] = K, { t, folder }
    return K.facts, messages
  end

  -- For the workshop. what: "creature", "poses", "rest", "plan", "plan_poses" or "plan_rest"; the table stands in for that file, nil gives the file back.
  function Rig.dev.replace(id, what, t)
    local K, source = Rig.kinds[id], Rig.sources[id]
    if what == "creature" then return Rig.kind(id, t, source[2]) end
    local pack, folder = K.pack, K.folder
    local of_plan = what:find("^plan") ~= nil
    if of_plan then
      pack, folder = K.plan:match("^([^:]+):(.+)$")
      folder = "plans/" .. folder
    end
    files[pack .. ":" .. folder .. "/" .. (what:match("^plan_(.+)$") or what) .. ".lua"] = t
    -- Everybody with this plan changes with it.
    local again = { id }
    for other, k in pairs(Rig.kinds) do if other ~= id and k.plan == K.plan and of_plan then again[#again + 1] = other end end
    local result, messages
    for n, other in ipairs(again) do
      local f, m = Rig.kind(other, Rig.sources[other][1], Rig.sources[other][2])
      if n == 1 then result, messages = f, m end
    end
    return result, messages
  end
end
