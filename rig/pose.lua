-- Sets and frames: compiled into lists of numbers at loading, and laid out as a body.
return function(Rig)
  local sin, cos, atan2, acos, sqrt, pi = math.sin, math.cos, math.atan2, math.acos, math.sqrt, math.pi
  local rad, abs, min, max, floor = math.rad, math.abs, math.min, math.max, math.floor

  -- Curves -----------------------------------------------------------------------------------------------------------

  -- How far a row or a strip of n pieces is turned at u of them, 0 to n, in degrees.
  local function curve(d, u, n)
    local turn = (d.bend or 0) * u / n
    local list = d.bends
    if list then
      for j = 1, floor(u) do turn = turn + (list[j] or list[#list]) end
      turn = turn + (u % 1) * (list[floor(u) + 1] or list[#list])
    end
    local wave = d.wave
    if wave then turn = turn + wave[1] * sin(2 * pi * ((wave[2] or 1) * u / n - (wave[3] or 0))) end
    return turn
  end
  -- What the row's curve adds to the turn of link k of n.
  function Rig.row_turn(d, k, n)
    return curve(d, k, n) - (k > 1 and curve(d, k - 1, n) or 0)
  end

  -- The middle line in n equal steps: the length of a step and the angle of each, straight down being 0.
  local function middle_line(g, wide, long, n)
    local spine = g.spine or { 0, 0, 0, g.ey }
    local lengths, total = {}, 0
    for k = 3, #spine, 2 do
      local l = sqrt(((spine[k] - spine[k - 2]) * wide) ^ 2 + ((spine[k + 1] - spine[k - 1]) * long) ^ 2)
      lengths[#lengths + 1], total = l, total + l
    end
    local function at(way)
      for k = 1, #lengths do
        if way <= lengths[k] or k == #lengths then
          local u, a = lengths[k] > 0 and way / lengths[k] or 0, k * 2 - 1
          return (spine[a] + (spine[a + 2] - spine[a]) * u) * wide, (spine[a + 1] + (spine[a + 3] - spine[a + 1]) * u) * long
        end
        way = way - lengths[k]
      end
    end
    local angles, x, y = {}, 0, 0
    for j = 1, n do
      local nx, ny = at(total * j / n)
      angles[j] = atan2(x - nx, ny - y)
      x, y = nx, ny
    end
    return total / n, angles, atan2(-x, y)
  end

  -- Laying out -------------------------------------------------------------------------------------------------------

  -- One part as a pose has it. In the list: angle against what it hangs on, x, y, long, wide, size, the angle of its end,
  -- the length of a step of its middle line, the angle of each step. Angles in radians, LOVE's way round; the curve as on the left.
  local ANGLE, X, Y, LONG, WIDE, SIZE, TIP, STEP = 1, 2, 3, 4, 5, 6, 7, 8

  local function record(K, i, d)
    local r, p = K.rest[i], K.parts[i]
    local s = p.side < 0 and -1 or 1
    local g = d.art and Rig.layout(K, i, d.art) or K.joints[i]
    local flip = r.flip
    if d.flip ~= nil then flip = d.flip end
    local hide, glow = r.hide, p.glow
    if hide == "above" then hide = false end
    if d.hide ~= nil then hide = d.hide end
    local under = r.under
    if d.under ~= nil then under = d.under end
    if d.glow ~= nil then glow = d.glow end
    local long, wide = r.long * (d.long or 1) * (d.stretch or 1), r.wide * (d.wide or 1)
    local v = { (d.reach or -s * rad(r.turn)) - s * rad(d.turn or 0), s * (d.x or 0), d.y or 0, long, wide, r.size * (d.size or 1), 0 }
    local rec = { v = v, hand = flip and -s or s, order = d.order or r.order, rank = under and p.under_rank or p.rank, h = d.h or r.h, high = d.h ~= nil, alpha = d.alpha or p.alpha, hide = hide,
      glow = type(glow) == "number" and glow or glow and 1 or 0, art = d.art, ex = g.spine and 0 or g.ex, ey = g.ey, endx = g.ex }
    local n = p.slices
    if n > 1 or g.spine then
      local step, angles, chord = middle_line(g, wide, long, max(n, g.spine and 8 or 1))
      n = #angles
      local straight = min(1, max(0, (r.straight or 0) + (d.straight or 0)))
      rec.bent = p.slices > 1 and (straight > 0 and g.spine ~= nil)
      local tip = n > 1 and angles[n] + (angles[n] - angles[n - 1]) / 2 or angles[1]
      v[TIP] = tip + (chord - tip) * straight - rad(p.slices > 1 and curve(r, n, n) + curve(d, n, n) or 0)
      for j = 1, n do
        local turn = p.slices > 1 and curve(r, j - 0.5, n) + curve(d, j - 0.5, n) or 0
        if abs(turn) > 0.01 then rec.bent = true end
        angles[j] = angles[j] + (chord - angles[j]) * straight - rad(turn)
      end
      v[STEP] = step
      for j = 1, n do v[STEP + j] = angles[j] end
    end
    -- The workshop writes frames that lie between two others, and asks what those say.
    if Rig.dev.keep then rec.told = d end
    return rec
  end

  -- An empty body of a creature.
  function Rig.bare(K)
    local rig = { kind = K, look = {}, seed = 1, x = 0, y = 0, heading = pi / 2, scale = K.scale, height = 0, depth = 0, sunk = 0, alpha = 1, above = false,
      frozen = 0, burnt = 0, light = 0, n = 0, show = {}, px = {}, py = {}, pa = {}, sx = {}, sy = {}, ph = {}, al = {}, gl = {}, art = {}, curve = {},
      stamp = 0, rec = {}, v = {}, size = {}, ex = {}, ey = {}, ea = {}, aim = {}, kick = {}, gone = {}, curves = {},
      add = {}, far = {}, held = {}, loose = {}, away = {}, foot_x = {}, foot_y = {}, foot_a = {} }      -- feet that stay on the ground
    for i = 1, #K.parts do
      rig.aim[i], rig.kick[i], rig.gone[i], rig.add[i], rig.far[i], rig.loose[i] = 0, 0, false, 0, 1, false
      rig.show[i] = K.order[i]
    end
    return rig
  end
  function Rig.pose_rest(rig)
    for i, r in ipairs(rig.kind.still) do rig.rec[i], rig.v[i] = r, r.v end
    Rig.lay(rig)
  end

  -- The bent middle line of part i, in map pixels as if it were a left part. Returns its end.
  local function bend(rig, i, v, size)
    local c = rig.curves[i]
    if not c then c = {} rig.curves[i] = c end
    rig.curve[i] = c
    local n, step, x, y = #v - STEP, v[STEP] * size, 0, 0
    c.n = n
    c[1], c[2], c[3] = 0, 0, n > 1 and v[STEP + 1] - (v[STEP + 2] - v[STEP + 1]) / 2 or v[STEP + 1]
    for j = 1, n do
      local a = v[STEP + j]
      x, y = x - sin(a) * step, y + cos(a) * step
      c[j * 3 + 1], c[j * 3 + 2], c[j * 3 + 3] = x, y, j < n and (a + v[STEP + j + 1]) / 2 or v[TIP]
    end
    return x, y
  end

  -- Works out the parts from number `from` on, by rig.rec (what each part is told), rig.v (its numbers), rig.add and rig.far.
  local function place(rig, from)
    local parts, px, py, pa, sizes, ex, ey, ea = rig.kind.parts, rig.px, rig.py, rig.pa, rig.size, rig.ex, rig.ey, rig.ea
    local ph, rest, away = rig.ph, rig.kind.rest, rig.away
    for i = from, #parts do
      local p, r, v, far = parts[i], rig.rec[i], rig.v[i], rig.far[i]
      local q, x, y, a, size, dx, dy = p.parent, 0, 0, 0, rig.scale, v[X], v[Y]
      if q == 0 then
        dx, dy = dx + (p.side < 0 and -p.ax or p.ax), dy + p.ay
      elseif p.tip then
        x, y, a, size = ex[q], ey[q], ea[q], sizes[q]
      else
        local above = rig.v[q]
        x, y, a, size = px[q], py[q], pa[q], sizes[q]
        dx, dy = dx + (p.side < 0 and -p.ax or p.ax) * above[WIDE], dy + p.ay * above[LONG] * rig.far[q]
      end
      local c, s = cos(a), sin(a)
      x, y = x + (dx * c - dy * s) * size, y + (dx * s + dy * c) * size
      a, size = a + v[ANGLE] + rig.aim[i] + rig.add[i], size * v[SIZE]
      c, s = cos(a), sin(a)
      if rig.kick[i] > 0 then x, y = x + s * p.recoil * size, y - c * p.recoil * size end
      local sx, sy = r.hand * v[WIDE] * size, v[LONG] * far * size
      px[i], py[i], pa[i], sizes[i], rig.sx[i], rig.sy[i] = x, y, a, size, sx, sy
      -- Without a height of its own in the frame it goes up and down with what it hangs on. A foot on the ground isn't lifted by it.
      local h = r.h
      if q > 0 and not r.high then
        h = max(min(h, 0.5), h + ph[q] / rig.scale - rest[q].h)
        if r.foot and not rig.loose[i] then h = min(h, r.h) end
      end
      away[i] = r.hide == "all" or q > 0 and away[q]
      ph[i], rig.al[i], rig.gl[i], rig.art[i] = h * rig.scale, r.alpha, r.glow, r.art
      local tx, ty
      if v[STEP] and (r.bent or rig.flowing) then
        tx, ty = bend(rig, i, v, size * far)
        local across = r.ex * abs(sx)
        tx, ty = (tx + across * cos(v[TIP])) * r.hand, ty + across * sin(v[TIP])
      else
        rig.curve[i] = nil
        tx, ty = r.endx * sx, r.ey * sy
      end
      ex[i], ey[i], ea[i] = x + tx * c - ty * s, y + tx * s + ty * c, a + v[TIP] * r.hand
    end
  end

  local function round(a) return (a + pi) % (2 * pi) - pi end

  -- How the one to three parts of a limb have to turn from where they lie, so that its end comes to gx, gy; with three it is the
  -- last joint that comes there, and the last part gets the angle `last`. Gives what to add to each angle, and the stretch.
  -- sign: which way the joint in the middle goes; without it by `bow`, or as it lies now, and it is given back.
  local function solve(rig, limb, gx, gy, last, sign, bow)
    local first, second, third = limb[1], limb[2], limb[3]
    local x0, y0, tx, ty = rig.px[first], rig.py[first], rig.ex[second or first], rig.ey[second or first]
    if third then tx, ty = rig.px[third], rig.py[third] end
    local way, aim = sqrt((gx - x0) ^ 2 + (gy - y0) ^ 2), atan2(x0 - gx, gy - y0)
    if not second then
      return aim - atan2(x0 - tx, ty - y0), 0, 0, min(1.15, max(1, way / max(0.01, sqrt((tx - x0) ^ 2 + (ty - y0) ^ 2)))), 1
    end
    local mx, my = rig.px[second], rig.py[second]
    local l1, a1 = sqrt((mx - x0) ^ 2 + (my - y0) ^ 2), atan2(x0 - mx, my - y0)
    local l2, a2 = sqrt((tx - mx) ^ 2 + (ty - my) ^ 2), atan2(mx - tx, ty - my)
    local stretch = min(1.15, max(1, way / max(0.01, l1 + l2)))
    l1, l2 = l1 * stretch, l2 * stretch
    local open = acos(max(-1, min(1, (way * way + l1 * l1 - l2 * l2) / max(0.01, 2 * way * l1))))
    if not sign then
      local now = round(a1 - atan2(x0 - tx, ty - y0))
      sign = now < 0 and -1 or 1
      if bow or abs(now) < 0.001 then
        -- Of the two places the joint can have, the one further from the middle is out.
        local s = rig.kind.parts[first].side < 0 and -1 or 1
        sign = -sin(aim + open) * s > -sin(aim - open) * s and 1 or -1
        if bow == "in" then sign = -sign end
      end
    end
    local a = aim + sign * open
    local turn = a - a1
    local turn2 = atan2(x0 - sin(a) * l1 - gx, gy - y0 - cos(a) * l1) - a2
    return turn, turn2 - turn, third and last - rig.pa[third] - turn2 or 0, stretch, sign
  end

  -- Feet on the ground stay where the frame below put them, whatever the action does with the body above them.
  local function hold_feet(rig)
    local feet, add, far, scale, from = rig.feet, rig.add, rig.far, rig.scale, #rig.v
    local u = rig.flowing and min(1, rig.flow_at / rig.flow) or 1
    for k = 1, #feet do
      if rig.held[k] then
        local limb = feet[k].limb
        from = min(from, limb[1])
        for j = 1, #limb do add[limb[j]] = 0 end
        -- As long as they are without the stretch the frame below gave them.
        local own = 1 + (1 / feet[k].stretch - 1) * u
        far[limb[1]], far[limb[2] or limb[1]] = own, own
      end
    end
    place(rig, 1)
    for k = 1, #feet do
      if rig.held[k] then
        local foot = feet[k]
        local limb, x, y, last = foot.limb, foot.x, foot.y, foot.angle
        if u < 1 then
          x, y = rig.foot_x[k] + (x - rig.foot_x[k]) * u, rig.foot_y[k] + (y - rig.foot_y[k]) * u
          last = rig.foot_a[k] + round(last - rig.foot_a[k]) * u
        end
        local one, two, three, stretch = solve(rig, limb, x * scale, y * scale, last, foot.sign)
        local first, second, third = limb[1], limb[2], limb[3]
        add[first], far[first] = one, far[first] * stretch
        if second then add[second], far[second] = two, far[second] * stretch end
        if third then add[third] = three end
      end
    end
    place(rig, from)
  end

  -- Works out the whole body, and what lies over what.
  function Rig.lay(rig)
    if rig.feet then hold_feet(rig) else place(rig, 1) end
    -- From below to above. The list keeps its order from the last time, so little moves.
    local order, show, n = rig.sorted, rig.show, 0
    if not order then order = Rig.copy(rig.kind.order) rig.sorted = order end
    for k = 2, #order do
      local i = order[k]
      local o, rank, j = rig.rec[i].order, rig.rec[i].rank, k - 1
      while j > 0 do
        local other = order[j]
        local oo = rig.rec[other].order
        if oo < o or (oo == o and rig.rec[other].rank < rank) then break end
        order[j + 1] = other
        j = j - 1
      end
      order[j + 1] = i
    end
    for k = 1, #order do
      local i = order[k]
      if not (rig.gone[i] or rig.away[i] or rig.rec[i].hide or rig.al[i] <= 0) then n = n + 1 show[n] = i end
    end
    rig.n, rig.stamp = n, rig.stamp + 1
  end

  -- Which limbs of the frame below are held: those the action doesn't name, when something above them may lie differently.
  local function take_feet(rig, feet, over, flow)
    local aims = rig.kind.aims
    rig.feet = nil
    for i = 1, #rig.add do rig.add[i], rig.far[i], rig.loose[i] = 0, 1, false end
    for k = 1, feet and #feet or 0 do
      local limb, above = feet[k].limb, feet[k].above
      local held = flow > 0
      for j = 1, #above do held = held or over and over[above[j]] or aims[above[j]] end
      local named = false
      for j = 1, #limb do named = named or over ~= nil and over[limb[j]] ~= nil end
      held = held and not named
      -- The action moves the leg, but says nothing of the foot: that is no longer on the ground.
      rig.loose[limb[#limb]] = named and not over[limb[#limb]]
      rig.held[k] = held
      if held then
        rig.feet = feet
        local i, third = limb[2] or limb[1], limb[3]
        rig.foot_x[k], rig.foot_y[k] = (third and rig.px[third] or rig.ex[i]) / rig.scale, (third and rig.py[third] or rig.ey[i]) / rig.scale
        rig.foot_a[k] = rig.pa[third or i]
      end
    end
  end

  -- Puts frame `over` (or nil) over frame `under` (or nil: at rest). flow: seconds in which it flows there.
  function Rig.take(rig, under, over, flow)
    local rec, v, still = rig.rec, rig.v, rig.kind.still
    if flow > 0 and rec[1] then
      local from, to = rig.from, rig.mix
      if not from then
        from, to = {}, {}
        rig.from, rig.mix = from, to
        for i = 1, #still do from[i], to[i] = {}, {} end
      end
      for i = 1, #still do
        local a, now = from[i], v[i]
        for k = 1, max(#a, #now) do a[k] = now[k] end
        a[ANGLE], a[LONG], a[STEP] = a[ANGLE] + rig.add[i], a[LONG] * rig.far[i], a[STEP] and a[STEP] * rig.far[i]
      end
    end
    take_feet(rig, under and under.feet, over, flow)
    for i = 1, #still do rec[i] = over and over[i] or under and under[i] or still[i] end
    rig.flowing = flow > 0 and rig.from ~= nil
    rig.flow, rig.flow_at = flow, 0
    if rig.flowing then Rig.flow(rig, 0) else for i = 1, #still do v[i] = rec[i].v end end
  end

  -- Moves on from the frame before to the one shown.
  function Rig.flow(rig, dt)
    rig.flow_at = rig.flow_at + dt
    local u, rec, v = min(1, rig.flow_at / rig.flow), rig.rec, rig.v
    if u >= 1 then
      rig.flowing = false
      for i = 1, #rec do v[i] = rec[i].v end
      return
    end
    for i = 1, #rec do
      local a, b, to = rig.from[i], rec[i].v, rig.mix[i]
      for k = 1, max(#a, #b) do to[k] = b[k] and (a[k] or b[k]) + (b[k] - (a[k] or b[k])) * u end
      -- By how many times, not by how much: a head that shrinks away and a trunk that makes up for it stay even on the way.
      if a[SIZE] ~= b[SIZE] then to[SIZE] = a[SIZE] * (b[SIZE] / a[SIZE]) ^ u end
      v[i] = to
    end
  end

  -- Sets -------------------------------------------------------------------------------------------------------------

  -- What is shown in place of a set nobody made, tried in turn.
  local FALL = {
    run = { "walk" }, crawl = { "walk" }, swim = { "walk" }, walk = { "idle" }, fly = { "hover", "idle" }, hover = { "fly", "idle" },
    alert = { "idle" }, cower = { "idle" }, stun = { "idle" }, down = { "sleep", "idle" }, sleep = { "down", "idle" }, held = { "idle" },
    burn = { "run", "idle" }, grab = { "bite", "strike" }, eat = { "bite" }, call = { "roar", "bite" }, stand = { "idle" },
    charge = { "run" }, leap = { "run" }, dive = { "run" }, dead = { "idle" }, fire = { "idle" }, idle = {}, strike = {},
  }
  Rig.BLOWS = { "bite", "slash", "slash2", "stab", "slam", "gore", "sting", "lash", "sweep", "stamp", "lunge", "throw", "strike" }
  for _, name in ipairs(Rig.BLOWS) do FALL[name] = FALL[name] or { "strike" } end
  for name in ("snatch pin carry engulf"):gmatch("%a+") do FALL[name] = { "grab", "bite", "strike" } end
  for name in ("spit breath roar point"):gmatch("%a+") do FALL[name] = { "roar", "bite" } end
  for name in ("sink rise birth burst brace paw shield"):gmatch("%a+") do FALL[name] = { "cower", "idle" } end
  Rig.FALL = FALL
  -- The ways of moving and standing; all other sets lie over one of these.
  local STAND = { idle = true, walk = true, run = true, charge = true, crawl = true, swim = true, fly = true, hover = true, alert = true, cower = true, stun = true,
    down = true, sleep = true, held = true, burn = true }
  local NO_HIT = { sink = true, rise = true, birth = true, burst = true, brace = true, paw = true, shield = true, roar = true, point = true, call = true,
    carry = true, pin = true, eat = true, hurt = true, stand = true }

  local function blow(name, set) return not (STAND[name] or NO_HIT[name] or name:find("^dead") or set.every or set.step) end

  -- The set shown for a name.
  local function fallen(K, name, seen)
    if K.sets[name] or seen[name] then return K.sets[name] end
    seen[name] = true
    -- "stab2" is "stab" turned round, and so is whatever stands in for it.
    local one = name:match("^(.+)2$")
    if one then
      local set = fallen(K, one, seen)
      return set and K.sets[set.name .. "2"] or set
    end
    for _, other in ipairs(FALL[name] or name:find("^dead") and { "dead" } or { "strike" }) do
      local set = fallen(K, other, seen)
      if set then return set end
    end
  end
  function Rig.find_set(K, name)
    local set = K.asked[name]
    if not set then set = fallen(K, name, {}) K.asked[name] = set end
    return set
  end

  -- Whether a name is a set's or has something that stands in for it.
  function Rig.has_set(K, name)
    local one = name:match("^(.+)2$")
    return K.sets[name] ~= nil or FALL[name] ~= nil or one ~= nil and Rig.has_set(K, one)
  end

  function Rig.set_names(K)
    local names = {}
    for name in pairs(FALL) do names[name] = true end
    for name in pairs(K.sets) do names[name] = true end
    return names
  end

  -- Every name of a set that can be asked for, with the set that is shown for it; "jump" for the strike nobody made.
  function Rig.sets(id)
    local K, all = Rig.kinds[id], {}
    for name in pairs(Rig.set_names(K)) do
      local set = Rig.find_set(K, name)
      all[name] = set.made == "jump" and "jump" or set.name
    end
    return all
  end

  -- Compiling --------------------------------------------------------------------------------------------------------

  local FRAME = { turn = "number", x = "number", y = "number", long = "positive", wide = "positive", size = "positive", bend = "number", bends = "numbers",
    wave = "numbers", straight = "number", order = "number", h = "number", art = "text", hide = "hide", glow = "light", alpha = "number", flip = "flag", under = "flag",
    to = "pair", bow = "bow" }
  local SET = { every = "positive", step = "positive", times = "times", hit = "frames", warn = "count", act = "count", after = "count", with = "text",
    mirror = "text", like = "text", smooth = "number", whole = "flag", [1] = true }
  Rig.KEYS.frame, Rig.KEYS.set = FRAME, SET

  local function swapped(name)
    local stem, side = Rig.side_of(name)
    return side and stem .. (side == "L" and "R" or "L") or name
  end

  -- A frame turned round: left and right change places, the middle is mirrored.
  local function mirrored(K, frame)
    local new = {}
    for name, d in pairs(frame) do
      local _, side = Rig.parse(K.defs, name)
      if side or K.limbs[name] and select(2, Rig.side_of(name)) then new[swapped(name)] = d
      else
        local g = K.index[name] and { K.index[name] } or K.groups[name] or K.limbs[name]
        d = Rig.copy(d)
        if g and K.parts[g[1]].side == 0 then
          for _, key in ipairs({ "turn", "x", "bend" }) do d[key] = d[key] and -d[key] end
          if d.bends then
            local bends = {}
            for k, b in ipairs(d.bends) do bends[k] = -b end
            d.bends = bends
          end
          if d.wave then d.wave = { -d.wave[1], d.wave[2], d.wave[3] } end
          if d.to then d.to = { -d.to[1], d.to[2] } end
          if d.bow then d.bow = d.bow == "out" and "in" or "out" end
          if d.art or d.flip ~= nil then
            local flip = d.flip
            if flip == nil then flip = K.rest[g[1]].flip end
            d.flip = not flip
          end
        end
        new[name] = d
      end
    end
    return new
  end

  -- The parts of a limb are turned so that its end comes to `to`; written as `reach`, the angle, and `stretch`.
  local function reach(K, rig, limb, d, deltas)
    local first, second, third = limb[1], limb[2], limb[3]
    local gx, gy = d.to[1] * (K.parts[first].side < 0 and -1 or 1), d.to[2]
    if third then
      -- The last part keeps its angle to the ground.
      local a = K.still_angle[third] - rig.pa[third]
      local vx, vy = rig.ex[third] - rig.px[third], rig.ey[third] - rig.py[third]
      gx, gy = gx - (vx * cos(a) - vy * sin(a)), gy - (vx * sin(a) + vy * cos(a))
    end
    local one, two, three, stretch, sign = solve(rig, limb, gx, gy, third and K.still_angle[third], nil, d.bow)
    local function set(i, more, long)
      deltas[i] = deltas[i] or {}
      deltas[i].reach, deltas[i].stretch = round(rig.v[i][ANGLE] + more), long
    end
    set(first, one, stretch)
    if second then set(second, two, stretch) end
    if third then set(third, three) end
    return sign
  end

  -- The limbs a name means: itself, or the left and the right one.
  local function limbs_of(K, name)
    return K.limbs[name] and { K.limbs[name] } or { K.limbs[name .. "L"] or K.limbs[name .. "R"], K.limbs[name .. "L"] and K.limbs[name .. "R"] }
  end

  local function join(a, b)
    local new = Rig.copy(a)
    for k, v in pairs(b) do new[k] = v end
    return new
  end

  -- What a frame tells each part, from names to indices.
  local function spread(K, frame)
    local deltas, limbs, names, reaching = {}, {}, {}, {}
    local function told(name) return K.index[name] and { K.index[name] } or K.groups[name] end
    for name in pairs(frame) do names[#names + 1] = name end
    -- From the general name to the exact one, so the exact one has the last word.
    local level = {}
    for _, name in ipairs(names) do level[name] = not told(name) and 0 or K.groups[name] and K.groups[name].level or 5 end
    table.sort(names, function(a, b) if level[a] ~= level[b] then return level[a] < level[b] end return a < b end)
    for _, name in ipairs(names) do
      local d = frame[name]
      if d.to or d.bow then
        for _, limb in ipairs(limbs_of(K, name)) do reaching[limb] = join(reaching[limb] or {}, d) end
      end
      local limb = not told(name)
      for _, g in ipairs(limb and limbs_of(K, name) or { told(name) }) do for n, i in ipairs(g) do
        local p, was = K.parts[i], deltas[i] or {}
        local new = join(was, d)
        new.to, new.bow = nil, nil
        local row = p.link and not (K.groups[name] and K.groups[name].link) and not limb and g[2]
        if row then
          new.bend, new.bends, new.wave, new.straight = was.bend, was.bends, was.wave, was.straight
          if d.bend or d.bends or d.wave then new.row = join(was.row or {}, { bend = d.bend, bends = d.bends, wave = d.wave }) end
        end
        if row and p.link > 1 or limb and n > 1 then
          new.x, new.y, new.size = was.x, was.y, was.size
          if limb then new.turn = was.turn end
        end
        deltas[i] = new
      end end
    end
    for i, d in pairs(deltas) do
      local p = K.parts[i]
      if d.row then d.turn = (d.turn or 0) + Rig.row_turn(d.row, p.link, p.links) end
    end
    for limb, d in pairs(reaching) do if d.to then limbs[#limbs + 1] = { limb, d } end end
    table.sort(limbs, function(a, b) return a[1][1] < b[1][1] end)
    return deltas, limbs
  end

  local function curves(d) return d.bend and d.bend ~= 0 or d.bends or d.wave or d.straight and d.straight ~= 0 end

  function Rig.compile_poses(K, raw, tell)
    -- What is wrong with a set that was made here is said of the set it was made from.
    local function say(level, file, text) if file ~= K.plan then tell(level, file, text) end end
    K.asked, K.arts = {}, {}      -- arts: every painting a pose asks for

    -- Reading: like, mirror and from are put in, names and keys are looked at.
    local cleaned = {}
    local function own_frame(node, name, f)
      local key = cleaned[node]
      if not key then key = {} cleaned[node] = key end
      if key[f] then return key[f] end
      local frame, new = node.set[f], { parts = {} }
      if frame ~= nil and type(frame) ~= "table" then say("warning", node.file, ('%s:%d needs a table, { claw = 20 }.'):format(name, f)) end
      local grouped = {}
      for part, d in pairs(type(frame) == "table" and frame or {}) do
        local where = name .. ":" .. f
        if part == "from" and type(d) == "string" or part == "mirror" and type(d) == "boolean" then new[part] = d
        elseif part == "from" or part == "mirror" then
          say("warning", node.file, ('%s: "%s" needs %s.'):format(where, part, part == "from" and 'a frame, "slash:2"' or "true or false"))
        elseif type(part) ~= "string" then say("warning", node.file, ('%s: "%s" isn\'t a part.'):format(where, tostring(part)))
        elseif not (Rig.parse(K.defs, part) or limbs_of(K, part)[1] or K.named[part]) then
          say("warning", node.file, ('%s: there is no part "%s".%s'):format(where, part, Rig.nearest(part, join(K.index, join(K.groups, K.limbs)))))
        else
          if type(d) == "number" then d = { turn = d } end
          if type(d) ~= "table" then say("warning", node.file, ('%s: "%s" needs a number of degrees or a table.'):format(where, part))
          else
            d = Rig.clean(d, FRAME, say, node.file, where .. " " .. part .. ".")
            local limb = limbs_of(K, part)[1]
            -- Turned round it is the other side's.
            local longest = 0
            for _, l in ipairs(limb and limbs_of(K, (Rig.side_of(part))) or {}) do longest = max(longest, #l) end
            longest = max(longest, limb and #limb or 0)
            if d.to and not limb then
              if Rig.parse(K.defs, part) and K.index[part] or K.groups[part] or K.named[part] then
                say("warning", node.file, ('%s: "to" is for a limb, and "%s" is none.%s'):format(where, part, Rig.nearest(part, K.limbs)))
              end
              d.to = nil
            elseif d.to and longest > 3 then
              say("warning", node.file, ('%s: limb "%s" has more than three parts and can\'t reach. Bend it.'):format(where, part))
              d.to = nil
            end
            if d.art then K.arts[#K.arts + 1] = { art = d.art, parts = K.index[part] and { K.index[part] } or K.groups[part] or {}, file = node.file, where = where } end
            if K.named[part] then grouped[#grouped + 1] = part grouped[part] = d else new.parts[part] = d end
          end
        end
      end
      -- What is said of a group is said of each of its parts; what a part is told by its own name wins.
      table.sort(grouped)
      local told = {}
      for _, group in ipairs(grouped) do
        for _, part in ipairs(K.named[group]) do told[part] = join(told[part] or {}, grouped[group]) end
      end
      for part, d in pairs(told) do new.parts[part] = join(d, new.parts[part] or {}) end
      key[f] = new
      return new
    end
    local function source(node, name, other, what)
      local to = other == name and node.below or other ~= name and raw[other]
      if not to then say("warning", node.file, ('%s: %s names the set "%s", which isn\'t there.%s'):format(name, what, other, Rig.nearest(other, raw))) end
      return to or nil
    end
    local function like(node) return type(node.set.like) == "string" and node.set.like or type(node.set.mirror) == "string" and node.set.mirror or nil end
    local frame_of
    local function count(node, name, depth)
      local other = like(node)
      local n = #node.set
      if other and depth < 20 then
        local to = source(node, name, other, node.set.like and "like" or "mirror")
        if to then n = max(n, (count(to, other, depth + 1))) end
      end
      return n
    end
    function frame_of(node, name, f, depth)
      if depth > 20 then
        say("warning", node.file, ("%s: it starts from itself. Take out one \"from\"."):format(name))
        return {}
      end
      local own, base = own_frame(node, name, f), nil
      if own.from then
        local other, k = tostring(own.from):match("^([^:]+):?(%d*)$")
        k = tonumber(k) or 1
        local to = other == name and k ~= f and node or other and source(node, name, other, "from")
        if to and k > count(to, other, 0) then
          say("warning", node.file, ('%s:%d: from names "%s", and "%s" has %d frames.'):format(name, f, own.from, other, count(to, other, 0)))
          to = nil
        end
        base = to and frame_of(to, other, k, depth + 1)
        if base and own.mirror then base = mirrored(K, base) end
      elseif like(node) then
        local other = like(node)
        local to = other == name and node.below or other ~= name and raw[other]
        base = to and f <= count(to, other, 0) and frame_of(to, other, f, depth + 1)
        if base and type(node.set.mirror) == "string" then base = mirrored(K, base) end
      end
      local new = Rig.copy(base or {})
      for name, d in pairs(own.parts) do new[name] = join(new[name] or {}, d) end
      if own.mirror and not own.from then new = mirrored(K, new) end
      return new
    end
    -- Second: where each stands, { set, file }, since a set that is like another has it from there.
    local function options(node, name, depth)
      local new, from = {}, {}
      local other = like(node)
      local to = other and (other == name and node.below or other ~= name and raw[other])
      if to and depth < 20 then
        new, from = options(to, other, depth + 1)
        if type(node.set.mirror) == "string" and new.with then new.with = swapped(new.with) end
      end
      local own = Rig.clean(node.set, SET, say, node.file, name .. ".")
      if own.every or own.step or own.times then new.every, new.step, new.times = nil, nil, nil end
      for k, v in pairs(own) do if type(k) == "string" and k ~= "like" and k ~= "mirror" then new[k], from[k] = v, { name, node.file } end end
      -- One way of keeping time: by the way it goes, going round, or once.
      local kept
      for _, key in ipairs({ "step", "every", "times" }) do
        if kept and new[key] then
          if own[key] then say("warning", node.file, ('%s has %s and %s, and only one can count. It is %s.'):format(name, kept, key, kept)) end
          new[key] = nil
        end
        kept = kept or new[key] and key
      end
      return new, from
    end
    -- The blow a set is like, or it is one itself: that is where its hit belongs.
    local function origin(name)
      local node = raw[name]
      for _ = 1, 20 do
        local other = like(node)
        local to = other ~= name and raw[other]
        if not to or not blow(other, (options(to, other, 0))) then break end
        node, name = to, other
      end
      return node, name
    end

    local function made(name, set, how) raw[name] = { set = set, file = K.plan, made = how } end
    if not raw.strike then
      local roots = {}
      for i, p in ipairs(K.parts) do if p.parent == 0 then roots[p.name] = true end end
      local function jump(y) local f = {} for name in pairs(roots) do f[name] = { y = y } end return f end
      made("strike", { hit = 2, times = { 0.25, 0.12, 0.2 }, jump(-1), jump(3), jump(1) }, "jump")
    end
    if not raw.idle then made("idle", { every = 1, {} }, "rest") end
    local blows = {}
    for name, node in pairs(raw) do
      if type(name) == "string" and not name:find("2$") and not raw[name .. "2"] and not node.made and not name:find("^fire%d$") and blow(name, options(node, name, 0)) then blows[#blows + 1] = name end
    end
    for _, name in ipairs(blows) do made(name .. "2", { mirror = name }, name) end
    if not raw.stand and (raw.down and raw.down.set.times or raw.dead) then
      local from = raw.down and raw.down.set.times and "down" or "dead"
      local set, n, times = {}, count(raw[from], from, 0), options(raw[from], from, 0).times
      for f = 1, n do set[f] = { from = from .. ":" .. n + 1 - f } end
      if type(times) == "table" then
        set.times = {}
        for f = 1, n do set.times[f] = times[n + 1 - f] or times[#times] end
      else set.times = times end
      made("stand", set, from)
    end

    local names = {}
    for name in pairs(raw) do if type(name) == "string" then names[#names + 1] = name end end
    table.sort(names)
    local sets = {}
    for _, name in ipairs(names) do
      local node = raw[name]
      local set, from = options(node, name, 0)
      set.from = from
      set.name, set.made, set.file, set.over = name, node.made, node.file, node.below ~= nil      -- over: its plan has it too
      set.n = count(node, name, 0)
      set.told = {}
      for f = 1, set.n do set.told[f] = frame_of(node, name, f, 0) end
      if set.n == 0 then say("warning", node.file, ('set "%s" has no frames.'):format(name)) set.n, set.told[1] = 1, {} end
      sets[#sets + 1] = set
    end

    -- Which parts are ever bent, and so are strips. An own number of slices counts.
    local function spread_all(told)
      local all = {}
      for f, frame in ipairs(told) do
        local deltas, limbs = spread(K, frame)
        all[f] = { deltas, limbs }
        for i, d in pairs(deltas) do if curves(d) then K.parts[i].slices = K.parts[i].slices or 8 end end
      end
      return all
    end
    for _, set in ipairs(sets) do
      local turned = {}
      for f, frame in ipairs(set.told) do turned[f] = mirrored(K, frame) end
      set.spread, set.turned = spread_all(set.told), spread_all(turned)
    end
    K.joints, K.still, K.order = {}, {}, {}
    for i, p in ipairs(K.parts) do
      p.slices = p.slices or curves(K.rest[i]) and 8 or 1
      K.joints[i] = Rig.layout(K, i)
      K.order[p.rank] = i
    end
    for i in ipairs(K.parts) do K.still[i] = record(K, i, {}) end
    table.sort(K.order, function(a, b)
      if K.still[a].order ~= K.still[b].order then return K.still[a].order < K.still[b].order end
      return K.still[a].rank < K.still[b].rank
    end)

    -- Frames as lists of numbers. `to` is worked out here with the frame's own chest and hips, in the plan's pixels.
    local rig = Rig.bare(K)
    rig.scale = 1
    Rig.pose_rest(rig)
    K.still_angle = Rig.copy(rig.pa)
    -- Where the frame just laid has the foot of a limb, how the limb gets there, and the parts it hangs on.
    local function foot_of(limb, sign, stretch)
      local first, second, third = limb[1], limb[2], limb[3]
      local i = second or first
      local x, y = third and rig.px[third] or rig.ex[i], third and rig.py[third] or rig.ey[i]
      local open = second and round(atan2(rig.px[first] - rig.px[second], rig.py[second] - rig.py[first]) - atan2(rig.px[first] - x, y - rig.py[first])) or 0
      if abs(open) > 0.01 then sign = open < 0 and -1 or 1 end
      local above, q = {}, K.parts[first].parent
      while q > 0 do above[#above + 1] = q q = K.parts[q].parent end
      return { limb = limb, x = x, y = y, angle = rig.pa[third or i], sign = sign, stretch = stretch, above = above }
    end
    local function compiled(all, whole, feet)
      local frames = {}
      for f, one in ipairs(all) do
        local deltas, limbs, signs = one[1], one[2], {}
        if #limbs > 0 then
          local reaching = {}
          for _, l in ipairs(limbs) do for _, i in ipairs(l[1]) do reaching[i] = true end end
          for i in ipairs(K.parts) do
            rig.rec[i] = deltas[i] and not reaching[i] and record(K, i, deltas[i]) or K.still[i]
            rig.v[i] = rig.rec[i].v
          end
          for _, l in ipairs(limbs) do
            Rig.lay(rig)
            signs[l] = reach(K, rig, l[1], l[2], deltas)
            for _, i in ipairs(l[1]) do
              rig.rec[i] = record(K, i, { reach = deltas[i] and deltas[i].reach, stretch = deltas[i] and deltas[i].stretch })
              rig.v[i] = rig.rec[i].v
            end
          end
        end
        local frame = {}
        for i in ipairs(K.parts) do
          if deltas[i] then frame[i] = record(K, i, deltas[i]) elseif whole then frame[i] = K.still[i] end
        end
        for _, l in ipairs(limbs) do frame[l[1][#l[1]]].foot = true end
        if feet and #limbs > 0 then
          for i in ipairs(K.parts) do rig.rec[i] = frame[i] or K.still[i] rig.v[i] = rig.rec[i].v end
          Rig.lay(rig)
          frame.feet = {}
          for k, l in ipairs(limbs) do
            frame.feet[k] = foot_of(l[1], signs[l], deltas[l[1][1]].stretch)
            if Rig.dev.keep then frame.feet[k].told = l[2] end
          end
        end
        frames[f] = frame
      end
      return frames
    end

    K.sets = {}
    for _, set in ipairs(sets) do
      local n, name, file = set.n, set.name, set.file
      local say = set.made and function() end or say
      local function within(key)
        if set[key] and set[key] > n then
          say("warning", set.from[key][2], ('%s.%s is frame %d, and there are %d.'):format(set.from[key][1], key, set[key], n))
          set[key] = nil
        end
      end
      within("warn") within("act") within("after")
      local hits = type(set.hit) == "number" and { set.hit } or set.hit
      if hits then
        local good = {}
        for _, h in ipairs(hits) do
          if h >= 1 and h <= n and h % 1 == 0 and h > (good[#good] or 0) then good[#good + 1] = h
          else say("warning", set.from.hit[2], ('%s.hit is frame %s, and there are %d.'):format(set.from.hit[1], tostring(h), n)) end
        end
        hits = #good > 0 and good or nil
      end
      if not hits and blow(name, set) then
        -- A weapon has fired already when its picture begins.
        local fires = name:find("^fire%d?$")
        hits = { fires and 1 or max(1, n > 2 and n - 1 or n) }
        if FALL[name] and not fires then
          local node, one = origin(name)
          say("warning", node.file, ('%s has no "hit": the frame that is shown when the blow lands. Frame %d is taken.'):format(one, hits[1]))
        end
      end
      set.hit = hits
      if not (set.every or set.step or set.times) then
        if STAND[name] then set.every = 0.5 else set.times = 0.12 end
      end
      if set.times then
        local times = {}
        for f = 1, n do times[f] = type(set.times) == "table" and max(0.01, set.times[f] or set.times[#set.times]) or type(set.times) == "number" and set.times end
        set.times, set.long = times, 0
        for f = 1, n do set.long = set.long + times[f] end
      end
      set.stands = STAND[name]
      -- Which side strikes: said, or the only one the hit names.
      local with, side = set.with, 0
      if with then
        local g = K.index[with] and { K.index[with] } or K.groups[with] or K.limbs[with]
        if not g then
          if not Rig.parse(K.defs, with) and not K.named[with] then
            say("warning", set.from.with[2], ('%s.with: there is no "%s".%s'):format(set.from.with[1], with, Rig.nearest(with, join(K.index, join(K.groups, K.limbs)))))
          end
          set.with = nil
        elseif g then side = K.parts[g[1]].side == K.parts[g[#g]].side and K.parts[g[1]].side or 0 end
      elseif hits then
        -- Of several names on that side the one furthest out.
        local far = 0
        for part in pairs(set.told[hits[1]]) do
          local s = select(2, Rig.side_of(part))
          s = s == "L" and 1 or s == "R" and -1 or 0
          if s ~= 0 then
            if side ~= 0 and side ~= s then side, set.with = 0, nil break end
            local g = K.index[part] and { K.index[part] } or K.groups[part] or K.limbs[part] or {}
            side = s
            if (g[#g] or 0) >= far then far, set.with = g[#g] or 0, part end
          end
        end
      end
      set.side = side
      local whole = set.whole or name:find("^dead") ~= nil
      set.frames = compiled(set.spread, whole, set.stands)
      if side ~= 0 then
        local other = Rig.copy(set)
        other.frames, other.side, other.with = compiled(set.turned, whole, set.stands), -side, set.with and swapped(set.with)
        set.other, other.other = other, set
      end
      set.told, set.spread, set.turned, set.from = nil, nil, nil, nil
      if set.other then set.other.told, set.other.spread, set.other.turned = nil, nil, nil end
      K.sets[name] = set
    end
  end
end
