-- The brain: what a creature sees and hears, whom it goes for, which way it walks, and when it asks for a move.
-- It thinks a few times a second and only walks in between.
return function(C)
  local Brain = {}
  C.Brain = Brain
  local Field, Moves
  local pi, huge = math.pi, math.huge
  local sqrt, atan2, cos, sin, floor, abs = math.sqrt, math.atan2, math.cos, math.sin, math.floor, math.abs
  local min, max, random = math.min, math.max, love.math.random
  local clock = 0

  -- Who is where. ---------------------------------------------------------------------------------------
  local CELL = 128
  local cells, ids, stamp, of = {}, {}, 0, nil
  -- Everybody alive, then the vehicles. R: the radius that pushes others away.
  local n, live, X, Y, R, side_of, tank = 0, {}, {}, {}, {}, {}, {}
  local after, first = {}, {}                             -- who goes for whom: first[i] is one of mine, then the next of him
  local n_mine, mine, widest = 0, {}, 0
  Brain.longest = 0                 -- how far any body reaches from its place

  local learn
  local function place(i, x, y)
    local key = floor(x / CELL) * 4096 + floor(y / CELL)
    local cell = cells[key]
    if not cell then cell = { stamp = 0, n = 0 } cells[key] = cell end
    if cell.stamp ~= stamp then cell.stamp, cell.n = stamp, 0 end
    cell.n = cell.n + 1
    cell[cell.n] = i
  end
  local function index()
    stamp = stamp + 1
    if stamp % 3600 == 0 or of ~= player.deployedTroops then cells, ids = {}, {} end
    of = player.deployedTroops
    local was, k, m = n, 0, 0
    widest = 0
    local longest = 0
    for i = 1, #of do
      local s = of[i]
      if s.dead == 0 and s.health > 0 then
        k = k + 1
        live[k], X[k], Y[k], R[k], side_of[k], tank[k], first[k], ids[s.id] = s, s.x, s.y, 0, s.faction, false, 0, k
        if s.creature and Field.live(s) then
          m = m + 1
          mine[m] = s
          local K = learn(Field.kind(s))
          if K.long > longest then longest = K.long end
          if Field.kind(s).body.solid ~= false then
            local r = K.r
            R[k] = r
            if r > widest then widest = r end
          end
        end
        place(k, s.x, s.y)
      end
    end
    for _, v in ipairs(player.deployedVehicles) do
      if (v.dead or 0) == 0 and (v.health or 0) > 0 and QM.AI.worth(v) then
        k = k + 1
        live[k], X[k], Y[k], R[k], side_of[k], tank[k], first[k], ids[v.id] = v, v.x, v.y, 0, v.faction, true, 0, k
      end
    end
    for i = k + 1, was do live[i] = nil end
    for j = m + 1, n_mine do mine[j] = nil end
    n, n_mine, Brain.longest = k, m, longest
  end

  -- The soldier or vehicle with that id while he lives, and his number in the lists.
  local function get(id)
    local i = id and ids[id]
    local s = i and live[i]
    if s and s.id == id and (s.dead or 0) == 0 and s.health > 0 then return s, i end
  end
  Brain.get = get

  --- fn(soldier, distance) for everybody alive within radius; side: only those of that faction. fn returns true: enough.
  function Brain.near(x, y, radius, side, fn)
    if of ~= player.deployedTroops then index() end
    local function look(i)
      local s = live[i]
      if s and not tank[i] and s.dead == 0 and (not side or s.faction == side) then
        local d = sqrt((s.x - x) ^ 2 + (s.y - y) ^ 2)
        if d <= radius then return fn(s, d) end
      end
    end
    if radius > 1000 then
      for i = 1, n do if look(i) then return end end
      return
    end
    -- Somebody can have walked over the edge of his cell since the frame began.
    for kx = floor((x - radius - 16) / CELL), floor((x + radius + 16) / CELL) do
      for ky = floor((y - radius - 16) / CELL), floor((y + radius + 16) / CELL) do
        local cell = cells[kx * 4096 + ky]
        if cell and cell.stamp == stamp then
          for k = 1, cell.n do if look(cell[k]) then return end end
        end
      end
    end
  end
  function C.near(x, y, radius, side, fn)
    if not C.host.place("near", x, y) or not C.host.number("near", "the radius", radius) then return end
    if type(fn) ~= "function" then C.host.call("near", "the last value is a function, not %s", fn) return end
    if player and Field then return Brain.near(x, y, radius, side, fn) end
  end

  -- What a creature's keys come to, worked out once. ---------------------------------------------------------
  local REFLEX = { "hurt", "health", "pressed", "burning", "held" }
  local function set(words) local t = {} for w in words:gmatch("%S+") do t[w] = true end return t end
  -- Moves that need no foe. The brain only thinks of them when the creature says when to use them.
  local FREE = set("feed hide cloud guard spawn grow hatch change revive burrow tunnel surface take_off land hover drag mount dismount burst")
  local function most(v) return type(v) == "table" and (v[2] or v[1]) or v or 0 end

  local known = setmetatable({}, { __mode = "k" })
  function learn(kind)
    local K = known[kind]
    if K then return K end
    local body = kind.body
    -- Of several bodies in one, the size of a single one counts for the ways it takes and for pushing.
    K = { space = kind.brain.space, r = kind.bodies and kind.facts.r or body.r, circle = body.r, long = body.chain and body.length + body.r + 16 or body.length / 2, reach = body.reach, reflex = {}, moves = {}, wrecks = false }
    for _, w in ipairs(kind.weapons or {}) do
      if w.blow then K.reach = max(K.reach, w.blow.reach or 0) end
      K.wrecks = K.wrecks or most(w.blow and w.blow.vehicle or w.vehicle) > 0
    end
    -- The rarer ones are asked first, or a plain blow would always come before them.
    for pass = 1, 2 do
      for _, m in ipairs(kind.moves) do
        local use = m.use or {}
        if (use.every ~= nil and not C.Keys.plain(m) or use.chance ~= nil) == (pass == 1) and not use.dying and not (FREE[m.type] and next(use) == nil) then
          local list = K.moves
          for _, key in ipairs(REFLEX) do if use[key] ~= nil then list = K.reflex end end
          list[#list + 1] = m
          K.wrecks = K.wrecks or most(m.vehicle) > 0
        end
      end
    end
    K.eyes = max(1, min(8, max(kind.facts.heads or 1, #(kind.weapons or {}))))
    K.stays = body.rooted or body.speed <= 0
    -- The most it can want anybody.
    K.eager = type(kind.brain.prey) == "function" and huge or 1
    if K.eager == 1 then for _, w in pairs(kind.brain.prey) do K.eager = max(K.eager, w) end end
    -- What it goes round.
    local small = K.r < 16
    K.round = { house = (body.houses or small and "enter" or "avoid") == "avoid", water = body.water == "avoid", other = true,
      wire = body.wire ~= "ignore" and body.wire ~= "tears" and K.r < 24, fire = not (body.hurt and body.hurt.fire == 0) }
    known[kind] = K
    return K
  end

  -- Rules of other mods. ---------------------------------------------------------------------------------------
  local rules = {}
  local function meant(which, s)
    local id = s.creature.kind
    if type(which) == "function" then return which(s) end
    if type(which) == "table" then
      for _, w in ipairs(which) do if meant(w, s) then return true end end
      return false
    end
    return which == id or which:sub(-1) == "*" and id:sub(1, #which - 1) == which:sub(1, -2)
  end
  --- rule: { order = fn(s, order), target = fn(s, foe, score), move = fn(s, id, foe), think = fn(s, c) } for the
  --- creatures `which` means: an id, "example_mod:*", a list or a function(soldier). rule nil ends the owner's.
  local ASKED = { order = true, target = true, move = true, think = true }
  function C.rule(which, rule, owner)
    if rule ~= nil then
      if type(which) ~= "string" and type(which) ~= "function" and type(which) ~= "table" then
        return C.host.call("rule", 'the first value is an id, "example_mod:*", a list of them or a function, not %s', which)
      end
      if type(rule) ~= "table" then return C.host.call("rule", "the second value is a table, { target = function(s, foe, score) ... end }, not %s", rule) end
      for name, fn in pairs(rule) do
        if not ASKED[name] then return C.host.call("rule", 'a rule has order, target, move or think, not "' .. tostring(name) .. '"') end
        if type(fn) ~= "function" then return C.host.call("rule", name .. " is a function, not %s", fn) end
      end
    end
    for i = #rules, 1, -1 do if rules[i].owner == owner and (rule == nil or rules[i].which == which) then table.remove(rules, i) end end
    if rule then
      -- For ids the answer holds for all of a kind; a function is asked each time.
      local asks = type(which) == "function"
      for _, w in ipairs(type(which) == "table" and which or {}) do asks = asks or type(w) == "function" end
      rules[#rules + 1] = { which = which, rule = rule, owner = owner, kinds = not asks and {} or nil }
    end
    return true
  end
  local function for_it(r, s)
    if not r.kinds then return meant(r.which, s) end
    local id = s.creature.kind
    if r.kinds[id] == nil then r.kinds[id] = meant(r.which, s) and true or false end
    return r.kinds[id]
  end
  -- Whether any rule has something to say to it on that.
  local function ruled(name, s)
    for i = 1, #rules do
      local r = rules[i]
      if r.rule[name] and (not r.kinds or for_it(r, s)) then return true end
    end
    return false
  end
  local function ask_one(r, name, s, a, b) if for_it(r, s) then return r.rule[name](s, a, b) end end
  -- What the rules say to it: the last answer that isn't nil.
  local function asked(name, s, a, b)
    local out
    for i = #rules, 1, -1 do
      local r = rules[i]
      if r.rule[name] then
        local ok, answer = pcall(ask_one, r, name, s, a, b)
        if not ok then
          C.host.failed(("Creatures.rule, called by %s: its %s failed and the rule is taken away"):format(tostring(r.owner), name), answer)
          table.remove(rules, i)
        elseif answer ~= nil and out == nil then out = answer end
      end
    end
    return out
  end

  -- What is on the map. ------------------------------------------------------------------------------------------
  -- Boxes to walk round: houses, wire, water, fire and what QuarterMaster has on its list.
  local blocks, n_blocks, houses, n_houses, newest = {}, 0, {}, -1, nil
  local mode, front, night, height, right, left = nil, 0, false, 720, 12800, 10
  local ALLIED = { faction = "allied" }      -- the player's side as such, at the place of whoever thinks
  local function block(what, x0, y0, x1, y1, side)
    n_blocks = n_blocks + 1
    local b = blocks[n_blocks] or {}
    blocks[n_blocks] = b
    b.what, b.x0, b.y0, b.x1, b.y1, b.side = what, x0, y0, x1, y1, side
  end
  -- Where a deck lies across water, the water ends at its sides.
  local decks = {}
  local function water(x0, y0, x1, y1, from)
    for i = from, #decks do
      local d = decks[i]
      if d[1] < x1 and d[3] > x0 and d[2] < y1 and d[4] > y0 then
        local down, across = d[2] <= y0 and d[4] >= y1, d[1] <= x0 and d[3] >= x1
        if down or across then
          local l, t, r, u = max(d[1], x0), max(d[2], y0), min(d[3], x1), min(d[4], y1)
          if down then
            if l > x0 then water(x0, y0, l, y1, i + 1) end
            if r < x1 then water(r, y0, x1, y1, i + 1) end
          else
            if t > y0 then water(x0, y0, x1, t, i + 1) end
            if u < y1 then water(x0, u, x1, y1, i + 1) end
          end
          return
        end
      end
    end
    -- A river comes in stretches one after the other: without a seam nobody slips through between two.
    local last = blocks[n_blocks]
    if n_blocks > 0 and last.what == "water" and last.y0 == y0 and last.y1 == y1 and x0 <= last.x1 + 5 and x1 >= last.x0 - 5 then
      last.x0, last.x1 = min(last.x0, x0), max(last.x1, x1)
    else block("water", x0, y0, x1, y1) end
  end
  local function look_at_map()
    local p = player
    mode, front, night, height = QM.Mode.name(), alliedFrontLine(), (p.bcModNight or 0) > 0, QM.Camera.height()
    left, right = p.mazocore and p.mazocore.floor or 10, p.mazocore and p.mazocore.generated or (p.endLine or 12600) + 200
    if n_houses ~= #p.buildings or newest ~= p.buildings[n_houses] then
      n_houses, houses, newest = #p.buildings, {}, p.buildings[#p.buildings]
      for _, h in ipairs(p.buildings) do houses[#houses + 1] = h.name ~= "camNet" and h.name ~= "telephonePost" and h.name ~= "antena" and QM.Map.footprint(h, "buildings") or nil end
    end
    n_blocks = 0
    for i = 1, #houses do local h = houses[i] block("house", h[1], h[2], h[3], h[4]) end
    for _, f in ipairs(p.fire) do
      if (f.size or 0) > 0 and (not f.burnTime or f.burnTime > 0) then
        local r = f.size * 75 + 10
        block("fire", f.x - r, f.y - r, f.x + r, f.y + r)
      end
    end
    for i = #decks, 1, -1 do decks[i] = nil end
    for _, g in ipairs(p.groundType) do
      if (g.name == "wood" or g.name == "metal") and (g.radius or 0) == 0 and (g.width or 0) > 0 then decks[#decks + 1] = { g.x, g.y, g.x + g.width, g.y + g.length } end
    end
    for _, g in ipairs(p.groundType) do
      local what = (g.name == "wire" or g.name == "entanglement") and "wire" or g.name == "water" and "water"
      if what == "water" and (g.radius or 0) == 0 and (g.width or 0) > 0 then water(g.x, g.y, g.x + g.width, g.y + g.length, 1)
      elseif what then
        local r = g.radius or 0
        if r > 0 then block(what, g.x - r, g.y - r, g.x + r, g.y + r)
        elseif (g.width or 0) > 0 then block(what, g.x, g.y, g.x + g.width, g.y + g.length) end
      end
    end
    for _, e in ipairs(QM.Obstacles.list()) do
      local w, h = (e.r or (e.w or 0) / 2) + (e.margin or 0), (e.r or (e.h or 0) / 2) + (e.margin or 0)
      block("other", e.x - w, e.y - h, e.x + w, e.y + h, e.side)
    end
  end

  -- Where the line from x, y to tx, ty comes into the box, 0 to 1, or nil. m: that much larger all round.
  local function enters(b, m, x, y, tx, ty)
    local t0, t1 = 0, 1
    local dx, dy = tx - x, ty - y
    if dx == 0 then if x <= b.x0 - m or x >= b.x1 + m then return end
    else
      local a, c = (b.x0 - m - x) / dx, (b.x1 + m - x) / dx
      if a > c then a, c = c, a end
      if a > t0 then t0 = a end
      if c < t1 then t1 = c end
    end
    if dy == 0 then if y <= b.y0 - m or y >= b.y1 + m then return end
    else
      local a, c = (b.y0 - m - y) / dy, (b.y1 + m - y) / dy
      if a > c then a, c = c, a end
      if a > t0 then t0 = a end
      if c < t1 then t1 = c end
    end
    if t0 < t1 then return t0 end
  end
  local function within(b, m, x, y) return x > b.x0 - m and x < b.x1 + m and y > b.y0 - m and y < b.y1 + m end
  local function matters(b, K, s) return K.round[b.what] and (not b.side or b.side == s.faction) end
  -- The first box on the way. One it stands in doesn't hold it.
  local function in_the_way(K, s, x, y, tx, ty)
    local best, at = nil, huge
    for i = 1, n_blocks do
      local b = blocks[i]
      if matters(b, K, s) then
        local t = enters(b, K.r, x, y, tx, ty)
        if t and t < at and not within(b, K.r, x, y) then best, at = b, t
        elseif t and t < at and within(b, K.r, x, y) and not within(b, 0, x, y) then
          -- Close to its edge: only when the way leads on into it.
          if enters(b, 0, x, y, tx, ty) then best, at = b, 0 end
        end
      end
    end
    return best
  end
  -- The corner of the box to walk to on that side of the way there.
  local function corner(b, m, side, x, y, tx, ty)
    local ahead, best, bx, by = atan2(ty - y, tx - x), -huge, nil, nil
    for i = 0, 3 do
      local cx, cy = i % 2 == 0 and b.x0 - m or b.x1 + m, i < 2 and b.y0 - m or b.y1 + m
      if (cx - x) ^ 2 + (cy - y) ^ 2 > 100 then
        local a = side * ((atan2(cy - y, cx - x) - ahead + pi) % (2 * pi) - pi)
        if a > best then best, bx, by = a, cx, cy end
      end
    end
    return bx, by
  end
  -- The next spot on the way to x, y. No way round: straight on.
  local function way(s, c, b, K, tx, ty)
    local x, y = s.x, s.y
    if n_blocks == 0 or c.z > 8 or K.round == nil then return tx, ty end
    local d = sqrt((tx - x) ^ 2 + (ty - y) ^ 2)
    if d > 600 then
      -- A stretch at a time, and never one that ends in what it goes round.
      local far, ax, ay = 600, (tx - x) / d, (ty - y) / d
      while far < d do
        local shut = false
        for i = 1, n_blocks do shut = shut or matters(blocks[i], K, s) and within(blocks[i], K.r + 6, x + ax * far, y + ay * far) end
        if not shut then break end
        far = far + 100
      end
      if far < d then tx, ty = x + ax * far, y + ay * far end
    end
    if not in_the_way(K, s, x, y, tx, ty) then b.side = nil return tx, ty end
    local best, bx, by, took = huge, nil, nil, nil
    for side = -1, 1, 2 do
      local px, py, len, fx, fy = x, y, 0, nil, nil
      for _ = 1, 8 do
        local hit = in_the_way(K, s, px, py, tx, ty)
        if not hit then
          len = (len + sqrt((tx - px) ^ 2 + (ty - py) ^ 2)) * (b.side == side and 0.8 or 1)
          if len < best then best, bx, by, took = len, fx, fy, side end
          break
        end
        local cx, cy = corner(hit, K.r + 6, side, px, py, tx, ty)
        local other = cx and in_the_way(K, s, px, py, cx, cy)
        if other and other ~= hit then cx, cy = corner(other, K.r + 6, side, px, py, cx, cy) end
        if not cx or cy < 5 or cy > height - 5 or cx < left or cx > right then break end
        len, px, py = len + sqrt((cx - px) ^ 2 + (cy - py) ^ 2), cx, cy
        if not fx then fx, fy = cx, cy end
      end
    end
    b.side = took
    return bx or tx, by or ty
  end
  -- A spot it can stand on: out of what it goes round, on the map.
  local function clear(s, c, K, x, y)
    x, y = max(left, min(right, x)), max(10, min(height - 10, y))
    if c.z > 8 then return x, y end
    for i = 1, n_blocks do
      local b = blocks[i]
      if matters(b, K, s) and within(b, K.r, x, y) then
        local m = K.r + 6
        local l, r, t, u = x - b.x0 + m, b.x1 + m - x, y - b.y0 + m, b.y1 + m - y
        if b.y0 - m < 5 then t = huge end
        if b.y1 + m > height - 5 then u = huge end
        local least = min(l, r, t, u)
        if least == l then x = b.x0 - m elseif least == r then x = b.x1 + m
        elseif least == t then y = b.y0 - m else y = b.y1 + m end
      end
    end
    return x, y
  end

  -- Sees and hears. ----------------------------------------------------------------------------------------------
  -- A line of sight is dear, so all of them together get a few a frame, the oldest question first. An answer holds
  -- 0.6 seconds for everybody who asks from about the same spot: the clock until then, below 0 when he isn't seen.
  local answers = {}
  local q_s, q_foe, q_key, q_tank, q_head, q_tail, waiting = {}, {}, {}, {}, 1, 0, {}
  local function sight_key(s, z, foe)
    return foe.id * 131072 + (z >= 60 and 65536 or 0) + (floor(s.x / 64) * 128 + floor(s.y / 64)) % 65536
  end
  local function question(s, foe, key, vehicle)
    if waiting[key] then return end
    waiting[key], q_tail = true, q_tail + 1
    q_s[q_tail], q_foe[q_tail], q_key[q_tail], q_tank[q_tail] = s, foe, key, vehicle
  end
  local function answer()
    local done, t0 = 0, love.timer.getTime()
    while q_head <= q_tail and (done < 6 or done < 30 and love.timer.getTime() - t0 < 3e-4) do
      local s, foe, key = q_s[q_head], q_foe[q_head], q_key[q_head]
      local seen = false
      if Field.live(s) and (foe.dead or 0) == 0 then
        done = done + 1
        if q_tank[q_head] then seen = los3(s, foe) else seen = los2(s, foe) end
        if not s.creature.foe then Field.body(s).think_at = 0 end
      end
      answers[key] = seen and clock + 0.6 or -(clock + 0.6)
      waiting[key], q_s[q_head], q_foe[q_head] = nil, false, false
      q_head = q_head + 1
    end
    if q_head > q_tail then q_head, q_tail = 1, 0 end
    if stamp % 3600 == 0 then answers = {} end
  end

  -- What was heard lately; `by` is who made it, false for nobody in particular.
  local noises, next_noise = {}, 1
  function Brain.noise(x, y, by, reach)
    if type(x) ~= "number" or type(y) ~= "number" then return end
    for i = 1, #noises do
      local h = noises[i]
      if clock - h.at < 1 and abs(h.x - x) < 80 and abs(h.y - y) < 80 and (h.by and h.by.faction) == (by and by.faction) then return end
    end
    local h = noises[next_noise] or {}
    noises[next_noise] = h
    next_noise = next_noise % 16 + 1
    h.x, h.y, h.by, h.at, h.reach = x, y, by, clock, reach or huge
    -- Those who think seldom, with nobody about, prick up their ears.
    for j = 1, n_mine do
      local s = mine[j]
      if s.creature and not s.creature.foe and Field.live(s) then
        local b = Field.body(s)
        b.think_at = min(b.think_at or 0, clock + 0.25 * random())
      end
    end
  end
  local function hears(s, hearing)
    local best, at = nil, hearing
    for i = 1, #noises do
      local h = noises[i]
      if clock - h.at < 3 then
        local d = sqrt((h.x - s.x) ^ 2 + (h.y - s.y) ^ 2)
        if d < at and d < h.reach and d > 60 and (not h.by or Field.hostile(s, h.by)) then best, at = h, d end
      end
    end
    return best
  end
  local function smells(s, smell)
    local bx, by
    local at = smell
    local function try(x, y)
      local d = sqrt((x - s.x) ^ 2 + (y - s.y) ^ 2)
      if d < at then bx, by, at = x, y, d end
    end
    for _, d in ipairs(player.deco) do
      if type(d.name) == "string" and (d.name:find("_dead$") or d.name:find("^blood")) then try(d.x, d.y) end
    end
    for _, d in ipairs(QM.Decals.list()) do if d.name == "creature_ground" then try(d.x, d.y) end end
    return bx, by
  end

  -- Choosing a foe. ------------------------------------------------------------------------------------------------
  local function name_of(m, i)
    if tank[i] then return "vehicle" end
    if m.creature and Field.live(m) then return "creature", m.creature.kind end
    return m.health <= 10 and "downed" or "man"
  end
  -- brain.prey or brain.fears as a function. One that fails is said once and counts as 0 from then on.
  local function said_by(kind, key, s, m)
    local ok, n = pcall(kind.brain[key], s, m)
    if ok then return tonumber(n) or 0 end
    C.host.failed(kind.id .. ": brain." .. key .. " failed and counts as 0", n)
    kind.brain[key] = function() return 0 end
    return 0
  end
  -- How much it wants somebody.
  local function wants(s, kind, K, m, i)
    local prey = kind.brain.prey
    if type(prey) == "function" then return said_by(kind, "prey", s, m) end
    local what, id = name_of(m, i)
    return id and prey[id] or prey[what] or (what ~= "vehicle" or K.wrecks) and C.Keys.prey[what] or 0
  end
  local function radius_of(m) return m.creature and Field.live(m) and Field.kind(m).body.r or 0 end
  -- How many can stand round him. Those that like room are fewer: the others wait behind them or go for somebody else.
  local function room(m, K) return max(1, floor(pi * (radius_of(m) + K.circle + K.reach) / (K.circle + 0.25 * K.space))) end

  local top, top_i = {}, {}                -- the best scores of this look, and whose
  -- Everybody it could go for within limit, and within leash of ax, ay. Leaves the best in top_i. Gives back the nearest
  -- enemy, seen or not, how far he is, somebody it fears, and the number of the nearest enemy who lies wounded close by.
  local function look(s, c, b, kind, K, limit, ax, ay, leash)
    local brain = kind.brain
    local x, y, z, eyes = s.x, s.y, c.z, K.eyes
    local sight = brain.sight * (night and 0.5 or 1) * (z >= 60 and 1.5 or 1)
    local far = max(1500, sight)
    local far2, near_d, near_m = far * far, huge, nil
    local ask, ask_score, ask_tank = nil, 0, false
    local old, focus = c.foe, (b.keep_till or 0) > clock and 1.5 or 1.3
    local lead = c.lead and c.lead ~= s.id and get(c.lead)
    local lead_foe = lead and lead.creature and lead.creature.foe
    local scared, down
    local down_d = brain.finishes and kind.body.r + 60 or 0
    -- While nobody has changed who is whose enemy, one's own side is passed over at a glance.
    local own = C.hostile == Brain.by_side and not brain.fears and s.faction
    local by_rule = ruled("target", s)
    local eager = by_rule and huge or 2.4 * K.eager
    b.unsure = false
    for e = 1, eyes do top[e], top_i[e] = 0, 0 end
    for i = 1, n do
      local dx, dy = X[i] - x, Y[i] - y
      local d2 = dx * dx + dy * dy
      if d2 < far2 and side_of[i] ~= own then
        local m = live[i]
        -- Whoever is swallowed or under the ground is there for nobody, not even for the one that has him.
        if m ~= s and (m.dead or 0) == 0 and not (m.creatureLinks and C.Links.hidden(m)) then
          local d = sqrt(d2)
          if brain.fears then
            local from, sure
            if type(brain.fears) == "function" then from, sure = said_by(kind, "fears", s, m), true
            else
              local what, id = name_of(m, i)
              sure = id and brain.fears[id]
              from = sure or brain.fears[what]
            end
            -- By what he is only an enemy; by his id, or when a function says so, anybody.
            if from and d < from and (sure or Field.hostile(s, m)) then scared = m end
          end
          local hostile = (d < near_d or d <= sight) and Field.hostile(s, m)
          if hostile and d < near_d and m.health > 10 then near_d, near_m = d, m end
          if hostile and d < down_d and m.health <= 10 and not tank[i] and not (m.id == b.bad and b.bad_till > clock) then down, down_d = i, d end
          if hostile and eager / (150 + d) > top[eyes] and d <= sight and d <= limit and (not leash or (X[i] - ax) ^ 2 + (Y[i] - ay) ^ 2 <= leash * leash) then
            local score = wants(s, kind, K, m, i)
            if score > 0 then
              score = score / (150 + d)
              if m.id == b.bad and b.bad_till > clock then score = score * 0.5
              elseif m.id == old then score = score * focus end
              if m.id == lead_foe then score = score * 1.3 end
              if m.health < (m.maxHealth or 100) / 2 then score = score * 1.2 end
              -- A rule can make more of somebody than he is worth by himself, so it is asked about all of them.
              if (by_rule or score > top[eyes]) and not (m.creature and Field.live(m) and Field.kind(m).body.ignored) then
                local others, j = m.id == old and -1 or 0, first[i]
                while j > 0 do others, j = others + 1, after[j] end
                if others > 0 then score = score / (1 + others / room(m, K)) end
                if by_rule then
                  local said = asked("target", s, m, score)
                  if said ~= nil then score = tonumber(said) or 0 end
                end
                if score > top[eyes] and ((m.stealth or 0) <= 0 or brain.sees_hidden or d < 30) then
                  local seen = d < 50
                  if not seen then
                    local key = sight_key(s, z, m)
                    local till = answers[key]
                    if till then seen = till > 0 else seen = m.id == old and clock - (b.saw or -9) < 0.6 end
                    if (not till or abs(till) < clock) and score > ask_score then ask, ask_score, ask_tank = m, score, tank[i] end
                    if not till then b.unsure = true end
                  end
                  if seen then
                    local e = eyes
                    while e > 1 and score > top[e - 1] do top[e], top_i[e] = top[e - 1], top_i[e - 1] e = e - 1 end
                    top[e], top_i[e] = score, i
                  end
                end
              end
            end
          end
        end
      end
    end
    if ask then question(s, ask, sight_key(s, z, ask), ask_tank) end
    return near_m, near_d, scared, down
  end

  -- When a move is asked for. ----------------------------------------------------------------------------------------
  local function count_foes(s, reach)
    local k = 0
    for i = 1, n do
      local m = live[i]
      if (X[i] - s.x) ^ 2 + (Y[i] - s.y) ^ 2 < reach * reach and m.health > 10 and Field.hostile(s, m) then k = k + 1 end
    end
    return k
  end
  local function has_friend(s, reach)
    for i = 1, n do
      local m = live[i]
      if m ~= s and not tank[i] and (X[i] - s.x) ^ 2 + (Y[i] - s.y) ^ 2 < reach * reach and not Field.hostile(s, m) then return true end
    end
    return false
  end
  --- Whether the creature would use that move of its own now: everything its `use` names holds.
  function Brain.may(s, m, foe, gap)
    local c, b, kind = s.creature, Field.body(s), Field.kind(s)
    local use = m.use or {}
    if (c.cool[m.id] or 0) > 0 then return false end
    local to = use.range and use.range[2] or m.type == "slam" and 0.8 * m.radius or m.reach or kind.body.reach
    if not FREE[m.type] or use.range then
      if not foe or gap > to or use.range and gap < use.range[1] then return false end
    end
    if foe and (m.type == "feed" or m.type == "hide" and gap < 150 and not use.hurt and not use.health) then return false end
    do
      -- In the saddle nobody holds it.
      local held = c.zone == "held" and not c.rides
      if use.held ~= nil and use.held ~= held or held and not use.held then return false end
      if use.hurt and clock - (b.hurt_at or -9) > 3 then return false end
      if use.health then
        local share = s.health / s.maxHealth
        if share < use.health[1] or share > use.health[2] then return false end
      end
      if use.pressed and b.pressed < use.pressed then return false end
      if use.burning ~= nil and use.burning ~= (s.onFire == 1) then return false end
      if use.night ~= nil and use.night ~= night then return false end
      if use.fed and (c.fed or 0) < use.fed then return false end
      if use.foes and count_foes(s, to + kind.body.r) < use.foes then return false end
      if use.alone and has_friend(s, use.alone) then return false end
      if use.chance and random() >= use.chance then return false end
    end
    if m.when then
      local ok, yes = pcall(m.when, s, foe)
      if not ok then
        C.host.failed(c.kind .. ": `when` of " .. m.id .. " failed and is left out", yes)
        m.when = nil
      elseif not yes then return false end
    end
    return #rules == 0 or asked("move", s, m.id, foe) ~= false
  end
  local function ask(list, s, c, foe, gap)
    for i = 1, #list do
      local m = list[i]
      if Brain.may(s, m, foe, gap) then
        local x, y = s.x + 10 * cos(c.h), s.y + 10 * sin(c.h)
        if foe and not FREE[m.type] then x, y = foe.x, foe.y end
        if Moves.start(s, m.id, x, y, foe) then return true end
      end
    end
    return false
  end

  -- Where to. -----------------------------------------------------------------------------------------------------------
  -- Goes to x, y: pace is times its speed, exact: not moved out of houses.
  local function go(s, c, b, K, x, y, pace, exact)
    if not exact then x, y = clear(s, c, K, x, y) end
    b.hurry = pace or 1
    Field.goal(s, x, y)
    -- A mod that finds paths is asked about long ways.
    if #QM.AI.routes > 0 and (x - s.x) ^ 2 + (y - s.y) ^ 2 > 160000 then
      if not b.route_x or (b.route_x - x) ^ 2 + (b.route_y - y) ^ 2 > 14400 then
        b.route_x, b.route_y, b.route, b.leg = x, y, QM.AI.route(s, x, y), 1
      end
      local spot = b.route and b.route[b.leg]
      while spot and (spot[1] - s.x) ^ 2 + (spot[2] - s.y) ^ 2 < max(100, K.r * K.r) do
        b.leg = b.leg + 1
        spot = b.route[b.leg]
      end
      if spot then x, y = spot[1], spot[2] end
    else b.route_x = nil end
    b.wx, b.wy = way(s, c, b, K, x, y)
  end
  -- Whether it gets on round something, though no nearer to where it wants to be: a dozen corners at most.
  local function rounds(s, b)
    if not b.wx then return false end
    local d = sqrt((b.wx - s.x) ^ 2 + (b.wy - s.y) ^ 2)
    if b.wx ~= b.corner_x or b.wy ~= b.corner_y then
      b.corner_x, b.corner_y, b.corner_d, b.corners = b.wx, b.wy, d, (b.corners or 0) + 1
      return b.corners <= 12
    end
    if d >= b.corner_d - 8 then return false end
    b.corner_d = d
    return b.corners <= 12
  end
  local function stand(s, b, foe)
    b.wx, b.wy, b.facing = nil, nil, foe or false
    Field.goal(s, s.x, s.y)
  end
  -- Wanders within radius of a place, and goes back to it when it is further away.
  local function roam(s, c, b, kind, K, x, y, radius)
    local d = sqrt((s.x - x) ^ 2 + (s.y - y) ^ 2)
    if d > radius + 60 and not (b.px and d < 6 * K.r) then b.rx = nil return go(s, c, b, K, x, y) end
    if radius < 20 or kind.brain.stroll == 0 then
      -- Somebody stands there already: near enough.
      if d > 20 and radius < 20 and not (b.px and d < 6 * K.r) then return go(s, c, b, K, x, y, max(0.5, kind.brain.stroll)) end
      return stand(s, b)
    end
    if not b.rx or clock > b.roam_at then
      local a, far = random() * 2 * pi, radius * sqrt(random())
      b.rx, b.ry, b.roam_at = x + far * cos(a), y + far * sin(a), clock + 4 + 6 * random()
    end
    go(s, c, b, K, b.rx, b.ry, kind.brain.stroll)
  end

  -- Off the map without dying.
  local function leave(s)
    Field.after_frame(function()
      if not Field.live(s) then return end
      C.emit("left", s)
      Field.off(s)
    end)
  end
  local function flee(c, b, kind, x, y, seconds)
    b.flee_till, b.flee_x, b.flee_y = clock + (seconds or 3 + 3 * random()), x, y
    if kind.spawn.goes == "edge" then c.leaving = true end
    c.foe, b.rx = nil, nil
  end
  local function run(s, c, b, kind, K)
    b.mood = "afraid"
    local fast = kind.body.run or 1.5
    if c.leaving then
      local out = kind.body.r + 40
      if s.y < 5 - out or s.y > height - 5 + out or s.x < left - out or s.x > right + out then return leave(s) end
      local up, down, on = s.y, height - s.y, right - s.x
      if up <= down and up <= on then go(s, c, b, K, s.x, -2 * out, fast, true)
      elseif down <= on then go(s, c, b, K, s.x, height + 2 * out, fast, true)
      else go(s, c, b, K, right + 2 * out, s.y, fast, true) end
      return
    end
    local a = atan2(s.y - b.flee_y, s.x - b.flee_x)
    local x, y = s.x + 260 * cos(a), s.y + 260 * sin(a)
    -- Against the edge of the map it turns along it.
    if y < 10 or y > height - 10 then
      x, y = s.x + (x >= s.x and 260 or -260), s.y + (y < 10 and 60 or -60)
      if x < left + 20 then x = s.x + 260 elseif x > right - 20 then x = s.x - 260 end
    end
    go(s, c, b, K, x, y, fast)
  end

  -- A place at its foe that nobody nearer has taken, the one nearest to its own way there.
  local function close_in(s, c, b, kind, K, foe, fi, d, gap)
    -- From middle to middle, so that the gap a blow is measured by is half its reach.
    local want = max(0, d - gap) + 0.5 * K.reach
    local own = atan2(s.y - foe.y, s.x - foe.x)
    local a, flank = own, kind.brain.flank
    if d < want + 8 * K.r + 120 then
      local places = room(foe, K)
      local step, free = 2 * pi / places, false
      for k = 0, places - 1 do
        a = own + (k % 2 == 0 and k / 2 or -(k + 1) / 2) * step
        free = true
        local j = first[fi]
        while j > 0 and free do
          local o = mine[j]
          local ob = o ~= s and Field.body(o)
          if ob and ob.at_foe == foe.id and ob.at_d < d and abs((ob.at - a + pi) % (2 * pi) - pi) < 0.75 * step then free = false end
          j = after[j]
        end
        if free then break end
      end
      if not free then a, want = own, want + 2 * K.circle + 6 end
      b.at, b.at_d, b.at_foe = a, d, foe.id
      -- Round him, not through him.
      local round = (a - own + pi) % (2 * pi) - pi
      if abs(round) > 1 then a, want = own + (round > 0 and 1 or -1), want + K.r end
      go(s, c, b, K, foe.x + want * cos(a), foe.y + want * sin(a))
    else
      b.at_foe = nil
      local off = flank * min(400, 0.9 * d) * (s.id % 2 == 0 and 1 or -1)
      go(s, c, b, K, foe.x - off * sin(own), foe.y + off * cos(own))
    end
  end

  local function fight(s, c, b, kind, K, foe, fi, hiding)
    local brain = kind.brain
    local d, gap = sqrt((foe.x - s.x) ^ 2 + (foe.y - s.y) ^ 2), Moves.gap(s, foe)
    if foe.id ~= b.gap_of or gap < b.gap - 12 or gap <= K.reach then b.gap_of, b.gap, b.gap_at, b.corners = foe.id, gap, clock, 0
    elseif rounds(s, b) then b.gap_at = clock end
    b.mood = gap <= 2 * K.reach and "angry" or "alert"
    if hiding then
      if d > 250 and clock < (b.wait_till or huge) then
        b.wait_till = b.wait_till or clock + brain.patience
        return
      end
      Moves.stop(s, "done")
    end
    if c.move == nil and ask(K.moves, s, c, foe, gap) then return end
    if K.stays or b.hold or gap <= 0.6 * K.reach and brain.range == 0 or (b.mill or 0) > clock then return stand(s, b, foe) end
    -- No nearer for 4 seconds: it can't get at him.
    if brain.range == 0 and clock - b.gap_at > 4 then b.bad, b.bad_till, b.gap_at = foe.id, clock + 10, clock end
    if brain.range > 0 then
      -- A gun of its own may not reach as far as its kind's.
      local own = Field.own_gun(kind, c)
      local range = min(brain.range, own and own.range or huge)
      if d < 0.35 * range then
        local a = atan2(s.y - foe.y, s.x - foe.x)
        go(s, c, b, K, s.x + 120 * cos(a), s.y + 120 * sin(a))
        b.facing = foe
      elseif d <= range then stand(s, b, foe)
      else go(s, c, b, K, foe.x, foe.y) end
      return
    end
    -- In wait, until he is near, it is found out, or it is tired of it.
    if brain.patience > 0 and d > 250 and clock - (b.hurt_at or -9) > 3 then
      if not b.wait_till then b.wait_till = clock + brain.patience end
      if clock < b.wait_till then return stand(s, b, foe) end
    end
    close_in(s, c, b, kind, K, foe, fi, d, gap)
    b.facing = foe
  end

  -- Packs. ----------------------------------------------------------------------------------------------------------------
  local function band(list, pack, lead)
    if not lead then
      for _, s in ipairs(list) do
        local body = Field.kind(s).body
        if not body.rooted and (not lead or body.r > Field.kind(lead).body.r or body.r == Field.kind(lead).body.r and s.health > lead.health) then lead = s end
      end
    end
    local k = 0
    for _, s in ipairs(list) do
      local c = s.creature
      c.pack, c.lead = pack, lead and lead.id
      if s ~= lead then k = k + 1 c.place = k end
    end
    return lead
  end
  local function members(pack)
    local out = {}
    for _, s in ipairs(player.deployedTroops) do if s.creature and Field.live(s) and s.creature.pack == pack then out[#out + 1] = s end end
    return out
  end
  --- Makes a pack of these soldiers. leader: one of them; unset, the biggest that can walk.
  function C.pack(list, leader)
    if type(list) ~= "table" then C.host.call("pack", "the first value is a list of creatures, not %s", list) return nil end
    local all, leads = {}, nil
    for _, s in ipairs(list) do
      if C.host.creature("pack", s) then
        all[#all + 1] = s
        if s == leader then leads = s end
      end
    end
    if #all > 0 then return band(all, random(1, 1e9), leads) end
  end
  --- The leader of its pack, itself perhaps; nil without one.
  function C.leader(s)
    if not C.host.creature("leader", s) then return nil end
    local c = s.creature
    if not (c and c.lead) then return nil end
    for _, m in ipairs(player.deployedTroops) do if m.id == c.lead and m.dead == 0 then return m end end
  end
  local function leader_lost(pack)
    local all, was = members(pack), nil
    for _, s in ipairs(all) do was = was or s.creature.lead end
    local by_word = {}
    for _, s in ipairs(all) do
      local b, word = Field.body(s), Field.kind(s).brain.leaderless
      if word then
        s.creature.pack, s.creature.lead = nil, nil
        if word == "rage" then s.creature.rage = true
        else
          local a = random() * 2 * pi
          flee(s.creature, b, Field.kind(s), s.x + 50 * cos(a), s.y + 50 * sin(a), word == "scatter" and 3 or nil)
        end
      else
        by_word[#by_word + 1] = s
        b.mill = clock + 2
      end
    end
    local lead = #by_word > 0 and band(by_word, pack) or nil
    C.emit("leader_lost", all, was, lead)
  end
  -- Round the leader, turning with him, in rings.
  local function follow(s, c, b, kind, K, lead)
    local lc, r = lead.creature, Field.kind(lead).body.r
    if kind.brain.preset == "guardian" and b.enemy and (b.enemy.dead or 0) == 0 then
      local a = atan2(b.enemy.y - lead.y, b.enemy.x - lead.x)
      local d = r + K.circle + 25
      go(s, c, b, K, lead.x + d * cos(a), lead.y + d * sin(a))
      b.facing = b.enemy
      return
    end
    if kind.brain.aggression == 0 and kind.brain.roam > 0 then return roam(s, c, b, kind, K, lead.x, lead.y, min(kind.brain.roam, 250 / kind.brain.pack)) end
    local place, ring = (c.place or 1) - 1, 1
    while place >= 6 * ring do place, ring = place - 6 * ring, ring + 1 end
    local a = (lc and lc.h or 0) + pi / 6 + 2 * pi * place / (6 * ring)
    local d = r + K.circle + kind.brain.space + (ring - 1) * (2 * K.circle + kind.brain.space)
    local x, y = lead.x + d * cos(a), lead.y + d * sin(a)
    if (x - s.x) ^ 2 + (y - s.y) ^ 2 < (b.wx and 100 or 900) then return stand(s, b) end
    go(s, c, b, K, x, y)
  end

  -- What it does by itself. ---------------------------------------------------------------------------------------------------
  local function marches(s) return player.gameType == 1 and player.mnb2SubGame ~= 8 and Field.hostile(s, ALLIED) end
  -- The place it keeps to, and how far from there it goes for a foe; nil: none.
  local function post_of(s, c, kind, lead)
    local brain, p = kind.brain, c.post
    local own = brain.leash < 100000 and brain.leash or nil
    if p then
      local at = p.id and get(p.id)
      if p.id and not at then c.post = nil
      else return at and at.x or p.x, at and at.y or p.y, p.leash or own or max(250, brain.range), at end
    end
    if s.playerControlled == 1 then return c.home.x, c.home.y, own or max(250, brain.range) end
    if lead then return lead.x, lead.y, brain.preset == "guardian" and own or max(250 / brain.pack, brain.range) end
    if player.gameType == 0 and Field.hostile(s, ALLIED) then return c.home.x, c.home.y, own end
  end
  -- Without a foe.
  local function wish(s, c, b, kind, K, lead)
    local brain = kind.brain
    b.mood = "calm"
    if c.move == nil and ask(K.moves, s, c, nil, 0) then return end
    if K.stays or b.hold or brain.preset == "drone" then return stand(s, b) end
    if (b.mill or 0) > clock then return roam(s, c, b, kind, K, s.x, s.y, 60) end
    local x, y, leash, whose = post_of(s, c, kind, lead)
    if brain.aggression > 0 then
      -- Where it saw one last, where it was shot from, what it hears or smells.
      if b.last and b.hurt_at and clock - b.hurt_at < 1 and b.last.by and b.last.by.x then b.lx, b.ly, b.look_till = b.last.by.x, b.last.by.y, clock + 8 end
      local h = brain.hearing > 0 and hears(s, brain.hearing)
      if h then b.lx, b.ly, b.look_till = h.x, h.y, clock + 8 end
      if not b.lx and brain.smell > 0 and clock > (b.smell_at or 0) then
        b.smell_at = clock + 2
        b.lx, b.ly = smells(s, brain.smell)
        b.look_till = clock + 8
      end
      local fire = type(brain.prey) == "table" and (brain.prey.fire or 0) > 0
      if fire and not b.lx then
        local at = brain.sight
        for i = 1, n_blocks do
          local f = blocks[i]
          local fx, fy = (f.x0 + f.x1) / 2, (f.y0 + f.y1) / 2
          local d = f.what == "fire" and sqrt((fx - s.x) ^ 2 + (fy - s.y) ^ 2) or huge
          if d < at then at, b.lx, b.ly, b.look_till = d, fx, fy, clock + 8 end
        end
      end
      if b.lx then
        if clock > b.look_till or (b.lx - s.x) ^ 2 + (b.ly - s.y) ^ 2 < 2500 or leash and (b.lx - x) ^ 2 + (b.ly - y) ^ 2 > leash * leash then b.lx = nil
        else
          b.mood = "alert"
          return go(s, c, b, K, b.lx, b.ly)
        end
      end
    end
    if whose or c.post then return roam(s, c, b, kind, K, x, y, s.playerControlled == 1 and 0 or min(brain.roam, leash)) end
    if s.playerControlled == 1 then return roam(s, c, b, kind, K, x, y, 0) end
    if lead then return follow(s, c, b, kind, K, lead) end
    local home = c.home
    if player.mnb2SubGame == 8 and player.gameType == 1 then
      if abs((s.trenchHome or s.x) - s.x) > 60 and brain.aggression > 0 then return go(s, c, b, K, s.trenchHome, s.y) end
      return roam(s, c, b, kind, K, s.trenchHome or s.x, s.y, min(brain.roam, 100))
    end
    if brain.aggression >= 0.5 then
      if marches(s) then
        if abs(front - s.x) > brain.roam + 60 or not b.there and abs(front - s.x) > 80 then b.there = nil return go(s, c, b, K, front, home.y) end
        b.there = true
        return roam(s, c, b, kind, K, front, s.y, brain.roam)
      elseif not Field.hostile(s, ALLIED) then
        -- With the Allies: a little behind their line.
        local at = max(left + 20, front - 100)
        if abs(at - s.x) > 80 then return go(s, c, b, K, at, home.y) end
        return roam(s, c, b, kind, K, at, home.y, min(brain.roam, 80))
      end
    end
    roam(s, c, b, kind, K, home.x, home.y, brain.roam)
  end

  -- Orders. ----------------------------------------------------------------------------------------------------------------------
  -- Whoever else writes a target for it gives an order: a click, another mod, an officer. QuarterMaster's stand on its list.
  local function hear_orders(s, c, b, kind)
    local q = QM.AI.orders[s] and QM.AI.order(s)
    local o, goal, new = c.order, c.goal, nil
    b.hold = q and q.hold or false
    b.target = q and q.target or nil
    if q and q.move then
      local x, y = q.move.x, q.move.y
      if not o or o.x ~= x or o.y ~= y then new = { x = x, y = y, by = "ai", force = q.move.force } end
    else
      if o and o.by == "ai" then
        -- QuarterMaster takes a move off its list where it ends.
        c.order = nil
        if (o.x - s.x) ^ 2 + (o.y - s.y) ^ 2 < 400 then C.emit("arrived", s, o.x, o.y) end
        o = nil
      end
      if goal and not b.hold and (s.targetx ~= goal.targetx or s.targety ~= goal.targety) then
        new = { x = s.targetx, y = s.targety, by = "click" }
        if o and o.x == new.x and o.y == new.y then new = nil end
      end
    end
    if not goal then Field.goal(s, s.targetx, s.targety) end
    if not new then return end
    if kind.brain.obey == "no" or #rules > 0 and asked("order", s, new) == false then
      if new.by == "ai" then QM.AI.clear(s) end
      Field.goal(s, goal and goal.targetx or s.x, goal and goal.targety or s.y)
      return
    end
    c.order, b.nearest, b.nearest_at, b.route_x, c.asleep, c.stands, b.flee_till = new, huge, clock, nil, nil, nil, nil
    if c.move and c.move.phase ~= "act" then Moves.stop(s, "broken") end
  end
  local function obey(s, c, b, K)
    local o = c.order
    b.mood = "alert"
    local d = sqrt((o.x - s.x) ^ 2 + (o.y - s.y) ^ 2)
    if not b.nearest or d < b.nearest - 8 then b.nearest, b.nearest_at, b.corners = d, clock, 0
    elseif rounds(s, b) then b.nearest_at = clock end
    -- A plan of QuarterMaster's goes on to its next step only when it stands on the spot.
    local near = QM.AI.plan_of(s) and 10 or max(10, K.r)
    if d > near and clock - b.nearest_at < 4 and not K.stays then
      local x, y = clear(s, c, K, o.x, o.y)
      if (x - s.x) ^ 2 + (y - s.y) ^ 2 > near * near then return go(s, c, b, K, o.x, o.y) end
    end
    if o.by == "ai" and not QM.AI.plan_of(s) then QM.AI.clear(s) end
    c.order = nil
    c.home.x, c.home.y = s.x, s.y
    if s.playerControlled == 1 then c.post = { x = o.x, y = o.y } if d > near then c.post.x, c.post.y = s.x, s.y end end
    stand(s, b)
    C.emit("arrived", s, o.x, o.y)
  end
  --- Its post: x, y and how far from there it goes for a foe, or another soldier it stays with. x nil takes it off.
  function C.post(s, x, y, leash)
    if not C.host.creature("post", s) then return false end
    local other = type(x) == "table" and x.id and x
    if other then leash = y
    elseif x ~= nil and not C.host.place("post", x, y) then return false end
    if leash ~= nil and not C.host.number("post", "how far it goes from there", leash) then return false end
    s.creature.post = other and { id = other.id, leash = leash } or x and { x = x, y = y, leash = leash } or nil
    return true
  end
  --- What its body shows for so many seconds: "calm", "alert", "angry", "afraid" or "asleep".
  local MOODS = { calm = true, alert = true, angry = true, afraid = true, asleep = true }
  function C.mood(s, name, seconds)
    if not C.host.creature("mood", s) then return false end
    if name ~= nil and not MOODS[name] then return C.host.call("mood", 'the second value is "calm", "alert", "angry", "afraid" or "asleep", not %s', name) end
    if seconds ~= nil and not C.host.number("mood", "how long", seconds) then return false end
    local c = s.creature
    c.shows, c.shows_for = name, name and (seconds or 5) or nil
    return true
  end
  --- Whether an enemy who can see it looks its way: within 60 degrees of where he faces.
  function C.watched(s)
    if not C.host.creature("watched", s) then return false end
    local b = Field.body(s)
    if clock < (b.watched_till or 0) then return b.watched end
    b.watched, b.watched_till = false, clock + 0.3
    for i = 1, n do
      local m = live[i]
      if not tank[i] and m.dead == 0 and m.health > 10 and Field.hostile(s, m) then
        local dx, dy = s.x - m.x, s.y - m.y
        if dx * dx + dy * dy < 810000 and abs((atan2(dy, dx) - m.rotation - pi / 2 + pi) % (2 * pi) - pi) < pi / 3 and los2(m, s) then
          b.watched = true
          break
        end
      end
    end
    return b.watched
  end

  -- The thought. ---------------------------------------------------------------------------------------------------------------------
  local function wakes(s, c, b, kind)
    if b.hurt_at and clock - b.hurt_at < 1 or hears(s, kind.brain.hearing) then return true end
    local near = c.asleep
    for i = 1, n do
      if (X[i] - s.x) ^ 2 + (Y[i] - s.y) ^ 2 < near * near and live[i].health > 10 and Field.hostile(s, live[i]) then return true end
    end
    return false
  end
  -- Fire it fears close by: gives its middle.
  local function burns_near(s, kind)
    local hurt, fears = kind.body.hurt and kind.body.hurt.fire or 1, kind.brain.fears
    local from = type(fears) == "table" and fears.fire or hurt > 0 and (kind.brain.nerve < 100 or hurt > 1) and 50 or 0
    if from == 0 then return end
    for i = 1, n_blocks do
      local f = blocks[i]
      if f.what == "fire" then
        local x, y = (f.x0 + f.x1) / 2, (f.y0 + f.y1) / 2
        if (x - s.x) ^ 2 + (y - s.y) ^ 2 < ((f.x1 - f.x0) / 2 + kind.body.r + from) ^ 2 then return x, y end
      end
    end
  end

  function Brain.think(s, c)
    local kind, b = Field.kind(s), Field.body(s)
    local K, brain = learn(kind), kind.brain
    ALLIED.x, ALLIED.y = s.x, s.y
    if not c.home then c.home = { x = s.x, y = s.y } end
    if c.side ~= s.faction then
      -- On another side now: nothing holds that it was told or did there.
      if c.side then c.order, c.post, c.pack, c.lead, c.foe, c.foes, c.goal = nil, nil, nil, nil, nil, nil, nil end
      c.side = s.faction
    end
    if c.arrive then return end
    b.facing = false
    if b.hurt_id ~= (b.hurt_seen or 0) then b.hurt_seen, b.hurt_at = b.hurt_id, clock end
    hear_orders(s, c, b, kind)
    if c.stands then b.mood = "calm" return stand(s, b) end
    local foe, fi = get(c.foe)
    if not c.move and #K.reflex > 0 and ask(K.reflex, s, c, foe, foe and Moves.gap(s, foe) or huge) then return end
    if c.zone == "held" and not c.rides or c.zone == "inside" or c.zone == "down" then return end
    if c.asleep then
      if not wakes(s, c, b, kind) then b.mood = "asleep" return stand(s, b) end
      c.asleep = nil
    end
    -- In hiding, and while it stands fast, it goes on watching; any other move is seen through first.
    local held = c.move and not c.move.walks and (c.move.type or c.move.id)
    local hiding, braced = held == "hide", held == "brace"
    if held and not hiding and not braced then return end
    if #rules > 0 and asked("think", s, c) then return end
    if kind.on_think then
      local ok, done = pcall(kind.on_think, s, c)
      if not ok then C.host.failed(c.kind .. ": on_think failed and is left out", done) kind.on_think = nil
      elseif done then return end
    end
    -- Either of them can have ended it, or made a man or another creature of it.
    if s.creature ~= c or s.dead ~= 0 then return end
    if s.onFire == 1 and not braced and not (kind.body.hurt and kind.body.hurt.fire == 0) and brain.preset ~= "drone" then
      if not b.panic_at or clock > b.panic_at then
        b.panic_at, b.panic = clock + 0.7, random() * 2 * pi
      end
      b.mood = "afraid"
      return go(s, c, b, K, s.x + 150 * cos(b.panic), s.y + 150 * sin(b.panic), kind.body.run or 1.5)
    end

    -- The pack.
    local lead
    if c.lead and c.lead ~= s.id then
      lead = get(c.lead)
      if not lead or not lead.creature or lead.creature.pack ~= c.pack then leader_lost(c.pack) lead = c.lead ~= s.id and get(c.lead) or nil end
      if brain.pack == 0 then lead = nil end
    end

    if c.order and not braced and (brain.obey ~= "loose" or c.order.force) then return obey(s, c, b, K) end
    if brain.preset == "drone" and not b.target then b.mood = "calm" return stand(s, b) end

    -- Whom.
    local ax, ay, leash = post_of(s, c, kind, lead)
    local limit = brain.aggression >= 1 and huge or max(K.reach + kind.body.r + 10, brain.aggression * brain.sight)
    if c.rage or brain.aggression > 0 and b.hurt_at and clock - b.hurt_at < 3 then limit = huge end
    if c.order then limit, leash = 150, nil end
    if K.stays then limit = max(limit, K.reach + kind.body.r + 10) end
    local enemy, enemy_d, scared, down = look(s, c, b, kind, K, limit, ax, ay, leash)
    b.enemy = enemy
    if enemy_d > 1500 then b.think_at = clock + 0.9 + 0.2 * random() end

    -- Fear.
    if not c.rage and not K.stays and not c.order and not braced then
      if c.leaving or (b.flee_till or 0) > clock then return run(s, c, b, kind, K) end
      local x, y
      if scared then x, y = scared.x, scared.y
      elseif enemy and brain.flee_at > 0 and s.health <= brain.flee_at * s.maxHealth and enemy_d < brain.alarm then x, y = enemy.x, enemy.y
      else x, y = burns_near(s, kind) end
      if x then
        flee(c, b, kind, x, y)
        return run(s, c, b, kind, K)
      end
    end

    local best = top_i[1] > 0 and live[top_i[1]] or nil
    local bi = top_i[1]
    if b.target then
      local told, ti = get(b.target.id)
      if told and (told.health > 10 or brain.finishes) then best, bi = told, ti end
    end
    -- One who is down gets the rest while nobody standing is in reach; only without another foe it goes to him.
    if down and not (b.target and best) and not (best and Moves.gap(s, best) <= K.reach) and (not (best or c.order or b.unsure) or Moves.gap(s, live[down]) <= K.reach) then
      best, bi = live[down], down
    end
    if K.eyes > 1 then
      local foes = c.foes or {}
      c.foes = foes
      local k = 0
      while k < K.eyes and top_i[k + 1] > 0 do k = k + 1 end
      for e = 1, K.eyes do foes[e] = k > 0 and live[top_i[(e - 1) % k + 1]].id or nil end
      for e = 1, kind.facts.heads or 1 do
        local m = k > 0 and live[top_i[(e - 1) % k + 1]] or best
        C.Rig.aim(b.rig, e, m and m.x, m and m.y, m and 12)
      end
    else C.Rig.aim(b.rig, 1, best and best.x, best and best.y, best and 12) end

    if best then
      if best.id ~= c.foe then
        local had = c.foe
        c.foe, b.keep_till, b.wait_till = best.id, clock + brain.focus, nil
        if not had and best.health > 10 then C.emit("woke", s, best) end
      end
      b.fx, b.fy, b.saw = best.x, best.y, clock
      if braced then b.facing = best return end
      return fight(s, c, b, kind, K, best, bi, hiding)
    end
    -- Out of sight: to where it saw him last.
    if foe and clock - (b.saw or -99) < max(3, brain.focus) and brain.aggression > 0 and foe.health > 10 and Field.hostile(s, foe)
        and not (leash and (b.fx - ax) ^ 2 + (b.fy - ay) ^ 2 > leash * leash) and not K.stays and not b.hold and brain.range >= 0 then
      b.mood = "alert"
      if braced then return end
      return go(s, c, b, K, b.fx, b.fy)
    end
    c.foe, b.at_foe = nil, nil
    if held then return end
    if c.order then return obey(s, c, b, K) end
    wish(s, c, b, kind, K, lead)
  end

  -- Walking. ---------------------------------------------------------------------------------------------------------------------------
  function Brain.walk(s, c, dt)
    local kind, b = Field.kind(s), Field.body(s)
    local body = kind.body
    if c.arrive then c.spd = 0 return end
    -- Out of the others' way.
    if b.px and not c.leaving then
      s.x, s.y = max(5, s.x + b.px * dt), max(5, min(height - 5, s.y + b.py * dt))
    end
    -- A new order is looked at in the next frame, not at the next thought.
    local goal, m = c.goal, c.move
    if not goal or s.targetx ~= goal.targetx or s.targety ~= goal.targety then b.think_at = 0 end
    if m and not m.walks then
      local at = (m.phase == "face" or m.phase == "warn") and m or m.type == "brace" and b.facing
      if at and (at.x ~= s.x or at.y ~= s.y) and not body.rooted then
        c.h, b.w = C.Rig.turn(c.h, b.w, atan2(at.y - s.y, at.x - s.x), kind.facts.T, body.turn * (m.phase == "face" and 3 or 1), dt)
      end
      c.spd = 0
      return
    end
    local tx, ty = b.wx or s.x, b.wy or s.y
    local dx, dy = tx - s.x, ty - s.y
    local d = sqrt(dx * dx + dy * dy)
    if d > 4 and not body.rooted then
      c.h, b.w = C.Rig.turn(c.h, b.w, atan2(dy, dx), kind.facts.T, body.turn, dt)
      local ahead = max(0, (cos(c.h) * dx + sin(c.h) * dy) / d)
      local most = s.speed * (b.hurry or 1) * C.Body.pace(s) * (1 - kind.brain.slowed * b.pressed)
      c.spd = min(most, (c.spd or 0) + (body.quickens or 4 * s.speed) * dt)
      local step = min(d, c.spd * ahead * dt)
      if step > 0 then
        s.x, s.y, s.moving = s.x + cos(c.h) * step, s.y + sin(c.h) * step, 1
      end
      -- At a corner: on at once.
      if d < 12 and (tx ~= s.targetx or ty ~= s.targety) then b.think_at = 0 end
    else
      c.spd = 0
      local f = b.facing
      if f and (f.dead or 0) == 0 and not body.rooted and not C.Links.grips(s, f) then
        c.h, b.w = C.Rig.turn(c.h, b.w, atan2(f.y - s.y, f.x - s.x), kind.facts.T, body.turn, dt)
      end
    end
  end

  -- Bodies push each other out of the way, the lighter one more; from 24 pixels on men as well. Worked out every third
  -- frame for each, as a speed that holds until the next time.
  local function apart(s, c, b, kind, i, dt)
    b.px, b.py = nil, nil
    local body, r = kind.body, R[i]
    if r == 0 or c.stands or c.zone == "held" or c.zone == "inside" or c.zone == "below" then return end
    local x, y, z, px, py = X[i], Y[i], c.z, 0, 0
    -- In a fight half of it, also while it stands and strikes.
    local space = kind.brain.space * (c.foe and 0.5 or s.moving == 1 and 1 or 0)
    local reach = r + widest + space
    local limit = s.speed / 2
    for kx = floor((x - reach) / CELL), floor((x + reach) / CELL) do
      for ky = floor((y - reach) / CELL), floor((y + reach) / CELL) do
        local cell = cells[kx * 4096 + ky]
        if cell and cell.stamp == stamp then
          for k = 1, cell.n do
            local j = cell[k]
            local ro = R[j]
            if j ~= i and (ro > 0 or r >= 24) and not (s.creatureLinks and C.Links.tows(s, live[j])) then
              local dx, dy = x - X[j], y - Y[j]
              local d2, need, more = dx * dx + dy * dy, r + ro, side_of[j] == side_of[i] and space or 0
              if d2 < (need + more) ^ 2 then
                local o = live[j]
                local oc = ro > 0 and o.creature
                local d = sqrt(d2)
                if d < 0.01 then dx, dy, d = cos(s.id), sin(s.id), 1 end
                if oc then
                  if abs(oc.z - z) < 30 and oc.zone ~= "held" and oc.zone ~= "inside" then
                    local by = (oc.stands or Field.kind(o).body.rooted) and 1 or ro * ro / (r * r + ro * ro)
                    local push = d2 < need * need and (need - d) * by * 10 or (need + more - d) * by * 1.5
                    px, py = px + dx / d * push, py + dy / d * push
                  end
                elseif ro == 0 and not o.creature and d2 < 0.8 * r * r and z < 20 and o.pinned ~= 1 and (o.onRock or 0) == 0 then
                  local far = min(60 * 3 * dt, 0.9 * r - d)
                  if far > 0 then
                    o.x, o.y = max(5, o.x - dx / d * far), max(5, min(height - 5, o.y - dy / d * far))
                  end
                end
              end
            end
          end
        end
      end
    end
    if px ~= 0 or py ~= 0 then
      if body.rooted then return end
      local l = sqrt(px * px + py * py)
      if l > limit then px, py = px * limit / l, py * limit / l end
      b.px, b.py = px, py
    end
  end

  -- Coming. -------------------------------------------------------------------------------------------------------------------------------
  -- Out of the ground or the sky: the move for it, or by itself when that doesn't come about.
  local function arriving(s, c, dt)
    local a, body = c.arrive, Field.kind(s).body
    local floor = (body.flies == "low" or body.flies == "always") and body.height or 0
    if a.how == "ground" and c.z >= 0 or a.how == "sky" and c.z <= floor then c.arrive = nil return end
    a.t = a.t - dt
    if a.t > 0 or c.move then return end
    if not a.asked then
      a.asked = true
      if Moves.start(s, a.how == "ground" and "surface" or "dive", s.x, s.y) then return end
    end
    C.Body.put(s, a.how == "ground" and min(0, c.z + 40 * dt) or max(floor, c.z - 500 * dt))
  end
  function Brain.arrives(s, opts)
    if not Field.live(s) then return end
    local c, kind = s.creature, Field.kind(s)
    c.home, c.side = { x = s.x, y = s.y }, s.faction
    Field.goal(s, s.x, s.y)
    if kind.brain.obey == "no" then s.playerControlled, s.npc = 0, 1 end
    if player.gameType == 1 and player.mnb2SubGame == 8 and (s.trenchHome or 0) == 0 then
      s.trenchHome = max(1, floor(s.x / 2000 + 0.5)) * 2000
    end
    if opts.pack and type(opts.pack) == "number" then
      local all = members(opts.pack)
      local lead = all[1] and C.leader(all[1])
      all[#all + 1] = s
      band(all, opts.pack, lead)
    end
    Brain.comes(s, opts.arrive or kind.spawn.arrive, opts.near)
  end
  --- how: "walk", "ground", "sky", "asleep", or "stands": awake where it is, without a thought, until an order.
  function Brain.comes(s, how, near)
    local c = s.creature
    if how == "ground" then c.arrive = { how = how, t = 0 } C.Body.put(s, -20)
    elseif how == "sky" then c.arrive = { how = how, t = 1.5 } C.Body.put(s, 400)
    elseif how == "asleep" then c.asleep = near or Field.kind(s).spawn.near
    elseif how == "stands" then c.stands = true end
  end
  --- The mission is over: nothing of the last map is kept.
  function Brain.over(c) c.home, c.asleep, c.stands, c.arrive, c.leaving, c.rage = nil, nil, nil, nil, nil, nil end
  function Brain.band(list, opts)
    if opts.pack == nil or opts.pack == true then C.pack(list) end
  end

  local function some(list) if #list > 0 then return list[random(#list)] end end
  -- A spot for those that come with a wave. at_x, at_y: where the wave is.
  local function spot(kind, side, at_x, at_y)
    local where = kind.spawn.where
    if type(where) == "function" then
      local ok, x, y = pcall(where, kind, side)
      if ok and tonumber(x) and tonumber(y) then return tonumber(x), tonumber(y) end
      C.host.failed(kind.id .. ": spawn.where gives no place, so it comes from the front", ok and "it has to return x and y" or x)
      where = nil
    end
    local ahead = side == "allied" and -1 or 1
    local function near(list, name, x_of, y_of)
      local out = {}
      for _, e in ipairs(list) do
        local x, y = x_of and x_of(e) or e.x, y_of and y_of(e) or e.y
        if type(x) == "number" and (not name or tostring(e.name):find(name)) and (x - front) * ahead > 150 and (x - front) * ahead < 3000 and y > 10 and y < height - 10 then out[#out + 1] = { x, y } end
      end
      return some(out)
    end
    local found
    if where == "water" then
      found = near(player.groundType, "^water$", function(g) return g.x + (g.width or 0) / 2 end, function(g) return g.y + (g.length or 0) / 2 end)
    elseif where == "house" then found = near(player.buildings)
    elseif where == "trees" then found = near(player.forest)
    elseif where == "grave" then found = near(player.placeables, "^tomb") or near(player.deco, "^tomb")
    elseif where == "flank" then return front + ahead * random(150, 600), random(2) == 1 and 15 or height - 15
    elseif where == "rear" then return max(320, front - ahead * random(500, 900)), random(20, height - 20)
    elseif where == "edge" then return front + ahead * random(100, 900), random(2) == 1 and -40 or height + 40 end
    if found then return found[1], found[2] end
    if where or not at_x then return max(20, min(right, front + ahead * (side == "allied" and 200 or random(900, 1300)))), random(20, height - 20) end
    return at_x, at_y or random(20, height - 20)
  end
  -- The creatures of the packs that come by themselves. wave nil: with the mission.
  local function come(wave)
    look_at_map()
    local left_over, troops = 30, player.deployedTroops
    for _, kind in pairs(C.kinds) do
      local w, modes = kind.spawn, kind.spawn.modes
      -- A form of a creature comes from the creature, not by itself.
      local here = w.waves and not kind.id:find("/", 1, true) and (not wave or wave >= w.waves[1] and wave <= w.waves[2]) and random() < w.chance
      if here and modes then
        here = false
        for _, name in ipairs(modes) do here = here or name == mode end
      end
      local count = here and min(left_over, random(w.count[1], max(w.count[1], w.count[2]))) or 0
      if count > 0 then
        local side = w.side or "axis"
        local last = troops[#troops]
        local x, y
        if wave then x, y = spot(kind, side, last and last.faction == side and last.x)
        elseif w.where then x, y = spot(kind, side)
        else x, y = side == "allied" and spot(kind, side) or random(2000, max(2001, right - 1200)), random(40, height - 40) end
        left_over = left_over - count
        C.spawn(kind.id, x, y, { side = side, n = count, pack = w.pack and true or false })
      end
    end
  end

  -- Every frame, before the creatures think. ------------------------------------------------------------------------------------------------
  local map_at, last = -1, 0
  function Brain.grid()
    Field, Moves = Field or C.Field, Moves or C.Moves
    clock = Field.clock
    local dt = max(0, min(0.7, clock - last))
    last = clock
    if of ~= player.deployedTroops then
      map_at, n_houses, q_head, q_tail, waiting, answers = -1, -1, 1, 0, {}, {}
      for i = #noises, 1, -1 do noises[i] = nil end
      next_noise = 1
    end
    index()
    if clock >= map_at then map_at = clock + 0.5 look_at_map() end
    answer()
    for j = 1, n_mine do
      local s = mine[j]
      local c = s.creature
      local _, i = get(c.foe)
      after[j] = 0
      if i then after[j], first[i] = first[i], j end
      if c.arrive then arriving(s, c, dt) end
      if (j + stamp) % 3 == 0 then
        local kind, b = Field.kind(s), Field.body(s)
        local _, at = get(s.id)
        apart(s, c, b, kind, at, dt)
        if c.shows then
          c.shows_for = c.shows_for - 3 * dt
          b.mood = c.shows
          if c.shows_for <= 0 then c.shows, c.shows_for = nil, nil end
        end
      end
    end
  end

  function Brain.install()
    Field, Moves = C.Field, C.Moves
    local E = QM.Events
    E.on("soldier_fired", function(by) if type(by) == "table" and by.x then Brain.noise(by.x, by.y, by) end end, C.MOD)
    E.on("wave_start", come, C.MOD)
    E.on("battle_start", function()
      local m = QM.Mode.name()
      -- Modes without waves: once for each mission, not again when it is resumed.
      if (m == "campaign" or m == "mazocore") and not player.creaturesCame then
        player.creaturesCame = true
        come()
      end
    end, C.MOD)
    E.on("battle_end", function() if player.ui_gameStarted ~= 1 then player.creaturesCame = nil end end, C.MOD)
    local explode = createExplosion
    function _G.createExplosion(tag, x, y, ...)
      Brain.noise(x, y, false)
      return explode(tag, x, y, ...)
    end
    local noise = QM.AI.noise
    function QM.AI.noise(x, y, side, reach)
      Brain.noise(x, y, side ~= "none" and { faction = side, x = x, y = y } or false, reach)
      return noise(x, y, side, reach)
    end
    -- Mazocore moves the world; what only this file remembers moves with it.
    local Origin = require("includes/worldOrigin")
    local shift = Origin.shift
    function Origin.shift(p, delta, ...)
      local moved, by = shift(p, delta, ...)
      if moved and p == player then
        for _, b in pairs(Field.bodies) do
          for _, key in ipairs({ "wx", "rx", "lx", "fx", "flee_x", "route_x" }) do if b[key] then b[key] = b[key] - by end end
          for _, q in ipairs(b.route or {}) do q[1] = q[1] - by end
        end
        for _, h in ipairs(noises) do h.x = h.x - by end
        map_at, n_houses, answers = -1, -1, {}
      end
      return moved, by
    end
  end
end
