-- Moves: a warning, the act, one contact and a recovery, on the battle's clock and in the save. What a contact does,
-- the library of moves, guns that fire beside them, and the player's buttons.
return function(C)
  local Moves = {}
  C.Moves = Moves
  local Field, Body                    -- there once the game runs
  local max, min, abs, floor, sqrt = math.max, math.min, math.abs, math.floor, math.sqrt
  local atan2, cos, sin, pi, rad, deg = math.atan2, math.cos, math.sin, math.pi, math.rad, math.deg
  local random = love.math.random
  local lg = love.graphics

  --- By type: { phases, turns, open, release, blow, from, start, step, contact, finish, verb }.
  local library = {}
  Moves.library = library

  -- Small things ----------------------------------------------------------------------------------------------------

  -- A number, or one between the least and the most.
  local function roll(v)
    if type(v) == "table" then return v[1] + (v[2] - v[1]) * random() end
    return v or 0
  end
  local function far(x1, y1, x2, y2) return sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2) end
  -- Between two directions, 0 to pi.
  local function between(a, b) return abs((a - b + pi) % (2 * pi) - pi) end
  local function man(v) return type(v.weapon) == "table" end
  local function height(v) return man(v) and v.creature and v.creature.z or 0 end
  local function shake(x, y, amount) if amount > 0 then C.Hosts.shake(x, y, amount) end end
  -- A handler or an effect may kill, spawn or explode: never in the middle of a loop.
  local function tell(...)
    local event, n = { ... }, select("#", ...)
    Field.after_frame(function() C.emit(unpack(event, 1, n)) end)
  end
  local colours = {}
  local function colour(hex, s)
    if not hex then
      local blood = Field.kind(s).body.blood
      hex = type(blood) == "string" and blood:find("^%x%x%x%x%x%x$") and blood or "8c8c78"
    end
    local c = colours[hex]
    if not c then
      c = { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
      colours[hex] = c
    end
    return c[1], c[2], c[3]
  end

  local function by_id(id)
    for _, s in ipairs(player.deployedTroops) do if s.id == id then return s end end
    for _, v in ipairs(player.deployedVehicles) do if v.id == id then return v end end
  end
  --- Whom the move is meant for, a soldier or a vehicle; nil when he is gone.
  function Moves.foe(s, m)
    if not m.foe then return nil end
    local b = Field.body(s)
    if not b.foe or b.foe.id ~= m.foe then b.foe = by_id(m.foe) end
    local foe = b.foe
    if foe and foe.dead ~= 1 and foe.health > 0 then return foe end
  end

  --- Pixels between the edges of two bodies; a man is a point, a vehicle its hull. Whom it holds is as near as can be.
  function Moves.gap(a, b)
    if C.Links.grips(a, b) then return 0 end
    if not man(b) then
      local x, y, d = Body.hull(b, a.x, a.y)
      return d > 0 and select(3, Body.edge(a, x, y)) or 0
    end
    local x, y = Body.edge(a, b.x, b.y)
    local _, _, d = Body.edge(b, x, y)
    return d
  end

  -- Who is near a spot. The list is used again by the next call.
  local found, count = {}, 0
  local who, both, at_x, at_y, limit
  local function take(v)
    if v == who or v.health <= 0 or not (both or Field.hostile(who, v)) then return end
    if select(3, Body.edge(v, at_x, at_y)) <= limit then count = count + 1 found[count] = v end
  end
  local WIDEST = 200
  --- Everybody of the other side whose body is within radius of a spot (friends: of its own as well): a list, how many.
  function Moves.gather(s, x, y, radius, friends)
    who, both, count, at_x, at_y, limit = s, friends, 0, x, y, radius
    C.near(x, y, radius + max(WIDEST, C.Brain.longest), nil, take)
    for i = #found, count + 1, -1 do found[i] = nil end
    return found, count
  end

  --- In reach by height, and not in a house a big body can't get into.
  local function reachable(s, v)
    local c = man(v) and v.creature
    if c and Field.live(v) and (c.zone == "below" or c.zone == "inside" or c.zone == "down") then return false end
    if C.Links.hidden(v) or abs(height(v) - height(s)) > 40 then return false end
    local body = C.kinds[s.creature.kind].body
    return not man(v) or body.r < 16 or body.houses == "smash" or insideBuilding2(v.x, v.y) <= 0
  end

  Moves.reachable = reachable

  -- A function a creature has for one of its moves. One that fails is left out from then on.
  local function hook(k, key, s, a, b, c)
    local ok, err = pcall(k[key], s, a, b, c)
    if ok then return end
    k[key] = nil
    C.host.failed((s.creature and s.creature.kind or "a creature") .. ": `" .. key .. "` of " .. tostring(k.id) .. " failed and is left out", err)
  end

  -- What stays on somebody --------------------------------------------------------------------------------------------

  --- What a creature did to him and still lasts: plain numbers on the soldier, in the save with him.
  function Moves.mark(v)
    v.creatureMark = v.creatureMark or {}
    return v.creatureMark
  end
  local function at_full_speed(v, e)
    if e.slow then v.speed, e.slow, e.slowed = v.speed + e.slow, nil, nil end
  end
  --- Gives him back what `slow` took, before his speed is written anew.
  function Moves.unslow(v) if v.creatureMark then at_full_speed(v, v.creatureMark) end end
  local function slow(v, share, seconds)
    local e = Moves.mark(v)
    local old = v.speed + (e.slow or 0)
    -- A man's gun takes its weight off his speed: below that he would walk backwards.
    local least = v.creature and Field.live(v) and 0 or min(old, (v.weapon.bulk or 0) + 8)
    local gone = min(old * share, old - least)
    if gone > (e.slow or 0) then v.speed, e.slow = old - gone, gone end
    e.slowed = max(e.slowed or 0, seconds)
  end
  -- A blow moves a body as heavy as its own, and hardly a heavier one.
  local function weight(s, v)
    if not (v.creature and Field.live(v)) then return 1 end
    return min(1, (C.kinds[s.creature.kind].body.r / Field.kind(v).body.r) ^ 2)
  end
  --- Throws him pixels far in a direction, within a quarter of a second.
  function Moves.push(v, dx, dy, pixels)
    local d, e = max(0.001, sqrt(dx * dx + dy * dy)), Moves.mark(v)
    e.px, e.py, e.pt = dx / d * pixels, dy / d * pixels, 0.25
  end
  local function lay_down(v, seconds)
    if v.creature and Field.live(v) then
      local b = Field.body(v)
      b.stagger = max(b.stagger or 0, seconds)
    else
      local e = Moves.mark(v)
      e.down = max(e.down or 0, seconds)
    end
  end
  --- What `gives` says: root, slow and seconds, buff, drops_gun.
  function Moves.give(v, gives)
    if gives.root then
      if v.creature and Field.live(v) then slow(v, 1, gives.root)
      else Moves.mark(v).root = max(Moves.mark(v).root or 0, gives.root) end
    end
    if gives.slow then slow(v, gives.slow, gives.seconds or 4) end
    if gives.buff then QM.Buffs.give(v, gives.buff, gives.seconds and { time = gives.seconds }) end
    if gives.drops_gun then Moves.mark(v).gun = 4 end
  end

  -- One frame of all that. Returns true when nothing is left.
  local function suffer(v, e, dt)
    if v.dead == 1 then at_full_speed(v, e) return true end
    local live = v.creature and Field.live(v)
    -- A forced order has him walk all the same: that step is taken back. Whoever is somewhere else at once was put there.
    if e.root_x and v.moving == 1 and far(v.x, v.y, e.root_x, e.root_y) < 20 then v.x, v.y, v.moving = e.root_x, e.root_y, 0 end
    if e.pt then
      local part = min(1, dt / e.pt)
      local dx, dy = e.px * part, e.py * part
      -- Somebody who stands there stays where he lands; a walking man goes on to where he was going.
      if not live and far(v.x, v.y, v.targetx, v.targety) < 10 then v.targetx, v.targety = v.targetx + dx, v.targety + dy end
      v.x, v.y = max(10, v.x + dx), max(10, min(QM.Camera.height() - 10, v.y + dy))
      e.px, e.py, e.pt = e.px - dx, e.py - dy, e.pt > dt and e.pt - dt or nil
    end
    if e.down then
      e.down = e.down > dt and e.down - dt or nil
      if e.down then
        v.pinned, v.state, v.aim, v.moving = 1, "pinned", 0, 0
        v.actionTimer, v.stateTimer = max(v.actionTimer, 0.3), max(v.stateTimer, 0.3)
      else v.pinned, v.state = 0, "idle" end
    end
    if e.root then
      e.root = e.root > dt and e.root - dt or nil
      v.temporaryStop = e.root and max(v.temporaryStop, 1) or 0
      e.root_x, e.root_y = e.root and v.x, e.root and v.y
    end
    if e.slowed then
      e.slowed = e.slowed - dt
      if e.slowed <= 0 then at_full_speed(v, e) end
    end
    if e.gun then
      e.gun = e.gun > dt and e.gun - dt or nil
      if not live then v.weapon.jammed = e.gun and 1 or 0 end
    end
    if e.bleeding then
      e.tick = (e.tick or 0) + dt
      if e.tick >= 1 then
        e.tick, e.bleeding = e.tick - 1, e.bleeding > 1 and e.bleeding - 1 or nil
        local amount, by = e.bleed, e.by and by_id(e.by)
        Field.after_frame(function() QM.Damage.deal(v, amount, { kind = "bleed", by = by, weapon = e.weapon }) end)
      end
    end
    return not (e.pt or e.down or e.root or e.slowed or e.gun or e.bleeding)
  end

  -- What a contact does ------------------------------------------------------------------------------------------------

  local blows = {}
  -- A vehicle takes it as a small charge against armour, without the smoke, the shaking and the flash of one.
  local function wreck(s, v, amount)
    amount = max(1, floor(amount + 0.5))
    local id = "creatures:blow_" .. amount
    if not blows[id] then
      blows[id] = true
      QM.Explosions.register({ id = id, size = 0.01, atRadius = 40, atDamage = amount, blastRadius = 0, blastDamage = 1, demoRadius = 0,
        fragRadius = 1, fragDamage = 1, moraleHit = 0, stunRange = 0, stunTime = 1, crater = 0, sound = "metalSlam", sounds = 1 })
    end
    local lists = { player.particles, player.topParticles }
    local before, top, timer, flash = { #lists[1], #lists[2] }, screenShake, screenShakeTimer, ambientLightFlash
    createExplosion(id, v.x, v.y, s)
    screenShake, screenShakeTimer, ambientLightFlash = top, timer, flash
    if v.health <= 0 or v.dead == 1 then return end
    for n, list in ipairs(lists) do
      for i = #list, before[n] + 1, -1 do
        if not tostring(list[i].typez):find("^spark") then table.remove(list, i) end
      end
    end
  end

  -- Something on the ground that does `gives` to whoever of the other side stands in it.
  local LEFT = "creature_left"
  local function leave(s, m, x, y)
    local k = Moves.keys(s.creature.kind, m.id)
    local w = k and k.leaves
    if not w then return end
    C.Hosts.room_for(LEFT, 300, "move")
    QM.Decals.add(LEFT, x, y, random() * 2 * pi, 10, { kind = s.creature.kind, move = m.id, by = s.id, side = s.faction,
      radius = w.radius or 40, left = w.seconds or 20, color = w.color or "5c5a46" })
  end

  --- All a contact can carry, for one victim: a man, a creature or a vehicle. k: the numbers; share: of the damage;
  --- x, y: where the push comes from, its own place when unset. Returns whether he was hit.
  function Moves.hit(s, v, k, m, share, x, y)
    if s.creature == nil then return false end
    share = share or 1
    if not Field.hostile(s, v) then share = share * (k.friends or 0) end
    if share <= 0 then return false end
    if not man(v) then
      local amount = roll(k.vehicle) * share
      if amount <= 0 then return false end
      Field.after_frame(function() if v.dead ~= 1 and v.health > 0 then wreck(s, v, amount) end end, true)
      return true
    end
    local c, up = s.creature, v.health > 10
    local weapon = c.kind .. "/" .. m.id
    if k.damage then
      local taken = QM.Damage.deal(v, roll(k.damage) * share, { kind = "melee", by = s, weapon = weapon })
      if taken > 0 then
        if v.dead == 0 and taken >= 8 then spawnBlood(v) end
        if k.drain and s.dead == 0 then s.health = min(s.maxHealth, s.health + taken * k.drain) end
      end
      if up and (v.dead == 1 or v.health <= 10) then c.kills = (c.kills or 0) + 1 end
    end
    if v.dead == 1 or v.health <= 10 then return true end
    local heavy = weight(s, v)
    local push, down = roll(k.push) * heavy, roll(k.down)
    if push > 1 then
      local dx, dy = v.x - (x or s.x), v.y - (y or s.y)
      if dx == 0 and dy == 0 then dx = 1 end
      Moves.push(v, dx, dy, push)
    end
    if down > 0 and heavy >= 0.4 then lay_down(v, down) end
    if k.bleed then
      local e = Moves.mark(v)
      e.bleed, e.bleeding, e.by, e.weapon = roll(k.bleed), 5, s.id, weapon
    end
    if k.burn and random(100) <= k.burn then QM.Fire.light(v, s) end
    if k.gives then Moves.give(v, k.gives) end
    return true
  end
  local function drop(list, v) list[#list + 1] = v end
  -- Everybody within radius of a spot. cover: the game's save against a blast helps him.
  local function area(s, m, k, x, y, radius, cover)
    local hits, list, n = {}, Moves.gather(s, x, y, radius, (k.friends or 0) > 0)
    local near = {}
    for i = 1, n do near[i] = list[i] end
    local blast = cover and { x = x, y = y, fragRadius = radius, blastRadius = radius, tag = "creature" }
    for _, v in ipairs(near) do
      if reachable(s, v) and not (blast and blastSave(v, blast)) and Moves.hit(s, v, k, m, 1, x, y) then drop(hits, v) end
    end
    if roll(k.vehicle) > 0 then
      for _, v in ipairs(player.deployedVehicles) do
        if v.dead ~= 1 and Field.hostile(s, v) and select(3, Body.hull(v, x, y)) <= radius and Moves.hit(s, v, k, m) then drop(hits, v) end
      end
    end
    leave(s, m, x, y)
    return hits
  end

  -- The runner -----------------------------------------------------------------------------------------------------------

  local plain = {}                     -- the library's own numbers, for a creature that doesn't list a move
  --- The numbers of a move of that kind of creature, every default filled in; nil: there is no such move.
  function Moves.keys(kind_id, id)
    local kind = C.kinds[kind_id]
    if not kind then return nil end
    local k = kind.moves[id]
    if k then return k end
    if not C.Keys.move[id] then return nil end
    local own = plain[kind] or {}
    plain[kind] = own
    if not own[id] then
      local one = { id = kind.id, body = kind.body, facts = kind.facts, facing = kind.facing, moves = { { type = id, id = id } } }
      C.Keys.fill_moves(one)
      own[id] = one.moves[1]
    end
    return own[id]
  end
  setmetatable(plain, { __mode = "k" })
  --- The numbers of a move that runs, and its type's functions; nil when the creature has another by that name now, as
  --- after an update of its pack.
  function Moves.running(c, m)
    local k = Moves.keys(c.kind, m.id)
    if k and k.type == m.type then return k, library[k.type] end
  end

  --- Fixes where it goes: the foe's place, or where he will be after `lead` seconds; no further than most.
  function Moves.aim(s, m, lead, most)
    local x, y, foe = m.x, m.y, Moves.foe(s, m)
    if foe then
      x, y = foe.x, foe.y
      if lead and foe.moving == 1 and foe.targetx then
        local d = far(x, y, foe.targetx, foe.targety)
        local step = min(d, foe.speed * lead)
        if d > 0 then x, y = x + (foe.targetx - x) / d * step, y + (foe.targety - y) / d * step end
      end
    end
    local d = far(s.x, s.y, x, y)
    if most and d > most then x, y = s.x + (x - s.x) * most / d, s.y + (y - s.y) * most / d end
    m.from = { x = s.x, y = s.y, z = s.creature.z, h = s.creature.h }
    m.targetx, m.targety = x, y
    return far(s.x, s.y, x, y)
  end

  -- A phase's length: the library's rule, the creature's number, or what its pose takes.
  local PART = { warn = 1, act = 2, recover = 3 }
  local function seconds(s, m, k, def, phase)
    local own = def.phases and def.phases[phase]
    if type(own) == "function" then return max(0, (own(s, m, k))) end   -- one value: a guarded one gives two
    if k[phase] or own then return k[phase] or own end
    if not m.verb then return 0 end
    local wind, strike, recover = C.Rig.natural(s.creature.kind, m.verb)
    if wind + strike + recover <= 0 then wind, strike, recover = 0.25, 0.12, 0.45 end
    -- Whoever is warned has to have a chance.
    if k.mark then wind = max(0.25, wind) end
    return PART[phase] == 1 and wind or PART[phase] == 2 and strike or recover
  end

  local function over(s, c, m, how, def, k)
    c.move = nil
    local b = Field.body(s)
    b.foe = nil
    if how == "broken" and (m.phase == "go" or m.phase == "face" or m.phase == "warn") and c.cool[m.id] then c.cool[m.id] = c.cool[m.id] / 2 end
    if def and def.finish then def.finish(s, m, how, k) end
    if k and k.on_end then Field.after_frame(function() if k.on_end then hook(k, "on_end", s, how) end end) end
    tell("move_end", s, m.id, how)
  end

  local function enter(s, c, m, k, def, phase)
    m.phase, m.hp = phase, s.health
    if phase == "warn" then
      m.len = m.wind
      if k.on_warn then Field.after_frame(function() if k.on_warn then hook(k, "on_warn", s) end end) end
      if k.mark then tell("warning", s, m.id, m.targetx or m.x, m.targety or m.y) end
    elseif phase == "act" then
      m.strike, m.done = seconds(s, m, k, def, "act"), false
      m.len = m.strike
    elseif phase == "recover" then m.len = seconds(s, m, k, def, "recover") end
    m.t = m.t + m.len
  end

  -- An angle beyond which it turns before it warns; nil: it needn't face anything.
  local function front(kind, def, k)
    if def.turns == false or kind.body.rooted or kind.facing == "none" then return nil end
    local arc = k.arc or 70
    if arc < 360 then return rad(arc) / 2 end
  end

  --- Starts a move, listed by the creature or not. more: fields for s.creature.move. False when it can't.
  function Moves.start(s, id, x, y, foe, more)
    if not Field.live(s) or s.creature.move then return false end
    local c, kind = s.creature, Field.kind(s)
    local k = Moves.keys(c.kind, id)
    local def = k and library[k.type]
    if not def or Body.gone(s, k.with) or Body.forbids(s, id) then return false end
    if def.from then
      if not def.from(c) then return false end
    elseif c.zone == "held" then
      -- In somebody's grip it does only what is meant for that; in the saddle, all it can.
      if not c.rides and not k.use.held then return false end
    elseif c.zone ~= "ground" and c.zone ~= "low" and c.zone ~= "air" then return false end
    if foe and C.Links.grips(s, foe) then x, y = s.x + cos(c.h) * 30, s.y + sin(c.h) * 30
    elseif foe then x, y = foe.x, foe.y end
    local m = { id = id, type = k.type, phase = "warn", t = 0, len = 0, n = 1, foe = foe and foe.id,
      x = x or s.x + cos(c.h) * 50, y = y or s.y + sin(c.h) * 50 }
    for key, v in pairs(more or {}) do m[key] = v end
    if def.walks then m.walks = true end
    if def.start and def.start(s, m, k) == false then return false end
    local verb, with = def.verb, nil
    if type(verb) == "function" then verb, with = verb(s, m, k) end
    m.verb, m.with = k.verb or verb, k.with or with
    m.power, m.ordered = roll(k.damage) / 40, c.order ~= nil
    -- Worked out ahead for the picture; where it goes is fixed only when the act begins.
    local tx, ty, from = m.targetx, m.targety, m.from
    m.wind, m.strike = seconds(s, m, k, def, "warn"), seconds(s, m, k, def, "act")
    m.targetx, m.targety, m.from = tx, ty, from
    c.act_id, c.move = c.act_id + 1, m
    Field.body(s).had = s.health
    c.cool[id] = k.use.every
    local arc = front(kind, def, k)
    if m.phase == "go" then m.t, m.len = 12, 12
    elseif arc and between(atan2(m.y - s.y, m.x - s.x), c.h) > arc then
      m.phase, m.hp = "face", s.health
      m.len = min(1.5, deg(between(atan2(m.y - s.y, m.x - s.x), c.h) - arc) / kind.body.turn + 0.1)
      m.t = m.len
    else enter(s, c, m, k, def, "warn") end
    tell("move_start", s, id)
    return true
  end

  --- What a dying creature still does, with `dying` in a move's `use`.
  local function last_act(s, c)
    local burst = c.burst              -- it is dying of that already
    for _, k in ipairs(C.kinds[c.kind].moves) do
      local def = library[k.type]
      if k.use.dying and def and def.contact and not (k.type == "burst" and burst) then
        if k.type == "burst" then c.burst = true end
        local m = { id = k.id, type = k.type, x = s.x, y = s.y, h = c.h, n = 1, dying = true, foe = c.foe }
        Field.after_frame(function() C.emit("move_contact", s, m.id, def.contact(s, m, k) or {}, m.x, m.y) end, true)
      end
    end
  end
  --- Ends its move; true when it did. Between the warning and the contact only death, undressing and a new body do,
  --- but for moves that are held (rush, guard, hide). sure: also then.
  function Moves.stop(s, how, sure)
    local c = s.creature
    if how == "dead" then last_act(s, c) end
    local m = c.move
    if not m then return false end
    local k, def = Moves.running(c, m)
    if def and m.phase == "act" and not def.open and not sure and how ~= "dead" and how ~= "undressed" and how ~= "held" then return false end
    over(s, c, m, how or "broken", def, k)
    return true
  end

  local function contact(s, c, m, k, def)
    m.done = true
    if not def.contact then return end
    Field.after_frame(function()
      if not Field.live(s) then return end
      local victims = def.contact(s, m, k)
      if victims == false then return end
      victims = type(victims) == "table" and victims or {}
      if #victims > 0 then m.hit = true end
      if k.on_contact then hook(k, "on_contact", s, victims, m.targetx or m.x, m.targety or m.y) end
      C.emit("move_contact", s, m.id, victims, m.targetx or m.x, m.targety or m.y)
    end)
  end

  -- What the end of a phase brings.
  local function advance(s, c, m, k, def)
    if m.phase == "face" then return enter(s, c, m, k, def, "warn") end
    if m.phase == "warn" then return enter(s, c, m, k, def, "act") end
    if m.phase == "act" then
      if not m.done then contact(s, c, m, k, def) end
      local times = def.blows and def.blows(s, m, k) or 1
      if m.n < times then
        m.n = m.n + 1
        if def.verb and def.new_limb then
          c.act_id, m.verb, m.with = c.act_id + 1, def.verb(s, m, k)
          m.verb, m.with = k.verb or m.verb, k.with or m.with
        end
        return enter(s, c, m, k, def, "act")
      end
      return enter(s, c, m, k, def, "recover")
    end
    return over(s, c, m, def.blow and not m.hit and "missed" or "done", def, k)
  end

  -- Walks towards a spot, turning as its body can.
  local function walk(s, x, y, speed, dt)
    local c, b, kind = s.creature, Field.body(s), Field.kind(s)
    local dx, dy = x - s.x, y - s.y
    local d = sqrt(dx * dx + dy * dy)
    if d < 1 then return 0 end
    c.h, b.w = C.Rig.turn(c.h, b.w, atan2(dy, dx), kind.facts.T, kind.body.turn, dt)
    local step = min(d, speed * max(0, cos(c.h) * dx / d + sin(c.h) * dy / d) * dt)
    s.x, s.y, s.moving = s.x + cos(c.h) * step, s.y + sin(c.h) * step, 1
    return step
  end

  Moves.walk = walk

  local passing, fire_guns           -- below
  function Moves.step(s, c, dt)
    for id, left in pairs(c.cool) do if left > 0 then c.cool[id] = left - dt end end
    local b = Field.body(s)
    passing(s, c, b, dt)
    fire_guns(s, c, b, dt)
    local m = c.move
    if not m then return end
    local k, def = Moves.running(c, m)
    if not def then return over(s, c, m, "broken") end
    local early = m.phase == "face" or m.phase == "warn"
    if early or def.timid then
      local lost = ((m.hp or s.health) - s.health) / s.maxHealth * 100
      local sudden = ((b.had or s.health) - s.health) / s.maxHealth * 100
      if def.timid and lost > 0 or early and not def.steady and (sudden > k.break_at or lost > 25 or b.stagger or b.cower or s.confused > 0) then
        b.had = s.health
        return over(s, c, m, "broken", def, k)
      end
    end
    b.had = s.health
    if m.phase == "act" and def.open and not def.follows and not m.walks and c.order and not m.ordered then return over(s, c, m, "broken", def, k) end
    if early or def.blow or m.phase == "go" then
      local foe = Moves.foe(s, m)
      if foe and C.Links.grips(s, foe) then m.x, m.y = s.x + cos(c.h) * 30, s.y + sin(c.h) * 30
      elseif foe then m.x, m.y = foe.x, foe.y end
    end
    m.t = m.t - dt
    if m.phase == "go" then
      local most = k.use.range and k.use.range[2] or k.far or Field.kind(s).body.reach
      if m.t <= 0 then return over(s, c, m, "broken", def, k) end
      if select(3, Body.edge(s, m.x, m.y)) > most then walk(s, m.x, m.y, s.speed * Body.pace(s), dt)
      else m.t = 0 enter(s, c, m, k, def, "warn") end
    elseif m.phase == "face" then
      local arc = front(Field.kind(s), def, k)
      m.wait = (m.wait or 0) + dt
      -- After two seconds more it goes on all the same, and strikes where it looks.
      if arc and between(atan2(m.y - s.y, m.x - s.x), c.h) > arc and m.wait < m.len + 2 then m.t = max(m.t, 0.001) else m.t = 0 end
    end
    if def.step then
      local how = def.step(s, m, dt, k)
      if c.move ~= m then return end
      if how == "next" then m.t = min(m.t, 0)
      elseif how then return over(s, c, m, how, def, k) end
    end
    while c.move == m and m.t <= 0 do
      -- The end of an act is always gone through, however long the frame.
      if m.phase == "act" and def.step then
        local late = m.t
        m.t = 0
        def.step(s, m, 0, k)
        m.t = late
        if c.move ~= m then return end
      end
      advance(s, c, m, k, def)
    end
  end

  local NUMBER = { go = 1, face = 1, warn = 2, act = 3, recover = 5 }
  function Moves.fill(s, c, want)
    local m = c.move
    want.act_id = c.act_id
    want.charges = m ~= nil and m.type == "charge" and m.phase == "act"
    if not m or not m.verb or m.phase == "go" then
      want.act, want.act_with, want.act_in, want.act_phase, want.act_part = nil, nil, 0, 1, 0
      return
    end
    local def = library[m.type]
    local t, part = max(0, m.t), m.len > 0 and max(0, min(1, 1 - m.t / m.len)) or 1
    want.act, want.act_with, want.act_phase, want.act_part = m.verb, m.with, NUMBER[m.phase], part
    if m.phase == "recover" then want.act_in = m.t - m.len
    elseif m.phase == "act" then want.act_in = t
    elseif m.phase == "warn" then want.act_in = t + m.strike
    else want.act_in = t + m.wind + m.strike end
    if def and def.release then
      -- Its picture is done when the thing leaves it.
      if m.phase == "act" then want.act_in, want.act_phase = t - m.len, 5
      elseif m.phase == "recover" then want.act_in = want.act_in - m.strike
      else want.act_in = want.act_in - m.strike end
    elseif m.since then want.act_in, want.act_phase = -m.since, 3 end
    want.act_x, want.act_y, want.act_h, want.power = m.targetx or m.x, m.targety or m.y, 12, m.power
  end

  -- The library: blows ------------------------------------------------------------------------------------------------------

  -- The weapon this blow is struck with, when the creature has any that strike: each in turn whose limb is still there.
  local function weapon_of(s, n)
    local list, there = Field.kind(s).weapons or {}, 0
    for _, w in ipairs(list) do if w.blow and not Body.gone(s, w.with) then there = there + 1 end end
    if there == 0 then return nil end
    n = (n - 1) % there + 1
    for i, w in ipairs(list) do
      if w.blow and not Body.gone(s, w.with) then
        n = n - 1
        if n == 0 then return w, i end
      end
    end
  end
  local function limb(s, m)
    local c, rig = s.creature, Field.body(s).rig
    local verb, with
    -- A limb that holds somebody is passed over, unless eight blows on there is still no other.
    for _ = 1, rig.holds and 8 or 1 do
      c.blows = (c.blows or 0) + 1
      verb, with = C.Rig.attack(c.kind, c.blows)
      local w, i = weapon_of(s, c.blows)
      m.weapon = i
      if w then verb, with = w.blow.verb or verb, w.with or with end
      if not C.Rig.holds_with(rig, with) then break end
    end
    return verb, with
  end
  -- The blow's numbers, over those of the move.
  local function numbers(s, m, k)
    local w = m.weapon and (C.kinds[s.creature.kind].weapons or {})[m.weapon]
    if not (w and w.blow) then return k end
    return setmetatable({}, { __index = function(_, key)
      local v = w.blow[key]
      if v == nil then v = k[key] end
      return v
    end })
  end
  local function in_arc(s, v, arc)
    local d = far(s.x, s.y, v.x, v.y)
    return arc >= 360 or d < 4 or C.Links.grips(s, v) or between(atan2(v.y - s.y, v.x - s.x), s.creature.h) <= rad(arc) / 2
  end
  Moves.in_arc = in_arc
  -- Of a swarm only those bodies strike that still stand.
  local function standing(s)
    local pack = Field.kind(s).bodies
    return pack and C.Hosts.standing(s) / (pack.count + (pack.kind == "self" and 0 or 1)) or 1
  end
  local function strike(s, m, k)
    k = numbers(s, m, k)
    local hits, struck = {}, {}
    local foe = Moves.foe(s, m)
    local function blow(v)
      m.hit = true                     -- somebody was there, even if he wards it off
      struck[v] = true
      if random(100) > k.hit then return end
      if k.parry and man(v) and not v.creature and random(100) <= (v.skill or 0) / 2 then return end
      if Moves.hit(s, v, k, m, standing(s)) then drop(hits, v) end
    end
    if foe and Moves.gap(s, foe) <= k.reach + 0.5 and in_arc(s, foe, k.arc) and reachable(s, foe) then blow(foe) end
    local left = floor(k.victims) - (next(struck) and 1 or 0)
    if left > 0 then
      local _, n = Moves.gather(s, s.x, s.y, C.kinds[s.creature.kind].body.r + k.reach, (k.friends or 0) > 0)
      local near = {}
      for i = 1, n do near[i] = found[i] end
      for _ = 1, left do
        local best, least
        for _, v in ipairs(near) do
          local d = Moves.gap(s, v)
          if not struck[v] and v.health > 10 and d <= k.reach and (not best or d < least) and in_arc(s, v, k.arc) and reachable(s, v) then best, least = v, d end
        end
        if not best then break end
        blow(best)
      end
    end
    leave(s, m, m.x, m.y)
    return hits
  end
  library.strike = { blow = true, verb = limb, contact = strike }
  library.bite = { blow = true, contact = strike }
  library.sweep = { blow = true, contact = strike }
  library.flurry = { blow = true, verb = limb, new_limb = true, contact = strike, blows = function(_, _, k) return k.blows end,
    phases = { act = function(s, m, k)
      if m.n > 1 then return k.every end
      return k.act or select(2, C.Rig.natural(s.creature.kind, m.verb or "strike"))
    end } }

  local function on_ground(c) return c.zone == "ground" or c.zone == "low" end
  library.slam = { blow = true, verb = "slam", from = on_ground,
    contact = function(s, m, k)
      local h = s.creature.h
      local x, y = s.x + cos(h) * k.ahead, s.y + sin(h) * k.ahead
      shake(x, y, k.shake)
      return area(s, m, k, x, y, k.radius, true)
    end }

  -- Going at them -----------------------------------------------------------------------------------------------------------

  local function house(x, y) return insideBuilding2(x, y) > 0 end
  local function known(list, id)
    for i = 1, #list do if list[i] == id then return true end end
    return false
  end
  local function touch(s, m, k, v)
    m.hit = true
    s.creature.act_id, m.verb, m.since = s.creature.act_id + 1, k.verb or "gore", 0
    local h, x, y = s.creature.h, s.x, s.y
    Field.after_frame(function()
      if not Field.live(s) then return end
      if Moves.hit(s, v, k, m) then
        local e = man(v) and v.creatureMark
        if e and e.pt then
          -- Aside, out of its way.
          local side = cos(h) * (v.y - y) - sin(h) * (v.x - x) < 0 and -1 or 1
          Moves.push(v, cos(h) * 0.5 - sin(h) * side, sin(h) * 0.5 + cos(h) * side, sqrt(e.px ^ 2 + e.py ^ 2))
        end
        if k.on_contact then hook(k, "on_contact", s, { v }, v.x, v.y) end
        C.emit("move_contact", s, m.id, { v }, v.x, v.y)
      end
    end)
  end
  library.charge = { blow = true, verb = "paw", from = on_ground, shape = "lane",
    phases = { recover = function(_, m, k) return m.hit and k.recover or k.recover_miss end },
    step = function(s, m, dt, k)
      if m.phase ~= "act" then return end
      local body, h = Field.kind(s).body, s.creature.h
      if not m.way then m.way, m.struck, m.speed, m.verb = 0, {}, s.speed, nil end
      if not m.most then m.most = min(k.far, far(s.x, s.y, m.x, m.y) + 80) end
      if m.since then
        m.since = m.since + dt
        if m.since > 0.35 then m.since, m.verb = nil, nil end
      end
      m.speed = min(s.speed * Body.pace(s) * k.faster, m.speed + s.speed * k.faster * dt / 0.6)
      local d = m.speed * dt
      local x, y = s.x + cos(h) * d, s.y + sin(h) * d
      if house(x + cos(h) * body.r, y + sin(h) * body.r) and not house(s.x, s.y) then
        if body.houses ~= "smash" then return "next" end
        m.crash = (m.crash or 0) - dt
        if m.crash <= 0 then
          m.crash = 1
          Field.after_frame(function() destruction(x + cos(h) * body.r, y + sin(h) * body.r, body.r) shake(x, y, 6) end)
        end
      end
      if y < 10 or y > QM.Camera.height() - 10 or x < 10 then return "next" end
      for _, v in ipairs(player.deployedVehicles) do
        if v.dead ~= 1 and select(3, Body.hull(v, x, y)) < body.r then
          if Field.hostile(s, v) then touch(s, m, k, v) end
          return "next"
        end
      end
      s.x, s.y, s.moving, m.way = x, y, 1, m.way + d
      local list, n = Moves.gather(s, x, y, body.r + 2, true)
      for i = 1, n do
        local v = list[i]
        if not known(m.struck, v.id) and reachable(s, v) then
          drop(m.struck, v.id)
          if Field.hostile(s, v) then
            touch(s, m, k, v)
            if not k.through or v.creature and Field.live(v) and Field.kind(v).body.r >= 30 then return "next" end
          elseif weight(s, v) >= 0.4 then
            local side = cos(h) * (v.y - y) - sin(h) * (v.x - x) < 0 and -1 or 1
            Moves.push(v, -sin(h) * side, cos(h) * side, body.r)
          end
        end
      end
      if m.way >= m.most then return "next" end
    end }

  -- Whether a house stands on the way.
  local function crosses(x1, y1, x2, y2)
    local d = far(x1, y1, x2, y2)
    for a = 20, d, 20 do if house(x1 + (x2 - x1) * a / d, y1 + (y2 - y1) * a / d) then return true end end
    return false
  end
  -- Where it is now between the start and the end of a flight.
  local function fly(s, m)
    local p = m.len > 0 and max(0, min(1, 1 - m.t / m.len)) or 1
    s.x, s.y, s.moving = m.from.x + (m.targetx - m.from.x) * p, m.from.y + (m.targety - m.from.y) * p, 1
    return p
  end
  library.leap = { blow = true, verb = "leap", from = on_ground, shape = "spot",
    phases = { act = function(s, m, k)
      local d = Moves.aim(s, m, 0.2, k.far)
      return max(0.35, d / k.quick)
    end },
    start = function(s, m, k)
      local d = min(k.far, far(s.x, s.y, m.x, m.y))
      return house(s.x, s.y) or not crosses(s.x, s.y, s.x + (m.x - s.x) * d / max(1, far(s.x, s.y, m.x, m.y)), s.y + (m.y - s.y) * d / max(1, far(s.x, s.y, m.x, m.y)))
    end,
    step = function(s, m, _, k)
      if m.phase ~= "act" then return end
      local p = fly(s, m)
      local top = max(k.high[1], min(k.high[2], far(m.from.x, m.from.y, m.targetx, m.targety) / 4))
      Body.put(s, m.from.z + 4 * top * p * (1 - p))
    end,
    contact = function(s, m, k)
      local _, n = Moves.gather(s, s.x, s.y, Field.kind(s).body.r + k.reach, (k.friends or 0) > 0)
      local near, hits = {}, {}
      for i = 1, n do near[i] = found[i] end
      table.sort(near, function(a, b)
        local x, y = Moves.gap(s, a), Moves.gap(s, b)
        if x ~= y then return x < y end
        return a.id < b.id
      end)
      for i = 1, min(#near, k.victims) do
        if reachable(s, near[i]) and Moves.hit(s, near[i], k, m) then drop(hits, near[i]) end
      end
      local foe = Moves.foe(s, m)
      if foe and not man(foe) and Moves.gap(s, foe) <= k.reach then
        if Moves.hit(s, foe, k, m) then drop(hits, foe) end
        -- A small one stays up there.
        if Field.kind(s).body.r < 14 and select(3, Body.hull(foe, s.x, s.y)) == 0 then
          local co, si, dx, dy = cos(foe.rotation), sin(foe.rotation), s.x - foe.x, s.y - foe.y
          C.link(foe, s, "ride", { side = dx * co + dy * si, ahead = dy * co - dx * si, free = true })
        end
      end
      leave(s, m, s.x, s.y)
      return hits
    end }

  -- The brain walks it meanwhile; what is faster or slower than that comes on top.
  local function hurry(s, k, dt)
    local c = s.creature
    local more = (c.spd or 0) * (k.faster - 1) * dt
    s.x, s.y = s.x + cos(c.h) * more, s.y + sin(c.h) * more
    return (c.spd or 0) * k.faster * dt
  end
  library.rush = { open = true, walks = true, turns = false, from = on_ground, phases = { warn = 0, recover = 0 },
    step = function(s, m, dt, k)
      if m.phase ~= "act" then return end
      local b, foe = Field.body(s), Moves.foe(s, m)
      s.pinned, b.stagger, b.cower = 0, nil, nil
      if not foe or Moves.gap(s, foe) <= Field.kind(s).body.reach then return "next" end
      hurry(s, k, dt)
    end }

  -- Under the ground ----------------------------------------------------------------------------------------------------------

  local DEEP = -20
  library.burrow = { open = true, turns = false, verb = "sink", from = on_ground, phases = { warn = 0, recover = 0, act = function(s, _, k)
      local body = Field.kind(s).body
      return body.chain and max(k.act, body.length / max(1, body.speed)) or k.act
    end },
    -- Told to go somewhere it goes there below; by itself it goes to its foe.
    start = function(s, m)
      m.goes = m.phase == "go" or nil
      -- What it was told before is over then, or it would be led there below. An order that comes while it digs counts.
      if m.goes and s.creature.order then s.creature.order = nil Field.goal(s, s.x, s.y) end
    end,
    step = function(s, m) if m.phase == "act" then Body.put(s, DEEP * max(0, min(1, 1 - m.t / max(0.001, m.len)))) end end,
    finish = function(s, m, how)
      if how == "done" then
        s.creature.under = m.foe or 0
        if Body.in_water(s) then C.Hosts.splash(s) end
        if m.goes then Moves.start(s, "tunnel", m.x, m.y, m.foe and by_id(m.foe)) end
      elseif how ~= "dead" then Body.put(s, 0) end
    end }
  local function below(c) return c.zone == "below" end
  -- Straight to its foe, or where it was sent: nothing stands in the way down there.
  library.tunnel = { open = true, follows = true, turns = false, from = below, phases = { warn = 0, recover = 0 },
    step = function(s, m, dt, k)
      if m.phase ~= "act" then return end
      local foe, near = Moves.foe(s, m), 15
      if s.creature.order then m.x, m.y = s.targetx, s.targety
      elseif foe then m.x, m.y, near = foe.x, foe.y, Field.kind(s).body.r + 5 end
      m.way = (m.way or 0) + walk(s, m.x, m.y, s.speed * k.faster, dt)
      if k.trace and m.way - (m.traced or -99) > 14 and not Body.in_water(s) then
        m.traced = m.way
        C.Hosts.room_for(LEFT, 300, "ridge")
        QM.Decals.add(LEFT, s.x, s.y, s.creature.h, 10, { ridge = true, radius = Field.kind(s).body.r * 0.7, left = 30, color = "4a4030" })
      end
      if m.way >= k.far or far(s.x, s.y, m.x, m.y) < near then return "next" end
    end,
    finish = function(s, _, how) if how == "done" then s.creature.under = nil Moves.start(s, "surface", s.x, s.y) end end }

  -- A place where it can come up.
  local function open_ground(s, k, x, y)
    local body = Field.kind(s).body
    if x < 20 or y < 20 or y > QM.Camera.height() - 20 then return false end
    for _, rock in ipairs(player.rocks) do if far(x, y, rock.x, rock.y) < 5 * rock.size + body.r * 0.5 then return false end end
    if body.water ~= "swim" and inWater2(x, y) then return false end
    if house(x, y) and body.houses ~= "smash" and (body.houses == "avoid" or body.r >= 16) then return false end
    if not k.through_floor then
      for _, g in ipairs(player.groundType) do
        if (g.name == "concrete" or g.name == "wood" or g.name == "metal") and g.width and g.width ~= 0 and x > g.x and x < g.x + g.width and y > g.y and y < g.y + g.length then return false end
      end
    end
    return true
  end
  library.surface = { blow = true, turns = false, steady = true, verb = "rise", from = below, shape = "self", seen = true,
    start = function(s, m, k)
      local x, y = m.x, m.y
      for ring = 0, 600, 25 do
        for i = 0, ring > 0 and 11 or 0 do
          local a = i * pi / 6 + ring
          local px, py = x + cos(a) * ring, y + sin(a) * ring
          if open_ground(s, k, px, py) then
            s.x, s.y, m.x, m.y, m.targetx, m.targety = px, py, px, py, px, py
            return true
          end
        end
      end
      -- Nowhere: where it is, or it would never be seen again.
      m.x, m.y = s.x, s.y
    end,
    step = function(s, m) if m.phase == "act" then
      Body.put(s, DEEP * max(0, min(1, m.t / max(0.001, m.len))))
    end end,
    contact = function(s, m, k)
      local r, water = Field.kind(s).body.r, Body.in_water(s)
      Body.put(s, 0)
      shake(s.x, s.y, k.shake)
      if water then C.Hosts.splash(s) end
      if house(s.x, s.y) and Field.kind(s).body.houses == "smash" then destruction(s.x, s.y, r) end
      local hits = area(s, m, k, s.x, s.y, r + k.reach)
      local list, n = Moves.gather(s, s.x, s.y, r, true)
      for i = 1, n do
        if not Field.hostile(s, list[i]) and weight(s, list[i]) >= 0.4 then Moves.push(list[i], list[i].x - s.x + 0.1, list[i].y - s.y, r) end
      end
      -- One right over it is struck twice as hard; the hull then pushes it out beside.
      for _, v in ipairs(player.deployedVehicles) do
        if v.dead ~= 1 and Field.hostile(s, v) and select(3, Body.hull(v, s.x, s.y)) == 0 then Moves.hit(s, v, k, m) end
      end
      if k.leave_hole then
        C.Hosts.room_for(LEFT, 100, "hole")
        QM.Decals.add(LEFT, s.x, s.y, 0, 10, { hole = true, radius = r, left = 1e9, side = s.faction, color = water and "16303e" or "1c1812" })
      end
      return hits
    end,
    finish = function(s, _, how) if how ~= "dead" and s.creature.z < 0 then Body.put(s, 0) end end }
  --- The holes near a spot: a list of { x, y, side, close = function }.
  function C.holes(x, y, radius)
    local out = {}
    if not C.host.place("holes", x, y) or not C.host.number("holes", "the radius", radius) then return out end
    for _, d in ipairs(QM.Decals.list()) do
      if d.name == LEFT and d.hole and far(d.x, d.y, x, y) <= radius then
        out[#out + 1] = { x = d.x, y = d.y, side = d.side, close = function() QM.Decals.remove(d) end }
      end
    end
    return out
  end

  -- In the air ---------------------------------------------------------------------------------------------------------------------

  local function up(c) return c.z > 20 end
  library.take_off = { turns = false, steady = true, from = on_ground, phases = { warn = 0 },
    start = function(s, m) m.from = { x = s.x, y = s.y, z = s.creature.z } end,
    step = function(s, m)
      if m.phase == "act" then Body.put(s, m.from.z + (Field.kind(s).body.height - m.from.z) * max(0, min(1, 1 - m.t / max(0.001, m.len)))) end
    end }
  -- Its feet are on the ground again, or as high above it as it always hovers.
  local function stand(s)
    local body = Field.kind(s).body
    Body.put(s, body.flies == "low" and body.height or 0)
  end
  library.land = { turns = false, steady = true, from = up, phases = { warn = 0 },
    start = function(s, m) m.from = { x = s.x, y = s.y, z = s.creature.z } end,
    step = function(s, m) if m.phase == "act" then Body.put(s, m.from.z * max(0, min(1, m.t / max(0.001, m.len)))) end end,
    contact = function(s, m, k) stand(s) return area(s, m, k, s.x, s.y, Field.kind(s).body.r * 0.7) end }
  library.hover = { open = true, turns = false, from = up, phases = { warn = 0, recover = 0 },
    step = function(s, m, dt, k)
      if m.phase ~= "act" then return end
      if not m.from then m.from = { x = s.x, y = s.y, a = 0 } end
      m.from.a = m.from.a + dt * 1.3
      s.x, s.y = m.from.x + sin(m.from.a) * k.drift, m.from.y + sin(m.from.a * 1.7) * k.drift * 0.6
      local foe, b, kind = Moves.foe(s, m), Field.body(s), Field.kind(s)
      if foe then s.creature.h, b.w = C.Rig.turn(s.creature.h, b.w, atan2(foe.y - s.y, foe.x - s.x), kind.facts.T, kind.body.turn, dt) end
    end }
  library.dive = { blow = true, verb = "dive", from = up, shape = "spot", seen = true,
    phases = { act = function(s, m, k)
      local t = max(0.15, (s.creature.z - (k.pull_up and 20 or 0)) / k.quick)
      Moves.aim(s, m, 0.3)
      return t
    end },
    step = function(s, m, _, k)
      if m.phase ~= "act" then return end
      local p = fly(s, m)
      Body.put(s, m.from.z + ((k.pull_up and 20 or 0) - m.from.z) * p)
    end,
    contact = function(s, m, k)
      if not k.pull_up then stand(s) end
      shake(s.x, s.y, k.shake)
      return area(s, m, k, s.x, s.y, Field.kind(s).body.r + k.reach)
    end,
    -- One that always flies goes up again by itself.
    finish = function(s, _, how, k) if k.pull_up and how ~= "dead" and how ~= "undressed" and Field.kind(s).body.flies ~= "always" then Moves.start(s, "take_off") end end }

  -- At a distance ---------------------------------------------------------------------------------------------------------------------

  local function mouth(s, m)
    local x, y, _, h = C.Rig.socket(Field.body(s).rig, m.with or "mouth")
    if not x then return s.x, s.y, 10 end
    return x, y, h or 10
  end
  local function here(s, m) if m.dying then return m.x, m.y, m.h end return s.x, s.y, s.creature.h end
  local function make_cloud(s, m, k, x, y)
    local list = player.losBlockers
    list[#list + 1] = { type = "creature", x = x, y = y, radius = k.radius or 90, side = s.faction, kind = s.creature.kind, by = s.id, weapon = s.creature.kind .. "/" .. m.id,
      hurts = k.damage_per_second or 0, heals = k.heals or 0, color = k.color or "", born = 0, lasts = k.seconds or 12, blood = C.kinds[s.creature.kind].body.blood }
    -- The game takes it away, so also when this mod is gone.
    player.delayedAction[#player.delayedAction + 1] = { action = "removeSmokeLos", timer = k.seconds or 12, arg1 = x, arg2 = y, arg3 = 0, arg4 = 0, arg5 = 0 }
  end
  library.spit = { blow = true, release = true, verb = "spit", shape = "spot",
    phases = { act = function(s, m, k)
      local d = Moves.aim(s, m, min(1, far(s.x, s.y, m.x, m.y) / k.quick), k.far)
      m.from.x, m.from.y, m.from.up = mouth(s, m)
      return max(0.05, d / k.quick)
    end },
    contact = function(s, m, k)
      local x, y = m.targetx, m.targety
      if k.explosion then Field.after_frame(function() createExplosion(k.explosion, x, y, s) end, true) m.hit = true end
      if k.fire then QM.Fire.start(x, y, { size = k.fire }) m.hit = true end
      if k.cloud then make_cloud(s, m, k.cloud, x, y) m.hit = true end
      if k.explosion then return {} end
      -- What comes down from above reaches whoever stands there, at any height but the air's.
      local z = s.creature.z
      s.creature.z = 0
      local hits = area(s, m, k, x, y, k.splash, true)
      s.creature.z = z
      return hits
    end }

  library.spray = { blow = true, verb = "breath", shape = "cone",
    blows = function(_, _, k) return max(1, floor(k.act / k.every + 0.5)) end,
    phases = { act = function(_, _, k) return k.every end },
    step = function(s, m, dt)
      if m.phase ~= "act" then return end
      local foe, b, kind = Moves.foe(s, m), Field.body(s), Field.kind(s)
      if foe then s.creature.h, b.w = C.Rig.turn(s.creature.h, b.w, atan2(foe.y - s.y, foe.x - s.x), kind.facts.T, kind.body.turn / 2, dt) end
    end,
    contact = function(s, m, k)
      local h, hits = s.creature.h, {}
      local x, y = mouth(s, m)
      if k.fire then QM.Fire.flash(x, y, h - pi / 2) end
      local list, n = Moves.gather(s, x, y, k.far, (k.friends or 0) > 0)
      local near = {}
      for i = 1, n do near[i] = list[i] end
      local blast = { x = x, y = y, fragRadius = k.far, blastRadius = 0, tag = "creature" }
      for _, v in ipairs(near) do
        if (far(x, y, v.x, v.y) < 8 or between(atan2(v.y - y, v.x - x), h) <= rad(k.width) / 2 + atan2(v.creature and Field.live(v) and Field.kind(v).body.r or 3, far(x, y, v.x, v.y)))
          and reachable(s, v) then
          local hit
          if k.fire then hit = QM.Fire.light(v, s) else hit = not blastSave(v, blast) and Moves.hit(s, v, k, m) end
          if hit then drop(hits, v) end
        end
      end
      return hits
    end }

  -- Armour on top of its own while it stands so.
  local function plated(side)
    return function(s, m, _, k) if m.phase == "act" then Body.plate(s, k.armour, side) end end, function(s) Body.plate(s) end
  end
  library.brace = { open = true, verb = "brace", phases = { act = function(_, _, k) return k.hold end },
    blows = function(_, _, k) return k.volley and k.volleys or 1 end,
    contact = function(s, m, k)
      if not k.volley then return false end
      local foe = Moves.foe(s, m)
      local x, y = m.x, m.y
      if foe then x, y = foe.x, foe.y end
      QM.Ordnance.callIn(k.volley, x, y, s, s.faction)
    end }

  -- Its young: as many as there may be, at a place, of its side and pack.
  local function brood(s, k, x, y, h)
    local out, alive = {}, 0
    local id = k.kind and C.renamed(C.Keys.creature(C.kinds[s.creature.kind], k.kind))
    if not id then return out end
    for _, v in ipairs(player.deployedTroops) do if v.creature and Field.live(v) and v.creature.mother == s.id then alive = alive + 1 end end
    for i = 1, min(k.n, k.most - alive) do
      local a = h + (i - (k.n + 1) / 2) * 0.7
      local one = C.spawn(id, x + cos(a) * 14, y + sin(a) * 14, { side = s.faction == "allied" and "allied" or "axis", pack = s.creature.pack })
      if one and Field.live(one) then
        one.faction, one.flagged = s.faction, s.flagged
        one.creature.mother, one.creature.foe, one.creature.h = s.id, s.creature.foe, a
        out[#out + 1] = one
      end
    end
    return out
  end
  library.launch = { release = true, verb = "birth",
    contact = function(s, m, k)
      local x, y, h = here(s, m)
      local out = brood(s, k, x, y, atan2(m.y - y, m.x - x))
      for i, one in ipairs(out) do
        local a = h + i * 2.4
        Moves.start(one, "leap", m.x + cos(a) * 25 * (i - 1), m.y + sin(a) * 25 * (i - 1), nil, { thrown = true })
        if one.creature.move then one.creature.move.t = 0 end
      end
      return out
    end }

  -- Round itself -------------------------------------------------------------------------------------------------------------------------

  --- Takes morale from everybody of `side` within radius (nil: of every side); creatures don't mind.
  C.fright = C.fright or function(x, y, radius, amount, side)
    if not C.host.place("fright", x, y) or not C.host.number("fright", "the radius", radius) or not C.host.number("fright", "the fourth value, how much,", amount) then return end
    C.near(x, y, radius, side, function(v)
      if v.creature and Field.live(v) then return end
      if v.faction == "allied" then moraleHit(v, amount) else v.momentum = (v.momentum or 0) - amount end
    end)
  end
  library.roar = { verb = "roar", turns = false,
    contact = function(s, m, k)
      local x, y = here(s, m)
      local hits, list, n = {}, Moves.gather(s, x, y, k.radius, true)
      local near = {}
      for i = 1, n do near[i] = list[i] end
      for _, v in ipairs(near) do
        if Field.hostile(s, v) then
          if not (v.creature and Field.live(v)) then
            if v.faction == "allied" then moraleHit(v, k.fright) else v.momentum = (v.momentum or 0) - k.fright end
          end
          Moves.hit(s, v, k, m)
          drop(hits, v)
        elseif k.helps then QM.Buffs.give(v, k.helps) end
      end
      return hits
    end }
  library.cloud = { verb = "breath", turns = false, contact = function(s, m, k)
    local x, y = here(s, m)
    make_cloud(s, m, k, x, y)
  end }
  library.spawn = { verb = "birth", turns = false, contact = function(s, m, k)
    local x, y, h = here(s, m)
    if k.socket and not m.dying then x, y = C.Rig.socket(Field.body(s).rig, k.socket)
    elseif not m.dying then x, y = x - cos(h) * Field.kind(s).body.r, y - sin(h) * Field.kind(s).body.r end
    return brood(s, k, x, y, h + pi)
  end }
  library.burst = { verb = "burst", turns = false, contact = function(s, m, k)
    local x, y = here(s, m)
    local hits = {}
    if k.explosion then Field.after_frame(function() createExplosion(k.explosion, x, y, s) end, true)
    else hits = area(s, m, k, x, y, C.kinds[s.creature.kind].body.r + k.radius, true) end
    if m.dying then return hits end
    local b = Field.body(s)
    s.creature.burst = true
    b.last = { kind = "burst", by = s, weapon = s.creature.kind .. "/" .. m.id, dx = 0, dy = 0, power = 1 }
    Field.slay(s)
    if b.corpse then C.Hosts.burst(s, b.corpse) end
    return hits
  end }

  -- What there is to eat near a place: { x, y, meat, of, look, eat = function(share) }. look: that of a man whom a mod
  -- has painted.
  local function eaten(share)
    share = tonumber(share) or 1
    return share == share and max(0, min(1, share)) or 0
  end
  -- Those of a list that fit. It can hold thousands of things, so of one that only grew just what is new is looked at.
  local function among(kept, list, fits)
    local n = #list
    if kept.of ~= list or n < kept.n or list[kept.n] ~= kept.last then
      for i = #kept, 1, -1 do kept[i] = nil end
      kept.of, kept.n = list, 0
    end
    for i = kept.n + 1, n do if fits(list[i]) then kept[#kept + 1] = list[i] end end
    kept.n, kept.last = n, list[n]
    return kept
  end
  local men = setmetatable({ n = 0 }, { __mode = "v" })
  local function dead_man(d) return type(d.name) == "string" and d.name:find("_dead$") ~= nil end
  C.corpses = C.corpses or function(x, y, radius)
    local out = {}
    if not player or not C.host.place("corpses", x, y) or not C.host.number("corpses", "the radius", radius) then return out end
    for _, d in ipairs(QM.Decals.list()) do
      if d.name == "creature_ground" and d.ready and far(d.x, d.y, x, y) <= radius then
        out[#out + 1] = { x = d.x, y = d.y, meat = d.meat * d.left, of = d.kind, eat = function(share)
          d.left = d.left - eaten(share)
          if d.left <= 0.05 then QM.Decals.remove(d) else QM.Decals.changed() end
        end }
      end
    end
    for _, d in ipairs(among(men, player.deco, dead_man)) do
      if far(d.x, d.y, x, y) <= radius then
        out[#out + 1] = { x = d.x, y = d.y, meat = 1, of = "man", look = d.modularVariant, eat = function(share)
          d.creatureLeft = (d.creatureLeft or 1) - eaten(share)
          if d.creatureLeft > 0.05 then return end
          for i = #player.deco, 1, -1 do if player.deco[i] == d then table.remove(player.deco, i) end end
        end }
      end
    end
    return out
  end
  local function meal(s)
    local best, least
    for _, d in ipairs(C.corpses(s.x, s.y, Field.kind(s).body.r + 40) or {}) do
      local way = far(d.x, d.y, s.x, s.y)
      if not best or way < least then best, least = d, way end
    end
    return best
  end
  library.feed = { open = true, timid = true, verb = "eat", from = on_ground, phases = { warn = 0, act = function(_, _, k) return k.time end },
    start = function(s, m)
      local d = meal(s)
      if not d then return false end
      m.foe, m.x, m.y = nil, d.x, d.y
    end,
    -- It goes on turning until its mouth is on him.
    step = function(s, m, dt)
      local kind, b = Field.kind(s), Field.body(s)
      if m.phase == "act" and not kind.body.rooted and (m.x ~= s.x or m.y ~= s.y) then
        s.creature.h, b.w = C.Rig.turn(s.creature.h, b.w, atan2(m.y - s.y, m.x - s.x), kind.facts.T, kind.body.turn, dt)
      end
    end,
    contact = function(s, m, k)
      local d = meal(s)
      if not d then return end
      s.health = min(s.maxHealth, s.health + k.feeds * d.meat)
      s.creature.fed = (s.creature.fed or 0) + 1
      d.eat(1)
      C.emit("fed", s, d.of, d)
    end }
  library.guard = { open = true, verb = "shield", from = on_ground, phases = { act = function(_, _, k) return k.hold end } }
  library.brace.step, library.brace.finish = plated()
  library.guard.step, library.guard.finish = plated("front")
  library.hide = { open = true, timid = true, verb = "cower", turns = false, from = on_ground, phases = { act = function(_, _, k) return k.hold end },
    step = function(s, m, dt, k)
      if m.phase ~= "act" then return end
      Body.hide(s, true)
      m.look = (m.look or 0) - dt
      if m.look > 0 then return end
      m.look = 0.25
      local _, n = Moves.gather(s, s.x, s.y, Field.kind(s).body.r + k.found)
      if n > 0 then return "next" end
    end,
    finish = function(s, _, how) if how ~= "dead" then Body.hide(s) end end }

  -- Changing ------------------------------------------------------------------------------------------------------------------------------

  local KEPT = { "goal", "order", "post", "home", "stands", "foe", "foes", "pack", "lead", "place", "rage", "kills", "fed", "act_id", "h", "z", "zone", "cool", "mother", "blows", "was_kind", "back_in", "rises", "risen", "downed" }
  -- A form of its own, by its name alone, or a creature's id.
  local function id_of(c, to)
    return C.renamed(C.Keys.creature(C.kinds[c.kind], to, C.renamed))
  end
  -- It has learnt that many skills; the man under it hasn't.
  local function learnt(s, level)
    local before = s.creature.before
    if (s.skillUpgrade or 0) >= level then return end
    if before.skillUpgrade == nil then before.skillUpgrade = s.skillUpgrade or false end
    s.skillUpgrade = level
  end
  -- Another body for the same soldier: his share of health, his foe, orders and pack stay.
  local function become(s, to)
    local old, kind = s.creature, Field.kind(s)
    local id = id_of(old, to)
    if not id then return false end
    local share, m, tx, ty = s.health / s.maxHealth, old.move, s.targetx, s.targety
    local buffs, perks, level = s.buff or {}, s.perks, s.skillUpgrade or 0
    old.move = nil
    -- The skin and the gun somebody chose are handed on, also through a body that has none of that name.
    Field.dress(s, C.kinds[id], { skin = old.kept, gun = old.gun, gun_for = old.gun_for, seed = old.seed, size = old.size, name = s.name ~= kind.name and s.name or nil, crew = false })
    local c = s.creature
    if not Field.live(s) then return true end        -- a handler of `spawned` has ended it
    for _, key in ipairs(KEPT) do c[key] = old[key] end
    for _, b in ipairs(buffs) do if b.buffType ~= "creature" then s.buff[#s.buff + 1] = b end end
    s.perks = perks
    learnt(s, level)
    c.move, s.targetx, s.targety, s.health = m, tx, ty, max(11, share * s.maxHealth)
    Body.sized(s, c)
    C.emit("changed", s, id, old.kind)
    return true
  end
  local function split(s, to, n)
    local list = type(to) == "table" and to or { to }
    local share, from = s.health / s.maxHealth, s.creature
    local r = Field.kind(s).body.r
    if not become(s, list[1]) or not Field.live(s) then return end
    for i = 2, max(#list, n or 1) do
      local a = from.h + pi / 2 + i * pi
      local id = id_of(from, list[(i - 1) % #list + 1])
      local one = id and C.spawn(id, s.x + cos(a) * r * i / 2, s.y + sin(a) * r * i / 2, { side = s.faction == "allied" and "allied" or "axis", control = s.playerControlled == 1, pack = from.pack })
      if one and Field.live(one) then
        one.faction, one.flagged, one.health, one.creature.foe, one.creature.h = s.faction, s.flagged, max(11, share * one.maxHealth), from.foe, from.h
      end
    end
  end
  library.change = { steady = true, turns = false, verb = "cower", from = function(c) return c.zone ~= "inside" and c.zone ~= "held" end,
    start = function(s, m, k)
      m.to = m.to or k.to
      if not m.to then return false end
      m.origin = s.creature.kind
    end,
    -- The new body counts from half way.
    step = function(s, m, _, k)
      if m.phase ~= "act" or m.changed or m.t > m.len / 2 then return end
      m.changed = true
      Field.after_frame(function()
        if not Field.live(s) then return end
        split(s, m.to, m.pieces)
        if k.back and Field.live(s) then s.creature.was_kind, s.creature.back_in = m.origin, k.back end
      end)
    end }
  library.grow = library.change
  library.hatch = library.change
  library.revive = { steady = true, turns = false, verb = "stand", from = function(c) return c.zone == "down" end, phases = { warn = 0, recover = 0 },
    finish = function(s, m, how, k)
      if how == "dead" then return end
      Body.put(s, 0)
      s.health = m.health or max(11, k.share * s.maxHealth)
    end }

  --- Another form or creature. opts: at_once.
  function C.change(s, to, opts)
    if not C.host.creature("change", s) then return false end
    local list = type(to) == "table" and to or { to }
    if #list == 0 then return C.host.call("change", 'the second value is a form or a creature, "ball", not %s', to) end
    for _, name in ipairs(list) do
      if type(name) ~= "string" or not id_of(s.creature, name) then return C.host.call("change", s.creature.kind .. " has no form %s, and there is no such creature", name) end
    end
    if type(opts) == "table" and opts.at_once then return split(s, to) or true end
    return Moves.start(s, "change", s.x, s.y, nil, { to = to })
  end

  -- What goes on by itself: coming up, flying, growing, hatching, changing back.
  function passing(s, c, b, dt)
    local kind = Field.kind(s)
    local grow, hatch = kind.moves.grow, kind.moves.hatch
    if c.rises then
      c.rises = c.rises - dt
      if c.rises > 0 or c.move then return end
      c.rises = nil
      -- One that can't any more is dead.
      if not Moves.start(s, "revive", s.x, s.y) then Field.after_frame(function() if s.creature == c and s.dead == 0 then Field.slay(s) end end) end
      return
    end
    if c.back_in then
      c.back_in = c.back_in - dt
      if c.back_in <= 0 and not c.move and Moves.start(s, "change", s.x, s.y, nil, { to = c.was_kind }) then c.back_in, c.was_kind = nil, nil end
    end
    if grow or hatch then c.age = (c.age or 0) + dt end
    if c.move or b.stagger or b.cower or s.confused > 0 then return end
    if c.zone == "below" then
      if c.arrive then return end
      local foe = c.under and by_id(c.under)
      if c.under and far(s.x, s.y, foe and foe.x or s.targetx, foe and foe.y or s.targety) > 40 then Moves.start(s, "tunnel", s.targetx, s.targety, foe)
      else Moves.start(s, "surface", s.x, s.y) end
      return
    end
    -- Up for a long way or to flee, down to strike and rest. One that always flies is the body's business.
    if kind.body.flies == "moves" and not c.arrive then
      local way = far(s.x, s.y, s.targetx, s.targety)
      if c.zone == "ground" and (way > 200 or b.mood == "afraid" and way > 40) then Moves.start(s, "take_off")
      elseif c.zone == "air" and way < 60 and b.mood ~= "afraid" then Moves.start(s, "land") end
    end
    if grow and (grow.fed and (c.fed or 0) >= grow.fed or grow.kills and c.kills >= grow.kills or grow.seconds and c.age >= grow.seconds) then
      if Moves.start(s, "grow", s.x, s.y) then c.fed, c.kills, c.age = 0, 0, 0 end
    end
    if hatch and not c.hatched then
      local now = hatch.after and c.age >= hatch.after or hatch.wounded and s.health < s.maxHealth
      if not now and hatch.near then now = select(2, Moves.gather(s, s.x, s.y, hatch.near)) > 0 end
      if now then c.hatched = true Moves.start(s, "hatch", s.x, s.y, nil, { pieces = hatch.n }) end
    end
  end

  -- Guns ------------------------------------------------------------------------------------------------------------------------------------

  local guns = setmetatable({}, { __mode = "k" })     -- by weapon: the game's table for its gun
  --- The table of a creature's gun number i.
  function Moves.gun(c, i)
    local kind = C.kinds[c.kind]
    local w = kind and Field.weapon_at(kind, c, i)
    if not (w and w.gun) then return nil end
    local gun = guns[w]
    if not gun then
      gun = {}
      local own = type(w.gun) == "table" and w.gun or {}
      weaponCreator(gun, own.like or w.gun)
      for key, v in pairs(own) do if key ~= "like" then gun[key] = v end end
      guns[w] = gun
    end
    return gun
  end

  local function shoot(s, w, i, foe, left)
    local gun, b = Moves.gun(s.creature, i), Field.body(s)
    local index = convertedId(s.id)
    if not gun or index < 1 then return end
    local x, y = C.Rig.socket(b.rig, w.socket)
    local weapon, rotation, at_rifle = s.weapon, s.rotation, s.atRifleShot
    local queue, sparks = #player.delayedAction, #player.particles
    gun.ammo, gun.jam, gun.jammed, gun.cycled = max(2, gun.maxAmmo or 99), 0, 0, 1
    s.weapon, s.targetPointer, s.vehicleTarget, s.aim, s.currentROF = gun, foe.id, man(foe) and 0 or 1, 1, left
    s.rotation, s.atRifleShot = atan2(foe.y - s.y, foe.x - s.x) - pi / 2, 9
    local ok, err = pcall(man(foe) and weaponFiring or weaponFiring2, index)
    s.weapon, s.rotation, s.atRifleShot = weapon, rotation, at_rifle
    s.state, s.aim, s.targetPointer, s.actionTimer, s.temporaryStop = "idle", 0, 0, 1e6, 2
    if not ok then error(err, 0) end
    -- The hit comes later and asks for the shooter's weapon then: it is told which it was.
    for n = queue + 1, #player.delayedAction do
      local a = player.delayedAction[n]
      if (a.action == "soldierHit" or a.action == "soldierMissed") and a.arg5 == 0 then a.arg5 = i end
    end
    for n = sparks + 1, #player.particles do
      local p = player.particles[n]
      if p.typez == "muzzleFlash" then p.x, p.y, p.xoffset, p.yoffset = x, y, 13, 20
      elseif p.typez == "muzzleSpark" then p.x, p.y, p.xoffset, p.yoffset = x, y, 0, 0 end
    end
    b.want.shot[i] = b.want.shot[i] + 1
  end

  -- Whether that gun may open fire now, and at whom.
  local function target_of(s, c, w, i, braced)
    if w.braced and not braced then return nil end
    local id = c.foes and (c.foes[w.id] or c.foes[i]) or c.foe
    local foe = id and by_id(id)
    if not foe or foe.dead == 1 or foe.health <= 10 or not Field.hostile(s, foe) then return nil end
    if far(s.x, s.y, foe.x, foe.y) > w.range or w.closest and Moves.gap(s, foe) < w.closest then return nil end
    return foe
  end
  function fire_guns(s, c, b, dt)
    local list = Field.kind(s).weapons
    if not list then return end
    local m = c.move
    if c.zone == "below" or c.zone == "down" or c.zone == "inside" or c.zone == "held" and not c.rides or b.stagger or b.cower or s.confused > 0
      or s.creatureMark and s.creatureMark.gun or m and (m.type == "hide" or m.type == "burrow" or m.type == "revive") then return end
    local braced = m and m.type == "brace" and m.phase == "act"
    b.guns = b.guns or {}
    for i = 1, #list do
      local w = Field.weapon_at(Field.kind(s), c, i)
      if w.gun and i <= 8 and not Body.gone(s, w.with) then
        local g = b.guns[i]
        -- none left: it was reloading when the battle was saved
        if not g then g = { t = c.rounds and c.rounds[i] == 0 and w.reload or random() * 0.5, left = 0 } b.guns[i] = g end
        g.t = g.t - dt * (braced and 2 or 1)
        local foe = (g.t <= 0 or w.turns) and target_of(s, c, w, i, braced)
        if foe and w.turns then C.Rig.aim(b.rig, w.with or w.socket, foe.x, foe.y, 12)
        elseif w.turns and g.t <= 0 then C.Rig.aim(b.rig, w.with or w.socket) end
        if g.t <= 0 then
          if c.rounds and c.rounds[i] == 0 then c.rounds[i] = nil end
          if foe and not w.turns and between(atan2(foe.y - s.y, foe.x - s.x), c.h) > rad(w.arc) / 2 then
            -- The body turns for it when it has nothing else to do.
            if not m and not c.rides and far(s.x, s.y, s.targetx, s.targety) < 5 then
              c.h, b.w = C.Rig.turn(c.h, b.w, atan2(foe.y - s.y, foe.x - s.x), Field.kind(s).facts.T, Field.kind(s).body.turn, dt)
            end
            foe = nil
          end
          if foe and g.left <= 0 and not (man(foe) and los2 or los3)(s, foe) then foe, g.t = nil, 0.5 end
          if foe then
            if g.left <= 0 then g.left = w.burst end
            shoot(s, w, i, foe, g.left)
            g.left = g.left - 1
            local each = Moves.gun(c, i).rofTime
            g.t = g.left > 0 and (type(each) == "number" and each < 2 and each or 0.25) or w.every
            if w.rounds then
              c.rounds = c.rounds or {}
              c.rounds[i] = max(0, (c.rounds[i] or w.rounds) - 1)
              if c.rounds[i] == 0 then g.left, g.t = 0, w.reload end
            end
          else g.left = 0 end
        end
      end
    end
  end

  -- A late hit or miss of one of its guns, with that gun in its hands.
  local function with_its_gun(game, hits) return function(shooter, target, a3, a4, i)
    local s = type(i) == "number" and i > 0 and by_id(shooter)
    local gun = s and s.creature and Moves.gun(s.creature, i)
    if not gun then return game(shooter, target, a3, a4, i) end
    local weapon, v = s.weapon, by_id(target)
    local before = v and v.health
    s.weapon = gun
    local ok, err = pcall(game, shooter, target, a3, a4, i)
    s.weapon = weapon
    if not ok then error(err, 0) end
    if hits and v and v.health < before and v.dead == 0 then
      local w = Field.weapon_at(C.kinds[s.creature.kind], s.creature, i)
      Moves.hit(s, v, w, { id = w.id })
    end
  end end

  -- Every frame, after all creatures --------------------------------------------------------------------------------------------------------

  local guards = {}
  local quarter, second = 0, 0
  -- Whoever left it there: he himself, or what is known of him when he is gone.
  local function left_by(d) return by_id(d.by) or { faction = d.side, x = d.x, y = d.y, creature = { kind = d.kind } } end
  -- What lies on the ground and what hangs in the air.
  local function ground(dt)
    quarter, second = quarter + dt, second + dt
    if quarter < 0.25 then return end
    local list = QM.Decals.list()
    for i = #list, 1, -1 do
      local d = list[i]
      if d.name == LEFT and not d.hole then
        d.left = d.left - quarter
        if d.left <= 0 then QM.Decals.remove(d)
        elseif d.move then
          local k = Moves.keys(d.kind, d.move)
          local gives = k and k.leaves and k.leaves.gives
          if gives then
            local by = left_by(d)
            C.near(d.x, d.y, d.radius, nil, function(v)
              if Field.hostile(by, v) and v.health > 10 and height(v) <= 8 then Moves.give(v, gives) end
            end)
          end
        end
      end
    end
    quarter = 0
    if second < 1 then return end
    for _, cloud in ipairs(player.losBlockers) do
      if cloud.type == "creature" and (cloud.hurts > 0 or cloud.heals > 0) then
        local by, whose = by_id(cloud.by), left_by(cloud)
        C.near(cloud.x, cloud.y, cloud.radius, nil, function(v)
          if not Field.hostile(whose, v) then v.health = min(v.maxHealth, v.health + (v.health > 10 and cloud.heals or 0))
          elseif cloud.hurts > 0 then Field.after_frame(function() QM.Damage.deal(v, cloud.hurts, { kind = "gas", by = by, weapon = cloud.weapon }) end) end
        end)
      end
    end
    second = 0
  end
  function Moves.lasting(dt)
    local n = 0
    for _, v in ipairs(player.deployedTroops) do
      local e = v.creatureMark
      if e and suffer(v, e, dt) then v.creatureMark = nil end
      local m = v.creature and v.creature.move
      if m and m.type == "guard" and m.phase == "act" and v.dead == 0 then n = n + 1 guards[n] = v end
    end
    for i = #guards, n + 1, -1 do guards[i] = nil end
    for _, cloud in ipairs(player.losBlockers) do if cloud.type == "creature" then cloud.born = cloud.born + dt end end
    ground(dt)
  end

  -- What a move does to a wound: somebody stands in the way, or it stands up again.
  local function wound(s, amount, source)
    if source.sure or amount <= 0 then return end
    if source.kind == "shot" and source.by and source.by.x then
      for i = 1, #guards do
        local g = guards[i]
        local k = g ~= s and g.dead == 0 and g.creature and g.creature.move and not Field.hostile(g, s) and Moves.running(g.creature, g.creature.move)
        if k and Moves.gap(g, s) <= (k.cover or 0) and Body.side(g, source) == "front" and (s.x - g.x) * (source.by.x - g.x) + (s.y - g.y) * (source.by.y - g.y) < 0 then
          QM.Damage.deal(g, amount, { kind = "shot", by = source.by, weapon = source.weapon })
          return 0
        end
      end
    end
    if not (s.creature and Field.live(s)) then return end
    local c = s.creature
    local rises = Field.kind(s).moves.revive
    if rises and not c.risen and s.health - amount <= 10 and not Body.forbids(s, rises.id) and not Body.gone(s, rises.with) then
      c.risen = true
      if random(100) <= rises.chance then
        amount = max(0, s.health - 11)
        if c.move then
          local k, def = Moves.running(c, c.move)
          over(s, c, c.move, "broken", def, k)
        end
        Body.put(s, 0, "down")
        c.rises = rises.after
      end
    end
    return amount
  end

  -- On the ground and over the roofs ----------------------------------------------------------------------------------------------------------

  -- A soft spot, for clouds, sprays and what lies on the ground.
  local soft
  local function blot(x, y, radius, turn, flat)
    if not soft then
      local data = love.image.newImageData(64, 64)
      data:mapPixel(function(px, py)
        local dx, dy = (px - 31.5) / 32, (py - 31.5) / 32
        local a = max(0, 1 - sqrt(dx * dx + dy * dy)) * (0.75 + 0.5 * love.math.noise(px * 0.09, py * 0.09))
        return 1, 1, 1, min(1, a * 1.6)
      end)
      soft = lg.newImage(data)
    end
    lg.draw(soft, x, y, turn or 0, radius / 32, radius / 32 * (flat or 1), 32, 32)
  end
  -- Where a big move will land: the player's own in yellow, the enemy's in red.
  local function marks()
    if not C.Hosts.setting("warning_marks") then return end
    for _, s in ipairs(player.deployedTroops) do
      local m = s.creature and Field.live(s) and s.creature.move
      local def = m and library[m.type]
      if def and def.shape and (m.phase == "warn" or m.phase == "act" and def.shape == "spot") then
        local k = Moves.running(s.creature, m)
        if k and k.mark and (def.seen or s.faction == "allied" or s.flagged > 0 or showEnemy == 1) then
          local kind, h = Field.kind(s), s.creature.h
          local x, y, part = m.targetx or m.x, m.targety or m.y, m.phase == "act" and 1 or max(0, min(1, 1 - m.t / max(0.001, m.len)))
          local line = def.shape == "line"
          local r = line and 6 or kind.body.r + (k.reach or 0)
          if k.splash then r = k.splash end
          local green, blue = 0.15, 0.1
          if s.faction == "allied" then green, blue = 0.85, 0.2 end
          lg.setColor(1, green, blue, 0.1 + 0.15 * part)
          if def.shape == "lane" or line then
            local way = line and kind.body.r + k.far or min(k.far, far(s.x, s.y, m.x, m.y) + 80)
            local ax, ay, bx, by = -sin(h) * r, cos(h) * r, cos(h), sin(h)
            lg.polygon("fill", s.x + ax, s.y + ay, s.x + ax + bx * way * part, s.y + ay + by * way * part, s.x - ax + bx * way * part, s.y - ay + by * way * part, s.x - ax, s.y - ay)
            lg.setColor(1, green, blue, 0.6)
            lg.polygon("line", s.x + ax, s.y + ay, s.x + ax + bx * way, s.y + ay + by * way, s.x - ax + bx * way, s.y - ay + by * way, s.x - ax, s.y - ay)
          elseif def.shape == "cone" then
            local a, reach = rad(k.width) / 2, kind.body.r + k.far
            lg.arc("fill", s.x, s.y, reach * part, h - a, h + a, 16)
            lg.setColor(1, green, blue, 0.6)
            lg.arc("line", s.x, s.y, reach, h - a, h + a, 16)
          else
            lg.circle("fill", x, y, r * part)
            lg.setColor(1, green, blue, 0.6)
            lg.circle("line", x, y, r)
          end
        end
      end
    end
    lg.setColor(1, 1, 1, 1)
  end

  local function sky()
    for _, cloud in ipairs(player.losBlockers) do
      if cloud.type == "creature" then
        local fade = min(1, cloud.born / 0.6, max(0, (cloud.lasts - cloud.born) / 2))
        local hex = cloud.color ~= "" and cloud.color or type(cloud.blood) == "string" and cloud.blood:find("^%x%x%x%x%x%x$") and cloud.blood or "8c8c78"
        local r, g, b = colour(hex)
        lg.setColor(r, g, b, 0.45 * fade)
        for i = 1, 9 do
          local a, d = i * 2.4 + cloud.born * 0.12, cloud.radius * 0.6 * sqrt((i - 1) / 8)
          blot(cloud.x + cos(a) * d, cloud.y + sin(a) * d, cloud.radius * (0.62 + 0.06 * sin(cloud.born + i)), i)
        end
      end
    end
    for _, s in ipairs(player.deployedTroops) do
      local m = s.creature and Field.live(s) and s.creature.move
      local k = m and m.phase == "act" and (m.type == "spit" or m.type == "spray") and Moves.running(s.creature, m)
      if k then
        local r, g, b = colour(k.color, s)
        if m.type == "spit" then
          local p = max(0, min(1, 1 - m.t / max(0.001, m.len)))
          local x, y = m.from.x + (m.targetx - m.from.x) * p, m.from.y + (m.targety - m.from.y) * p
          local z = (m.from.up or 10) * (1 - p) + 4 * min(60, far(m.from.x, m.from.y, m.targetx, m.targety) / 6) * p * (1 - p)
          lg.setColor(0, 0, 0, 0.3)
          lg.circle("fill", x + z * 0.3, y + z * 0.3, k.size / 2)
          lg.setColor(r, g, b, 1)
          lg.circle("fill", x, y, k.size / 2 * (1 + z / 120))
        elseif not k.fire then
          local x, y = mouth(s, m)
          local t = m.n * m.len - m.t
          for i = 1, 20 do
            local way = (i / 20 + t * 1.6) % 1
            local a = s.creature.h + sin(i * 12.9 + floor(t * 1.6 + i / 20)) * rad(k.width) / 2
            lg.setColor(r, g, b, 0.9 * (1 - way))
            blot(x + cos(a) * way * k.far, y + sin(a) * way * k.far, 5 + way * k.far * 0.14, i)
          end
        end
      end
    end
    lg.setColor(1, 1, 1, 1)
  end

  local function draw_left(d)
    local r, g, b = colour(d.color)
    lg.setColor(r, g, b, d.hole and 1 or 0.55 * min(1, d.left / 3))
    if d.ridge then blot(d.x, d.y, d.radius * 1.4, d.rotation + pi / 2, 0.7)
    elseif d.hole then
      lg.circle("fill", d.x, d.y, d.radius * 0.8)
      blot(d.x, d.y, d.radius * 1.4, d.rotation)
    else
      for i = 1, 6 do
        local t = d.rotation + i * 2.4
        blot(d.x + cos(t) * d.radius * 0.4, d.y + sin(t) * d.radius * 0.4, d.radius * 0.8, t)
      end
    end
    lg.setColor(1, 1, 1, 1)
  end

  -- For the player, and for other code ---------------------------------------------------------------------------------------------------------

  --- A move now, listed by the creature or not. x, y: where to; foe: at whom; opts: go, into reach first. False when it can't.
  function C.act(s, id, x, y, foe, opts)
    if not C.host.creature("act", s) then return false end
    if type(id) ~= "string" or not Moves.keys(s.creature.kind, id) then
      return C.host.call("act", "there is no move %s." .. C.host.nearest(id, C.Keys.move), id)
    end
    if (x ~= nil or y ~= nil) and not C.host.place("act", x, y) then return false end
    if foe ~= nil and not (type(foe) == "table" and foe.id and foe.x) then return C.host.call("act", "the fifth value is a soldier or a vehicle, not %s", foe) end
    if opts ~= nil and type(opts) ~= "table" then return C.host.call("act", "the options are a table, { go = true }, not %s", opts) end
    return Moves.start(s, id, x, y, foe, opts and opts.go and { phase = "go" } or nil)
  end
  --- The id of the move that runs, or false.
  function C.busy(s) return type(s) == "table" and s.creature ~= nil and s.creature.move ~= nil and s.creature.move.id or false end
  function C.stop(s) return C.host.creature("stop", s) and Moves.stop(s, "broken") end
  -- What a move of a pack's own can hold.
  local FIELDS = { verb = "string", phases = "table", keys = "table", shape = "string" }
  for key in ("start step contact finish from blows"):gmatch("%a+") do FIELDS[key] = "function" end
  for key in ("turns blow open walks steady timid release follows new_limb seen"):gmatch("[%a_]+") do FIELDS[key] = "boolean" end
  -- What one of its functions gives when it fails: the move ends, or goes on without it.
  local INSTEAD = { start = false, step = "broken", contact = false, blows = 1 }
  local function safe(name, def)
    local function guarded(what, fn, instead)
      return function(a, b, c, d)
        local ok, x, y = pcall(fn, a, b, c, d)
        if ok then
          if y == nil then return x end
          return x, y
        end
        C.host.failed(('the move "%s": its %s failed'):format(name, what), x)
        return instead
      end
    end
    local out = {}
    for key, v in pairs(def) do out[key] = type(v) == "function" and guarded(key, v, INSTEAD[key]) or v end
    if def.phases then
      out.phases = {}
      for phase, v in pairs(def.phases) do out.phases[phase] = type(v) == "function" and guarded("phases." .. tostring(phase), v, 0) or v end
    end
    return out
  end
  --- A move of a pack's own: { phases, keys, verb, start, step, contact, finish }, and turns = false, open, release, blow.
  function C.register_move(name, def)
    if type(name) ~= "string" then return C.host.call("register_move", 'the first value is a name, "shockwave", not %s', name) end
    if type(def) ~= "table" then return C.host.call("register_move", "the second value is a table, { verb = \"slam\", contact = function(s, m, k) ... end }, not %s", def) end
    for key, v in pairs(def) do
      local sort = FIELDS[key]
      if not sort then C.host.call("register_move", '"' .. tostring(key) .. '" is nothing a move has.' .. C.host.nearest(key, FIELDS))
      elseif type(v) ~= sort and not (key == "verb" and type(v) == "function") then return C.host.call("register_move", key .. " of " .. name .. " is a " .. sort .. ", not %s", v) end
    end
    for phase, v in pairs(def.phases or {}) do
      if type(v) ~= "function" and not (type(v) == "number" and v >= 0 and v <= 600) then
        return C.host.call("register_move", "phases." .. tostring(phase) .. " of " .. name .. " is a number of seconds or a function, not %s", v)
      end
    end
    for key, d in pairs(def.keys or {}) do
      local least = type(d) == "table" and d[2]
      if not (least == "flag" or type(least) == "table" or type(least) == "function" or type(least) == "number" and type(d[3]) == "number") then
        return C.host.call("register_move", "keys." .. tostring(key) .. " of " .. name .. ' needs { default, least, most, "what it is" }, not %s', d)
      end
    end
    if library[name] then C.host.call("register_move", 'there is a move "' .. name .. '" already; the later one counts') end
    library[name] = safe(name, def)
    if def.keys or not C.Keys.move[name] then C.Keys.add_move(name, def.keys) end
    if C.refresh then C.refresh(true) end
    return true
  end

  local CLICK = 5210
  local armed
  local function nearest(s, most)
    local best, least
    local list, n = Moves.gather(s, s.x, s.y, most)
    for i = 1, n do
      local d = Moves.gap(s, list[i])
      if list[i].health > 10 and (not best or d < least) then best, least = list[i], d end
    end
    return best
  end
  -- The button: starts its move, or walks into reach of it first. False: the cooldown doesn't begin.
  local function order(s, id, x, y, foe)
    if s.creature.move then Moves.stop(s, "broken") end
    return Moves.start(s, id, x, y, foe, { phase = "go" })
  end
  local function free_again(s, slot) Field.after_frame(function() s["skill" .. slot .. "Timer"] = 0 end) end
  local function press(s, id, slot)
    buttoned = 1                       -- or the game takes the click for an order as well
    local k = s.creature and Field.live(s) and Moves.keys(s.creature.kind, id)
    if not k then return free_again(s, slot) end
    local aim = k.button.aim or "none"
    if aim == "spot" then
      mousePrompt, mousePrompter, mousePromptLock, armed = CLICK, s.id, 1, { s = s, id = id, slot = slot, cooldown = k.button.cooldown or 20 }
      return free_again(s, slot)
    end
    if aim == "foe" then
      local foe = nearest(s, max(400, k.use.range and k.use.range[2] or 0))
      if not foe or not order(s, id, foe.x, foe.y, foe) then free_again(s, slot) end
    else
      if s.creature.move then Moves.stop(s, "broken") end
      if not Moves.start(s, id) then free_again(s, slot) end
    end
  end
  local function click(x, y, button)
    if mousePrompt ~= CLICK or button ~= 1 or player.gameState ~= 0 or pause ~= 0 or mousePromptLock ~= 0 or require("includes/pauseMenu").active() then return false end
    local a = armed
    mousePrompt, armed, selecting = 0, nil, false
    if a and a.s.creature and Field.live(a.s) then
      local mx, my = QM.Camera.to_map(x, y)
      if order(a.s, a.id, mx, my) then a.s["skill" .. a.slot .. "Timer"] = a.cooldown end
    end
    return true
  end
  local set_up = {}
  -- A button without an icon shows the creature as it is when that move strikes.
  local function icon_of(kind, k)
    local name = ("creature_button_" .. kind.id .. "_" .. k.id):gsub("[^%w]", "_")
    if not rawget(_G, name) then
      local verb = k.verb or library[k.type].verb
      rawset(_G, name, C.Rig.icon(kind.id, type(verb) == "string" and verb or C.Rig.attack(kind.id, 1), 34))
    end
    return name
  end
  -- The class skills of a creature the player commands, once for each kind.
  local function buttons(s)
    if s.playerControlled ~= 1 or not (s.creature and Field.live(s)) then return end
    local kind, any = Field.kind(s), false
    for _, k in ipairs(kind.moves) do
      if k.button then
        any = true
        local key = s.spec .. " " .. k.id
        if s.spec ~= "" and not set_up[key] then
          set_up[key] = true
          local b, id, def = k.button, k.id, nil
          -- The game's three places by the portrait first; a class of the mod's own choosing keeps its skills there.
          local slot = kind.rules and kind.rules.class and 4 or 1
          while QM.Skills.get(s.spec, slot) do slot = slot + 1 end
          def = QM.Skills.set({ class = s.spec, slot = slot, name = b.name or id, description = b.text, icon = b.icon or icon_of(kind, k), backdrop = not b.icon or nil, cooldown = b.cooldown or 20, unlock = b.unlock or 1,
            use = function(one) press(one, id, def.slot) end })
        end
      end
    end
    -- What comes with the first level is there from the start.
    if any then learnt(s, 1) end
  end

  function Moves.install()
    Field, Body = C.Field, C.Body
    _G.soldierHit = with_its_gun(soldierHit, true)
    _G.soldierMissed = with_its_gun(soldierMissed)
    QM.Damage.on(function(s, amount, source)
      local ok, left = pcall(wound, s, amount, source)
      if ok then return left end
      C.host.failed("what a move does to a wound wasn't worked out, so it counts as it came", left)
    end, C.MOD .. ":moves")
    QM.Decals.register(LEFT, { live = true, draw = draw_left })
    QM.Camera.on_map(marks, C.MOD .. ":moves")
    QM.Draw.at("sky", sky, C.MOD .. ":moves")
    CREATURES_BOOT.click = click
    C.on("spawned", buttons, C.MOD .. ":moves")
    local function all()
      armed = nil
      for _, s in ipairs(player.deployedTroops) do if s.creature then buttons(s) end end
    end
    QM.Events.on("battle_start", all, C.MOD .. ":moves")
    QM.Events.on("game_loaded", all, C.MOD .. ":moves")
    -- In the file a man has his own speed, so he isn't slow for ever without this mod.
    local P = require("includes/particlePersistence")
    local snapshot = P.snapshot
    function P.snapshot(...)
      local copy, stats = snapshot(...)
      for _, v in ipairs(copy.deployedTroops or {}) do
        local e = v.creatureMark
        if e and not (v.creature and v.dead == 0) then
          at_full_speed(v, e)
          if e.down then v.pinned = 0 end
          v.creatureMark = nil
        end
      end
      return copy, stats
    end
  end
end
