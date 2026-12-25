-- A creature in a soldier's place: dressing him, keeping the game's own thinking off him, the order of a frame,
-- death, the save, and the end of a mission.
return function(C)
  local Field = {}
  C.Field = Field
  local pi, sqrt, max, min = math.pi, math.sqrt, math.max, math.min
  local warn = C.host.warn

  local PLAIN = { axis = "axis", allied = "allied" }
  local NO_GUN = "creature_none"      -- the weapon of one without a gun: its pictures are empty
  local STATES = {}
  for name, count in ("idle:0 aim:0 fire:0 pinned:0 pinCover:0 parry:0 hit:0 dead:0 deadBBQ:0 call:0 observe:0 analyze:0 brief:0 point:0 "
    .. "bazooka:0 bazookaFired:0 faustFired:0 faustToss:0 jagerMove:0 proneAim:0 proneFire:0 smoking:2 unjam:2 attack:4 reload:10 "
    .. "mortar:4 flare:7 fragThrow:3 bazooka:3 buringMan:4"):gmatch("(%a+):(%d+)") do
    if count == "0" then STATES[#STATES + 1] = name end
    for i = 1, tonumber(count) do STATES[#STATES + 1] = name .. i end
  end
  local ITEMS = {}
  for name in ("faust improvedFaust lootFaust fliegerfaust shrek shrekShot shrekAmmo bazooka atGrenade contactFrag lootContactFrag "
    .. "lootFrag frags smoke redSmoke purpleSmoke greySmoke yellowSmoke blueSmoke pinkSmoke lootSmoke molotov mortar rifleGrenade radio "
    .. "callID medicBag toolBox shovel detector lootNet alarmKit observationKit extinguisher camo supplyBox blendkorper leuchtPistole "
    .. "flare redFlare boysRifle pz39 atRifleShot bangalore HEMine wireCutter intel map actionableIntel ironCross ironCrossSave save "
    .. "flamer officerHat headShot assassination bipod"):gmatch("%a+") do ITEMS[#ITEMS + 1] = name end
  -- What parking writes each frame; the man's own values are kept beside those of dressing.
  local PARKED = { actionTimer = 1e6, temporaryStop = 2, moving = 0, state = "idle", stepTimer = 1, noObserve = 1e6, observing = 0, spamTimer = 2 }

  -- What isn't saved, by host: { rig, want, w, last wound ... }. Made again from s.creature when it is missing.
  local bodies = setmetatable({}, { __mode = "k" })
  Field.bodies = bodies
  Field.clock = 0

  --- A soldier who is a creature now: alive, and not a plain man who only keeps its coat.
  function Field.live(s)
    local c = s.creature
    return c ~= nil and s.dead == 0 and not c.coat
  end
  -- Also a dead one.
  local function mine(s)
    local c = s.creature
    return c ~= nil and not c.coat
  end
  function Field.kind(s) return C.kinds[s.creature.kind] end

  function C.hostile(a, b) return type(a) == "table" and type(b) == "table" and a.faction ~= b.faction end
  local by_side, slipped = C.hostile, nil
  C.Brain.by_side = by_side
  --- What Creatures.hostile says, for this mod's own code: another mod may have put its own there, and where that one
  --- fails the sides decide.
  function Field.hostile(a, b)
    local asked = C.hostile
    if asked == by_side then return a.faction ~= b.faction end
    local ok, yes = pcall(asked, a, b)
    if ok then return yes end
    if slipped ~= asked then
      slipped = asked
      C.host.failed("Creatures.hostile, as another mod has it, failed; where it does, the sides decide", yes)
    end
    return a.faction ~= b.faction
  end
  function C.of(s) if type(s) == "table" and mine(s) then return s.creature.kind end end
  function C.list(id, side)
    local out = {}
    for _, s in ipairs(player and player.deployedTroops or out) do
      if Field.live(s) and (not id or s.creature.kind == id) and (not side or s.faction == side) then out[#out + 1] = s end
    end
    return out
  end

  function Field.look(s)
    local c = s.creature
    return { skin = c.skin, seed = c.seed, size = c.size, side = s.faction }
  end
  function Field.body(s)
    local b = bodies[s]
    if not b then
      b = { rig = C.Rig.new(s.creature.kind, Field.look(s)), want = C.Rig.want(), w = 0, pressed = 0, hurt_id = 0, fade = 1, age = 0 }
      bodies[s] = b
    end
    return b
  end
  -- For the line of the game's that counts who has broken through (qm.toml).
  function C.hunts(s) return Field.live(s) and not Field.kind(s).body.crosses end
  --- Where a socket of its body is on the map: x, y, heading and height.
  function C.socket(s, name)
    if not C.host.creature("socket", s) then return nil end
    if type(name) ~= "string" then C.host.call("socket", 'the second value is the name of a socket, "mouth", not %s', name) return nil end
    return C.Rig.socket(Field.body(s).rig, name)
  end

  -- Pictures and weapons. ------------------------------------------------------------------------
  local empty
  local function picture(name) if rawget(_G, name) == nil then rawset(_G, name, empty) end end
  local function base(id) return id:match("^[^/]+") end
  local function first_gun(kind) for i, w in ipairs(kind.weapons or {}) do if w.gun then return i end end end
  local function name_of(gun) return type(gun) == "table" and gun.like or gun end
  --- What c, a creature that was given a gun of its own, has other than its kind; nil without one, or when its gun is gone.
  function Field.own_gun(kind, c)
    local own = c and c.gun
    if own and C.renamed(c.gun_for) == base(kind.id) and (own.gun == nil or C.host.has_gun(name_of(own.gun))) then return own end
  end
  local laid = setmetatable({}, { __mode = "k" })      -- by creature: that weapon of its kind with its own over it
  --- Weapon number i of its kind, as c has it.
  function Field.weapon_at(kind, c, i)
    local w = (kind.weapons or {})[i]
    local own = w and w.gun and Field.own_gun(kind, c)
    if not own or first_gun(kind) ~= i then return w end
    local l = laid[c]
    if not l or l.from ~= w then
      l = { from = w, w = {} }
      for _, t in ipairs({ w, own }) do for k, v in pairs(t) do l.w[k] = v end end
      laid[c] = l
    end
    return l.w
  end
  local function gun_of(kind, c)
    local i = first_gun(kind)
    return i and Field.weapon_at(kind, c, i).gun
  end
  function Field.weapon_pictures(kind)
    for _, w in ipairs(empty and kind.weapons or {}) do
      local tag = type(w.gun) == "table" and (w.gun.tag or w.gun.like) or w.gun
      if tag then picture("top_" .. tag) picture("side_" .. tag) end
    end
  end
  -- The game asks every soldier for a weapon. Without a gun of its own: a rifle that is never fired.
  function Field.weapon(kind, c)
    local gun, w = gun_of(kind, c), {}
    local tag = type(gun) == "table" and gun.tag or name_of(gun)
    if tag and empty then picture("top_" .. tag) picture("side_" .. tag) end
    if type(gun) == "table" then
      weaponCreator(w, gun.like or "k98")
      for k, v in pairs(gun) do if k ~= "like" then w[k] = v end end
    else
      weaponCreator(w, gun or "k98")
      if not gun then w.tag, w.ammo, w.maxAmmo, w.jam, w.bulk = NO_GUN, 99, 99, 0, 0 end
    end
    return w
  end
  -- The class of one the player commands, with all the game looks up for a class.
  local function class_of(s, kind)
    if s.playerControlled ~= 1 then return "" end
    local class = kind.rules and kind.rules.class or "mc_" .. kind.id:gsub("[^%w]", "_")
    picture("spec_" .. class) picture("classFrame_" .. class)
    if rawget(_G, "specTxt_" .. class) == nil then rawset(_G, "specTxt_" .. class, kind.name) end
    for i = 1, 3 do
      picture(class .. "_skill_" .. i)
      if rawget(_G, class .. "_skillText_" .. i) == nil then rawset(_G, class .. "_skillText_" .. i, "") end
    end
    return class
  end
  local function unlock(profile)
    if type(profile.unlock) ~= "table" then return end
    for _, s in ipairs(profile.deployedTroops) do
      if Field.live(s) and s.spec ~= "" and not profile.unlock[s.spec] then profile.unlock[s.spec] = { "k98", "k98", "k98" } end
    end
  end

  -- Dressing. --------------------------------------------------------------------------------------
  -- Copies a field; false: there is none.
  local function keep(to, key, s)
    to[key] = s[key]
    if to[key] == nil then to[key] = false end
  end
  -- Writes a field and keeps the man's own value once.
  local function put(s, key, value)
    local before = s.creature.before
    if before[key] == nil then keep(before, key, s) end
    s[key] = value
  end
  -- What battle conditions have put on his most health. The game takes it back later from whoever he is then, so it stays
  -- on him in any body, and before.maxHealth is without it.
  local function lent(s) return (s.bcHealthMaxAffected or 0) + (s.mazocoreBCHealth or 0) end
  -- Its most health, at least 11: with less the game takes it for a dying man. c.propped is how much of that it only has
  -- until the condition is over.
  local function set_most(s, n)
    s.creature.propped = n < 11 and 11 - n or nil
    s.maxHealth = max(11, n)
  end
  local function most(s) return s.maxHealth - (s.creature.propped or 0) end
  local function give_back(s, all)
    for k, v in pairs(s.creature.before) do
      if all or k ~= "health" then s[k] = v or nil end
    end
    s.maxHealth = s.maxHealth + lent(s)
    s.tag, s.qmBody = PLAIN[s.faction] or "axis", nil
  end

  local function buff(s, nerve)
    s.buff = s.buff or {}
    for i = #s.buff, 1, -1 do if s.buff[i].buffType == "creature" then table.remove(s.buff, i) end end
    buffer(s, "rally")
    local b = s.buff[#s.buff]
    b.buffType, b.buffTimer, b.pinResist = "creature", 999, nerve
    s.pinResist = nerve
  end

  -- What a call was given: the creature, or nil, and its options without those that can't be.
  local function known(call, id)
    if type(id) ~= "string" then C.host.call(call, 'a creature is named by its id, "example_mod:name", not %s', id) return nil end
    local kind = C.kinds[C.renamed(id)]
    if not kind then C.host.call(call, "there is no creature %s." .. C.Rig.nearest(id, C.kinds), id) end
    return kind
  end
  local ARRIVE = { stands = true }
  for _, word in ipairs(C.Keys.spawn.arrive[2]) do ARRIVE[word] = true end
  local FITS = { gun = function(v) return type(v) == "string" or type(v) == "table" end, side = function(v) return PLAIN[v] end, arrive = function(v) return ARRIVE[v] end }
  for name, most in pairs({ n = { 1, 200 }, size = { 0.1, 10 }, near = { 0, 5000 }, seed = { -1e9, 1e9 } }) do
    FITS[name] = function(v) return type(v) == "number" and v >= most[1] and v <= most[2] end
  end
  local OPTIONS = { side = '"axis" or "allied"', arrive = '"walk", "ground", "sky", "asleep" or "stands"', control = "boolean", crew = "boolean", n = "a number from 1 to 200", size = "a number from 0.1 to 10",
    gun = 'a gun\'s name or a table, { gun = "mg42", burst = 8 }', seed = "a number", near = "a number from 0 to 5000", skin = "string", name = "string", pack = "" }
  local WORDS = { boolean = "true or false", string = "a text in quotes" }
  local function options(call, opts, kind)
    local out = {}
    if opts ~= nil and type(opts) ~= "table" then C.host.call(call, 'the options are a table, { side = "allied" }, not %s', opts) return out end
    for name, v in pairs(opts or out) do
      local sort = OPTIONS[name]
      if not sort then C.host.call(call, 'there is no option "' .. tostring(name) .. '".' .. C.Rig.nearest(tostring(name), OPTIONS))
      elseif FITS[name] and FITS[name](v) or type(v) == sort or sort == "" then out[name] = v
      else C.host.call(call, name .. " is " .. (WORDS[sort] or sort) .. ", not %s", v) end
    end
    local K = C.Rig.kinds[kind.id]
    if out.skin and not C.Rig.has_skin(K, out.skin) then
      C.host.call(call, kind.id .. " has no skin %s." .. C.Rig.nearest(out.skin, K.look.skins or {}), out.skin)
      out.skin = nil
    end
    if out.gun then
      local slips
      out.gun, slips = C.Keys.own_gun(out.gun, kind)
      for _, text in ipairs(slips) do C.host.call(call, text) end
    end
    local gun = out.gun and name_of(out.gun.gun)
    if gun and not C.host.has_gun(gun) then
      C.host.call(call, "there is no gun %s." .. C.Rig.nearest(gun, C.host.guns()), gun)
      out.gun = nil
    elseif out.gun and not gun_of(kind) then
      C.host.call(call, kind.id .. " has no gun among its weapons, so it can't have another")
      out.gun = nil
    end
    return out
  end

  --- Turns a soldier into a creature. opts: control, skin, seed, size, name, gun, arrive, near. False when it can't be.
  function C.dress(s, id, opts)
    if not C.host.ready("dress") then return false end
    if type(s) ~= "table" or type(s.weapon) ~= "table" then return C.host.call("dress", "the first value is a soldier, not %s", s) end
    local kind = known("dress", id)
    if not kind or s.dead ~= 0 then return false end
    opts = options("dress", opts, kind)
    Field.dress(s, kind, opts)
    if opts.arrive and Field.live(s) then C.Brain.comes(s, opts.arrive, opts.near) end
    return true
  end
  function Field.dress(s, kind, opts)
    -- One of the squad's own keeps his place in it, whatever becomes of the creature. One that was called in has none.
    local was, control, npc = Field.live(s) and s.creature, s.playerControlled, s.npc
    local slot = control == 1 or nil
    if was then
      slot = was.slot
      C.undress(s)
      s.playerControlled, s.npc = control, npc
    end
    C.Moves.unslow(s)
    C.Links.steady(s)
    local body, more, skin = kind.body, lent(s), opts.skin
    if skin and not C.Rig.has_skin(C.Rig.kinds[kind.id], skin) then skin = nil end
    -- kept: the skin somebody chose, for the bodies after this one; that of its side is each body's own.
    s.creature = { kind = kind.id, before = {}, v = kind.v or 1, z = 0, zone = "ground", act_id = 0, kills = 0, cool = {},
      skin = skin or kind.sides and kind.sides[s.faction], kept = opts.skin, seed = opts.seed or love.math.random(1, 999999),
      size = opts.size, h = (s.rotation or 0) + pi / 2, slot = slot, gun = opts.gun, gun_for = opts.gun and (opts.gun_for or base(kind.id)),
      given = { health = body.health, speed = body.speed } }
    s.creatureAsked = true
    put(s, "tag", "creature")
    control = opts.control
    -- The squad can't win while one of it won't go where it is sent.
    if kind.brain.obey == "no" and (control or s.playerControlled == 1) then control = false end
    if control ~= nil then
      s.playerControlled = control and 1 or 0
      s.npc = 1 - s.playerControlled
    end
    put(s, "spec", class_of(s, kind))
    for _, k in ipairs(ITEMS) do put(s, k, 0) end
    put(s, "primarySwap", "") put(s, "pionier", nil) put(s, "pionierJob", nil) put(s, "perks", {})
    for _, k in ipairs({ "supplied", "noBleed", "interogated", "spotCalled", "announced", "called" }) do put(s, k, 1) end
    put(s, "breathTimer", 0) put(s, "weaponUpgrade", 3)
    put(s, "maxHealth", body.health) set_most(s, body.health + more) put(s, "health", s.maxHealth)
    s.creature.before.maxHealth = s.creature.before.maxHealth - more
    put(s, "skill", body.skill) put(s, "speed", body.speed)
    put(s, "morale", body.morale) put(s, "maxMorale", body.morale)
    put(s, "name", opts.name or kind.name)
    for k, v in pairs(C.Hosts.face(s)) do put(s, k, v) end
    put(s, "weapon", Field.weapon(kind, s.creature))
    put(s, "pinResist", 0) put(s, "buff", nil) buff(s, kind.brain.nerve)
    for k, v in pairs(PARKED) do put(s, k, v) end
    s.pinned, s.aim, s.targetPointer = 0, 0, 0
    s.targetx, s.targety = s.x, s.y
    bodies[s] = nil
    C.Body.sized(s, s.creature)
    if s.spec ~= "" then unlock(player) end
    local c = s.creature
    C.emit("spawned", s)
    -- A handler can have ended it, or made something else of it.
    if s.creature == c and s.dead == 0 then C.Links.crew(s, opts) end
    return true
  end

  --- The man under it again, with his share of the health.
  function C.undress(s)
    if not C.host.creature("undress", s) then return false end
    C.Links.free(s, "undressed")
    C.Moves.stop(s, "undressed")
    C.Moves.unslow(s)
    local share, own = s.health / s.maxHealth, s.creature.before.health
    local spec, tag = s.creature.before.spec, s.creature.before.tag
    give_back(s, true)
    if s.creature.slot and s.faction == "allied" then s.playerControlled, s.npc = 1, 0 end
    s.spec, s.tag, s.actionTimer, s.temporaryStop = spec, tag, 0.5, 0
    s.health = max(11, min(s.maxHealth, own * share))
    s.creature, bodies[s] = nil, nil
    return true
  end

  --- Makes a creature. opts: side "axis" or "allied", control, n (then a list comes back), and those of dress.
  --- nil when it can't be.
  function C.spawn(id, x, y, opts)
    if not C.host.ready("spawn") then return nil end
    local kind = known("spawn", id)
    if not kind or not C.host.place("spawn", x, y) then return nil end
    if player.gameState ~= 0 then C.host.call("spawn", "there is no battle now. Call it in an event such as battle_start") return nil end
    opts = options("spawn", opts, kind)
    if not opts.n then return Field.spawn(kind, x, y, opts) end
    local out = {}
    for i = 1, opts.n do
      local a, d = i * 2.4, kind.body.r * 1.6 * sqrt(i - 1)
      out[i] = Field.spawn(kind, x + math.cos(a) * d, y + math.sin(a) * d, opts)
    end
    C.Brain.band(out, opts)
    return out
  end
  function Field.spawn(kind, x, y, opts)
    local side = opts.side or kind.spawn.side or "axis"
    local troops, s = player.deployedTroops, nil
    if side == "allied" then
      s = {}
      createAlliedSoldier(s)
      troops[#troops + 1] = s
      s.playerControlled, s.npc = 0, 1
    else
      spawnAxisTroops(x, y, "")
      s = troops[#troops]
    end
    s.x, s.y, s.targetx, s.targety = x, y, x, y
    Field.dress(s, kind, opts)
    C.Brain.arrives(s, opts)
    return s
  end

  --- An order, as a player's click gives it, to a creature or to the man on its back.
  function C.order(s, x, y)
    if type(s) ~= "table" then return C.host.call("order", "the first value is a soldier, not %s", s) end
    if s.dead ~= 0 or type(s.weapon) ~= "table" or not C.host.place("order", x, y) then return false end
    s.targetx, s.targety = x, y
    C.Links.told(s)
    return true
  end

  -- Soldiers the game makes. ------------------------------------------------------------------------
  local dressers = {}
  --- fn(soldier) gives a creature's id and options for dress, or nil. Every new soldier is asked about once,
  --- before he is seen. fn nil ends the owner's.
  function C.dresser(fn, owner)
    if fn ~= nil and type(fn) ~= "function" then return C.host.call("dresser", "the first value is a function, not %s", fn) end
    for i = #dressers, 1, -1 do if dressers[i].owner == owner then table.remove(dressers, i) end end
    if not fn then return end
    dressers[#dressers + 1] = { fn = fn, owner = owner }
    local p = rawget(_G, "player")
    if #dressers == 1 and p and p.gameState == 0 then
      for _, s in ipairs(p.deployedTroops) do s.creatureAsked = true end
    end
  end
  function Field.ask()
    if #dressers == 0 then return end
    for _, s in ipairs(player.deployedTroops) do
      if not s.creatureAsked then
        s.creatureAsked = true
        for i = #dressers, 1, -1 do
          local d = s.dead == 0 and not s.creature and dressers[i]
          if d then
            local ok, id, opts = pcall(d.fn, s)
            if not ok then
              C.host.failed(("a dresser failed and is taken away (Creatures.dresser, called by %s)"):format(tostring(d.owner)), id)
              table.remove(dressers, i)
            elseif id and not C.renamed(id) then
              warn(("Creatures.dresser, called by %s: its function gives %s, and there is no such creature.%s"):format(tostring(d.owner), C.Keys.shown(id), C.Rig.nearest(tostring(id), C.kinds)))
            elseif id then C.dress(s, id, opts) end
          end
        end
      end
    end
  end

  local musters = {}
  local FEW = { heavy = 1 / 3, huge = 1 / 8 }
  local function bulk(kind) return kind.body.bulk or kind.body.r >= 30 and "huge" or kind.body.r > 15 and "heavy" or "man" end
  --- Enemies the game makes come as creatures. opts: kinds (a list of ids), share 0 to 1 (1), side ("axis"),
  --- modes ({ "classic" }), battles (1: only the next one). opts nil ends it.
  function C.muster(owner, opts)
    local key = "muster:" .. tostring(owner)
    musters[key] = nil
    if opts == nil then return C.dresser(nil, key) end
    if type(opts) ~= "table" or type(opts.kinds) ~= "table" or #opts.kinds == 0 then
      return C.host.call("muster", 'the second value says which creatures come, { kinds = { "example_mod:name" }, share = 0.2 }, not %s', opts)
    end
    for _, name in ipairs({ "share", "battles" }) do
      if opts[name] ~= nil and not C.host.number("muster", name, opts[name]) then return false end
    end
    if opts.side ~= nil and not PLAIN[opts.side] then return C.host.call("muster", 'side is "axis" or "allied", not %s', opts.side) end
    if opts.modes ~= nil and type(opts.modes) ~= "table" then return C.host.call("muster", 'modes is a list, { "classic" }, not %s', opts.modes) end
    C.host.later(function()
      for _, id in ipairs(opts.kinds) do
        if not C.kinds[id] then warn(("Creatures.muster, called by %s: there is no creature %s.%s"):format(tostring(owner), C.Keys.shown(id), C.Rig.nearest(tostring(id), C.kinds))) end
      end
    end)
    local m = { left = opts.battles }
    musters[key] = m
    local modes = {}
    for _, name in ipairs(opts.modes or { "classic" }) do modes[name] = true end
    C.dresser(function(s)
      if s.faction ~= (opts.side or "axis") or not modes[QM.Mode.name()] then return end
      m.used = true
      if love.math.random() >= (opts.share or 1) then return end
      local sum = 0
      for _, id in ipairs(opts.kinds) do if C.kinds[id] then sum = sum + (FEW[bulk(C.kinds[id])] or 1) end end
      local roll = love.math.random() * sum
      for _, id in ipairs(opts.kinds) do
        if C.kinds[id] then
          roll = roll - (FEW[bulk(C.kinds[id])] or 1)
          if roll <= 0 then return id end
        end
      end
    end, key)
  end
  local function musters_over()
    for key, m in pairs(musters) do
      if m.used and m.left then
        m.left, m.used = m.left - 1, nil
        if m.left <= 0 then musters[key] = nil C.dresser(nil, key) end
      end
    end
  end

  -- The frame. ----------------------------------------------------------------------------------------
  local later, blasts = {}, {}
  --- fn runs at the end of the frame's step, outside the game's loops. blast: it makes an explosion; at most
  --- eight of those a frame, the rest in the next.
  function Field.after_frame(fn, blast)
    local list = blast and blasts or later
    list[#list + 1] = fn
  end
  local function call(fn)
    local ok, err = pcall(fn)
    if not ok then warn("something at the end of a frame failed and is left out: " .. tostring(err)) end
  end
  local function run_later()
    local i = 1
    while later[i] do call(later[i]) i = i + 1 end
    for k = #later, 1, -1 do later[k] = nil end
    for _ = 1, min(8, #blasts) do call(table.remove(blasts, 1)) end
  end

  --- Writes where the brain wants it to go, so that anybody else's order can be told from it.
  function Field.goal(s, x, y)
    local m = player.mazocore
    if m and s.playerControlled == 1 then x = max(m.floor or 0, min(x, m.generated - 100)) end
    local goal = s.creature.goal or {}
    s.creature.goal = goal
    goal.targetx, goal.targety, s.targetx, s.targety = x, y, x, y
  end

  local function park(s)
    s.actionTimer, s.temporaryStop, s.moving, s.state, s.stepTimer, s.noObserve, s.observing, s.spamTimer = 1e6, 2, 0, "idle", 1, 1e6, 0, 2
  end

  -- Kills it with the killer and weapon of its last wound.
  function Field.slay(s)
    local last = Field.body(s).last or {}
    return QM.Damage.kill(s, { by = last.by, weapon = last.weapon, kind = last.kind, sure = true })
  end

  local function in_the_squad(s) s.faction, s.playerControlled, s.npc = "allied", 1, 0 end
  --- Takes a man or a creature off the field without a body: no grave, no letter, no loss. The game sends another for one
  --- of the squad's own, as for a dead one.
  function Field.off(s)
    if Field.live(s) then
      local slot = s.creature.slot
      C.undress(s)
      if slot then in_the_squad(s) else s.playerControlled = 0 end
    end
    s.health, s.dead, s.called, s.state, s.selected, s.x, s.y = 0, 1, 1, "dead", false, 10000, 10000
  end
  -- Set dead past the game's `death`: by Classic's order to withdraw, or by another mod.
  local function found_dead(s)
    s.dead = 0
    if s.x >= 10000 and s.y >= 10000 then return Field.off(s) end
    s.health = min(0, s.health)
    Field.slay(s)
  end

  -- Conditions that take health at the start of a mission leave a small one alive, as they leave a man.
  local function rested(s)
    if Field.body(s).begun or s.creature.zone == "down" or lent(s) >= 0 and (player.bcModAlliesHpBonus or 0) >= 0 then return false end
    set_most(s, most(s))
    s.health = 11
    return true
  end

  local fought           -- the profile whose battle runs
  local function before()
    local troops = player.deployedTroops
    if player.gameState == 0 then fought = player end
    C.Links.hear()
    for i = 1, #troops do
      local s = troops[i]
      if s.creature and Field.live(s) then
        if s.creature.propped then
          set_most(s, most(s))
          s.health = min(s.health, s.maxHealth)
        end
        -- The game lays anybody at 1 to 10 health down as a dying man.
        if s.health <= 10 and not (rested(s) or C.Body.lies(s, s.creature)) then Field.slay(s) end
        if s.dead == 0 then
          if s.pinned == 1 then
            local b, nerve = Field.body(s), Field.kind(s).brain.nerve
            if nerve >= 100 then s.pinned, b.stagger = 0, 0.6
            elseif not b.cower then
              b.cower = 1 + 3 * (1 - nerve / 100)
              s.creature.act_id = s.creature.act_id + 1
            end
          end
          park(s)
        end
      elseif s.creature and s.dead ~= 0 and s.creature.before and not s.creature.coat then found_dead(s) end
    end
  end

  -- A big body fades where one of the player's men or the mouse is under it.
  local function hides(s, kind)
    local r = kind.body.r
    if r < 30 and not kind.body.rooted and s.creature.z < 60 then return false end
    local _, _, mx, my = QM.Camera.mouse()
    if (mx - s.x) ^ 2 + (my - s.y) ^ 2 < r * r then return true end
    for _, m in ipairs(player.deployedTroops) do
      if m.playerControlled == 1 and m.dead == 0 and m ~= s and not m.creatureLinks and (m.x - s.x) ^ 2 + (m.y - s.y) ^ 2 < r * r then return true end
    end
    return false
  end

  local function fill(s, c, b, kind)
    local want = b.want
    want.x, want.y, want.face = s.x, s.y, c.h
    want.height, want.depth, want.above = max(0, c.z), max(0, -c.z), c.z >= 60
    want.health, want.pressed = max(0, min(1, s.health / s.maxHealth)), b.pressed
    want.hurt_id = b.hurt_id
    if b.last then want.hurt_dx, want.hurt_dy, want.hurt_power = b.last.dx, b.last.dy, b.last.power end
    want.burning, want.stunned = s.onFire == 1, s.confused > 0
    want.mood = b.mood or "calm"
    C.Moves.fill(s, c, want)
    C.Links.fill(s, c, want)
    C.Body.fill(s, c, want)
    if b.cower then want.act, want.act_id, want.act_with, want.act_in, want.act_phase, want.act_part = "cower", c.act_id, nil, b.cower, 3, 0.5 end
  end

  -- What it decides and does in this frame. Code of other mods runs in here: it can end the creature, or fail.
  local function live_on(s, c, b, kind, dt)
    local able = C.Body.step(s, c, dt)
    local free = able and not (b.stagger or b.cower) and s.confused <= 0
    if (free or c.zone == "held" and not c.freeze and s.confused <= 0) and Field.clock >= (b.think_at or 0) then
      b.think_at = Field.clock + (0.9 + 0.2 * love.math.random()) / kind.brain.rate
      C.Brain.think(s, c, dt)
      if s.creature ~= c or s.dead ~= 0 then return end
    end
    if not c.freeze then C.Moves.step(s, c, dt) end
    if free and s.creature == c and s.dead == 0 then C.Brain.walk(s, c, dt) end
  end

  -- What goes on for everybody at once. An error in it isn't the end of the battle.
  local function for_all(step, what, dt)
    local ok, err = pcall(step, dt)
    if not ok then C.host.failed(what .. ": something in it failed and is tried again in the next frame", err) end
  end

  local function after(dt)
    Field.clock = Field.clock + dt
    local troops, Rig = player.deployedTroops, C.Rig
    local thinking = player.landed == 1
    C.Brain.grid()
    for i = 1, #troops do
      local s = troops[i]
      if s.creature and Field.live(s) then
        local c, b, kind = s.creature, Field.body(s), Field.kind(s)
        c.h = c.h or (s.rotation or 0) + pi / 2
        b.pressed, b.age = max(0, b.pressed - dt / 2), b.age + dt
        if b.stagger then b.stagger = b.stagger > dt and b.stagger - dt or nil end
        if b.cower then
          b.cower = b.cower > dt and b.cower - dt or nil
          if not b.cower then s.pinned = 0 end
        end
        s.moving = 0
        if thinking then
          local ok, err = pcall(live_on, s, c, b, kind, dt)
          if not ok then
            -- What the move had put on it, armour or hiding, goes with it.
            if s.creature == c then pcall(C.Moves.stop, s, "broken", true) end
            c.move = nil
            C.host.failed(c.kind .. ": what it was about to do failed and is broken off", err)
          end
        end
        if s.creature == c and s.dead == 0 then
          s.rotation = c.h - pi / 2
          if Field.clock >= (b.hides_at or 0) then b.hides, b.hides_at = hides(s, kind), Field.clock + 0.1 end
          b.fade = max(0.45, min(1, b.fade + (b.hides and -1 or 1) * dt * 0.55 / 0.3))
        end
      end
    end
    for_all(C.Body.men, "who falls", dt)
    for_all(C.Moves.lasting, "what creatures leave behind", dt)
    for_all(C.Links.step, "who holds and rides whom", dt)
    for_all(C.Hosts.hosts, "steps, voices and corpses", dt)
    for i = 1, #troops do
      local s = troops[i]
      if s.creature and Field.live(s) then
        local b = Field.body(s)
        fill(s, s.creature, b, Field.kind(s))
        Rig.step(b.rig, dt, b.want)
      end
    end
    run_later()
  end

  -- Once a second: the game hands guns and trades to the last man of its list, whoever that is.
  local tidied = 0
  local function tidy()
    if Field.clock - tidied < 1 and Field.clock >= tidied then return end
    tidied = Field.clock
    for _, s in ipairs(player.deployedTroops) do
      if s.creature and Field.live(s) then
        local kind = Field.kind(s)
        local gun = gun_of(kind, s.creature)
        local tag = type(gun) == "table" and (gun.tag or gun.like) or gun or NO_GUN
        if s.weapon.tag ~= tag then s.weapon = Field.weapon(kind, s.creature) end
        s.spec = class_of(s, kind)
      elseif s.tag == "creature" and not s.creature then s.tag = PLAIN[s.faction] or "axis" end
    end
  end

  -- Who is drawn. ---------------------------------------------------------------------------------------
  local men, shown = {}, {}
  -- Being below hides it as a buff of the game's does, but its way down and up is seen, and a shape under water is faint already.
  local function veiled(s, b)
    local dives = C.Body.dives(s.creature) or b.want.ground == "deep"
    for _, buff in ipairs(s.buff) do
      if (buff.buffType == "stealth" or buff.buffType == "camo") and not (dives and buff.creature) then return true end
    end
    return false
  end
  local function alpha(s, b, kind)
    local seen = kind.body.seen or (kind.body.ignored or kind.body.rooted) and "always"
    local a = b.fade
    if s.faction == "allied" then
      if veiled(s, b) then a = a * 0.2 end
    elseif seen ~= "always" and showEnemy ~= 1 then a = a * max(0, min(1, s.flagged / 2.5)) end
    return a
  end
  local function soldiers(list, _, _, pass)
    Field.ask()
    local n, k = 0, 0
    for i = 1, #list do
      local s = list[i]
      if s.creature and Field.live(s) then
        k = k + 1
        shown[k] = s
        local b = Field.body(s)
        b.want.alpha = alpha(s, b, Field.kind(s))
        -- A creature made since the last step has no place in the picture yet.
        if b.age == 0 then fill(s, s.creature, b, Field.kind(s)) C.Rig.step(b.rig, 0, b.want) end
      elseif not C.Links.carried(s) then
        n = n + 1
        men[n] = s
      end
    end
    for i = #shown, k + 1, -1 do shown[i] = nil end
    for i = #men, n + 1, -1 do men[i] = nil end
    if k == 0 and not C.Hosts.dying() then return pass(n < #list and men or list) end
    C.Hosts.draw(shown, men, pass)
  end

  -- Death. -----------------------------------------------------------------------------------------------
  local quiet            -- who dies right now: the game writes no name and years over it
  local function strip(list, from)
    for i = #list, from + 1, -1 do
      local name = list[i].name or ""
      if name:find("_dead$") or name:find("^side_") then table.remove(list, i) end
    end
  end
  local WAY = { blast = "burst", mine = "burst" }
  local function die(game, s, killer, outcome)
    local c, kind, b = s.creature, Field.kind(s), Field.body(s)
    local last = b.last or {}
    local by = last.by
    if killer and not (by and by.id == killer) then
      for _, m in ipairs(player.deployedTroops) do if m.id == killer then by = m end end
    end
    C.Links.free(s, "dead")
    C.Moves.stop(s, "dead")
    -- The game makes a new man for each dead one of the player's, and has a letter written.
    local mourned = kind.body.mourned and s.playerControlled == 1
    if not mourned then s.playerControlled = 0 end
    local deco, loot = #player.deco, #player.lootables
    quiet = not mourned and s or nil
    local ok, err = pcall(game, s, killer, outcome)
    quiet = nil
    strip(player.deco, deco)
    strip(player.lootables, loot)
    if type(by) == "table" and by ~= s and type(by.kills) == "number" then by.kills = by.kills + 1 end
    if kind.body.fright_on_death > 0 and s.faction == "allied" then demoralizeTroops(s, 350, kind.body.fright_on_death) end
    local how = c.burst and "burst" or WAY[last.kind] or last.kind or true
    b.frail = c.given.health < kind.body.frail
    b.corpse = C.Hosts.corpse(s, how)
    -- From here on he is a plain dead man: the game keeps him in its list and in the save.
    local name = s.name
    give_back(s, false)
    if mourned then s.name = name end
    s.dead, s.state, s.called = 1, "dead", 1   -- called: another bullet on its way is no second kill
    s.creature = { kind = c.kind, skin = c.skin, v = c.v, slot = c.slot }
    -- The game looks for the squad's six at the head of the list, and sends a man for each dead one there.
    if c.slot and s.faction == "allied" then in_the_squad(s) end
    if mourned then C.Hosts.mourn(s) end
    Field.after_frame(function()
      C.emit("died", s, by, how, b.corpse)
      -- Two dead ones who remember each other would never be let go of.
      if b.last then b.last.by = nil end
      for k, v in pairs(b) do if type(v) == "table" and v.faction then b[k] = nil end end
    end)
    if not ok then error(err, 0) end
  end

  -- The save. ----------------------------------------------------------------------------------------------
  -- In the file a creature is the soldier he was, with his share of the health, who carries it with him in c.coat: so the
  -- file opens without this mod, and he goes on in it. c.left: what he was like then, to see what became of him.
  local function coat(s, profile)
    local c, share = s.creature, s.health / s.maxHealth
    C.Moves.unslow(s)
    local k = {}
    for key in pairs(c.before) do
      if key ~= "weapon" then keep(k, key, s) end
    end
    k.maxHealth = most(s) - lent(s)
    give_back(s, false)
    s.tag, s.health = c.before.tag, max(11, min(s.maxHealth, c.before.health * share))
    c.left = { id = s.id, health = s.health, mission = profile.missionCounter }
    s.x = max(10, min(s.x, (profile.endLine or 12600) + 200))
    s.y = max(10, min(s.y, QM.Camera.height() - 10))
    for _, key in ipairs({ "faction", "playerControlled", "npc" }) do keep(k, key, s) end
    -- Nobody but the squad is the player's in a Campaign's file: with one of his behind the enemies in the list, the game
    -- stops when the mission is won.
    if c.slot then in_the_squad(s) elseif profile.gameType == 0 then s.playerControlled, s.npc = 0, 1 end
    c.coat = k
  end
  local function renumber(s)
    local given, body = s.creature.given, Field.kind(s).body
    if given.health ~= body.health then
      local share, more = s.health / s.maxHealth, lent(s)
      set_most(s, (most(s) - more) * body.health / given.health + more)
      s.health, given.health = share * s.maxHealth, body.health
    end
    if given.speed ~= body.speed then
      C.Moves.unslow(s)
      s.speed, given.speed = s.speed + body.speed - given.speed, body.speed
    end
  end
  -- The skin somebody chose, if it still has that one, else that of its side.
  local function reskin(s)
    local c, kind, b = s.creature, Field.kind(s), bodies[s]
    c.skin = c.kept and C.Rig.has_skin(C.Rig.kinds[kind.id], c.kept) and c.kept or kind.sides and kind.sides[s.faction]
    if not b then return end
    b.lofty, b.legs = nil, nil
    b.rig.look.skin = c.skin
    for _, m in ipairs(b.members or {}) do if m.id == c.kind then m.rig.look.skin = c.skin end end
  end
  function Field.new_numbers()
    local p = rawget(_G, "player")
    for _, s in ipairs(p and p.deployedTroops or {}) do
      if s.creature and Field.live(s) then
        renumber(s)
        buff(s, Field.kind(s).brain.nerve)
        reskin(s)
        C.Body.sized(s, s.creature)
        C.Hosts.recount(s)
      end
    end
  end
  -- Nothing that this mod keeps on a soldier is the next one's in his record.
  local function empty_record(s)
    for _, key in ipairs({ "creature", "creatureAsked", "creatureMark", "creatureLinks", "creatureFlight", "creatureFall", "creatureTrial", "qmBody" }) do s[key] = nil end
    bodies[s] = nil
  end
  local mission_over, come_home
  --- Takes the coats off again. A soldier whose creature isn't there stays a plain man and keeps his.
  function C.uncoat(profile)
    if type(profile) ~= "table" then return end
    for _, s in ipairs(profile.deployedTroops or {}) do
      local c = s.creature
      local left = c and c.coat and c.left
      -- The game made a recruit in his record while this mod was away.
      if left and left.id ~= s.id then
        empty_record(s)
        c = nil
      end
      local id = c and c.coat and s.dead == 0 and C.renamed(c.kind)
      if id then
        local share
        if left then
          -- What he learnt, found and lost without this mod is his.
          for key in pairs(c.before) do if key ~= "health" then keep(c.before, key, s) end end
          c.before.maxHealth = s.maxHealth - lent(s)
          if s.health ~= left.health then share, c.before.health = s.health / s.maxHealth, s.maxHealth end
        end
        for k, v in pairs(c.coat) do s[k] = v or nil end
        if left then set_most(s, s.maxHealth + lent(s)) end
        if share then s.health = max(11, min(1, share) * s.maxHealth) end
        c.coat, c.left, c.kind = nil, nil, id
        for k, v in pairs(C.Hosts.face(s)) do put(s, k, v) end
        s.weapon = Field.weapon(C.kinds[id], c)
        s.spec = class_of(s, C.kinds[id])
        renumber(s)
        C.Body.sized(s, c)
        -- He has been through the end of that mission as a man.
        if left and left.mission ~= profile.missionCounter then
          mission_over(s)
          come_home({ s })
        end
      end
    end
    if profile.ui_gameStarted ~= 1 then Field.mission_over(profile) end
    unlock(profile)
    C.Hosts.faces(profile)
  end
  local function wrap_saves()
    local P = require("includes/particlePersistence")
    local snapshot, restore = P.snapshot, P.restore
    function P.snapshot(profile, ...)
      local copy, stats = snapshot(profile, ...)
      for _, s in ipairs(copy.deployedTroops or {}) do
        if s.creature and Field.live(s) then coat(s, copy) end
      end
      C.Hosts.plain_faces(copy)
      return copy, stats
    end
    function P.restore(profile, ...)
      local out = restore(profile, ...)
      local ok, err = pcall(C.uncoat, out)
      if not ok then warn("the creatures of this save stay ordinary soldiers: " .. tostring(err)) end
      return out
    end
  end

  -- The end of a mission. ------------------------------------------------------------------------------------
  -- Nothing of the last battle's goes on: what waits, bodies in the middle of dying, pictures.
  local function forget()
    for k = #later, 1, -1 do later[k] = nil end
    for k = #blasts, 1, -1 do blasts[k] = nil end
    for s in pairs(bodies) do bodies[s] = nil end
    C.Hosts.clear()
  end
  -- One of the squad's own who takes no orders, or fights for the others, is the man he was when the mission is over.
  function come_home(list)
    for _, s in ipairs(list) do
      if mine(s) and s.creature.slot and not (s.faction == "allied" and s.playerControlled == 1) then
        if Field.live(s) then C.undress(s) end
        in_the_squad(s)
      end
    end
  end
  local unturned = false           -- somebody has no heading until the next battle
  -- Whoever lives goes into the next one without moves, links, foes, orders and heights.
  function mission_over(s)
    local c = s.creature
    C.Links.over(s)
    if c and Field.live(s) then
      unturned = true
      c.move, c.foe, c.foes, c.order, c.goal, c.post, c.h = nil, nil, nil, nil, nil, nil, nil
      c.zone, c.z, c.cool, c.rises = "ground", 0, {}, nil
      C.Brain.over(c)
      C.Body.over(s, c)
    elseif c and s.dead == 1 and not c.slot then s.playerControlled = 0 end
  end
  function Field.mission_over(profile)
    for _, s in ipairs(profile.deployedTroops) do mission_over(s) end
    come_home(profile.deployedTroops)
  end

  -- Boot. ------------------------------------------------------------------------------------------------------
  function Field.start()
    empty = love.graphics.newImage(love.image.newImageData(8, 8))
    Field.empty = empty
    for _, state in ipairs(STATES) do picture("creature_" .. state) end
    picture("top_" .. NO_GUN) picture("side_" .. NO_GUN)
    for _, kind in pairs(C.kinds) do Field.weapon_pictures(kind) end
    wrap_saves()
  end

  local function wrap(name, make) rawset(_G, name, make(_G[name])) end
  function Field.finish()
    wrap("infantryUpdate", function(game) return function(dt, ...)
      before()
      game(dt, ...)
      after(dt)
      tidy()
    end end)
    -- A blow of another soldier's can still set his timer for a frame.
    wrap("soldierAI", function(game) return function(s, ...)
      if s.creature and Field.live(s) then return end
      return game(s, ...)
    end end)
    wrap("death", function(game) return function(s, killer, outcome)
      if s.creature and Field.live(s) and s.health <= 0 then return die(game, s, killer, outcome) end
      return game(s, killer, outcome)
    end end)
    -- After an explosion's kill, or at once from a vehicle's gun.
    wrap("gib", function(game) return function(s, ...)
      if not mine(s) then return game(s, ...) end
      if s.dead == 0 then Field.slay(s) end
      local b = bodies[s]
      if s.dead == 0 or b and not b.frail then return end
      if b then C.Hosts.burst(s, b.corpse) end
      s.x, s.y, s.health = 10000, 10000, 0
    end end)
    wrap("dropLoot", function(game) return function(s, ...) if not mine(s) then return game(s, ...) end end end)
    wrap("demoralizeThirdParty", function(game) return function(s, ...) if not mine(s) then return game(s, ...) end end end)
    -- Only its own rules end its hiding.
    wrap("unstealth", function(game) return function(s, ...) if not mine(s) then return game(s, ...) end end end)
    wrap("floatyText", function(game) return function(s, ...) if s ~= quiet or not quiet then return game(s, ...) end end end)
    -- A vehicle's gun kills whoever was called for already without the game's `death`.
    wrap("soldierHit2", function(game) return function(vehicle, target, ...)
      local s = player.deployedTroops[target]
      local ours = s and s.creature and Field.live(s)
      if ours then s.called = 0 end
      game(vehicle, target, ...)
      if ours and Field.live(s) then s.called = 1 end
    end end)
    -- The game clears the field while it goes through the list, which only holds as long as all the player's
    -- soldiers come first.
    wrap("clearNPCs", function(game) return function()
      local troops, there, waits = player.deployedTroops, {}, false
      come_home(troops)
      for _, s in ipairs(troops) do
        there[s] = true
        waits = waits or mine(s) and s.faction == "allied"
      end
      if not waits then return game() end
      -- The vehicles go at once, as ever; of the soldiers, later, those who are here now: the game may make the next map
      -- before the frame is over.
      player.deployedTroops = {}
      local ok, err = pcall(game)
      player.deployedTroops = troops
      Field.after_frame(function()
        for i = #troops, 1, -1 do
          local s = troops[i]
          if there[s] and (s.faction ~= "allied" or s.playerControlled ~= 1) then table.remove(troops, i) end
        end
      end)
      if not ok then error(err, 0) end
    end end)
    -- A recruit can be made in the record of a dead man, or of one the player calls back.
    wrap("createAlliedSoldier", function(game) return function(s, ...)
      local extra = type(s) == "table" and s.creature and s.creature.before and not s.creature.slot
      if type(s) == "table" then empty_record(s) end
      game(s, ...)
      -- Nobody comes for one that has no place in the squad.
      if extra then
        Field.off(s)
        s.playerControlled = 0
      end
    end end)
    -- Its wounds give experience for no more health than a strong man has.
    local share = 1
    wrap("giveXp", function(game) return function(s, xp, ...) return game(s, xp * share, ...) end end)
    local function scaled(target, fn, ...)
      if target and target.creature and Field.live(target) then share = min(1, Field.kind(target).body.worth / target.maxHealth) end
      local ok, err = pcall(fn, ...)
      share = 1
      if not ok then error(err, 0) end
    end
    wrap("soldierHit", function(game) return function(shooter, target, ...)
      local s, from = player.deployedTroops[convertedId(target)], #player.particles
      scaled(s, game, shooter, target, ...)
      if s and mine(s) then C.Hosts.bleed(s, from) end
    end end)
    wrap("cqc", function(game) return function(a, d, ...) scaled(d, game, a, d, ...) end end)

    -- The game moves what it knows itself; the rigs have to come along in the same moment.
    local Origin = require("includes/worldOrigin")
    local shift = Origin.shift
    function Origin.shift(p, delta, ...)
      local moved, amount = shift(p, delta, ...)
      if moved and p == player then
        for _, b in pairs(bodies) do C.Rig.shift(b.rig, -amount, 0) end
        C.Hosts.shift(-amount)
      end
      return moved, amount
    end

    -- Before QuarterMaster looks for new soldiers, so its handlers find the creature.
    local E = QM.Events
    local tick = E.tick
    -- All looks are painted ahead, a few milliseconds a frame, from the first menu on.
    local looks, painted = {}, false
    for id in pairs(C.kinds) do
      for side in pairs(PLAIN) do looks[#looks + 1] = { id, { side = side } } end
    end
    function E.tick(...)
      painted = painted or #looks == 0 or C.Rig.ready(looks)
      if player and player.gameState == 0 then
        Field.ask()
        -- Before battle_start, whose handlers may have it do something at once.
        if unturned then
          unturned = false
          for _, s in ipairs(player.deployedTroops) do if s.creature and Field.live(s) then s.creature.h = s.creature.h or (s.rotation or 0) + pi / 2 end end
        end
      end
      return tick(...)
    end
    local function loaded()
      forget()
      C.uncoat(player)
    end
    E.on("game_loaded", loaded, C.MOD)
    E.on("battle_start", function()
      C.refresh()
      unlock(player)
    end, C.MOD)
    E.on("battle_end", function()
      -- A Classic battle that ends has the Campaign's profile in play again by now.
      if fought and fought.ui_gameStarted ~= 1 then Field.mission_over(fought) musters_over() end
      forget()
      fought = nil
    end, C.MOD)

    C.Body.install()
    C.Brain.install()
    C.Moves.install()
    C.Links.install()
    C.Hosts.install()
    -- whole: it goes before those that hand on only a part of the list.
    QM.Draw.take("soldiers", soldiers, C.MOD, { whole = true })
    C.refresh()
    C.uncoat(player)
  end
end
