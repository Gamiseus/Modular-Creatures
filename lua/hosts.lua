-- What is seen and heard of the creatures: bodies, swarms, voices, steps, corpses, pieces, blood, portraits, settings.
return function(C)
  local Hosts = {}
  C.Hosts = Hosts
  local pi, sqrt, sin, cos, atan2, min, max, floor, ceil = math.pi, math.sqrt, math.sin, math.cos, math.atan2, math.min, math.max, math.floor, math.ceil
  local random = love.math.random
  local lg = love.graphics
  local CORPSE, STAIN, DROP, PRINT = "creature_ground", "creature_stain", "creature_blood", "creature_print"
  local MOST, MOST_PRINTS, MOST_STAINS = 200, 300, 400

  -- The player's settings, as config.toml has them.
  local USUAL = { creature_sounds = 100, screen_shake = true, warning_marks = true, warning_captions = false, gore = "game" }
  function Hosts.setting(id)
    local v = C.host.option(C.MOD, id)
    if v == nil then return USUAL[id] end
    return v
  end

  -- Voices. ---------------------------------------------------------------------------------------
  local asked, asking = {}, 0      -- what wants to be heard in this frame: { voice, d, volume, soft }, used again
  local playing = {}               -- at most eight: { source, d }
  local VOICES, STEPS = 8, 4       -- steps never take more than half of them
  local packs = { idle = {}, spotted = {} }      -- one voice for a pack: when it was last heard, by pack

  --- How loud something at s.x, s.y is, 0 to 1, by the game's own steps of distance.
  function Hosts.loud(s) return stepScale(s) end

  local function ask(voice, s, far, soft)
    local volume = Hosts.setting("creature_sounds") / 100
    if volume <= 0 then return false end
    local loud = Hosts.loud(s)
    local d = (s.x - 640 - player.screenx) ^ 2 + (s.y - 360 - player.screeny) ^ 2
    if far and d < 1240 ^ 2 then loud = max(loud, 0.5) end
    if loud <= 0 then return false end
    asking = asking + 1
    local a = asked[asking]
    if not a then a = {} asked[asking] = a end
    a.voice, a.d, a.volume, a.soft = voice, d, volume * loud * voice.volume, soft
    return true
  end

  --- A creature's voice for an occasion or a move's id. far: a warning, heard well from 1,240 pixels away.
  function Hosts.voice(s, what, far)
    local c = s.creature
    local kind = C.kinds[c.kind]
    local voice = kind and kind.voice and kind.voice[what]
    if not voice then return false end
    local b, now = C.Field.body(s), C.Field.clock
    -- They don't all begin at once.
    if not b.spoke then b.spoke = { idle = now - random() * (kind.voice.idle and kind.voice.idle.every or 0) } end
    local spoke, key = b.spoke, what
    if packs[what] and c.pack then spoke, key = packs[what], c.pack end
    if voice.every > 0 then
      if spoke[key] and now < spoke[key] + voice.every then return false end
      -- One too far away to be heard doesn't speak for its pack.
      if not far and Hosts.loud(s) <= 0 then return false end
      spoke[key] = now
    end
    if voice.chance < 1 and random() >= voice.chance then return false end
    return ask(voice, s, far, what == "step")
  end

  local function start(a)
    local voice = a.voice
    if voice.missing then return end
    if not (QM.Sounds.lines[voice.sound] or QM.Sounds.find(voice.sound)) then
      voice.missing = true
      return
    end
    local source = QM.Sounds.play(voice.sound, min(1, a.volume))
    if not source then return end
    source:setPitch(voice.pitch[1] + (voice.pitch[2] - voice.pitch[1]) * random())
    playing[#playing + 1] = { source = source, d = a.d }
  end
  -- The nearest first. When all places are taken, a nearer one gets that of the farthest.
  local function speak()
    if asking == 0 then return end
    for i = 2, asking do
      local a, k = asked[i], i - 1
      while k > 0 and asked[k].d > a.d do asked[k + 1] = asked[k] k = k - 1 end
      asked[k + 1] = a
    end
    for i = #playing, 1, -1 do if not playing[i].source:isPlaying() then table.remove(playing, i) end end
    for pass = 1, 2 do
      for i = 1, asking do
        local a = asked[i]
        if (a.soft and 2 or 1) == pass then
          if #playing >= VOICES and pass == 1 then
            local far = 1
            for k = 2, #playing do if playing[k].d > playing[far].d then far = k end end
            if playing[far].d > a.d then playing[far].source:stop() table.remove(playing, far) end
          end
          if #playing < (pass == 1 and VOICES or STEPS) then start(a) end
        end
      end
    end
    asking = 0
  end

  -- Captions and shaking. --------------------------------------------------------------------------
  local captions = {}              -- { text, t }
  --- A line for those who can't hear a warning.
  function Hosts.caption(text)
    if not Hosts.setting("warning_captions") then return end
    for i = #captions, 1, -1 do if captions[i].text == text then table.remove(captions, i) end end
    captions[#captions + 1] = { text = text, t = 3 }
    if #captions > 3 then table.remove(captions, 1) end
  end
  local function draw_captions()
    if #captions == 0 then return end
    lg.setFont(bigFont)
    for i = 1, #captions do
      local e = captions[i]
      local y, a = 610 - (#captions - i) * 26, min(1, e.t * 2)
      lg.setColor(0, 0, 0, a)
      for k = -1, 1, 2 do lg.printf(e.text, k, y, 1280, "center") lg.printf(e.text, 0, y + k, 1280, "center") end
      lg.setColor(1, 0.93, 0.7, a)
      lg.printf(e.text, 0, y, 1280, "center")
    end
    lg.setColor(1, 1, 1, 1)
  end

  local spot = { x = 0, y = 0 }
  --- Shakes the screen, less the farther away x, y is. The game's own shells shake it by 3 to 5.
  function Hosts.shake(x, y, amount)
    if not Hosts.setting("screen_shake") then return end
    spot.x, spot.y = x, y
    amount = amount * Hosts.loud(spot)
    if amount >= 0.5 and amount > screenShake then screenShake, screenShakeTimer = amount, 0.2 end
  end

  -- Steps. ------------------------------------------------------------------------------------------
  local function heavy(sound, low, high) return { sound = sound, volume = 1, pitch = { low, high } } end
  local THUD = { earth = heavy("dirtStep", 0.5, 0.6), mud = heavy("hurtgenStep", 0.5, 0.6), snow = heavy("snowStep", 0.5, 0.6), water = heavy("waterStep", 0.6, 0.7) }
  local FALL, SPLASH = heavy("bodyFalls", 0.5, 0.6), heavy("waterExplo", 0.8, 1)

  local function ground(s)
    if inWater(s) then return "water" end
    if player.gainz > 138 and player.gainz < 163 then return "mud" end
    if player.gainz > 186 and player.gainz < 216 or player.gameType == 1 and specialEvent == "Xmas" and player.mnb2SubGame == 99 then return "snow" end
    return "earth"
  end
  local puffs = 0                  -- how many may still be raised: a herd raises no more than 40 a second
  local function dust(on, x, y, n, size)
    if on == "water" then return createWaterCircle(x, y, 3 * size) end
    if on == "mud" then return end
    for _ = 1, n do
      local p = QM.Particles.spawn(on == "snow" and "snowBall" or "lilSmoke", x + random(-4, 4) * size, y + random(-4, 4) * size, random() * 2 * pi)
      p.scale = on == "snow" and 0.2 or size
      if on == "earth" then p.alpha, p.fade = 40, 0.4 end
    end
  end

  --- Water thrown up where it goes under or comes out.
  function Hosts.splash(s)
    local r = C.Field.kind(s).body.r
    for i = 1, 3 do createWaterCircle(s.x, s.y, r * i / 2) end
    for i = 1, min(36, 1.5 * r) do
      local a = random() * 2 * pi
      local p = QM.Particles.spawn(i % 3 == 0 and "snowBall" or "waterBall2", s.x + cos(a) * r * 0.7, s.y + sin(a) * r * 0.7, a)
      if i % 3 == 0 then p.alpha, p.fade, p.scale = 110, 1, r / 120 else p.velocity, p.scale = r * (4 + 6 * random()), min(1.5, 0.4 + r / 40) end
    end
    ask(SPLASH, s)
  end

  local function print_of(id)
    local kind = C.kinds[id]
    return kind and kind.body.prints and C.host.picture(kind, kind.body.prints)
  end
  --- Takes the oldest away when there are `most` of a name, or of those of it that have a key.
  function Hosts.room_for(name, most, key)
    local n, first = 0, nil
    for _, d in ipairs(QM.Decals.list()) do
      if d.name == name and (not key or d[key]) then n, first = n + (d.small and 0.1 or 1), first or d end
    end
    if n >= most then QM.Decals.remove(first) end
  end
  local room_for = Hosts.room_for

  local function step(s, c, b, kind, x, y, weight)
    if c.z > 8 or c.z < 0 and C.Body.in_water(s) then return end
    b.foot = b.foot == 1 and -1 or 1
    x, y = x - sin(c.h) * kind.body.r * 0.5 * b.foot, y + cos(c.h) * kind.body.r * 0.5 * b.foot
    local own = kind.voice and kind.voice.step
    if own then Hosts.voice(s, "step") end
    if weight < 2 and not kind.body.prints then return end
    local on = ground(s)
    if kind.body.prints and on ~= "water" and print_of(c.kind) then
      room_for(PRINT, MOST_PRINTS)
      QM.Decals.add(PRINT, x, y, c.h - pi / 2, 5 * (c.size or 1), { kind = c.kind, foot = b.foot })
    end
    if weight < 2 then return end
    if not own then ask(THUD[on], s, false, true) end
    if (b.want.alpha or 0) > 0 then
      local n = on == "water" and 1 or min(3, floor(weight / 2), floor(puffs))
      puffs = puffs - n
      if n > 0 then dust(on, x, y, n, min(2, 0.6 + weight / 6)) end
    end
    if weight >= 4 then Hosts.shake(x, y, 1) end
  end
  local function land(s, c, b, weight)
    if (b.want.alpha or 0) > 0 then dust(ground(s), s.x, s.y, min(8, 2 + ceil(weight)), min(2, 0.8 + weight / 6)) end
    if weight < 2 then return end
    ask(FALL, s)
    Hosts.shake(s.x, s.y, min(5, 1 + weight / 2))
  end

  -- Several bodies with one health. ------------------------------------------------------------------
  -- b.members: those that stand beside the first one, { i, rig, want, x, y, h, w, r }, i from 2 on. The first one's
  -- place is the soldier's, and it falls last. c.fallen, in the save: the numbers of those that are gone.
  local function together(kind) return kind.bodies.count + (kind.bodies.kind == "self" and 0 or 1) end
  local function sort_of(kind) return kind.bodies and ("%s %d %g"):format(kind.bodies.kind, together(kind), kind.bodies.radius) end
  local function wander(m, s)
    local t, k = C.Field.clock, m.sway
    return s.x + cos(m.a) * m.d + sin(t * m.slow + m.a) * k, s.y + sin(m.a) * m.d + sin(t * m.quick + m.a * 2) * k
  end
  local function members(s, b, kind)
    if b.members then return b.members end
    local c, list = s.creature, {}
    b.members, b.reached, b.sort = list, {}, sort_of(kind)
    local n = together(kind)
    local id = kind.bodies.kind == "self" and c.kind or C.renamed(kind.bodies.kind)
    if not id then
      kind.bodies = nil
      return list
    end
    local gone, fallen = {}, {}
    for _, i in ipairs(c.fallen or {}) do if i <= n then gone[i], fallen[#fallen + 1] = true, i end end
    -- One that was wounded in another body, or by other rules, has no more of them than its health is worth.
    local left = max(1, ceil(n * s.health / s.maxHealth))
    for i = n, 2, -1 do if not gone[i] and n - #fallen > left then gone[i], fallen[#fallen + 1] = true, i end end
    c.fallen = fallen[1] and fallen or nil
    for i = 2, n do
      if not gone[i] then
        local seed = c.seed + i * 7919
        local look = C.Field.look(s)
        look.seed = seed
        if id ~= c.kind then look.skin, look.size = nil, nil end
        local m = { i = i, id = id, rig = C.Rig.new(id, look), want = C.Rig.want(), h = c.h, w = 0, r = C.kinds[id].facts.r * (look.size or 1),
          a = 2.4 * i + c.seed % 6.28, d = kind.bodies.radius * sqrt((i - 1.5) / (n - 1)), sway = 0.35 * kind.bodies.radius / sqrt(n),
          slow = 2 * pi / (3 + seed % 4), quick = 2 * pi / (3.6 + seed % 3) }
        m.x, m.y = wander(m, s)
        m.want.x, m.want.y, m.want.face, m.want.alpha = m.x, m.y, m.h, b.want.alpha
        C.Rig.step(m.rig, 0, m.want)
        list[#list + 1] = m
      end
    end
    return list
  end
  local function bodies_of(s)
    local kind = C.Field.kind(s)
    if not kind.bodies then return nil end
    local list = members(s, C.Field.body(s), kind)
    return kind.bodies and list
  end

  --- After new rules: when they say other bodies, those are made anew.
  function Hosts.recount(s)
    local b = C.Field.bodies[s]
    if b and b.members and b.sort ~= sort_of(C.Field.kind(s)) then b.members = nil end
    for _, m in ipairs(b and b.members or {}) do m.r = C.kinds[m.id].facts.r * (m.rig.look.size or 1) end
  end
  --- How many of a creature's bodies stand; 1 for most.
  function Hosts.standing(s)
    local list = bodies_of(s)
    return list and #list + 1 or 1
  end
  --- Where the i-th of a creature's bodies is, 1 to Hosts.standing(s); nil: there is none.
  function C.member(s, i)
    if not C.host.creature("member", s) or not C.host.number("member", "the second value", i) then return nil end
    if i == 1 then return s.x, s.y end
    local list = bodies_of(s)
    local m = list and list[i - 1]
    if m then return m.x, m.y end
  end

  -- The body nearest to x, y (nil: the first one), the distance to its middle, and its radius.
  local function nearest(s, list, x, y)
    local best, r = nil, C.Field.kind(s).facts.r * (s.creature.size or 1)
    local near = sqrt((s.x - x) ^ 2 + (s.y - y) ^ 2)
    for i = 1, #list do
      local m = list[i]
      local d = sqrt((m.x - x) ^ 2 + (m.y - y) ^ 2)
      if d - m.r < near - r then best, near, r = m, d, m.r end
    end
    return best, near, r
  end
  --- The point of a swarm nearest to x, y, and how far away it is: the edge of one of its bodies.
  function Hosts.edge(s, x, y)
    local m, d, r = nearest(s, bodies_of(s) or {}, x, y)
    if d <= r then return x, y, 0 end
    m = m or s
    return m.x + (x - m.x) * r / d, m.y + (y - m.y) * r / d, d - r
  end
  --- What a wound takes from a swarm. A blast takes the bodies it reaches, a blow or a bullet one, and none loses
  --- more than its own share of the health.
  function Hosts.reached(s, amount, source)
    local list = bodies_of(s)
    if not list then return amount end
    local b, share = C.Field.body(s), s.maxHealth / together(C.Field.kind(s))
    local blast, from = source.explosion, source.by
    if source.lethal then amount = share end
    if type(blast) == "table" and blast.x then
      local inner, outer = (blast.blastRadius or 0) / 2, blast.fragRadius or 0
      local sum = 0
      for i = 0, #list do
        local m = list[i] or s
        local d = sqrt((m.x - blast.x) ^ 2 + (m.y - blast.y) ^ 2) - (m.r or C.Field.kind(s).facts.r)
        local k = d <= inner and 1 or d <= outer and 0.5 or 0
        sum = sum + k
        if k > 0 and m ~= s then b.reached[#b.reached + 1] = m.i end
      end
      return sum * min(share, amount)
    end
    if source.kind == "fire" or source.kind == "gas" or type(from) ~= "table" or not from.x then return amount end
    local m = nearest(s, list, from.x, from.y)
    if m then b.reached[#b.reached + 1] = m.i end
    return min(share, amount)
  end

  local lay_down
  -- One falls: one a wound reached, else the last.
  local function fall(s, c, b, how)
    local list, at = b.members, nil
    for k = #b.reached, 1, -1 do
      for i = 1, #list do if list[i].i == b.reached[k] then at = i end end
      b.reached[k] = nil
      if at then break end
    end
    local m = table.remove(list, at or #list)
    c.fallen = c.fallen or {}
    c.fallen[#c.fallen + 1] = m.i
    lay_down(m.id, m.rig, m.want, m.h, how, s, 0.1)
  end
  local function follow(s, c, b, kind, dt)
    local list, main = members(s, b, kind), b.want
    if not kind.bodies then return end
    local stand = max(1, ceil(together(kind) * s.health / s.maxHealth))
    while #list + 1 > stand do fall(s, c, b, b.last and b.last.kind or true) end
    -- Healed or given new numbers: nobody comes back.
    if #b.reached > 4 * #list then for k = #b.reached, 1, -1 do b.reached[k] = nil end end
    local still = main.stunned or main.frozen == 1
    for i = 1, #list do
      local m, want = list[i], list[i].want
      local x, y = wander(m, s)
      local dx, dy = x - m.x, y - m.y
      local d = sqrt(dx * dx + dy * dy)
      if d > 400 then m.x, m.y = x, y          -- put somewhere else
      elseif d > 0.5 and not still then
        local go = min(d, min(1.6 * max(s.speed, 30), 3 * d) * dt)
        m.x, m.y = m.x + dx * go / d, m.y + dy * go / d
      end
      local near = main.act and (main.act_x - m.x) ^ 2 + (main.act_y - m.y) ^ 2 < (m.r + kind.body.reach + 30) ^ 2
      local face = near and atan2(main.act_y - m.y, main.act_x - m.x) or d > 4 and atan2(dy, dx) or c.h
      if not still then m.h, m.w = C.Rig.turn(m.h, m.w, face, C.kinds[m.id].facts.T, C.kinds[m.id].body.turn, dt) end
      want.x, want.y, want.face, want.alpha = m.x, m.y, m.h, main.alpha
      want.height, want.depth, want.above, want.ground, want.mood = main.height, main.depth, main.above, main.ground, main.mood
      want.burning, want.stunned, want.frozen, want.wet = main.burning, main.stunned, main.frozen, main.wet
      want.charges = main.charges
      want.act, want.act_id, want.act_with, want.act_in = near and main.act or nil, main.act_id, main.act_with, main.act_in
      want.act_phase, want.act_part, want.power = main.act_phase, main.act_part, main.power
      want.act_x, want.act_y, want.act_h = main.act_x, main.act_y, main.act_h
      C.Rig.step(m.rig, dt, want)
    end
  end

  -- Bodies. ---------------------------------------------------------------------------------------
  local rigs, high = {}, {}
  local dying = {}          -- { rig, want, corpse, t }
  local falling = {}        -- the corpses of those
  local thrown = {}         -- pieces that fly or lie: { list, t, keep }
  function Hosts.dying() return #dying > 0 or #thrown > 0 end

  local function clean() lg.setColor(1, 1, 1, 1) lg.setBlendMode("alpha") lg.setShader() end
  local function height(s) return C.Field.kind(s).body.tall + s.creature.z + (C.Links.clings(s) and 14 or 0) end
  local tall = setmetatable({}, { __mode = "k" })     -- how high each one reaches in this frame
  local function lower(a, b)
    local x, y = tall[a], tall[b]
    if x ~= y then return x < y end
    if a.y ~= b.y then return a.y < b.y end
    return a.id < b.id
  end
  local function draw_all(s, b, pass)
    for i = 1, b.members and #b.members or 0 do C.Rig.draw(b.members[i].rig, pass) end
    C.Rig.draw(b.rig, pass)
  end

  local STARS = { "star1", "star2", "star3", "star4", "star5", "star6" }
  local FLAMES
  local function flames(rig, r, a)
    FLAMES = FLAMES or { burningFlame1, burningFlame2, burningFlame3, burningFlame4 }
    local size = 0.5 * max(0.4, min(1, r / 10))
    lg.setColor(1, 1, 1, a * 160 / 255)
    for i = 0, ceil(r / 20) do
      local x, y = rig.x, rig.y
      if i > 0 then x, y = C.Rig.surface(rig, i) end
      local beat = floor(C.Field.clock * 12) + i * 7
      lg.draw(FLAMES[beat % 4 + 1], x, y, beat * 2.4, size, size, 60, 67)
    end
  end
  -- What lies over a body whatever its height: flames, and stars round a stunned one.
  local function over_it(s, b)
    local a = b.want.alpha
    if a <= 0 then return end
    if s.onFire == 1 then
      flames(b.rig, C.Field.kind(s).facts.r, a)
      for i = 1, b.members and #b.members or 0 do flames(b.members[i].rig, b.members[i].r, a) end
    end
    if s.confused > 0 then
      lg.setColor(1, 1, 1, a)
      local out = stunStar:getHeight() + max(0, C.Field.kind(s).body.r - 10) / 0.2
      for i = 1, 6 do lg.draw(stunStar, s.x, s.y, s[STARS[i]], 0.2, 0.2, stunStar:getWidth() / 2, out) end
    end
    lg.setColor(1, 1, 1, 1)
  end
  -- Who sits on it or hangs in its claws comes between its body and what lies in front of him.
  local one, body, above = {}, nil, nil
  local function with_it(v)
    if v.creature and C.Field.live(v) then return body(v) end
    one[1] = v
    clean()
    QM.Draw.run("soldiers", one)
  end
  local function with_it_above(v)
    if v.creature and C.Field.live(v) then return above(v) end
    with_it(v)
  end
  function body(s)
    local b = C.Field.body(s)
    draw_all(s, b, "body")
    if not C.Links.high(s) then
      C.Links.each(s, with_it)
      draw_all(s, b, "front")
      over_it(s, b)
    end
  end
  function above(s)
    local b = C.Field.body(s)
    draw_all(s, b, "over")
    if C.Links.high(s) then
      C.Links.each(s, with_it_above)
      draw_all(s, b, "front")
      over_it(s, b)
    end
  end

  --- One by itself, with whom it carries, on something that isn't a creature.
  function Hosts.draw_one(s) clean() body(s) clean() end

  local function circle(s, size, r, g, b, a)
    if size <= 0 then return end
    lg.setColor(r, g, b, max(0, a))
    lg.circle("line", s.x, s.y, size * (s.qmBody and s.qmBody.ring or 1))
  end
  -- The game's circles at the creature's size.
  local function circles(s)
    if s.selected == true or s.retreating > 0 and s.playerControlled == 1 then
      local ring = s.qmBody and s.qmBody.ring or 1
      if s.selected == true then
        lg.setColor(1, 1, 1, 50 / 255)
        lg.draw(selectionCircle, s.x, s.y, 0, ring * (1 + selectCircle / 10), ring * (1 + selectCircle / 10), 20, 20)
      end
      if s.retreating > 0 and s.playerControlled == 1 then
        lg.setColor(1, 0, 0, 50 / 255)
        lg.draw(selectionCircle, s.x, s.y, 0, ring * (1 + panicCircle / 10), ring * (1 + panicCircle / 10), 20, 20)
      end
    end
    circle(s, s.promotionCircle, 1, 1, 0, 1 - s.promotionCircle * 3 / 255)
    circle(s, s.highlightCircle, 1, 1, 1, 1 - s.highlightCircle * 3 / 255)
    if C.Field.body(s).want.alpha > 0 then circle(s, s.fearCircle, 1, 0, 0, 1) end
  end

  -- All shadows, then all pieces: one change of the blend mode for all of them.
  local function draw_pieces(lying)
    if #thrown == 0 then return end
    for pass = 1, 2 do
      if pass == 2 then lg.setBlendMode("alpha", "premultiplied") end
      for i = 1, #thrown do
        local e = thrown[i]
        local a = min(1, (e.keep - e.t) / 3)
        for k = 1, #e.list do
          local p = e.list[k]
          if (p.height <= 0) == lying then
            local o = pass == 1 and 1.5 + 0.42 * max(0, p.height) or 0
            if pass == 1 then lg.setColor(0, 0, 0, 0.3 * a) else lg.setColor(p.r * a, p.g * a, p.b * a, a) end
            lg.draw(p.image, p.quad, p.x + o, p.y + o, p.angle, p.sx, p.sy, p.ox, p.oy)
          end
        end
      end
    end
    lg.setBlendMode("alpha")
    lg.setColor(1, 1, 1, 1)
  end

  --- list: the creatures to show; men: everybody else, drawn by pass(men).
  function Hosts.draw(list, men, pass)
    local Rig, n, k = C.Rig, #list, 0
    for i = 1, n do tall[list[i]] = height(list[i]) end
    table.sort(list, lower)
    for i = 1, n do
      local b = C.Field.body(list[i])
      k = k + 1
      rigs[k] = b.rig
      local more = bodies_of(list[i])
      for m = 1, more and #more or 0 do k = k + 1 rigs[k] = more[m].rig end
    end
    for i = 1, #dying do k = k + 1 rigs[k] = dying[i].rig end
    for i = #rigs, k + 1, -1 do rigs[i] = nil end
    Rig.crowd = k > 100
    local x0, y0, x1, y1 = QM.Camera.view()
    Rig.frame(rigs, k, x0, y0, x1, y1, QM.Camera.zoom())
    draw_pieces(true)
    for i = 1, k do Rig.draw(rigs[i], "under") end
    clean()
    for i = 1, n do circles(list[i]) end
    clean()
    Rig.shadows("ground")
    for i = 1, #dying do Rig.draw(dying[i].rig, "body") Rig.draw(dying[i].rig, "front") end
    C.Links.shadows()
    -- Below 0.7 of a man's height they are under the men, the others over them.
    local i = 1
    while i <= n and height(list[i]) < 14 do if not C.Links.carried(list[i]) then body(list[i]) end i = i + 1 end
    clean()
    pass(men)
    clean()
    while i <= n do if not C.Links.carried(list[i]) then body(list[i]) end i = i + 1 end
    clean()
    draw_pieces(false)
    for h = 1, n do high[h] = list[h] end
    for h = #high, n + 1, -1 do high[h] = nil end
  end
  local function sky()
    if #high == 0 then return end
    C.Rig.shadows("high")
    for i = 1, #high do
      if not C.Links.carried(high[i]) then above(high[i]) end
    end
  end
  local function lights()
    for i = #high, 1, -1 do
      draw_all(high[i], C.Field.body(high[i]), "glow")
      high[i] = nil
    end
  end

  -- Pieces. -------------------------------------------------------------------------------------------
  -- Throws the parts of a body about, or those meant by name, away from a blast on the side of -dx, -dy.
  local function throw(rig, name, dx, dy)
    local gore = Hosts.setting("gore")
    if gore == "none" then return end
    local list, out = C.Rig.pieces(rig, name), {}
    for i, p in ipairs(list) do
      if gore == "game" or i % 2 == 1 then
        p.vx, p.vy, p.spin = p.vx + dx * 60, p.vy + dy * 60, (random() - 0.5) * 16
        p.height = max(1, p.height)
        out[#out + 1] = p
      end
    end
    thrown[#thrown + 1] = { list = out, t = 0, keep = gore == "less" and 10 or 60 }
    local n = 0
    for i = #thrown, 1, -1 do
      n = n + #thrown[i].list
      if n > 400 then table.remove(thrown, i) end
    end
  end
  local function fly(dt)
    for i = #thrown, 1, -1 do
      local e = thrown[i]
      e.t = e.t + dt
      if e.t >= e.keep then table.remove(thrown, i)
      else
        for k = 1, #e.list do
          local p = e.list[k]
          if p.height > 0 then
            p.vh = p.vh - 260 * dt
            p.height = p.height + p.vh * dt
            p.x, p.y, p.angle = p.x + p.vx * dt, p.y + p.vy * dt, p.angle + p.spin * dt
          end
        end
      end
    end
  end

  -- Death and corpses. ------------------------------------------------------------------------------
  local smoking = {}               -- burnt corpses: { x, y, t, puff }
  -- A body goes on dying where it stands and then lies there. small: how much it counts among the corpses.
  function lay_down(id, rig, want, h, how, s, small)
    local burnt = how == "fire" or want.burning and true or false
    local look = rig.look
    room_for(CORPSE, MOST)
    local d = QM.Decals.add(CORPSE, want.x, want.y, rig.kind.look.facing == "none" and 0 or h - pi / 2, 10, { kind = id, skin = look.skin, seed = look.seed,
      scale = look.size, side = s.faction, small = small and true or nil, burnt = burnt or nil,
      meat = (C.kinds[id].body.meat or s.creature.given.health / 100) * (small or 1), left = 1, ready = false })
    want.dead, want.act, want.health, want.burning = type(how) == "string" and "dead_" .. how or how, nil, 0, burnt
    dying[#dying + 1] = { rig = rig, want = want, corpse = d, t = 0, fall = C.Body.falls(s) }
    falling[d] = true
    if burnt then smoking[#smoking + 1] = { x = want.x, y = want.y, t = 10, puff = 0 } end
    QM.Decals.changed()
    return d
  end
  --- Called while s is still the creature. Its other bodies fall with it.
  function Hosts.corpse(s, how)
    if s.creature.zone == "below" then return C.Body.mound(s) end
    local c, b = s.creature, C.Field.body(s)
    Hosts.voice(s, "death")
    b.want.x, b.want.y = s.x, s.y
    local last = b.last
    if how == "burst" and last and c.given.health >= C.Field.kind(s).body.frail and last.power * s.maxHealth / 5 >= 150 and Hosts.setting("gore") ~= "none" then
      -- A strong one stays whole but for a few limbs.
      local limbs = C.Field.kind(s).facts.limbs
      for _ = 1, min(#limbs, random(3)) do
        local name = limbs[random(#limbs)]
        if not b.want.lost[name] then
          b.want.lost[name] = 1
          throw(b.rig, name, last.dx, last.dy)
        end
      end
    end
    b.corpses = {}
    for i, m in ipairs(b.members or {}) do b.corpses[i] = lay_down(m.id, m.rig, m.want, m.h, how, s, 0.1) end
    return lay_down(c.kind, b.rig, b.want, c.h, how, s, b.members and 0.1)
  end
  local function lay(i)
    local e = table.remove(dying, i)
    falling[e.corpse] = nil
    local _, pose = C.Rig.rest(e.rig)
    e.corpse.pose, e.corpse.ready = pose, true
    QM.Decals.changed()
  end
  local function remove(d)
    for i = #dying, 1, -1 do if dying[i].corpse == d then table.remove(dying, i) end end
    for i = #smoking, 1, -1 do if smoking[i].x == d.x and smoking[i].y == d.y then table.remove(smoking, i) end end
    falling[d] = nil
    QM.Decals.remove(d)
  end
  --- Torn apart: no body stays, only pieces and stains. d: the corpse it already has.
  function Hosts.burst(s, d)
    local gore = Hosts.setting("gore")
    if gore == "none" then return end
    local b = C.Field.bodies[s]
    if d then remove(d) end
    if b then
      local dx, dy = b.last and b.last.dx or 0, b.last and b.last.dy or 0
      throw(b.rig, nil, dx, dy)
      for i, m in ipairs(b.members or {}) do
        if b.corpses and b.corpses[i] then remove(b.corpses[i]) end
        throw(m.rig, nil, dx, dy)
      end
    end
    for _ = 1, 4 do spawnBlood(s) end
  end

  local scorched = 0
  -- Fires on the ground blacken the corpses they touch, once a second.
  local function scorch()
    if C.Field.clock < scorched + 1 and C.Field.clock >= scorched or #player.fire == 0 then return end
    scorched = C.Field.clock
    local changed = false
    for _, d in ipairs(QM.Decals.list()) do
      if d.name == CORPSE and not d.burnt then
        for _, f in ipairs(player.fire) do
          if (f.x - d.x) ^ 2 + (f.y - d.y) ^ 2 < 25 ^ 2 then d.burnt, changed = true, true break end
        end
      end
    end
    if changed then QM.Decals.changed() end
  end

  -- The frame, after the creatures have walked. -------------------------------------------------------
  function Hosts.hosts(dt)
    puffs = min(8, puffs + 40 * dt)
    local troops = player.deployedTroops
    for i = 1, #troops do
      local s = troops[i]
      if s.creature and C.Field.live(s) then
        local c, b, kind = s.creature, C.Field.body(s), C.Field.kind(s)
        local n, events = C.Rig.events(b.rig)
        for k = 1, n do
          local e = events[k]
          if e.what == "step" then step(s, c, b, kind, e.x, e.y, e.weight)
          elseif e.what == "land" then land(s, c, b, e.weight) end
        end
        if kind.voice then
          if not c.foe and not c.move then Hosts.voice(s, "idle") end
          local seen = s.flagged > 0
          if seen and not b.seen and s.faction ~= "allied" then Hosts.voice(s, "spotted") end
          b.seen = seen
        end
        if kind.bodies then follow(s, c, b, kind, dt) end
      end
    end
    for i = #dying, 1, -1 do
      local e = dying[i]
      e.t = e.t + dt
      C.Rig.step(e.rig, dt, e.want)
      local up = e.fall and C.Body.falling(e.fall, e.want, e.corpse, dt)
      if not up and (C.Rig.over(e.rig) or e.t > 2) then lay(i) end
    end
    for i = #smoking, 1, -1 do
      local e = smoking[i]
      e.t, e.puff = e.t - dt, e.puff - dt
      if e.puff <= 0 then
        e.puff = 0.7
        local p = QM.Particles.spawn("blackSmoke", e.x, e.y, 0)
        p.scale, p.alpha = 0.2, 40
      end
      if e.t <= 0 then table.remove(smoking, i) end
    end
    for i = #captions, 1, -1 do
      captions[i].t = captions[i].t - dt
      if captions[i].t <= 0 then table.remove(captions, i) end
    end
    scorch()
    fly(dt)
    speak()
  end
  local laid, count = nil, 0       -- the corpses in the picture: their sum (below) and how many
  local function empty(list) for i = #list, 1, -1 do list[i] = nil end end
  function Hosts.clear()
    if count > 0 then
      laid, count = nil, 0
      C.Rig.corpses({})
    end
    empty(dying) empty(high) empty(thrown) empty(smoking) empty(captions)
    for d in pairs(falling) do falling[d] = nil end
    for _, list in pairs(packs) do for k in pairs(list) do list[k] = nil end end
    asking = 0
    QM.Decals.changed()
  end
  function Hosts.shift(dx)
    for _, e in ipairs(dying) do e.want.x = e.want.x + dx C.Rig.shift(e.rig, dx, 0) end
    for _, e in ipairs(smoking) do e.x = e.x + dx end
    for _, e in ipairs(thrown) do for _, p in ipairs(e.list) do p.x = p.x + dx end end
    for _, b in pairs(C.Field.bodies) do
      for _, m in ipairs(b.members or {}) do m.x, m.want.x = m.x + dx, m.want.x + dx C.Rig.shift(m.rig, dx, 0) end
    end
  end

  local rest = {}
  local function decals(list, _, _, pass)
    -- sum: a number that changes with whatever is seen of the corpses.
    local n, k, sum = 0, 0, 0
    for i = 1, #list do
      local d = list[i]
      if d.name == CORPSE then
        k = k + 1
        -- Left while it was dying: it lies in the last picture of its death.
        if not d.ready and not falling[d] then d.ready = true end
        if d.ready then sum = (sum * 7 + d.x + 3 * d.y + 11 * d.left + (d.burnt and 5 or 0) + (C.renamed(d.kind) and 2 or 1)) % 1e9 end
      else n = n + 1 rest[n] = d end
    end
    for i = #rest, n + 1, -1 do rest[i] = nil end
    if k > 0 or count > 0 then
      if sum ~= laid or k ~= count then
        laid, count = sum, k
        local lying = {}
        for i = 1, #list do
          local d = list[i]
          if d.name == CORPSE and d.ready and C.renamed(d.kind) then
            lying[#lying + 1] = { key = d, x = d.x, y = d.y, rotation = d.rotation, kind = C.renamed(d.kind), pose = d.pose or "dead", left = d.left,
              burnt = d.burnt and 1 or 0, look = { skin = d.skin, seed = d.seed, size = d.scale, side = d.side } }
          end
        end
        C.Rig.corpses(lying)
      end
      C.Rig.draw_corpses()
      clean()
    end
    if n > 0 then pass(rest) end
  end

  -- Blood: body.blood is "red", "none" or a colour, "7fae3c". ----------------------------------------
  local stains, stain = {}, nil    -- where each lies in the one picture that holds them all
  local colours = {}
  local function colour(hex)
    local c = colours[hex]
    if not c then
      c = { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
      colours[hex] = c
    end
    return c[1], c[2], c[3]
  end
  local function blood_of(s)
    local gore = Hosts.setting("gore")
    local kind = C.kinds[s.creature.kind]
    return gore == "none" and "none" or kind and kind.body.blood or "red", gore == "less"
  end
  --- The drops the game added to its particles since from, for a creature that was hit.
  function Hosts.bleed(s, from)
    local blood, less = blood_of(s)
    if blood == "red" and not less then return end
    for i = #player.particles, from + 1, -1 do
      local p = player.particles[i]
      if type(p.sprite) == "string" and p.sprite:find("^bloodPix") then
        local drop = blood ~= "none" and not (less and i % 2 == 0)
        if blood ~= "red" or not drop then table.remove(player.particles, i) end
        if drop and blood ~= "red" then
          local own = QM.Particles.spawn(DROP, p.x, p.y, p.rotationz)
          for k, v in pairs(p) do if k ~= "typez" and k ~= "sprite" then own[k] = v end end
          own.tint = blood
        end
      end
    end
  end

  -- Portraits. ------------------------------------------------------------------------------------------
  -- The game puts a face together from numbers: _G["face_eyes" .. soldier.eyes]. A creature has names there instead:
  -- its portrait as the eyes, and nothing for the rest.
  local faces, unpainted, painted = {}, {}, {}      -- painted: the names of the pictures; false: to be painted anew
  function C.portrait(id, look, w, h)
    if not C.host.ready("portrait") then return nil end
    if not C.renamed(id) then C.host.call("portrait", "there is no creature %s", id) return nil end
    if look ~= nil and type(look) ~= "table" then C.host.call("portrait", 'the second value is a table, { skin = "red" }, not %s', look) return nil end
    if not C.host.number("portrait", "the width", w) or not C.host.number("portrait", "the height", h) then return nil end
    return C.Rig.portrait(C.renamed(id), look or {}, max(1, min(2048, w)), max(1, min(2048, h)))
  end
  -- On a dark ground with an edge, over the man's head the game draws first.
  local function framed(id, look, w, h)
    local face = C.Rig.portrait(id, look, w - 2, h - 2)
    local canvas = lg.newCanvas(w, h, { dpiscale = 1 })
    lg.push("all")
    lg.reset()
    lg.setCanvas(canvas)
    lg.clear(0, 0, 0, 1)
    lg.setColor(0.42, 0.42, 0.32)
    lg.rectangle("fill", 1, 1, w - 2, h - 2)
    lg.setColor(1, 1, 1)
    lg.draw(face, 1, 1)
    lg.pop()
    local data = canvas:newImageData()
    canvas:release()
    return lg.newImage(data)
  end
  local function face_name(c) return "c_" .. (c.kind .. "_" .. tostring(c.skin or "")):gsub("[^%w]", "_") end
  --- What stands in a creature's eyes, nose, hair and mouth.
  function Hosts.face(s)
    local key = face_name(s.creature)
    if not faces[key] then
      faces[key] = { eyes = key, nose = "c_none", hair = "c_none", mouth = "c_none" }
      _G["face_eyes" .. key] = C.Field.empty
      for _, part in ipairs({ "nose", "hair", "mouth" }) do _G["face_" .. part .. "c_none"] = C.Field.empty end
    end
    -- Nobody sees the face of an enemy.
    if s.faction == "allied" then unpainted[#unpainted + 1] = s end
    return faces[key]
  end
  -- One at a time and never while the battle is drawn: painting reads the picture back.
  local function paint_faces()
    local s = table.remove(unpainted)
    local c = s and s.creature
    if not c or c.coat or not C.kinds[c.kind] then return end
    local look = { skin = c.skin, seed = 1, side = s.faction }
    local function paint(name, w, h)
      if rawget(_G, name) ~= C.Field.empty and painted[name] ~= false then return end
      local ok, picture = pcall(framed, c.kind, look, w, h)
      if ok then _G[name], painted[name] = picture, true else C.host.failed(c.kind .. ": its portrait can't be painted", picture) end
    end
    paint("face_eyes" .. face_name(c), faceBase:getDimensions())
    if s.spec ~= "" then
      paint("classFrame_" .. s.spec, classFrame_:getDimensions())
      paint("spec_" .. s.spec, 46, 46)
    end
  end
  --- After new pictures: all that live have theirs painted anew.
  function Hosts.repaint()
    for name in pairs(painted) do painted[name] = false end
    for _, s in ipairs(C.list(nil, "allied")) do unpainted[#unpainted + 1] = s end
  end
  --- One that is mourned keeps its own face on the letter and the memorial. The man's stays beside it for the file.
  function Hosts.mourn(s)
    s.creature.face = { eyes = s.eyes, nose = s.nose, hair = s.hair, mouth = s.mouth }
    for part, v in pairs(Hosts.face(s)) do s[part] = v end
  end
  local function mourned(profile, fn)
    for _, list in ipairs({ profile.cimetery or {}, profile.deployedTroops or {} }) do
      for _, s in ipairs(list) do if type(s.creature) == "table" and s.creature.face then fn(s) end end
    end
  end
  --- In the file: a game without this mod has no such pictures.
  function Hosts.plain_faces(profile)
    mourned(profile, function(s) for part, v in pairs(s.creature.face) do s[part] = v end end)
  end
  function Hosts.faces(profile)
    mourned(profile, function(s)
      if not C.renamed(s.creature.kind) then return end
      s.creature.kind = C.renamed(s.creature.kind)
      for part, v in pairs(Hosts.face(s)) do s[part] = v end
    end)
  end

  -- Boot. --------------------------------------------------------------------------------------------------
  function Hosts.install()
    QM.Decals.register(CORPSE, { live = true, draw = function() end })
    QM.Decals.register(STAIN, { draw = function(d)
      local r, g, b = colour(d.tint)
      lg.setColor(r, g, b, 1)
      local one = stains[d.n]
      lg.draw(stain, one.quad, d.x, d.y, d.rotation, d.size / 10, d.size / 10, one.w / 2, one.h / 2)
      lg.setColor(1, 1, 1, 1)
    end })
    QM.Decals.register(PRINT, { draw = function(d)
      local image = print_of(d.kind)
      if image then lg.draw(image, d.x, d.y, d.rotation, d.size / 10 * d.foot, d.size / 10, image:getWidth() / 2, image:getHeight() / 2) end
    end })
    local sheet = love.image.newImageData(5 * 128, 128)
    for n = 1, 5 do
      local data = love.image.newImageData("sprites/blood" .. n .. ".png")
      local w, h = min(126, data:getWidth()), min(126, data:getHeight())
      data:mapPixel(function(_, _, r, g, b, a) return 0.6 + 0.4 * max(r, g, b), 0.6 + 0.4 * max(r, g, b), 0.6 + 0.4 * max(r, g, b), a end)
      sheet:paste(data, (n - 1) * 128 + 1, 1, 0, 0, w, h)
      stains[n] = { quad = lg.newQuad((n - 1) * 128 + 1, 1, w, h, 5 * 128, 128), w = w, h = h }
    end
    stain = lg.newImage(sheet)
    -- One white dot: hundreds of pictures of the same go to the screen at once, rectangles one by one.
    local dot = love.image.newImageData(1, 1)
    dot:setPixel(0, 0, 1, 1, 1, 1)
    local drop = lg.newImage(dot)
    QM.Particles.register(DROP, { setup = function() end, draw = function(p)
      local r, g, b = colour(p.tint)
      lg.setColor(r, g, b, p.alpha / 255)
      lg.draw(drop, p.x, p.y)
    end })

    local bleeds = spawnBlood
    function _G.spawnBlood(s)
      if not s.creature or s.creature.coat then return bleeds(s) end
      local blood, less = blood_of(s)
      if blood == "none" or less and random(2) == 1 then return end
      if blood == "red" then return bleeds(s) end
      room_for(STAIN, MOST_STAINS)
      QM.Decals.add(STAIN, s.x + random(-25, 25), s.y + random(-25, 25), random() * 2 * pi, random(6, 10), { tint = blood, n = random(5) })
    end
    local explode = createExplosion
    function _G.createExplosion(...)
      local there, n = {}, #player.explosions
      for _, d in ipairs(QM.Decals.list()) do if d.name == CORPSE then there[#there + 1] = d end end
      local out = explode(...)
      local e = #player.explosions > n and player.explosions[#player.explosions]
      for _, d in ipairs(e and there or {}) do
        if (d.x - e.x) ^ 2 + (d.y - e.y) ^ 2 < (e.blastRadius / 2) ^ 2 then remove(d) end
      end
      return out
    end
    -- The game's sounds of a man, steps and cries alike, ask for their loudness here. What the squad says is as loud as
    -- its first one is near: the game asks who that is just before, and then a creature counts like a man.
    local loud, first, speaker = stepScale, firstGuy, nil
    Hosts.loud = loud
    function _G.firstGuy(...)
      local i = first(...)
      speaker = player.deployedTroops[i]
      return i
    end
    function _G.stepScale(s, ...)
      local speaks = s == speaker
      speaker = nil
      if s and s.creature and not s.creature.coat and not speaks then return 0 end
      return loud(s, ...)
    end

    C.on("woke", function(s) if C.Field.live(s) then Hosts.voice(s, "alert") end end, C.MOD)
    C.on("hurt", function(s) if C.Field.live(s) then Hosts.voice(s, "hurt") end end, C.MOD)
    local function move_of(s, id)
      for _, m in ipairs(C.Field.kind(s).moves) do if m.id == id then return m end end
    end
    -- One with a mark is heard with its warning, which comes as well.
    C.on("move_start", function(s, id)
      if C.Field.live(s) and not (C.Moves.keys(s.creature.kind, id) or {}).mark then Hosts.voice(s, id) end
    end, C.MOD)
    C.on("warning", function(s, id)
      if not C.Field.live(s) then return end
      Hosts.voice(s, id, true)
      local move = move_of(s, id)
      if s.faction ~= "allied" then Hosts.caption(move and move.caption or s.name .. " is about to attack") end
    end, C.MOD)

    local E = QM.Events
    local tick = E.tick
    function E.tick(...)
      if #unpainted > 0 then paint_faces() end
      return tick(...)
    end

    QM.Camera.on_screen(draw_captions, C.MOD)
    QM.Draw.take("mod_decals", decals, C.MOD)
    QM.Draw.at("sky", sky, C.MOD)
    QM.Draw.at("lights", lights, C.MOD)
  end
end
