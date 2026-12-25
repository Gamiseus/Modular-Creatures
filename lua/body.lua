-- The body in the rules: its shape and height, its wounds, the ground under it, and what keeps men and vehicles
-- sane beside a body that is big or can't be seen.
return function(C)
  local Body = {}
  C.Body = Body
  local sqrt, max, min, ceil, sin, cos, pi = math.sqrt, math.max, math.min, math.ceil, math.sin, math.cos, math.pi
  local random = love.math.random
  local HUGE, FAR, NONE = math.huge, 1e6, {}
  local FALL = 100 / 0.6      -- pixels a second
  local Field
  local lg = love.graphics

  -- Shape. ---------------------------------------------------------------------------------------------
  local STEP = 16             -- pixels between the points of a trail

  local function heading(s) return s.creature.h or (s.rotation or 0) + pi / 2 end
  local function on_line(x0, y0, x1, y1, x, y)
    local dx, dy = x1 - x0, y1 - y0
    local l = dx * dx + dy * dy
    local k = l > 0 and max(0, min(1, ((x - x0) * dx + (y - y0) * dy) / l)) or 0
    return x0 + dx * k, y0 + dy * k
  end

  -- The point of the body's middle line nearest to x, y. Of a trail only what is above the ground counts.
  local function middle(s, x, y)
    local c, body = s.creature, Field.kind(s).body
    if body.chain and c.trail then
      local bx, by, best = s.x, s.y, HUGE
      local lx, ly, up = s.x, s.y, c.z >= -5
      if up then best = (x - lx) ^ 2 + (y - ly) ^ 2 end
      for i = 1, #c.trail do
        local p = c.trail[i]
        local shown = p.z >= -5
        if shown then
          local px, py = p.x, p.y
          if up then px, py = on_line(lx, ly, px, py, x, y) end
          local d = (x - px) ^ 2 + (y - py) ^ 2
          if d < best then bx, by, best = px, py, d end
        end
        lx, ly, up = p.x, p.y, shown
      end
      return bx, by
    end
    local half = body.length / 2 - body.r
    if half <= 0 then return s.x, s.y end
    local h = heading(s)
    local dx, dy = cos(h) * half, sin(h) * half
    return on_line(s.x - dx, s.y - dy, s.x + dx, s.y + dy, x, y)
  end

  --- The point of the body nearest to x, y, and how far away it is, 0 inside. A man is a point.
  function Body.edge(s, x, y)
    if not Field.live(s) then return s.x, s.y, sqrt((x - s.x) ^ 2 + (y - s.y) ^ 2) end
    if Field.kind(s).bodies and C.Hosts.edge then return C.Hosts.edge(s, x, y) end
    local px, py = middle(s, x, y)
    local r, dx, dy = Field.kind(s).body.r, x - px, y - py
    local d = sqrt(dx * dx + dy * dy)
    if d <= r then return x, y, 0 end
    return px + dx * r / d, py + dy * r / d, d - r
  end
  function C.edge(s, x, y)
    if type(s) ~= "table" or not s.x then C.host.call("edge", "the first value is a soldier, not %s", s) return nil end
    if Field and C.host.place("edge", x, y) then return Body.edge(s, x, y) end
  end

  -- Heights. -------------------------------------------------------------------------------------------
  -- Some of a trail is still, or already, above the ground.
  local function shows(s, c)
    if Field.kind(s).body.chain then
      for _, p in ipairs(c.trail or NONE) do if p.z >= -5 then return true end end
    end
    return false
  end
  local function hidden(s, c) return c.zone == "inside" or c.zone == "down" or c.zone == "below" and not shows(s, c) end

  --- "ground", "low", "leap", "air", "below", "held", "inside" or "down".
  function Body.zone(s)
    local c = s.creature
    return c.zone == "ground" and c.z > 8 and "leap" or c.zone
  end
  --- Whether a man's blade reaches it.
  function Body.touchable(s)
    local zone = Body.zone(s)
    return zone == "ground" or zone == "low" or zone == "held"
  end
  --- Puts it at a height. zone: only for "below", "held", "inside" and "down"; the others follow from z.
  function Body.put(s, z, zone)
    local c = s.creature
    c.z = z
    c.zone = zone or z < -5 and "below" or z >= 60 and "air" or z > 8 and Field.kind(s).body.flies == "low" and "low" or "ground"
  end

  -- Hiding is a buff of the game's: enemies overlook who has it. One that somebody else gave it isn't touched.
  local function cloak(s, on)
    local own, others = nil, 0
    for i, b in ipairs(s.buff) do
      if b.creature then own = i else others = others + (b.stealth or 0) end
    end
    if on == (own ~= nil) then return end
    if on then
      buffer(s, "stealth")
      local b = s.buff[#s.buff]
      b.buffTimer, b.creature = 999, true
    else table.remove(s.buff, own) end
    s.stealth = others + (on and 100 or 0)
  end
  local function hides(c) return c.hidden == true or c.zone == "below" end
  --- Nobody notices it until it is called again without on.
  function Body.hide(s, on)
    s.creature.hidden = on and true or nil
    cloak(s, hides(s.creature))
  end

  -- What the game is told of the size, at dressing and whenever it changes.
  function Body.sized(s, c)
    local body = C.kinds[c.kind].body
    -- Also called for a save that is read before the battle's bodies are there.
    local b = C.Field.bodies[s]
    QM.Bodies.set(s, {
      hit_chance = (body.hit or body.rooted and 1.5 or max(0.5, min(2, sqrt(body.r / 10)))) * (c.zone == "air" and 0.7 or 1),
      cover_scale = b and b.swims and 1.5 or body.cover or body.length > 80 and 0 or max(0, min(1, 1.5 - body.r / 20)),
      radius = body.r,
      click = body.click or max(25, min(400, 2 * body.r)),
      ring = body.ring or max(1, min(10, body.r / 14)),
    }, C.MOD)
  end

  -- What the game measures. ------------------------------------------------------------------------------
  local asking                -- "mine" or "fire" while the game looks who is near one; else it is a blast
  local function during(name, game, ...)
    asking = name
    local ok, err = pcall(game, ...)
    asking = nil
    if not ok then error(err, 0) end
  end

  local function shape(s, x, y)
    local c = s.creature
    if not (c and Field.live(s)) then return nil end
    local zone, body = Body.zone(s), Field.kind(s).body
    if zone == "inside" or zone == "below" and not shows(s, c) then return false end
    if asking then
      if c.z > 8 and zone ~= "low" then return false end
      if asking == "mine" and (zone == "low" or (body.bulk or body.r < 7 and "light") == "light") then return false end
      return Body.edge(s, x, y)
    end
    local px, py, d = Body.edge(s, x, y)
    -- The game's numbers are from a man's middle: a body as wide as a man is measured as he is.
    if not Field.kind(s).bodies then
      local mx, my = middle(s, x, y)
      d = max(0, sqrt((x - mx) ^ 2 + (y - my) ^ 2) - max(0, body.r - 10))
    end
    local up = c.z > 8 and zone ~= "low" and c.z or 0
    return px, py, sqrt(d * d + up * up)
  end

  -- Wounds. --------------------------------------------------------------------------------------------
  local KIND = { vehicle_gun = "shot", backblast = "blast" }

  --- "front", "flank" or "rear": where a wound comes from, or anything else with x and y.
  function Body.side(s, source)
    local from = source.explosion or source.by or source
    local kind = Field.kind(s)
    if not from.x or kind.body.rooted or kind.facing == "none" or Field.body(s).rig.kind.look.facing == "none" then return "flank" end
    local a = math.abs((math.atan2(from.y - s.y, from.x - s.x) - heading(s) + pi) % (2 * pi) - pi)
    return a <= math.rad(50) and "front" or a >= math.rad(130) and "rear" or "flank"
  end
  function C.side_of(s, thing)
    if not C.host.creature("side_of", s) then return nil end
    if type(thing) ~= "table" then C.host.call("side_of", "the second value is a wound or something with x and y, not %s", thing) return nil end
    return Body.side(s, thing)
  end

  --- Armour on top of its own, in percent, on one side or all round, until the next call.
  function Body.plate(s, percent, side)
    local b = Field.body(s)
    b.plate, b.plate_side = percent, side
  end

  -- Parts with health of their own. creature.parts holds what is left of those that were hit; 0 is gone.
  local function legs(s, c, kind)
    local k = 1
    for _, p in ipairs(kind.body.parts or NONE) do
      if p.speed and c.parts and c.parts[p.id] == 0 then k = k * p.speed end
    end
    Field.body(s).legs = k
  end
  local function has(p, name)
    if p.id == name then return true end
    for _, at in ipairs(p.at) do if at == name then return true end end
    return false
  end
  --- Whether a limb or part is lost.
  function Body.gone(s, name)
    local c = s.creature
    if not (name and c.parts) then return false end
    for _, p in ipairs(Field.kind(s).body.parts or NONE) do
      if c.parts[p.id] == 0 and has(p, name) then return true end
    end
    return false
  end
  --- Whether a lost part took this move with it.
  function Body.forbids(s, id)
    local c = s.creature
    for _, p in ipairs(c.parts and Field.kind(s).body.parts or NONE) do
      if c.parts[p.id] == 0 then
        for _, move in ipairs(p.moves or NONE) do if move == id then return true end end
      end
    end
    return false
  end
  -- One wound meets one part: the first that stands and lies on that side. What is left for the body.
  local function part_of(s, c, kind, amount, side)
    for _, p in ipairs(kind.body.parts or NONE) do
      local left = c.parts and c.parts[p.id] or p.health
      if left > 0 and (not p.side or p.side == side) then
        c.parts = c.parts or {}
        local taken = amount * p.share / 100
        c.parts[p.id] = max(0, left - taken)
        if taken >= left then
          if p.regrow then
            c.regrow = c.regrow or {}
            c.regrow[p.id] = p.regrow
          end
          legs(s, c, kind)
          if c.move and (has(p, c.move.with) or Body.forbids(s, c.move.id)) then C.Moves.stop(s, "broken") end
          Field.after_frame(function() C.emit("part_lost", s, p.id) end)
          if p.vital then
            local stands = false
            for _, q in ipairs(kind.body.parts) do stands = stands or q.vital and c.parts[q.id] ~= 0 end
            if not stands then return s.health + 1 end
          end
        end
        return amount - taken
      end
    end
    return amount
  end

  --- What the body takes of a wound.
  function Body.wound(s, amount, source)
    if amount <= 0 then return 0 end         -- somebody before this one let nothing of it through
    local c, kind, b = s.creature, Field.kind(s), Field.body(s)
    local body, what, blast = kind.body, KIND[source.kind] or source.kind, source.explosion
    local zone = c.zone
    if zone == "down" then
      return (what == "blast" or what == "mine" or what == "fire") and max(amount, s.health + 1) or 0
    end
    if (zone == "inside" or zone == "below" and not shows(s, c)) and not source.deep then return 0 end
    if not c.shield and body.shield then c.shield = body.shield[1] end
    -- What kills a man whatever his health comes as twice that. If it is less than such a wound takes, somebody before this
    -- one let only that much through.
    if source.lethal then
      if what == "shot" then amount = min(amount, 120)
      else
        if s.maxHealth < body.frail and not kind.bodies and (c.shield or 0) <= 0 then
          b.last = { by = source.by, weapon = source.weapon, kind = source.kind, dx = 0, dy = 0, power = 5, amount = amount }
          return amount
        end
        amount = min(amount, max(150, 1.5 * (blast and blast.atDamage or 0)))
      end
    end
    if kind.bodies and C.Hosts.reached then amount = C.Hosts.reached(s, amount, source) end
    local side = Body.side(s, source)
    -- Neither flames on it, nor gas, nor a fall ask for armour.
    if not source.burning and what ~= "gas" and what ~= "fall" then
      local armour = body.armour[side] + ((not b.plate_side or b.plate_side == side) and b.plate or 0)
      amount = amount * (1 - min(95, armour) / 100)
    end
    local by = type(source.by) == "table" and source.by or blast and type(blast.dad) == "table" and blast.dad or nil
    amount = amount * (body.hurt[what] or 1) * (by and body.hurt.side[by.faction] or 1)
    if (c.shield or 0) > 0 and what ~= "gas" then
      local taken = min(c.shield, amount)
      c.shield, amount = c.shield - taken, amount - taken
    end
    if amount > 0 then amount = part_of(s, c, kind, amount, side) end
    if kind.on_hurt then
      local ok, left = pcall(kind.on_hurt, s, amount, source)
      if not ok then C.host.failed(c.kind .. ": on_hurt failed and is left out", left) kind.on_hurt = nil
      elseif type(left) == "number" then amount = left end
    end
    b.quiet = 0
    if amount <= 0 then return 0 end
    local from, dx, dy = blast or by, 0, 0
    if from and from.x then
      local d = max(1, sqrt((s.x - from.x) ^ 2 + (s.y - from.y) ^ 2))
      dx, dy = (s.x - from.x) / d, (s.y - from.y) / d
    end
    b.hurt_id = b.hurt_id + 1
    b.last = { by = by, weapon = source.weapon, kind = source.kind, dx = dx, dy = dy, power = 5 * amount / s.maxHealth, amount = amount, side = side }
    if amount > 0.15 * s.maxHealth then b.stagger = max(b.stagger or 0, 0.4) end
    if what == "blast" then b.pressed = min(1, b.pressed + 0.25) end
    Field.after_frame(function() C.emit("hurt", s, amount, source, side) end)
    return amount
  end

  local function lie_down(s, c)
    Body.put(s, 0, "down")
    s.health, s.onFire, c.burn, c.fall, c.downed = 10, 0, nil, nil, true
  end
  local function get_up(s, c)
    s.health, c.downed = max(s.health, 0.2 * s.maxHealth), nil
    Body.put(s, 0)
  end
  --- At 10 health or less: true when it lies wounded instead of dying.
  function Body.lies(s, c)
    if s.health <= 0 then return false end
    if c.zone == "down" then return true end
    if not Field.kind(s).body.downed then return false end
    C.Moves.stop(s, "broken")
    lie_down(s, c)
    return true
  end
  --- This one lies wounded, whatever its kind does: out of any grip or saddle, until it has more than 10 health again.
  function C.down(s)
    if not C.host.creature("down", s) then return false end
    local c = s.creature
    if c.downed then return true end
    C.Links.free(s, "down", { lead = true, tow = true })
    C.Moves.stop(s, "broken", true)
    c.rises = nil
    Field.body(s).before_down = s.health
    lie_down(s, c)
    return true
  end
  --- One that lies wounded gets up. health: what it has then; unset, a fifth. False when it doesn't lie there.
  function C.up(s, health)
    if not C.host.creature("up", s) or health ~= nil and not C.host.number("up", "the health", health) then return false end
    local c = s.creature
    if not c.downed then return false end
    health = max(11, min(s.maxHealth, health or 0.2 * s.maxHealth))
    C.Moves.stop(s, "broken", true)
    c.downed = nil
    -- One that can't do it is simply up.
    if not C.Moves.start(s, "revive", s.x, s.y, nil, { health = health }) then
      s.health = health
      get_up(s, c)
    end
    return true
  end

  -- Fire. ------------------------------------------------------------------------------------------------
  local function out(s, c) s.onFire, c.burn = 0, nil end
  local function burning(s, c, b, kind, dt)
    if (s.onFire or 0) <= 0 then c.burn = nil return end
    if b.wet or c.zone == "below" or c.zone == "inside" then return out(s, c) end
    if not c.burn then
      if kind.body.burns <= 0 or c.z > 8 and c.zone ~= "low" then return out(s, c) end
      c.burn = kind.body.burns
      Field.after_frame(function() C.emit("burning", s) end)
    end
    local before = ceil(c.burn)
    c.burn = max(0, c.burn - dt)
    if ceil(c.burn) < before then
      QM.Damage.deal(s, max(8, 0.015 * s.maxHealth), { kind = "fire", by = b.lit, burning = true })
      if c.burn == 0 then out(s, c) end
    end
  end

  -- The ground. ------------------------------------------------------------------------------------------
  local function on(g, x, y)
    local r = g.radius or 0
    if r ~= 0 then return (g.x - x) ^ 2 + (g.y - y) ^ 2 < r * r end
    return (g.width or 0) ~= 0 and x > g.x and x < g.x + g.width and y > g.y and y < g.y + g.length
  end

  --- What the ground does to it, asked four times a second. t: seconds since the last time.
  function Body.terrain(s, c, t)
    local b, body = Field.body(s), Field.kind(s).body
    local pace, wet, wire = 1, false, nil
    if c.zone == "ground" and c.z <= 8 then
      for _, g in ipairs(player.groundType) do
        local name = g.name
        if (name == "water" or name == "wire" or name == "entanglement") and on(g, s.x, s.y) then
          if name == "water" then wet = true else wire = name end
        end
      end
      if slowedDown(s) and not (wet and body.water == "swim") then pace = 0.5 end
      if wire and body.wire ~= "ignore" then
        pace, b.wire = 0.5, (b.wire or 0) + t
        if b.wire >= 0.5 then
          b.wire = 0
          if (body.wire or body.r >= 24 and "tears") == "tears" then
            if wire == "wire" then destroyClosestWire(s) else destroyClosestEntanglement(s) end
          else
            QM.Damage.deal(s, wire == "wire" and random(0, 5) or 0, { kind = "wire" })
          end
        end
      end
    end
    b.pace, b.wet = pace, wet
    local swims = wet and body.water == "swim" or nil
    if swims ~= b.swims then b.swims = swims Body.sized(s, c) end
  end
  --- What the ground, its legs and its buffs make of its speed: 1 is all of it.
  function Body.pace(s)
    local b = Field.body(s)
    if Field.kind(s).body.rooted then return 0 end
    if not b.legs then legs(s, s.creature, Field.kind(s)) end
    return (b.pace or 1) * b.legs * max(0, 1 + (s.moveBonus or 0) / 100)
  end

  local function breaks(s, c, b, body, t)
    if c.z > 8 or not b.vx or b.vx * b.vx + b.vy * b.vy < 25 then return end
    if body.trees == "push" then
      for _, tree in ipairs(player.forest) do
        if (tree.x - s.x) ^ 2 + (tree.y - s.y) ^ 2 < body.r * body.r then
          local kept = player.buildings
          player.buildings = NONE
          local ok, err = pcall(destruction, s.x, s.y, body.r)
          player.buildings = kept
          if not ok then error(err, 0) end
          break
        end
      end
    end
    b.smash = max(0, (b.smash or 0) - t)
    if body.houses == "smash" and b.smash == 0 then
      for _, place in ipairs(player.buildings) do
        local f = (place.x - s.x) ^ 2 + (place.y - s.y) ^ 2 < 600 ^ 2 and place.name ~= "camNet" and QM.Map.footprint(place, "buildings")
        if f and s.x > f[1] - body.r and s.x < f[3] + body.r and s.y > f[2] - body.r and s.y < f[4] + body.r then
          b.smash, b.stagger = 1, max(b.stagger or 0, 0.3)
          return destruction(place.x, place.y, max(body.r, 10), 1)
        end
      end
    end
  end

  -- Vehicles. -----------------------------------------------------------------------------------------------
  local TRACKED = {}
  for tag in ("panzer4 flakPanzer tiger panther churchill stug m10 sherman stuart priest wespe halfTrack sdkfz r35 m5"):gmatch("%w+") do TRACKED[tag] = true end
  local sizes = {}
  local function size(v)
    -- a variant of QuarterMaster's has pictures of its own, and its tag's for those it lacks
    local art = tostring(v.qmArt or v.tag)
    local e = sizes[art]
    if not e then
      local picture = rawget(_G, art .. "Body") or rawget(_G, tostring(v.tag) .. "Body")
      e = picture and { picture:getWidth() * 0.42, picture:getHeight() * 0.46 } or { 25, 45 }
      sizes[art] = e
    end
    return e[1], e[2]
  end
  -- x, y as the vehicle sees it: across and ahead.
  local function seen_from(v, x, y)
    local a, dx, dy = v.rotation or 0, x - v.x, y - v.y
    local co, si = cos(a), sin(a)
    return dx * co + dy * si, dy * co - dx * si, co, si
  end
  --- The point of a vehicle's hull nearest to x, y, and how far away it is.
  function Body.hull(v, x, y)
    local w, l = size(v)
    local across, ahead, co, si = seen_from(v, x, y)
    local a, h = max(-w, min(w, across)), max(-l, min(l, ahead))
    return v.x + a * co - h * si, v.y + a * si + h * co, sqrt((across - a) ^ 2 + (ahead - h) ^ 2)
  end

  local function vehicles(s, c, b, kind)
    local list, body = player.deployedVehicles, kind.body
    if #list == 0 or not body.solid or body.rooted or kind.bodies or c.zone ~= "ground" and c.zone ~= "low" or c.z > 40
      or Body.zone(s) == "leap" then return end
    for i = 1, #list do
      local v = list[i]
      if v.hidden ~= 1 and not C.Links.tows(s, v) and (v.x - s.x) ^ 2 + (v.y - s.y) ^ 2 < (300 + body.r) ^ 2 then
        local rolls = TRACKED[v.tag] and v.dead == 0 and (v.currentSpeed or 0) > 1 and body.r < 10 and c.zone == "ground" and Field.hostile(s, v)
        if rolls then
          if (v.x - s.x) ^ 2 + (v.y - s.y) ^ 2 < 625 and Field.clock >= (b.crushed or 0) then
            b.crushed = Field.clock + 1
            QM.Damage.deal(s, 100, { kind = "crush", by = v })
          end
        elseif body.r >= 7 then
          local w, l = size(v)
          local across, ahead, co, si = seen_from(v, s.x, s.y)
          local a, h = max(-w, min(w, across)), max(-l, min(l, ahead))
          local dx, dy = across - a, ahead - h
          local d = sqrt(dx * dx + dy * dy)
          if d < body.r then
            if d > 0 then across, ahead = a + dx * body.r / d, h + dy * body.r / d
            elseif w - math.abs(across) < l - math.abs(ahead) then across = (across < 0 and -1 or 1) * (w + body.r)
            else ahead = (ahead < 0 and -1 or 1) * (l + body.r) end
            s.x, s.y = v.x + across * co - ahead * si, v.y + across * si + ahead * co
          end
        end
      end
    end
  end
  -- An enemy vehicle doesn't drive on into a big body: it stops and fights.
  local function stops(s, body)
    for _, v in ipairs(player.deployedVehicles) do
      if v.dead == 0 and (v.currentSpeed or 0) > 0 and Field.hostile(s, v) then
        local w, l = size(v)
        local across, ahead = seen_from(v, s.x, s.y)
        if ahead > 0 and ahead - l - body.r < 70 and math.abs(across) < w + body.r then v.temporaryStop, v.currentSpeed = 1, 0 end
      end
    end
  end

  -- Once a second one enemy with an anti-tank weapon in his hands may use it on a body like a tank's.
  local function armed(m)
    return (m.faust or 0) > 0 or (m.improvedFaust or 0) > 0 or (m.shrek or 0) > 0 and (m.shrekShot or 0) > 0 or (m.bazooka or 0) > 0 and (m.zookTimer or 0) <= 0
  end
  local function at_men(s, b)
    if Field.clock < (b.fired_at or 0) then return end
    local best, near = nil, 1000
    for _, m in ipairs(player.deployedTroops) do
      if m.dead == 0 and m.health > 10 and m.playerControlled ~= 1 and m.pinned == 0 and m.onFire == 0 and m.confused <= 0 and armed(m)
        and not m.state:find("^bazooka") and Field.hostile(s, m) then
        local d = sqrt((m.x - s.x) ^ 2 + (m.y - s.y) ^ 2)
        if d >= 250 and d < near and los3(m, s) then best, near = m, d end
      end
    end
    if not best or random(100) > 25 then return end
    b.fired_at = Field.clock + 5
    if (best.bazooka or 0) > 0 then
      best.actionTimer = 3
      return zooking(best, s.x, s.y)
    end
    local spread = near / 10
    best.rotation = math.atan2(best.y - s.y, best.x - s.x) + 1.5
    best.state, best.stateTimer, best.actionTimer, best.temporaryStop, best.aim = "bazooka1", random(200) / 100, 3, 3, 0
    best.fragx, best.fragy = s.x - spread + 2 * spread * random(), s.y - spread + 2 * spread * random()
    local sound = faustEquip:clone()
    sound:setVolume(stepScale(best))
    sound:play()
  end

  -- Treading: whoever of the other side is under a heavy foot as it comes down, once a second each.
  local STEP_ON = { id = "tread" }
  local trod = setmetatable({}, { __mode = "k" })
  local walker, under = nil, {}
  local function underfoot(m)
    if m ~= walker and Field.hostile(walker, m) and m.health > 0 and Field.clock >= (trod[m] or 0) and select(3, Body.edge(walker, m.x, m.y)) <= 12 then
      under[#under + 1] = m
    end
  end
  local function treads(s, tread)
    if not Field.live(s) or Body.zone(s) ~= "ground" then return end
    walker = s
    C.Brain.near(s.x, s.y, Field.kind(s).body.r + Field.kind(s).body.length / 2 + 12, nil, underfoot)
    if (tread.vehicle or 0) > 0 then
      for _, v in ipairs(player.deployedVehicles) do
        local x, y = Body.hull(v, s.x, s.y)
        if v.dead ~= 1 and Field.hostile(s, v) and Field.clock >= (trod[v] or 0) and select(3, Body.edge(s, x, y)) <= 12 then under[#under + 1] = v end
      end
    end
    for i = #under, 1, -1 do
      trod[under[i]] = Field.clock + 1
      C.Moves.hit(s, under[i], tread, STEP_ON)
      under[i] = nil
    end
  end

  -- Healing. ---------------------------------------------------------------------------------------------------
  local medic, foes, patient
  local function by_it(m)
    if m == patient then return end
    if Field.hostile(patient, m) then if m.health > 10 then foes = true end
    elseif m.spec == "medic" and m.health > 10 then
      local _, _, d = Body.edge(patient, m.x, m.y)
      medic = medic or d <= 40
    end
  end
  local function heals(s, c, b, body, t)
    local h = body.heals
    if h.rest > 0 and b.quiet >= 10 and c.zone ~= "down" then s.health = min(s.maxHealth, s.health + h.rest / 100 * s.maxHealth * t) end
    if h.medic > 0 and s.health < s.maxHealth then
      patient, medic, foes = s, false, false
      C.Brain.near(s.x, s.y, 200 + body.r, nil, by_it)
      if medic and not foes then s.health = min(s.maxHealth, s.health + h.medic * t) end
      patient = nil
    end
    if c.downed and s.health > 10 then get_up(s, c) end
    if h.between < 1 then c.hale = s.health / s.maxHealth end
  end
  -- Between missions the game makes whoever is the player's whole. At its first step it gives back what was too much, also when
  -- somebody has hit it before that.
  local function rested(s, c, body)
    local was = c.rested
    c.rested = nil
    if was and s.health / s.maxHealth > was then
      s.health = max(11, s.health - s.maxHealth * (1 - was) * (1 - body.heals.between))
    end
  end

  -- Falling. -----------------------------------------------------------------------------------------------------
  --- Lets go of a man or a creature at this height.
  function Body.drop(s, z)
    if Field.live(s) then
      local b = Field.body(s)
      Body.put(s, z)
      s.creature.fall = { vx = b.vx or 0, vy = b.vy or 0, hurt = z > 25 and 60 * z / 90 or 0 }
    elseif s.dead == 0 then
      s.creatureFall = { left = z / FALL, down = 1.5, hurt = z > 25 and 60 * z / 90 or 0 }
    end
  end
  local function falls(s, c, b, dt)
    local f = c.fall
    if c.zone == "held" or c.zone == "inside" then c.fall = nil return end
    Body.put(s, max(0, c.z - FALL * dt))
    s.x, s.y = s.x + f.vx * dt, s.y + f.vy * dt
    if c.z > 0 then return end
    c.fall, b.stagger = nil, max(b.stagger or 0, 1.5)
    if f.hurt > 0 then QM.Damage.deal(s, f.hurt, { kind = "fall" }) end
  end
  --- Men who were let go: they fall, and lie for a moment.
  function Body.men(dt)
    local troops = player.deployedTroops
    for i = 1, #troops do
      local m = troops[i]
      local f = m.creatureFall
      if f then
        if m.dead ~= 0 or m.creature and m.creature.kind then m.creatureFall = nil
        else
          m.pinned, m.state, m.stateTimer, m.moving = 1, "pinned", 0.5, 0
          if f.left > 0 then
            f.left = f.left - dt
            if f.left <= 0 and f.hurt > 0 then QM.Damage.deal(m, f.hurt, { kind = "fall" }) end
          else
            f.down = f.down - dt
            if f.down <= 0 then m.creatureFall, m.pinned, m.state = nil, 0, "idle" end
          end
        end
      end
    end
  end
  --- For one that dies: how it falls, or nil on the ground.
  function Body.falls(s)
    if s.creature.z <= 25 then return nil end
    local b = Field.body(s)
    return { s = s, vx = b.vx or 0, vy = b.vy or 0, r = Field.kind(s).body.r }
  end
  --- One step of a dead body's fall. want: what its picture is told. True while it is in the air.
  function Body.falling(f, want, corpse, dt)
    want.height, want.above = max(0, want.height - FALL * dt), false
    want.x, want.y = want.x + f.vx * dt, want.y + f.vy * dt
    corpse.x, corpse.y = want.x, want.y
    if want.height > 0 then return true end
    if f.r >= 24 and not f.landed then
      f.landed = true
      for _, m in ipairs(player.deployedTroops) do
        if m.dead == 0 and Field.hostile(f.s, m) and (m.x - want.x) ^ 2 + (m.y - want.y) ^ 2 < f.r * f.r then
          Field.after_frame(function() QM.Damage.deal(m, 40, { kind = "fall", by = f.s }) end)
        end
      end
    end
    return false
  end

  local MOUND = "creature_mound"
  --- What it goes down through is water: it says so, or it is in some.
  function Body.in_water(s)
    local digs = Field.kind(s).body.digs
    return digs == "water" or not digs and inWater2(s.x, s.y)
  end
  --- What is left of one that dies under the ground. Water closes over it.
  function Body.mound(s)
    if Body.in_water(s) then return nil end
    C.Hosts.room_for(MOUND, 200)
    local d = QM.Decals.add(MOUND, s.x, s.y, random() * 2 * pi, 10, { r = Field.kind(s).body.r })
    QM.Decals.changed()
    return d
  end
  local function draw_mound(d)
    lg.push()
    lg.translate(d.x, d.y)
    lg.rotate(d.rotation)
    lg.setColor(0.2, 0.15, 0.1, 0.55) lg.ellipse("fill", 0, 0, d.r * 1.15, d.r * 0.9)
    lg.setColor(0.36, 0.28, 0.19, 0.8) lg.ellipse("fill", -d.r * 0.08, -d.r * 0.08, d.r * 0.85, d.r * 0.62)
    lg.setColor(0.47, 0.38, 0.27, 0.7) lg.ellipse("fill", -d.r * 0.2, -d.r * 0.18, d.r * 0.4, d.r * 0.26)
    lg.pop()
    lg.setColor(1, 1, 1, 1)
  end

  -- The frame. -----------------------------------------------------------------------------------------------------
  -- Creatures no man can fight hand to hand, or doesn't know of.
  local away = setmetatable({}, { __mode = "k" })

  --- It stands still as it is. tint: and is blue.
  function C.freeze(s, seconds, tint)
    if not C.host.creature("freeze", s) or not C.host.number("freeze", "the second value", seconds) then return false end
    s.creature.freeze, s.creature.tint = seconds, tint and true or nil
    return true
  end

  local function trail(s, c, body)
    local list = c.trail
    if not list then
      list = {}
      c.trail = list
      local h = heading(s)
      for i = 1, ceil(body.length / STEP) do list[i] = { x = s.x - cos(h) * i * STEP, y = s.y - sin(h) * i * STEP, z = c.z } end
    end
    local first = list[1]
    if not first or (s.x - first.x) ^ 2 + (s.y - first.y) ^ 2 < STEP * STEP then return end
    local last = table.remove(list)
    last.x, last.y, last.z = s.x, s.y, c.z
    table.insert(list, 1, last)
  end

  local function regrows(s, c, kind, t)
    for id, left in pairs(c.regrow) do
      left = left - t
      c.regrow[id] = left > 0 and left or nil
      if left <= 0 then
        c.parts[id] = nil
        legs(s, c, kind)
        Field.after_frame(function() C.emit("part_back", s, id) end)
      end
    end
    if next(c.regrow) == nil then c.regrow = nil end
  end

  -- What needs no more than four looks a second.
  local function seldom(s, c, b, kind, t)
    local body = kind.body
    cloak(s, hides(c))
    Body.terrain(s, c, t)
    if c.regrow then regrows(s, c, kind, t) end
    if body.shield then
      c.shield = c.shield or body.shield[1]
      if b.quiet >= 5 then c.shield = min(body.shield[1], c.shield + body.shield.regrow * t) end
    end
    heals(s, c, b, body, t)
    if body.climbs then
      b.foe_z = 0
      for _, m in ipairs(player.deployedTroops) do
        if m.id == c.foe and Field.live(m) then b.foe_z = m.creature.z end
      end
    end
    if c.zone == "ground" or c.zone == "low" then
      if body.r >= 30 then stops(s, body) end
      breaks(s, c, b, body, t)
    end
    b.second = (b.second or 0) + t
    if b.second >= 1 then
      b.second = 0
      local at = body.at_target
      if at == nil then at = s.maxHealth >= 400 and body.r >= 24 end
      if at and not hidden(s, c) and c.zone ~= "held" then at_men(s, b) end
    end
  end

  --- Everything the body does by itself in a frame. False: it can neither think nor walk now.
  function Body.step(s, c, dt)
    local b, kind = Field.body(s), Field.kind(s)
    local body = kind.body
    if not b.begun then
      b.begun, b.quiet, b.look, b.stun = true, 0, random() * 0.25, s.confused
      rested(s, c, body)
      if (body.flies == "low" or body.flies == "always") and c.zone == "ground" and c.z == 0 and not c.move then Body.put(s, body.height) end
      Body.terrain(s, c, 0)
    end
    -- Laid down out of an outright kill: whoever asked gives it back the health it had when the kill came.
    if b.before_down then
      if c.downed and s.health == b.before_down then s.health = 10 end
      b.before_down = nil
    end
    b.quiet, b.look = b.quiet + dt, b.look + dt
    if s.confused > b.stun then s.confused = max(b.stun, 0) + (s.confused - max(b.stun, 0)) * body.stun end
    b.stun = s.confused
    if c.freeze then
      c.freeze = c.freeze - dt
      if c.freeze <= 0 then c.freeze, c.tint = nil, nil end
    end
    burning(s, c, b, kind, dt)

    if c.fall then falls(s, c, b, dt)
    elseif (body.flies == "low" or body.flies == "always") and (c.zone == "ground" or c.zone == "low" or c.zone == "air") and not c.move and not c.freeze then
      local to = body.climbs and max(body.height, b.foe_z or 0) or body.height
      if c.z ~= to then Body.put(s, c.z < to and min(to, c.z + 60 * dt) or max(to, c.z - 60 * dt)) end
    elseif c.z ~= 0 and (not body.flies and c.zone == "air" or body.flies ~= "low" and body.flies ~= "always" and c.zone == "ground")
      and not (c.move or c.arrive or c.freeze or s.creatureFlight) then
      -- Up there, or a little below, by a move that is over or in a body that can't fly.
      if c.z < 0 then Body.put(s, 0) else c.fall = { vx = 0, vy = 0, hurt = 0 } end
    end
    if b.zone ~= c.zone then
      b.zone = c.zone
      cloak(s, hides(c))
      Body.sized(s, c)
      -- One in the air or under the ground doesn't pull its side's front line along.
      local off = c.zone == "air" or c.zone == "below"
      if off and s.bridgeSoldier == 0 then
        c.before.bridgeSoldier = 0
        s.bridgeSoldier = -1
      elseif not off and s.bridgeSoldier == -1 then s.bridgeSoldier = 0 end
    end
    away[s] = (c.hidden or c.zone == "air" or hidden(s, c)) and true or nil

    if b.look >= 0.25 then
      seldom(s, c, b, kind, b.look)
      b.look = 0
    end
    vehicles(s, c, b, kind)
    if dt > 0 then
      b.vx, b.vy = (s.x - (b.was_x or s.x)) / dt, (s.y - (b.was_y or s.y)) / dt
      if b.vx * b.vx + b.vy * b.vy > 1e6 then b.vx, b.vy = 0, 0 end
      b.was_x, b.was_y = s.x, s.y
    end
    if body.chain then trail(s, c, body) end
    if body.tread then
      local n, events = C.Rig.events(b.rig)
      for i = 1, n do
        if events[i].what == "step" and events[i].weight >= 4 then Field.after_frame(function() treads(s, body.tread) end) break end
      end
    end
    return not (c.freeze or c.fall or c.zone == "held" or c.zone == "inside" or c.zone == "down")
  end

  --- It is going down or coming up: everybody sees that.
  local DIVES = { burrow = true, surface = true, drag = true }
  function Body.dives(c) return c.move ~= nil and DIVES[c.move.type] == true end

  --- What the picture is told of all this.
  function Body.fill(s, c, want)
    local b, body = Field.body(s), Field.kind(s).body
    for _, p in ipairs(body.parts or NONE) do want.lost[p.id] = c.parts and c.parts[p.id] == 0 and 1 or nil end
    want.wet, want.ground = b.wet or false, (b.wet or c.z < 0 and Body.in_water(s)) and "water" or "earth"
    -- The hole stays behind when it goes on below.
    if want.ground == "water" and c.zone == "below" and not Body.dives(c) then want.ground = "deep" end
    if b.swims then want.depth = 8 end
    want.frozen = c.freeze and (c.tint and 1 or 0.5) or 0
    if c.zone == "down" and not c.move and not c.downed then want.dead = true else want.dead = nil end
    if c.downed then want.act, want.act_id, want.act_with, want.act_in, want.act_phase, want.act_part = "down", c.act_id, nil, 1, 3, 0.5 end
  end

  --- The mission is over: whatever hung on the ground and the air of the last one ends. Also asked for a save that
  --- is read before install.
  function Body.over(s, c)
    s.onFire, c.burn, c.freeze, c.tint, c.fall, c.hidden, c.trail, c.shield = 0, nil, nil, nil, nil, nil, nil, nil
    if C.kinds[c.kind].body.heals.between >= 1 then c.parts, c.regrow, c.fallen = nil, nil, nil end
    c.rested = c.hale
    if c.downed then s.health, c.downed = max(s.health, 0.2 * s.maxHealth), nil end
    if s.bridgeSoldier == -1 then s.bridgeSoldier = 0 end
  end

  -- What the game asks about the others. ------------------------------------------------------------------------------
  local function grounded(s) return s.creature.zone ~= "air" and s.creature.zone ~= "below" end
  -- game(who) without the creatures that are away, or only those in the air and under the ground: they are far off for so long.
  local function without(x, high, game, who)
    if next(away) == nil then return game(who) end
    for s in pairs(away) do
      if not Field.live(s) then away[s] = nil
      elseif s ~= who and not (high and grounded(s)) then
        local b = Field.body(s)
        b.away_x, s.x = s.x, x
      end
    end
    local ok, n = pcall(game, who)
    for s in pairs(away) do
      local b = Field.body(s)
      if b.away_x then s.x, b.away_x = b.away_x, nil end
    end
    if not ok then error(n, 0) end
    return n
  end

  local function wrap(name, make) rawset(_G, name, make(_G[name])) end
  local function creature(s) return type(s) == "table" and s.creature and s.creature.zone and Field.live(s) end

  local function wrap_sight()
    local function sight(game) return function(from, to, ...)
      local a, b = creature(from), creature(to)
      if a or b then
        if b and Field.kind(to).body.ignored then return false end
        if a and hidden(from, from.creature) or b and hidden(to, to.creature) then return false end
        local high_a, high_b = a and from.creature.zone == "air", b and to.creature.zone == "air"
        if high_a or high_b then return not (not high_a and underRoof(from.x, from.y) or not high_b and underRoof(to.x, to.y)) end
      end
      return game(from, to, ...)
    end end
    wrap("los2", sight)
    wrap("los3", sight)
  end

  local function wrap_neighbours()
    wrap("enemyCqc", function(game) return function(s) return without(FAR, false, game, s) end end)
    -- Men don't shoot at who has one of theirs beside him. A big body is shot at all the same, a small one
    -- after two seconds.
    wrap("friendliesCloseToTarget", function(game) return function(target)
      if not creature(target) then return without(FAR, false, game, target) end
      if Field.kind(target).body.r >= 16 or target.creature.zone == "air" then return 0 end
      local n = without(FAR, false, game, target)
      if n > 0 then
        local b, now = Field.body(target), Field.clock
        if not b.crowd or now - b.crowd_last > 2 or now < b.crowd then b.crowd = now end
        b.crowd_last = now
        if now - b.crowd >= 2 then return 0 end
      end
      return n
    end end)
    -- A shooter's comrades stand in his way, but nobody stands in a creature's.
    wrap("checkObstruction", function(game) return function(s)
      if creature(s) then return 0 end
      return without(FAR, false, game, s)
    end end)
    wrap("alliedFrontLine", function(game) return function()
      local front = without(-FAR, true, game)
      if front == 100 and next(away) ~= nil then
        for _, m in ipairs(player.deployedTroops) do
          if m.faction == "allied" and m.health > 0 and not (away[m] and not grounded(m)) then return front end
        end
        return game()
      end
      return front
    end end)
  end

  local function wrap_melee()
    -- The game overwrites the skill of whoever is struck, and leaves him in a man's parry.
    wrap("cqc", function(game) return function(attacker, s, ...)
      if not creature(s) then return game(attacker, s, ...) end
      if not Body.touchable(s) then return end
      local skill, state, timer = s.skill, s.state, s.actionTimer
      s.skill = Field.kind(s).body.guard
      local ok, err = pcall(game, attacker, s, ...)
      if Field.live(s) then s.skill, s.state, s.actionTimer = skill, state, timer end
      if not ok then error(err, 0) end
    end end)
    wrap("infantryVsInfantry", function(game) return function(man, ...)
      game(man, ...)
      if player.landed ~= 1 then return end
      local s = player.deployedTroops[convertedId(man.targetPointer) or 0]
      if not creature(s) then return end
      if man.state == "attack1" and not Body.touchable(s) then
        man.state = "idle"
        combatDecision(man, s)
      elseif man.state ~= "attack1" and Body.touchable(s) then
        local hand = QM.Weapons and QM.Weapons.of and QM.Weapons.of(man.weapon)
        if not hand or hand.ranged ~= false then return end
        local x, y, d = Body.edge(s, man.x, man.y)
        if d < 30 then
          man.state, man.stateTimer, man.actionTimer = "attack1", random(200 - math.floor(man.xp or 0)) / 100, 3
          man.targetx, man.targety = man.x, man.y
        elseif man.targetx == s.x and man.targety == s.y then
          -- He runs at its edge: on the way to its middle he would never stand still to strike.
          man.targetx, man.targety = x + (man.x - x) * 12 / d, y + (man.y - y) * 12 / d
        end
      end
    end end)
  end

  local function wrap_blasts()
    wrap("mineCheck", function(game) return function(...) return during("mine", game, ...) end end)
    wrap("blendkorperEffect", function(game) return function(...) return during("fire", game, ...) end end)
    -- The game sends whoever a fire hurts away from it, which would look like an order.
    wrap("fireUpdate", function(game) return function(...)
      for s, b in pairs(Field.bodies) do b.to_x, b.to_y = s.targetx, s.targety end
      during("fire", game, ...)
      for s, b in pairs(Field.bodies) do if b.to_x then s.targetx, s.targety = b.to_x, b.to_y end end
    end end)
    wrap("createExplosion", function(game) return function(...)
      local n = #player.explosions
      local given = game(...)
      local e = #player.explosions > n and player.explosions[#player.explosions]
      if not e then return given end
      for _, s in ipairs(player.deployedTroops) do
        if creature(s) then
          local c, _, _, d = s.creature, Body.edge(s, e.x, e.y)
          if c.zone == "below" then
            if e.blastDamage >= 50 and d < 40 then
              Field.after_frame(function()
                if Field.live(s) then QM.Damage.deal(s, e.blastDamage / 3, { kind = "blast", explosion = e, by = type(e.dad) == "table" and e.dad or nil, deep = true }) end
              end)
            end
          elseif d < e.fragRadius * 2 then
            local b = Field.body(s)
            b.pressed = min(1, b.pressed + 0.25)
          end
        end
      end
      return given
    end end)
    if type(CampaignMemorial) == "table" and CampaignMemorial.ignite then
      local ignite = CampaignMemorial.ignite
      function CampaignMemorial.ignite(s, kind, by, ...)
        if creature(s) then Field.body(s).lit = type(by) == "table" and by.weapon and by or nil end
        return ignite(s, kind, by, ...)
      end
    end
  end

  -- Texts and signs stand at the upper edge of a body.
  local function lift(game) return function(s, ...)
    if not creature(s) then return game(s, ...) end
    local y = s.y
    s.y = y - Field.kind(s).body.r
    local ok, err = pcall(game, s, ...)
    s.y = y
    if not ok then error(err, 0) end
  end end

  function Body.install()
    Field = C.Field
    QM.Bodies.shape(shape, C.MOD)
    QM.Decals.register(MOUND, { draw = draw_mound })
    wrap_sight()
    wrap_neighbours()
    wrap_melee()
    wrap_blasts()
    wrap("floatyText", lift)
    wrap("floatyIcon", lift)

    QM.Damage.on(function(s, amount, source)
      if source.sure or not s.creature or not Field.live(s) then return end
      local ok, left = pcall(Body.wound, s, amount, source)
      if ok then return left end
      C.host.failed(s.creature.kind .. ": a wound wasn't worked out, so it counts as it came", left)
      if source.lethal then return 150 end
    end, C.MOD)
    local missed = soldierMissed
    function _G.soldierMissed(shooter, target, ...)
      local s = player.deployedTroops[convertedId(target)]
      if not (s and s.creature and Field.live(s)) then return missed(shooter, target, ...) end
      local b, morale = Field.body(s), s.morale
      b.pressed = min(1, b.pressed + 0.25)
      -- The game rolls against morale too: a creature has its nerve there.
      s.morale = min(morale, Field.kind(s).brain.nerve)
      local ok, err = pcall(missed, shooter, target, ...)
      s.morale = morale
      if not ok then error(err, 0) end
    end
  end
end
