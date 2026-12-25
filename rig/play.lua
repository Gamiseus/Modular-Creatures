-- A body in time: which frame it shows, from what the rules tell it each step.
return function(Rig)
  local sin, cos, atan2, sqrt, pi = math.sin, math.cos, math.atan2, math.sqrt, math.pi
  local abs, min, max, floor = math.abs, math.min, math.max, math.floor

  -- What the rules tell a body. One table for each, filled anew every frame.
  function Rig.want()
    return { x = 0, y = 0, face = pi / 2, height = 0, depth = 0, ground = "earth", above = false, alpha = 1,
      act = nil, act_id = 0, act_with = nil, act_in = 0, act_phase = 1, act_part = 0, act_x = 0, act_y = 0, act_h = 0, power = 0,
      shot = { 0, 0, 0, 0, 0, 0, 0, 0 }, holds = 0, hold_with = {}, hold_x = {}, hold_y = {}, hold_h = {}, mood = "calm",
      health = 1, pressed = 0, hurt_id = 0, hurt_dx = 0, hurt_dy = 0, hurt_power = 0, burning = false, stunned = false, frozen = 0, wet = false, charges = false,
      gripped = false, grip_x = 0, grip_y = 0, grip_h = 0, lost = {}, alive = 1, dead = nil }
  end

  -- 0 to 1 from a seed, the same each time.
  local function chance(seed, n)
    local v = sin(seed * 12.9898 + n * 78.233) * 43758.5453
    return v - floor(v)
  end

  local function sized(rig)
    local own = rig.kind.look.individuals
    local size = own and type(own.size) == "number" and own.size or 0
    rig.scale = rig.kind.scale * rig.grown * (1 + size * (chance(rig.seed, 1) * 2 - 1))
    rig.light = own and type(own.light) == "number" and own.light * (chance(rig.seed, 2) * 2 - 1) or 0
  end

  local made = 0
  local function new(K, look)
    local rig = Rig.bare(K)
    rig.look = Rig.copy(look or {})
    if not rig.look.seed then made = made + 1 rig.look.seed = made end
    rig.seed = tonumber(rig.look.seed) or 1
    rig.grown = type(rig.look.size) == "number" and rig.look.size > 0 and rig.look.size or 1
    sized(rig)
    -- No two stand or walk in step.
    rig.clock, rig.way, rig.speed = chance(rig.seed, 3) * 60, chance(rig.seed, 4) * 1000, 0
    rig.push, rig.push_x, rig.push_y = 0, 0, 0
    rig.act_id, rig.struck, rig.since, rig.hurt = 0, 0, 0, nil
    rig.shots, rig.lost, rig.losses = { 0, 0, 0, 0, 0, 0, 0, 0 }, {}, 0
    rig.aim_x, rig.aim_y, rig.aimed = {}, {}, {}
    rig.events, rig.happened = {}, 0
    return rig
  end

  function Rig.new(id, look)
    local K = Rig.kinds[id]
    if not K then return nil end
    local rig = new(K, look)
    rig.id = id
    Rig.pose_rest(rig)
    return rig
  end

  local function happen(rig, what, x, y, weight)
    local n = rig.happened + 1
    local e = rig.events[n]
    if not e then e = {} rig.events[n] = e end
    e.what, e.x, e.y, e.weight = what, x, y, weight
    rig.happened = n
  end
  -- What happened in the last step: n, list of { what, x, y, weight }.
  function Rig.events(rig) return rig.happened, rig.events end

  -- The action ---------------------------------------------------------------------------------------------------------

  -- Fits the frames before contact number `struck + 1` into `left` seconds: too little time squeezes them, and leaves out the first.
  local function wind_up(rig, left)
    local set = rig.act
    local hits = set.hit
    local h = rig.struck % #hits + 1
    rig.hit, rig.first = hits[h], h > 1 and hits[h - 1] + 1 or 1
    local times, sum = set.times, 0
    if not times then rig.squeeze = 1 return end
    for f = rig.first, rig.hit - 1 do sum = sum + times[f] end
    rig.squeeze = sum > left and left / sum or 1
    while rig.first < rig.hit - 1 do
      local short = false
      for f = rig.first, rig.hit - 1 do short = short or times[f] * rig.squeeze < 0.03 end
      if not short then break end
      sum = sum - times[rig.first]
      rig.first = rig.first + 1
      rig.squeeze = sum > left and left / sum or 1
    end
  end

  local function begin(rig, want, K)
    rig.act_id, rig.verb, rig.over_act = want.act_id, want.act, false
    rig.act, rig.stands = nil, nil
    rig.struck, rig.since, rig.before, rig.waits = 0, 0, want.act_in or 0, false
    local set = want.act and Rig.find_set(K, want.act)
    if not set then return end
    if set.stands then
      -- An idle in place of a set nobody made: it goes on as it was.
      if set.name ~= "idle" then rig.stands = set end
      return
    end
    local with = want.act_with
    if with and set.other then
      local limb = K.limbs[with] or K.named[with] and K.groups[with]
      local i = K.index[with] or limb and limb[1]
      if i and K.parts[i].side == -set.side and (not limb or K.parts[limb[#limb]].side == -set.side) then set = set.other end
    end
    rig.act = set
    local left, phase = rig.before, want.act_phase or 0
    rig.phased = phase > 0 and (set.warn or set.act or set.after or set.hit and left <= 0 and phase < 4) and true or false
    if set.hit and not rig.phased then
      if left > 0 or phase < 5 then
        rig.waits = true
        wind_up(rig, left)
      else
        -- Taken up again after its contact.
        rig.struck, rig.hit, rig.since = 1, set.hit[#set.hit], -left
      end
    elseif not set.hit then rig.waits = left > 0 end
  end

  local function contact(rig)
    rig.struck = rig.struck + 1
    happen(rig, "contact", rig.x, rig.y, rig.kind.facts.weight)
  end

  -- The frame of a long move, by its phase.
  local function by_phase(rig, want, set)
    local phase, part = want.act_phase or 1, min(0.9999, max(0, want.act_part or 0))
    local hit = set.hit and set.hit[1] or set.n
    local warn = set.warn or 1
    local act = set.act or min(warn + 1, hit)
    local after = set.after or min(hit + 1, set.n + 1)
    local from, to
    if phase <= 1 then from, to = 1, max(1, warn - 1)
    elseif phase == 2 then from, to = warn, max(warn, act - 1)
    elseif phase == 3 then from, to = act, set.act and max(act, hit - 1) or hit - 1      -- with `act` on the hit it is held open
    elseif phase == 4 then from, to = hit, max(hit, after - 1)
    else from, to = after, set.n end
    if phase >= 4 and rig.struck == 0 then
      contact(rig)
      return hit
    end
    if from > to then from = max(1, min(from, set.n + 1) - 1) to = from end
    return from + floor(part * (to - from + 1))
  end

  -- The frame of the action, or nil when it shows none.
  local function act_frame(rig, want, dt)
    local set, left = rig.act, want.act_in or 0
    if rig.phased then
      if want.act then return by_phase(rig, want, set) end
      return nil
    end
    rig.since = rig.since + dt
    local before = rig.before
    rig.before = left
    if not set.hit then
      if want.act and rig.waits and (left <= 0 or left > before + 0.001) then rig.waits = left > 0 contact(rig) end
      if set.every then return floor(rig.since / set.every) % set.n + 1 end
      if set.step then return floor(rig.way / (set.step * rig.scale)) % set.n + 1 end
      local t = rig.since
      for f = 1, set.n do
        t = t - set.times[f]
        if t < 0 then return f end
      end
      return set.n
    end
    if want.act then
      if rig.waits and (left <= 0 or left > before + 0.001) then
        local hit = rig.hit
        contact(rig)
        rig.since = max(0, min(dt, -left))
        rig.waits = left > 0
        if rig.waits then rig.last = hit wind_up(rig, left) end
        return hit
      elseif not rig.waits and left > 0 and left > before + 0.001 then
        rig.waits, rig.last = true, rig.hit
        wind_up(rig, left)
      end
    end
    local times = set.times
    if not times then return rig.waits and rig.first < rig.hit and rig.first or rig.hit end
    if rig.waits then
      -- Counted backwards from the contact.
      local t = 0
      for f = rig.hit - 1, rig.first, -1 do
        t = t + times[f] * rig.squeeze
        if left <= t + 1e-6 then return f end
      end
      if rig.struck > 0 then
        local f, since = rig.last, rig.since
        while f and f <= set.n and f <= (rig.first == 1 and set.n or rig.last) do
          since = since - times[f]
          if since < 0 then return f end
          f = f + 1
        end
      end
      if rig.first < rig.hit then return rig.first end
      return rig.struck > 0 and rig.last or nil
    end
    -- After the contact: the hit and what follows the last hit, at their own times.
    local since, f = rig.since, rig.hit
    while f <= set.n do
      since = since - times[f]
      if since < 0 then return f end
      f = f == rig.hit and max(f, set.hit[#set.hit]) + 1 or f + 1
    end
    rig.over_act = true
    return nil
  end

  -- How it moves or stands -----------------------------------------------------------------------------------------------

  local function stance(rig, want, K)
    local name
    local moving, verb = rig.moving, rig.stands
    if want.gripped then name = "held"
    elseif want.stunned and want.stunned ~= 0 then name = "stun"
    elseif verb then
      if verb.name == "down" and moving and K.sets.crawl then name = "crawl" else return verb end
    elseif want.burning and want.burning ~= 0 and (moving or K.sets.burn) then name = "burn"
    elseif moving then
      local fast = K.speed * K.run_from * (rig.runs and 0.9 or 1)
      rig.runs = rig.speed > fast
      if (want.height or 0) > 8 then name = "fly"
      elseif want.ground == "water" then name = "swim"
      else name = rig.runs and (want.charges and "charge" or "run") or "walk" end
    elseif (want.height or 0) > 8 then name = "hover"
    elseif want.mood == "asleep" then name = "sleep"
    elseif want.mood == "afraid" then name = "cower"
    elseif want.mood == "alert" or want.mood == "angry" then name = "alert"
    else name = "idle" end
    return Rig.find_set(K, name)
  end

  local function stance_frame(rig, set, dt)
    if set ~= rig.under then rig.stood = 0 else rig.stood = rig.stood + dt end
    if set.step then return floor(rig.way / (set.step * rig.scale)) % set.n + 1 end
    if set.every then return floor(rig.clock / set.every) % set.n + 1 end
    local t = rig.stood
    for f = 1, set.n - 1 do
      t = t - set.times[f]
      if t < 0 then return f end
    end
    return set.n
  end

  -- Turning towards things -------------------------------------------------------------------------------------------------

  -- Head number `part`, or the part of that name, turns towards a place until told otherwise; nil for x lets go.
  function Rig.aim(rig, part, x, y)
    local K = rig.kind
    local g
    if type(part) == "number" then g = K.heads[part] else g = K.index[part] or K.groups[part] end
    if type(g) == "number" then rig.aimed[g], rig.aim_x[g], rig.aim_y[g] = x ~= nil, x, y
    else for k = 1, g and #g or 0 do rig.aimed[g[k]], rig.aim_x[g[k]], rig.aim_y[g[k]] = x ~= nil, x, y end end
  end

  local NOTCH = math.rad(3)
  local function round(a) return (a + pi) % (2 * pi) - pi end
  -- True when a part has turned so far that the body has to be laid out again.
  local function turn_parts(rig, dt)
    local K, again = rig.kind, false
    local c, s, most = sin(rig.heading), cos(rig.heading), K.aim_rate * dt
    -- The dead let go, and are straight by their last moment: the corpse is drawn without the aim.
    local left = rig.death and (rig.death.long or 0) - rig.died
    for k = 1, #K.aiming do
      local i = K.aiming[k]
      local all_round = K.aims[i] >= pi
      local wanted, now = 0, rig.turned and rig.turned[i] or 0
      if rig.aimed[i] and not left then
        local dx, dy = rig.aim_x[i] - rig.x, rig.aim_y[i] - rig.y
        -- The place in the body's own axes, from the part's joint.
        local vx, vy = dx * c - dy * s - rig.px[i], dx * s + dy * c - rig.py[i]
        if vx * vx + vy * vy > 1 then
          wanted = round(atan2(-vx, vy) - (rig.pa[i] - rig.aim[i]))
          wanted = max(-K.aims[i], min(K.aims[i], wanted))
        end
      end
      if wanted ~= now or now ~= rig.aim[i] then
        if not rig.turned then rig.turned = {} end
        -- The short way, over its back too when nothing stops it there.
        local way = all_round and round(wanted - now) or wanted - now
        local step = left and max(most, left > 0 and abs(now) * dt / (left + dt) or pi) or most
        if abs(way) <= step then now = wanted else now = round(now + (way < 0 and -step or step)) end
        rig.turned[i] = now
        local off = abs(round(now - rig.aim[i]))
        if off >= NOTCH or now == wanted and off > 0.01 then rig.aim[i] = now again = true end
      end
    end
    return again
  end

  -- Lost parts -------------------------------------------------------------------------------------------------------------

  -- The parts a name in want.lost means: an id of body.parts, a part, a pair, a row or a limb.
  local function meant(K, name)
    local list = K.losing[name]
    if list then return list end
    list = {}
    local names = { name }
    local parts = Rig.sources[K.id] and Rig.sources[K.id][1]
    parts = type(parts) == "table" and type(parts.body) == "table" and parts.body.parts
    for _, p in ipairs(type(parts) == "table" and parts or {}) do
      if type(p) == "table" and p.id == name and p.at then names = type(p.at) == "table" and p.at or { p.at } end
    end
    for _, n in ipairs(names) do
      for _, i in ipairs(K.index[n] and { K.index[n] } or K.groups[n] or K.limbs[n] or {}) do list[#list + 1] = i end
    end
    K.losing[name] = list
    return list
  end

  -- What is gone takes with it what hangs on it. True when something changed.
  local function lose(rig, lost)
    local known, n, changed = rig.lost, 0, false
    if next(lost) == nil and rig.losses == 0 then return false end
    for name, share in pairs(lost) do
      if share >= 1 then
        n = n + 1
        if not known[name] then changed = true end
      end
    end
    if not changed and n == rig.losses then return false end
    for name in pairs(known) do known[name] = nil end
    local parts, gone = rig.kind.parts, rig.gone
    for i = 1, #parts do gone[i] = false end
    for name, share in pairs(lost) do
      if share >= 1 then
        known[name] = true
        local list = meant(rig.kind, name)
        for k = 1, #list do gone[list[k]] = true end
      end
    end
    for i = 1, #parts do
      local q = parts[i].parent
      if q > 0 and gone[q] then gone[i] = true end
    end
    rig.losses = n
    return true
  end

  -- One step -----------------------------------------------------------------------------------------------------------------

  -- The body as it was, on a creature that was compiled anew.
  local function refit(rig, K)
    local fresh = new(K, rig.look)
    fresh.id, fresh.placed, fresh.at_x, fresh.at_y, fresh.stamp = rig.id, rig.placed, rig.at_x, rig.at_y, rig.stamp + 1
    fresh.clock, fresh.way, fresh.hurt, fresh.pinned = rig.clock, rig.way, rig.hurt, nil
    for i = 1, 8 do fresh.shots[i] = rig.shots[i] end
    for k in pairs(rig) do rig[k] = nil end
    for k, v in pairs(fresh) do rig[k] = v end
    Rig.pose_rest(rig)
  end

  -- In a crowd what only flows from pose to pose, or turns, is laid every second frame. A new pose is laid at once.
  Rig.crowd = false
  function Rig.step(rig, dt, want)
    local K = rig.kind
    if rig.id and Rig.kinds[rig.id] ~= K and Rig.kinds[rig.id] then
      K = Rig.kinds[rig.id]
      refit(rig, K)
    end
    rig.happened = 0
    local again = false

    -- Place, and the way it has gone.
    local x, y = want.x, want.y
    if not rig.placed then
      rig.placed, rig.at_x, rig.at_y, rig.height = true, x, y, want.height or 0
      rig.hurt = want.hurt_id
      for i = 1, 8 do rig.shots[i] = want.shot[i] or 0 end
    end
    local heading = K.look.facing == "none" and pi / 2 or want.face
    local dx, dy = x - rig.at_x, y - rig.at_y
    local way = sqrt(dx * dx + dy * dy)
    rig.at_x, rig.at_y = x, y
    local frozen = want.frozen == true and 1 or want.frozen or 0
    if frozen > 0 then dt = 0 end
    if dt > 0 then
      if way > 200 then way = 0 end      -- put somewhere else
      rig.speed = rig.speed + (way / dt - rig.speed) * min(1, dt * 12)
      rig.moving = rig.speed > (rig.moving and 3 or 6)
      rig.way = rig.way + (dx * cos(heading) + dy * sin(heading) < 0 and -way or way)
      rig.clock = rig.clock + dt
    end
    rig.heading = heading
    if frozen ~= rig.frozen then rig.frozen, rig.stamp = frozen, rig.stamp + 1 end
    if (want.height or 0) <= 0.5 and rig.height > 6 then happen(rig, "land", x, y, K.facts.weight) end
    rig.height, rig.above, rig.alpha = want.height or 0, want.above, want.alpha or 1
    if rig.depth ~= (want.depth or 0) or rig.ground ~= want.ground then rig.depth, rig.ground, rig.stamp = want.depth or 0, want.ground, rig.stamp + 1 end
    if lose(rig, want.lost) then again = true end

    -- Being hit.
    if want.hurt_id ~= rig.hurt then
      rig.hurt = want.hurt_id
      if not want.dead then
        if K.sets.hurt then rig.brief, rig.brief_at = K.sets.hurt, -dt
        else
          local l = sqrt(want.hurt_dx ^ 2 + want.hurt_dy ^ 2)
          if l > 0 then rig.push, rig.push_x, rig.push_y = 1, want.hurt_dx / l * K.flinch, want.hurt_dy / l * K.flinch end
        end
      end
    end

    -- A weapon that fired kicks for a moment, and the body shows its set from the frame of the shot on.
    for n = 1, 8 do
      local shot, i = want.shot[n] or 0, K.kicks[n]
      if shot ~= rig.shots[n] then
        rig.shots[n] = shot
        if i then
          if rig.kick[i] <= 0 then again = true end
          rig.kick[i] = 0.08
        end
        local set = K.fires[n]
        if set and not want.dead then
          rig.brief, rig.brief_at = set, -dt
          for f = 1, set.hit[1] - 1 do rig.brief_at = rig.brief_at + set.times[f] end
        end
      elseif i and rig.kick[i] > 0 then
        rig.kick[i] = rig.kick[i] - dt
        if rig.kick[i] <= 0 then again = true end
      end
    end

    -- Dying takes over from everything.
    local under, over, u, o
    if want.dead then
      if not rig.death then
        rig.death = Rig.find_set(K, type(want.dead) == "string" and (K.sets[want.dead] and want.dead or "dead_" .. want.dead) or "dead")
        rig.died, rig.act, rig.stands, rig.brief = 0, nil, nil, nil
        if want.burning and want.burning ~= 0 then rig.burnt = 1 end
      else rig.died = rig.died + dt end
      over = rig.death
      local t = rig.died
      o = over.times and over.n or 1
      for f = 1, over.times and over.n - 1 or 0 do
        t = t - over.times[f]
        if t < 0 then o = f break end
      end
    else
      if rig.death then rig.death, rig.burnt = nil, 0 end
      -- A contact that fell between two steps is shown before anything else begins.
      local late = rig.act and rig.waits and not rig.phased and rig.act.hit and rig.before <= dt and dt > 0
        and (not want.act or want.act_id ~= rig.act_id)
      if late then
        contact(rig)
        rig.waits, rig.since, over, o = false, 0, rig.act, rig.hit
      else
        if want.act and (want.act_id ~= rig.act_id or want.act ~= rig.verb) then begin(rig, want, K)
        elseif not want.act then
          rig.stands, rig.verb = nil, nil
          if rig.act and (rig.waits or rig.phased or not rig.act.hit) then rig.act = nil end
        end
        if rig.act and not rig.over_act then o = act_frame(rig, want, dt) over = o and rig.act end
      end
      if rig.over_act then rig.act = nil end
      -- Being hit or firing, whichever came last. A move goes first: a wound shows after it, a shot is past by then.
      if over then
        if rig.brief ~= K.sets.hurt then rig.brief = nil end
      elseif rig.brief then
        rig.brief_at = rig.brief_at + dt
        local set, t = rig.brief, rig.brief_at
        for f = 1, set.times and set.n or 0 do
          t = t - set.times[f]
          if t < -1e-9 then over, o = set, f break end
        end
        if not over then rig.brief = nil end
      end
      under = stance(rig, want, K)
      u = stance_frame(rig, under, dt)
      if under == rig.under and u ~= rig.under_frame and under.step then happen(rig, "step", x, y, K.facts.weight) end
    end

    rig.x, rig.y = x + rig.push_x * rig.push, y + rig.push_y * rig.push
    if rig.push > 0 then rig.push = max(0, rig.push - dt / 0.15) end

    if frozen == 0 and turn_parts(rig, dt) then rig.due = true end

    if rig.pinned then under, over, u, o = nil, rig.pinned, nil, rig.pinned_frame end
    -- Below the ground its low parts are left out, but a sink or rise of its own says itself what is seen.
    local shown = (over or under).name
    -- At 20 it is all the way down, however tall it is.
    local sunk = (shown == "sink" or shown == "rise") and 0 or rig.depth >= 20 and 1e9 or rig.depth
    if sunk ~= rig.sunk then rig.sunk, rig.stamp = sunk, rig.stamp + 1 end
    if under ~= rig.under or u ~= rig.under_frame or over ~= rig.over_set or o ~= rig.over_frame then
      -- Nothing of the frame below is seen, so nothing has to flow.
      local flow = over and over.smooth or not over and (rig.over_set and rig.over_set.smooth or under.smooth) or K.smooth
      if rig.stamp <= 1 then flow = 0 end
      rig.under, rig.under_frame, rig.over_set, rig.over_frame = under, u, over, o
      Rig.take(rig, under and under.frames[u], over and over.frames[o], flow)
      again = true
    end
    if rig.flowing then Rig.flow(rig, dt) rig.due = true end
    if again or rig.due and (rig.waited or not Rig.crowd) then
      Rig.lay(rig)
      rig.due, rig.waited = false, false
    else rig.waited = rig.due end
  end

  -- True once the death is played; at once for a body nobody saw.
  function Rig.over(rig)
    return rig.death ~= nil and (rig.seen == false or rig.died >= (rig.death.long or 0))
  end

  -- The heading and the turning speed after dt, on the way to `wanted`. T: how slow it is by its weight; limit in degrees a second.
  function Rig.turn(heading, w, wanted, T, limit, dt)
    T = T > 0.1 and T < 100 and T or 1
    local k = 11 / T
    local most = math.rad(limit or min(720, 286 / (T * T)))
    while dt > 0 do
      local h = min(dt, 0.3 / k)
      dt = dt - h
      local d = (wanted - heading + pi) % (2 * pi) - pi
      if abs(d) < math.rad(2) and abs(w) < 0.1 then return heading, 0 end
      w = max(-most, min(most, w + (k * k * d - 2 * k * w) * h))
      heading = heading + w * h
    end
    return heading, w
  end

  function Rig.shift(rig, dx, dy)
    if not rig.placed then return end
    rig.at_x, rig.at_y, rig.x, rig.y = rig.at_x + dx, rig.at_y + dy, rig.x + dx, rig.y + dy
    for i in pairs(rig.aim_x) do rig.aim_x[i], rig.aim_y[i] = rig.aim_x[i] + dx, rig.aim_y[i] + dy end
  end

  -- Where things are ---------------------------------------------------------------------------------------------------------

  local function on_map(rig, x, y)
    local s, c = sin(rig.heading), cos(rig.heading)
    return rig.x + x * s + y * c, rig.y - x * c + y * s
  end

  -- x, y on the map, heading and height of a named place on the body.
  function Rig.socket(rig, name)
    local K = rig.kind
    local socket = K.sockets[name] or Rig.find_socket(K, name)
    local i, tip = socket.part, socket.tip
    if rig.gone[i] then
      -- The stump.
      while K.parts[i].parent > 0 and rig.gone[K.parts[i].parent] do i = K.parts[i].parent end
      local x, y = on_map(rig, rig.px[i], rig.py[i])
      return x, y, rig.heading, rig.height + rig.ph[i]
    end
    local x, y, a = rig.ex[i], rig.ey[i], rig.ea[i]
    if not tip then
      a = rig.pa[i]
      local ax, ay, c, s = socket[1] * rig.sx[i], socket[2] * rig.sy[i], cos(a), sin(a)
      x, y = rig.px[i] + ax * c - ay * s, rig.py[i] + ax * s + ay * c
    end
    x, y = on_map(rig, x, y)
    return x, y, rig.heading + a, rig.height + rig.ph[i]
  end

  -- The i-th of many points spread over the body.
  function Rig.surface(rig, i)
    if rig.n == 0 then return rig.x, rig.y end
    local k = rig.show[(i * 7) % rig.n + 1]
    local u = (i * 0.618034) % 1
    return on_map(rig, rig.px[k] + (rig.ex[k] - rig.px[k]) * u, rig.py[k] + (rig.ey[k] - rig.py[k]) * u)
  end

  -- Radius from its place and the edges on the map; of the trunk, or with `all` of every part and the shadow.
  function Rig.bounds(rig, all)
    local K, most = rig.kind, 0
    local x0, y0, x1, y1 = rig.x, rig.y, rig.x, rig.y
    for k = 1, rig.n do
      local i = rig.show[k]
      if all or K.parts[i].core then
        local g = K.joints[i]
        local down = all and 1.5 + 0.42 * (rig.height + rig.ph[i]) or 0
        local c, sn = cos(rig.pa[i]), sin(rig.pa[i])
        -- Its corners, and its end, which may be bent away from them.
        for n = 1, 5 do
          local x, y = rig.ex[i], rig.ey[i]
          if n < 5 then
            local gx, gy = (n % 2 == 0 and g.x0 or g.x1) * rig.sx[i], (n < 3 and g.y0 or g.y1) * rig.sy[i]
            x, y = rig.px[i] + gx * c - gy * sn, rig.py[i] + gx * sn + gy * c
          end
          x, y = on_map(rig, x, y)
          x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x + down), max(y1, y + down)
          most = max(most, sqrt((x - rig.x) ^ 2 + (y - rig.y) ^ 2))
        end
      end
    end
    return most, x0, y0, x1, y1
  end

  -- Blows ------------------------------------------------------------------------------------------------------------------------

  -- Verb and limb of the n-th blow.
  function Rig.attack(id, n)
    local K = Rig.kinds[id]
    local a = K.attacks[(n - 1) % #K.attacks + 1]
    return a[1], a[2] or Rig.find_set(K, a[1]).with
  end

  -- Whether a blow with this part or limb would swing somebody along whom it holds (Rig.holding). The trunk doesn't count.
  function Rig.holds_with(rig, name)
    local K = rig.kind
    local one = K.index[name or ""]
    local function hangs_on(i, top)
      while K.parts[i].parent > 0 do
        if i == top then return true end
        i = K.parts[i].parent
      end
    end
    for held in pairs(rig.holds or {}) do
      for _, i in ipairs(one and { one } or K.limbs[name] or K.groups[name] or {}) do
        if hangs_on(held, i) or hangs_on(i, held) then return true end
      end
    end
    return false
  end

  -- Seconds before the strike, in it, and from the contact to the end.
  function Rig.natural(id, verb)
    local set = Rig.find_set(Rig.kinds[id], verb)
    if not set.times then return 0, 0, 0 end
    local hit = set.hit and set.hit[1] or set.n
    local act = min(set.act or hit - 1, hit)
    local wind, strike, recover = 0, 0, 0
    for f = 1, set.n do
      if f >= hit then recover = recover + set.times[f]
      elseif f >= act then strike = strike + set.times[f]
      else wind = wind + set.times[f] end
    end
    return wind, strike, recover
  end

  -- Lying still ------------------------------------------------------------------------------------------------------------------

  -- Its look, and "dead:3/tail4": the last frame of its death and the parts that are gone.
  function Rig.rest(rig)
    local set = rig.death or Rig.find_set(rig.kind, "dead")
    local names = {}
    for i, p in ipairs(rig.kind.parts) do
      if rig.gone[i] and not rig.gone[p.parent] then names[#names + 1] = p.name end
    end
    return rig.look, set.name .. ":" .. (set.times and set.n or 1) .. (#names > 0 and "/" .. table.concat(names, ",") or "")
  end

  -- A body in a pose of Rig.rest, at 0, 0 and facing down.
  function Rig.posed(kind, look, pose)
    local K = type(kind) == "table" and kind or Rig.kinds[kind]
    if not K then return nil end
    local rig = new(K, look)
    rig.id = K.id
    local name, frame, gone = tostring(pose or "dead"):match("^([^:/]+):?(%d*)/?(.*)$")
    local set = Rig.find_set(K, K.sets[name] and name or "dead")
    frame = max(1, min(set.n, tonumber(frame) or set.times and set.n or 1))
    for part in (gone or ""):gmatch("[^,]+") do rig.lost[part] = 1 end
    local lost = rig.lost
    rig.lost = {}
    lose(rig, lost)
    Rig.take(rig, nil, set.frames[frame], 0)
    Rig.lay(rig)
    return rig
  end

  -- For the workshop ------------------------------------------------------------------------------------------------------------

  -- Every part as it lies now.
  function Rig.dev.parts(rig)
    local list = {}
    for i, p in ipairs(rig.kind.parts) do
      list[i] = { name = p.name, base = p.base, side = p.side, link = p.link, parent = p.parent, box = p.box, order = rig.rec[i].order, hide = rig.away[i] or rig.rec[i].hide,
        x = rig.px[i], y = rig.py[i], angle = rig.pa[i], sx = rig.sx[i], sy = rig.sy[i], end_x = rig.ex[i], end_y = rig.ey[i], end_angle = rig.ea[i] }
    end
    return list
  end

  -- Holds one frame of a set, over the body at rest; nil for the set lets go.
  function Rig.dev.show(rig, name, frame)
    if Rig.kinds[rig.id] and Rig.kinds[rig.id] ~= rig.kind then refit(rig, Rig.kinds[rig.id]) end
    rig.pinned = name and Rig.find_set(rig.kind, name) or nil
    rig.under, rig.over_set, rig.under_frame, rig.over_frame = nil, nil, nil, nil
    if not rig.pinned then return end
    rig.pinned_frame = max(1, min(rig.pinned.n, frame or 1))
    rig.over_set, rig.over_frame = rig.pinned, rig.pinned_frame
    Rig.take(rig, nil, rig.pinned.frames[rig.pinned_frame], 0)
    Rig.lay(rig)
  end
end
