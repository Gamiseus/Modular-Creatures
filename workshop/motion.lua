-- Live (cursed) mode: the body goes from frame to frame without a stop, as in an animation program, and what lies between two
-- frames can be kept as a frame. Nothing of it is in the files: the game jumps from frame to frame as before.
local Edit = require("edit")

return function(A)
  local pi, floor, deg = math.pi, math.floor, math.deg
  local ANGLE, X, Y, LONG, WIDE, SIZE, STEP = 1, 2, 3, 4, 5, 6, 8      -- a part's numbers, as in rig/pose.lua
  local GOES = { walk = 1, run = 1.3, crawl = 1, swim = 1, fly = 1, burn = 1 }
  A.live = false

  local function set_now() return A.K.sets[A.shown] or A.K.sets.strike end
  -- The frame that follows. The last one of a set that plays once has none.
  local function next_of(set, i) return i < set.n and i + 1 or set.n > 1 and (set.every or set.step) and 1 or nil end
  local function speed_of(set) return A.K.speed * (GOES[A.set] or 1) * (A.set == "run" and A.K.run_from or 1) end
  local function seconds(set, i, scale)
    if set.step then return set.step * scale / math.max(20, speed_of(set)) end
    return set.every or set.times and set.times[i] + (next_of(set, i) and 0 or 0.6) or 0.5
  end

  -- Between -----------------------------------------------------------------------------------------------------------

  local function foot_of(frame, limb) for _, f in ipairs(frame.feet or {}) do if f.limb == limb then return f end end end
  -- A frame with only those feet on the ground that are there in the other one too.
  local function standing(frame, other)
    local feet = {}
    for _, f in ipairs(frame.feet or {}) do if foot_of(other, f.limb) then feet[#feet + 1] = f end end
    return setmetatable({ feet = #feet > 0 and feet }, { __index = frame })
  end

  -- Lays the body where it is at u, 0 to 1, of the way from frame i to the next one. What can't lie between two frames, such as
  -- a layer or another painting, changes in the middle.
  function A.between(rig, i, u)
    local Rig, set = A.Rig, set_now()
    local j = next_of(set, i)
    local near, far, w = set.frames[i], set.frames[j or i], 1 - u
    if not j then w = 1 elseif u >= 0.5 then near, far, w = far, near, u end
    near, far = standing(near, far), standing(far, near)
    Rig.take(rig, far, nil, 0)
    Rig.lay(rig)
    local old = {}
    for k, r in ipairs(rig.rec) do old[k] = r end
    Rig.take(rig, near, nil, 1)
    for k, from in ipairs(rig.from) do
      -- the short way round
      from[ANGLE] = from[ANGLE] + 2 * pi * floor((rig.rec[k].v[ANGLE] - from[ANGLE]) / (2 * pi) + 0.5)
      local r, o = rig.rec[k], old[k]
      if r.high == o.high and r.h ~= o.h or r.alpha ~= o.alpha then
        rig.rec[k] = setmetatable({ h = r.high == o.high and o.h + (r.h - o.h) * w or nil, alpha = o.alpha + (r.alpha - o.alpha) * w }, { __index = r })
      end
    end
    rig.flow_at = w
    Rig.flow(rig, 0)
    Rig.lay(rig)
  end

  -- The same as a frame that can be written: { [name] = turn or { key = value } } -----------------------------------------

  local function tenth(v) v = floor(v * 10 + 0.5) / 10 return v == 0 and 0 or v end
  local AS_THEY_ARE = { "order", "art", "hide", "glow", "flip", "under", "h", "alpha" }
  local NONE = {}
  local function curved(d) return d.bend or d.bends or d.wave or d.straight end

  -- The links of a row that say the same but for their turns are one line, and so are two sides that say the same.
  local function shorter(out)
    local K, names, rows = A.K, A.doc.names, {}
    for _, p in ipairs(K.parts) do
      local name = p.base .. (p.side == 1 and "L" or p.side == -1 and "R" or "")
      local g = p.link == 1 and K.groups[name]
      if g and g[2] and #g == p.links then rows[name] = g end
    end
    for name, g in pairs(rows) do
      local first, bends, alike = out[K.parts[g[1]].name], {}, true
      local rest = type(first) == "table" and Edit.copy(first) or {}
      rest.turn = nil
      for k, i in ipairs(g) do
        local e = out[K.parts[i].name]
        local own = type(e) == "table" and Edit.copy(e) or {}
        bends[k], own.turn = type(e) == "number" and e or own.turn or 0, nil
        alike = alike and e ~= nil and Edit.same(own, rest)
      end
      if alike and not (rest.x or rest.y or rest.size or curved(rest)) then
        for _, i in ipairs(g) do out[K.parts[i].name] = nil end
        rest.bends, out[name] = bends, rest
      end
    end
    local list = {}
    for name in pairs(out) do list[#list + 1] = name end
    for _, name in ipairs(list) do
      local n, base = names[name], name:gsub("L(%d*)$", "%1")
      if n and n.side == 1 and n.other and names[base] and names[base].pair and not out[base] and Edit.same(out[name], out[n.other]) then
        out[base], out[name], out[n.other] = out[name], nil, nil
      end
    end
    return out
  end

  -- What `to` and `bow` have to say for the foot to be where it is now; nil when the leg is stretched or moved by itself too, for
  -- then only its turns can say it.
  local function place_of(rig, foot, a, b, u)
    local K, limb, scale = A.K, foot.limb, rig.scale
    local first, second, third = limb[1], limb[2], limb[3]
    local turned
    for _, p in ipairs({ first, second }) do
      for _, d in ipairs({ a[p] and a[p].told or NONE, b[p] and b[p].told or NONE }) do
        if d.long or d.size or d.x or d.y or d.wide then return nil end
        turned = turned or d.turn
      end
    end
    local one, two = foot_of(a, limb), foot_of(b, limb)
    local x, y = one.x + (two.x - one.x) * u, one.y + (two.y - one.y) * u
    local bow = foot.told.bow
    if turned and second then
      -- which way the knee goes, where the turns may have brought it to the other side
      local s = K.parts[first].side < 0 and -1 or 1
      local gx, gy, px, py = x * scale, y * scale, rig.px, rig.py
      local ex, ey = third and px[third] or rig.ex[second], third and py[third] or rig.ey[second]
      local l1 = math.sqrt((px[second] - px[first]) ^ 2 + (py[second] - py[first]) ^ 2)
      local l2 = math.sqrt((ex - px[second]) ^ 2 + (ey - py[second]) ^ 2)
      local way, aim = math.sqrt((gx - px[first]) ^ 2 + (gy - py[first]) ^ 2), math.atan2(px[first] - gx, gy - py[first])
      local open = math.acos(math.max(-1, math.min(1, (way * way + l1 * l1 - l2 * l2) / math.max(0.01, 2 * way * l1))))
      local out = -math.sin(aim + open) * s > -math.sin(aim - open) * s and 1 or -1
      if foot.sign then bow = foot.sign == out and "out" or "in" end
    end
    if third then
      -- `to` is where its toes would be with the foot as at rest
      local t = K.still_angle[third] - rig.pa[third]
      local vx, vy = (rig.ex[third] - rig.px[third]) / scale, (rig.ey[third] - rig.py[third]) / scale
      x, y = x + vx * math.cos(t) - vy * math.sin(t), y + vx * math.sin(t) + vy * math.cos(t)
    end
    return { tenth(x * (K.parts[first].side < 0 and -1 or 1)), tenth(y) }, bow
  end

  -- by_turns: { [number of its first part] = true } for legs that are written as turns and not by the place of the foot. Gives the legs written by it, too.
  function A.frame_between(i, u, by_turns)
    local K, set, rig, standing_on = A.K, set_now(), A.body(1), {}
    local a, b = set.frames[i], set.frames[next_of(set, i)]
    local near, out, held = u < 0.5 and a or b, {}, {}
    local function mix(x, y) return x + (y - x) * u end
    A.between(rig, i, u)
    -- A foot that stands in both frames is told its place again, so that it can still be dragged.
    for k, foot in ipairs(rig.feet or NONE) do
      local to, bow
      if rig.held[k] and not (by_turns and by_turns[foot.limb[1]]) then to, bow = place_of(rig, foot, a, b, u) end
      if to then
        standing_on[#standing_on + 1] = foot.limb
        for name, limb in pairs(K.limbs) do if limb == foot.limb then out[name] = { to = to, bow = bow } end end
        for n, p in ipairs(foot.limb) do held[p] = n < 3 and "leg" or "foot" end
      end
    end
    for p, part in ipairs(K.parts) do
      local da, db = a[p] and a[p].told or NONE, b[p] and b[p].told or NONE
      if next(da) ~= nil or next(db) ~= nil then
        local rest, v, s = K.rest[p], rig.v[p], part.side < 0 and -1 or 1
        -- the turns of a leg are in the place of its foot already
        local turn, long = held[p] == "leg" and 0 or mix(da.turn or 0, db.turn or 0), mix(da.long or 1, db.long or 1)
        if not held[p] then
          local is = -s * deg(v[ANGLE] + rig.add[p]) - rest.turn
          turn = is + 360 * floor(((da.reach or db.reach) and 0 or turn - is) / 360 + 0.5)
          if da.reach or db.reach then turn = (is + 180) % 360 - 180 end
          long = v[LONG] * rig.far[p] / rest.long
        end
        local e = { turn = tenth(turn), x = tenth(s * v[X]), y = tenth(v[Y]), long = Edit.round("long", long),
          wide = Edit.round("wide", v[WIDE] / rest.wide), size = tonumber(("%.3g"):format(v[SIZE] / rest.size)) }
        if part.slices > 1 and (curved(da) or curved(db)) then
          e.straight = Edit.round("straight", mix(da.straight or 0, db.straight or 0))
          if da.bends or da.wave or db.bends or db.wave then
            e.bends = {}
            for k = 1, #v - STEP do e.bends[k] = tenth(mix(A.Rig.row_turn(da, k, #v - STEP), A.Rig.row_turn(db, k, #v - STEP))) end
          else e.bend = tenth(mix(da.bend or 0, db.bend or 0)) end
        end
        for key, at_rest in pairs(Edit.REST) do if e[key] == at_rest then e[key] = nil end end
        local told = near[p] and near[p].told or NONE
        for _, key in ipairs(AS_THEY_ARE) do e[key] = told[key] end
        if da.h and db.h then e.h = tenth(mix(da.h, db.h)) end
        if type(da.alpha) == "number" and type(db.alpha) == "number" then e.alpha = Edit.round("alpha", mix(da.alpha, db.alpha)) end
        -- named and at rest: it is held there
        local first = next(e)
        if first == nil then e = 0 elseif first == "turn" and next(e, first) == nil then e = e.turn end
        if e ~= 0 or not held[p] then out[part.name] = e end
      end
    end
    return shorter(out), standing_on
  end

  -- That frame, tried out: a leg that wouldn't lie as it does now by the place of its foot is told its turns.
  local function tried(i, u)
    local rig = A.body(1)
    A.between(rig, i, u)
    local seen, frame, legs, turns = A.Rig.dev.parts(rig), nil, nil, {}
    frame, legs = A.frame_between(i, u)
    if #legs == 0 then return frame end
    local back = A.try(function(_, f)
      for name in pairs(f) do f[name] = nil end
      for name, e in pairs(frame) do f[name] = e end
    end)
    for _, limb in ipairs(legs) do
      for _, p in ipairs(limb) do
        local a, b = seen[p], A.lies[p]
        local off = math.max(math.abs(a.x - b.x), math.abs(a.y - b.y), math.abs(a.end_x - b.end_x), math.abs(a.end_y - b.end_y))
        if off > rig.scale * 0.5 then turns[limb[1]] = true end
      end
    end
    back()
    return next(turns) and A.frame_between(i, u, turns) or frame
  end

  -- Playing -------------------------------------------------------------------------------------------------------------

  local play, play_on = A.play, A.play_on
  local function lay()
    local p = A.playing
    A.between(p.rig, p.i, p.u)
    p.rig.x, p.rig.y, p.frame = p.x, p.y, p.i
    p.rig.height = (A.set == "fly" or A.set == "hover") and 24 or 0
  end

  -- Plays, and stops it where it is and lets it go on. again: something was changed meanwhile.
  function A.play(again)
    if not (A.live and A.mode == "poses") then return play(again) end
    if not A.K then return end
    local p = A.playing
    if p and p.live and not again then p.held = not p.held return end
    local was = p and p.live and p or { i = not p and A.frame or 1, u = 0 }
    A.playing = { live = true, i = math.min(was.i, set_now().n), u = was.u, held = was.held, x = was.x or 0, y = was.y or 0, flash = 0, rig = A.body(1) }
    lay()
  end

  function A.play_on(real)
    local p = A.playing
    if not p.live then return play_on(real) end
    p.flash = math.max(0, p.flash - real)
    if p.held then return end
    local set, left, hit = set_now(), math.min(real, 0.1) * A.speed, false
    if GOES[A.set] then p.y = p.y + speed_of(set) * left end
    for _ = 1, 20 do
      local all = seconds(set, p.i, p.rig.scale)
      if left < (1 - p.u) * all then p.u = p.u + left / all break end
      left, p.i, p.u = left - (1 - p.u) * all, next_of(set, p.i) or 1, 0
      for _, h in ipairs(set.hit or NONE) do hit = hit or h == p.i end
    end
    lay()
    if hit then p.flash, p.hit_x, p.hit_y = 0.35, A.Rig.socket(p.rig, A.raw and A.raw.with or "front") end
  end

  -- Stops it at u of the way from frame i.
  function A.scrub(i, u)
    if not A.playing then A.play() end
    local p = A.playing
    if not (p and p.live) then return end
    p.i, p.u, p.held, p.flash = i, u, true, 0
    lay()
  end

  -- An arrow key goes to the frame itself.
  local step_frame = A.step_frame
  function A.step_frame(by)
    local p = A.playing
    if not (p and p.live) then return step_frame(by) end
    A.scrub(by < 0 and p.u > 0 and p.i or (p.i - 1 + by) % set_now().n + 1, 0)
  end

  function A.go_live(on)
    A.live = on
    if A.playing then A.playing = nil A.play() end
  end

  -- What is shown becomes a frame between the two it lies between. The set takes as long as before.
  function A.keep()
    local p = A.playing
    if not (p and p.live) then A.say("Light Live and stop it between two frames first. Then what you see can become a frame.") return end
    p.held = true
    if not A.raw then return A.can_change() end
    local set, i, u = set_now(), p.i, p.u
    local j = next_of(set, i)
    if not j or u < 0.03 or u > 0.97 then A.say(("This is frame %d itself. Stop it on the way to the next one."):format(u > 0.97 and j or i)) return end
    if #A.raw >= 9 then A.say("A set has nine frames at most.", "bad") return end
    A.playing, A.frame, A.View.ghosts = nil, i, true
    local frame = tried(i, u)
    A.add_frame(frame, function(raw)
      if set.times then
        raw.times = {}
        for k = 1, set.n do raw.times[k] = set.times[k] end
        raw.times[i] = math.max(0.01, Edit.round("times", set.times[i] * u))
        table.insert(raw.times, i + 1, math.max(0.01, Edit.round("times", set.times[i] - raw.times[i])))
      else
        local key = set.step and "step" or "every"
        raw[key] = Edit.round("times", set[key] * set.n / (set.n + 1))
      end
    end)
    A.say(("Frame %d is new, %d%% of the way from frame %d to frame %d. Change it like any other."):format(i + 1, u * 100 + 0.5, i, j == 1 and 1 or j + 1), "good")
  end
end
