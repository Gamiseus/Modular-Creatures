-- One body on, in or under another: held in claws or jaws, pinned to the ground, swallowed, clung to, ridden, led. How it
-- begins and ends, where he is meanwhile and how he is drawn, and the moves that do it.
--
-- Both have it in creatureLinks, a list in the save: { type, id, role }, id the other one's, role "holder" or "held". What
-- there is to know about it stands at the held one's: seat, socket, t (seconds it lasts), z (his height) and what the move said.
return function(C)
  local Links = {}
  C.Links = Links
  local Field, Body                    -- there once the game runs
  local Moves = C.Moves
  local max, min, abs, sqrt, floor = math.max, math.min, math.abs, math.sqrt, math.floor
  local atan2, cos, sin, pi, rad = math.atan2, math.cos, math.sin, math.pi, math.rad
  local random = love.math.random
  local lg = love.graphics

  local TYPES = { held = true, pin = true, inside = true, cling = true, ride = true, lead = true, tow = true }
  local PLACED = { held = true, inside = true, cling = true, ride = true }   -- he is where the other one takes him
  local GRIPS = { held = true, pin = true, inside = true }                   -- one of these at a time
  local TOW = { tow = true }
  local DEEP = -5                                                            -- from here on nobody sees him

  local function roll(v)
    if type(v) == "table" then return v[1] + (v[2] - v[1]) * random() end
    return v or 0
  end
  local function far(x1, y1, x2, y2) return sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2) end
  local function live(v) return v.creature ~= nil and Field.live(v) end
  local function soldier(v) return type(v.weapon) == "table" end
  local function heading(v) return live(v) and v.creature.h or (v.rotation or 0) + pi / 2 end

  local known, of = setmetatable({}, { __mode = "v" }), nil
  local function find(id)
    if of ~= player.deployedTroops then known, of = setmetatable({}, { __mode = "v" }), player.deployedTroops end
    local s = known[id]
    if s and s.id == id then return s end
    for _, v in ipairs(of) do if v.id == id then known[id] = v return v end end
    -- A vehicle can leave the list while it is whole, so it is looked for each time.
    for _, v in ipairs(player.deployedVehicles) do if v.id == id then return v end end
  end

  -- How big it is, 1 to 4.
  local RANK = { light = 1, man = 2, heavy = 3, huge = 4 }
  local function rank(v)
    if not live(v) then return 2 end
    local kind = Field.kind(v)
    local r = kind.bodies and kind.facts.r or kind.body.r
    return RANK[kind.body.bulk] or r < 7 and 1 or r <= 15 and 2 or r < 30 and 3 or 4
  end
  -- What a mount says of the seat he has there; nil when there is none, or none any more.
  local function seat_of(h, l) return l.seat and live(h) and (Field.kind(h).seats or {})[l.seat] or nil end
  -- The last one who fights on the player's side.
  local function last_one(v) return v.playerControlled == 1 and v.dead == 0 and v.health > 10 and squadSize() <= 1 end

  -- The records ----------------------------------------------------------------------------------------------------

  -- By whom he is held in one of these ways: his record, and who.
  local function held_in(v, types)
    for _, l in ipairs(v.creatureLinks or {}) do
      if l.role == "held" and types[l.type] then return l end
    end
  end
  local function holder_of(v, types)
    local l = held_in(v, types)
    if l then return l, find(l.id) end
  end
  local function record(v, id, type, role)
    for i, l in ipairs(v.creatureLinks or {}) do
      if l.id == id and l.type == type and l.role == role then return l, i end
    end
  end
  local function drop(v, id, type, role)
    local _, i = record(v, id, type, role)
    if not i then return end
    table.remove(v.creatureLinks, i)
    if #v.creatureLinks == 0 then v.creatureLinks = nil end
  end

  --- Whether somebody else draws him: his mount, or whoever has him in its grip.
  function Links.carried(v)
    if not v.creatureLinks then return false end
    local l, h = holder_of(v, PLACED)
    return l ~= nil and h ~= nil and not (soldier(h) and not live(h))
  end
  --- Whether it has him in its grip: it needn't turn to him then.
  function Links.grips(s, v) return v.creatureLinks ~= nil and record(v, s.id, "held", "held") ~= nil end
  --- Whether one of them pulls the other: they don't push each other away then.
  function Links.tows(a, b) return a.creatureLinks ~= nil and (record(a, b.id, "tow", "holder") or record(a, b.id, "tow", "held")) ~= nil end
  --- A body that clings to a man: it is drawn after the men.
  function Links.clings(v) return v.creatureLinks ~= nil and record(v, (holder_of(v, PLACED) or {}).id, "cling", "held") ~= nil end
  --- Nobody can see or reach him: swallowed, or taken under the ground.
  function Links.hidden(v)
    if not v.creatureLinks then return false end
    local l = holder_of(v, GRIPS)
    return l ~= nil and (l.type == "inside" or l.type == "held" and (l.z or 0) < DEEP)
  end

  local seat_height
  -- Its riders sit over the roofs though it stands on the ground.
  local function lofty(s)
    local b, kind = Field.body(s), Field.kind(s)
    if b.lofty == nil then
      b.lofty = false
      for i = 1, kind.body.tall >= 26 and kind.seats and #kind.seats or 0 do b.lofty = b.lofty or seat_height(s, i) > 45 end
    end
    return b.lofty
  end
  --- Whoever it carries is drawn over the roofs.
  function Links.high(s)
    if s.creature.z >= 60 or lofty(s) then return true end
    local _, h = holder_of(s, PLACED)
    return h ~= nil and live(h) and Links.high(h)
  end
  -- fn with everybody it carries whom one can see. A swallowed one shows through as far as the move says.
  local paint, through = lg.setColor, 1
  local function faint(r, g, b, a) return paint(r, g, b, (a or 1) * through) end
  function Links.each(s, fn)
    for _, l in ipairs(s.creatureLinks or {}) do
      if l.role == "holder" and PLACED[l.type] then
        local v = find(l.id)
        local own = v and record(v, s.id, l.type, "held")
        if own and (own.z or 0) >= DEEP then
          if own.type ~= "inside" then fn(v)
          elseif own.shows and not live(v) then
            through, paint = own.shows, lg.setColor
            lg.setColor = faint
            local ok, err = pcall(fn, v)
            lg.setColor = paint
            if not ok then error(err, 0) end
          end
        end
      end
    end
  end

  -- Where he is ----------------------------------------------------------------------------------------------------

  -- The way its picture looks: one without a front never turns.
  local function looks(s) return Field.body(s).rig.kind.look.facing == "none" and pi / 2 or s.creature.h end
  -- A socket as the body stands now: the picture is a step behind.
  local function socket(s, name)
    local c, rig = s.creature, Field.body(s).rig
    local x, y, h, z = C.Rig.socket(rig, name)
    local turn = looks(s) - rig.heading
    local dx, dy, co, si = x - rig.x, y - rig.y, cos(turn), sin(turn)
    return s.x + dx * co - dy * si, s.y + dx * si + dy * co, h + turn, z - rig.height + c.z
  end
  local function seat_socket(s, i)
    local seat, sockets = Field.kind(s).seats[i], Field.body(s).rig.kind.sockets
    return seat.at or sockets["seat" .. i] and "seat" .. i or "back", seat
  end
  function seat_height(s, i)
    local name, seat = seat_socket(s, i)
    return seat.h or select(4, C.Rig.socket(Field.body(s).rig, name)) - Field.body(s).rig.height
  end
  -- x, y, heading and height of the place where l has him.
  local function spot(h, l)
    if not live(h) then
      local co, si = cos(h.rotation or 0), sin(h.rotation or 0)
      local side, ahead = l.side or 0, l.ahead or 0
      return h.x + side * co - ahead * si, h.y + side * si + ahead * co, heading(h), l.up or (soldier(h) and 6 or 20)
    end
    local c, kind = h.creature, Field.kind(h)
    if l.type == "inside" then
      local t, d = l.t * 0.7, l.shows and kind.body.r * 0.4 or 0
      return h.x + sin(t) * d, h.y + sin(t * 1.7) * d, c.h + sin(t * 0.6), c.z
    elseif l.type == "ride" and seat_of(h, l) then
      local name, seat = seat_socket(h, l.seat)
      local x, y = socket(h, name)
      return x + cos(c.h) * seat.y + sin(c.h) * seat.x, y + sin(c.h) * seat.y - cos(c.h) * seat.x, c.h, c.z + seat_height(h, l.seat)
    end
    local x, y, _, z = socket(h, l.socket or "centre")
    if l.socket2 then
      local x2, y2, _, z2 = socket(h, l.socket2)
      x, y, z = (x + x2) / 2, (y + y2) / 2, (z + z2) / 2
    end
    -- On its way there, at the end of a tongue.
    if l.pull and l.t < l.pull then
      local p = l.t / l.pull
      x, y = l.from.x + (x - l.from.x) * p, l.from.y + (y - l.from.y) * p
    end
    return x, y, l.across and looks(h) + pi / 2 or looks(h), z
  end

  -- Where a rope or a shaft is fastened to h: the socket it was linked by, or its hind end.
  local function hitch(h, l)
    if l.socket then return socket(h, l.socket) end
    local body = Field.kind(h).body
    local back = max(body.r, body.length / 2)
    return h.x - cos(h.creature.h) * back, h.y - sin(h.creature.h) * back
  end
  -- Like a trailer: always as far from there, its front to it.
  local function tow(h, v, l)
    local x, y = hitch(h, l)
    local a, long = heading(v), l.length or 60
    if far(x, y, v.x, v.y) > 0.01 then a = atan2(y - v.y, x - v.x) end
    v.x, v.y = max(5, x - cos(a) * long), max(5, min(QM.Camera.height() - 5, y - sin(a) * long))
    if live(v) then
      local c = v.creature
      c.h, Field.body(v).w, v.rotation = a, 0, a - pi / 2
      if c.home then c.home.x, c.home.y = v.x, v.y end
    else
      v.rotation = v.rotation + (a - heading(v) + pi) % (2 * pi) - pi
      v.intendedRotation, v.currentSpeed, v.targetx, v.targety = v.rotation, 0, v.x, v.y
    end
  end

  -- A man who can do nothing: he lies there and thinks no further than for a moment.
  local function keep_down(v)
    v.pinned, v.state, v.aim, v.moving = 1, "pinned", 0, 0
    v.actionTimer, v.stateTimer, v.temporaryStop, v.stepTimer = max(v.actionTimer, 0.3), max(v.stateTimer, 0.3), max(v.temporaryStop, 1), 1
  end
  -- What anybody writes as his target after this is an order.
  local function stays(v, l)
    v.targetx, v.targety, l.targetx, l.targety = v.x, v.y, v.x, v.y
  end
  local function place(h, v, l, dt)
    local x, y, a, z = spot(h, l)
    v.x, v.y, l.z = x, y, z
    if live(v) then
      local c, b = v.creature, Field.body(v)
      Body.put(v, z, l.type == "inside" and "inside" or "held")
      c.rides = l.type == "ride" or nil
      local foe = c.rides and c.foe and find(c.foe)
      -- In the saddle it looks at its foe, as far as it can turn there.
      if foe and l.free then a = atan2(foe.y - y, foe.x - x)
      elseif foe then a = a + max(-1.2, min(1.2, (atan2(foe.y - y, foe.x - x) - a + pi) % (2 * pi) - pi)) end
      if c.rides then c.h, b.w = C.Rig.turn(c.h, b.w, a, Field.kind(v).facts.T, Field.kind(v).body.turn, dt) else c.h = a end
      v.rotation = c.h - pi / 2
      return
    end
    if l.type == "ride" then
      if v.pinned == 1 or v.state:find("^pin") then v.pinned, v.state = 0, "idle" end
      v.moving, v.temporaryStop, v.stepTimer = 0, 2, 1
      if v.state == "idle" and v.aim ~= 1 then v.rotation = a - pi / 2 end
    else
      keep_down(v)
      v.rotation = a - pi / 2
      if l.type == "inside" then v.selected = false end
    end
    -- His side's front line isn't where he is dragged to.
    if v.bridgeSoldier == 0 and (l.type == "held" or l.type == "inside") then v.bridgeSoldier, l.bridge = -1, true end
    stays(v, l)
  end
  -- Everybody it carries, and whom they carry.
  local function place_all(h, dt)
    for _, l in ipairs(h.creatureLinks or {}) do
      if l.role == "holder" and PLACED[l.type] then
        local v = find(l.id)
        local own = v and record(v, h.id, l.type, "held")
        if own then
          place(h, v, own, dt)
          place_all(v, dt)
        end
      end
    end
  end

  -- Beginning and ending -------------------------------------------------------------------------------------------

  local function tell(name, ...)
    local a, b, c, d = ...
    Field.after_frame(function() C.emit(name, a, b, c, d) end)
  end
  -- The limbs that hold somebody are drawn over him.
  local function show_grips(h)
    if not live(h) then return end
    local names
    for _, l in ipairs(h.creatureLinks or {}) do
      if l.role == "holder" and l.type == "held" then
        local v = find(l.id)
        local own = v and record(v, h.id, "held", "held")
        if own then
          names = names or {}
          names[#names + 1] = own.socket
          names[#names + 1] = own.socket2 or nil
        end
      end
    end
    local b = Field.body(h)
    if names or b.rig.holds then C.Rig.holding(b.rig, names) end
    b.holding = true
    Body.sized(h, h.creature)
  end

  --- Takes from a rider what a gallop does to his aim.
  function Links.steady(v)
    for i = #(v.buff or {}), 1, -1 do if v.buff[i].buffType == "gallop" then table.remove(v.buff, i) end end
  end
  -- What becomes of him when it is over: how is "dismounted", "thrown", "dead", or why he was let go.
  local function release(v, l, how)
    if v.dead ~= 0 or v.health <= 0 then return end
    if l.type == "ride" then Links.steady(v) end
    local z = l.z or 0
    if live(v) then
      local c = v.creature
      c.rides = nil
      if l.type == "pin" or l.type == "lead" or l.type == "tow" then return end
      if how == "thrown" then Body.put(v, max(0, z))
      elseif z > 8 and how ~= "dismounted" then Body.drop(v, z)
      else
        local body = Field.kind(v).body
        Body.put(v, body.flies == "low" and body.height or 0)
        if l.type ~= "ride" and l.type ~= "cling" then Field.body(v).stagger = 1 end
      end
      return
    end
    if l.bridge then v.bridgeSoldier = 0 end
    if l.type == "lead" or l.type == "tow" then return end
    v.pinned, v.state, v.temporaryStop, v.actionTimer, v.stateTimer = 0, "idle", 0, max(0.5, min(v.actionTimer, 3)), 0.3
    if l.type == "held" or l.type == "inside" or l.type == "ride" and how ~= "dismounted" then
      if l.type == "inside" then v.health = max(11, min(v.health, v.health * 0.5)) end
      if how ~= "thrown" then Body.drop(v, max(0, z)) end
    end
    -- What he was told meanwhile he does now.
    v.targetx, v.targety = v.x, v.y
    if l.order then v.targetx, v.targety = l.order.targetx, l.order.targety end
  end

  -- Its rider is dead.
  local function riderless(h, l)
    local what = (seat_of(h, l) or {}).riderless
    if what == "waits" then C.post(h, h.x, h.y, 0)
    elseif what == "flees" then
      local b = Field.body(h)
      b.flee_till, b.flee_x, b.flee_y = Field.clock + 8, h.x + cos(h.creature.h) * 50, h.y + sin(h.creature.h) * 50
      h.creature.foe = nil
    end
  end

  local function undo(h, v, type, how)
    local l = record(v, h.id, type, "held")
    drop(h, v.id, type, "holder")
    drop(v, h.id, type, "held")
    if l then release(v, l, how) end
    show_grips(h)
    tell("unlinked", h, v, type, how)
  end
  --- Ends all it has with others, whichever side it is on. but: the types that stay.
  function Links.free(s, how, but)
    for i = #(s.creatureLinks or {}), 1, -1 do
      local l = s.creatureLinks[i]
      local o = find(l.id)
      if but and but[l.type] then -- stays
      elseif not (o and record(o, s.id, l.type, l.role == "held" and "holder" or "held")) then drop(s, l.id, l.type, l.role)
      elseif l.role == "held" then
        undo(o, s, l.type, how)
        if how == "dead" and l.type == "ride" then riderless(o, l) end
      else undo(s, o, l.type, how) end
    end
  end
  --- The mission is over: nothing of it is left on anybody.
  function Links.over(s)
    local held = held_in(s, PLACED)       -- a save is read before the game has its player: nobody can be looked up yet
    if held and not s.creature then s.pinned, s.state, s.temporaryStop = 0, "idle", 0 end
    if held and held.bridge then s.bridgeSoldier = 0 end
    if held then Links.steady(s) end
    if s.creature then s.creature.rides = nil end
    s.creatureLinks, s.creatureFlight = nil, nil
  end

  -- How many have it in their saddle, one on the other, and how many it has.
  local function above(v) local _, h = holder_of(v, PLACED) return h and 1 + above(h) or 0 end
  local function below(v)
    local most = 0
    for _, l in ipairs(v.creatureLinks or {}) do
      local o = l.role == "holder" and PLACED[l.type] and find(l.id)
      if o then most = max(most, 1 + below(o)) end
    end
    return most
  end
  local function has(h, v)
    local _, up = holder_of(h, PLACED)
    return h == v or up ~= nil and has(up, v)
  end
  local function free_seat(h)
    local taken = {}
    for _, l in ipairs(h.creatureLinks or {}) do
      local v = l.type == "ride" and l.role == "holder" and find(l.id)
      local own = v and record(v, h.id, "ride", "held")
      if own and own.seat then taken[own.seat] = true end
    end
    for i = 1, #(live(h) and Field.kind(h).seats or {}) do if not taken[i] then return i end end
  end

  local function somebody(v) return type(v) == "table" and v.id ~= nil and v.x ~= nil end
  local function is_table(v) return type(v) == "table" end
  local NUMBERS = {}
  for name in ("seat ahead side up hold lets_go digest feeds shows shakes length shares"):gmatch("%a+") do NUMBERS[name] = true end
  local function sizes(v) return type(v) == "number" and v >= 0 and v <= 1000 end
  -- Others that can't be anything: what they are, and whether v is that.
  local SHAPES = {
    length = { "from 0 to 1000", sizes },
    damage = { "a number or two, { 5, 10 }", function(v) return type(v) == "number" and v == v or is_table(v) and type(v[1]) == "number" and type(v[2]) == "number" end },
    rope = { '{ width = 3, color = "3a2c1c" }', function(v) return is_table(v) and (v.width == nil or sizes(v.width)) and (v.color == nil or type(v.color) == "string" and v.color:find("^%x%x%x%x%x%x$") ~= nil) end },
  }
  --- a has b: "held", "pin", "inside", "cling" (b on a), "ride" (b on a), "lead" or "tow" (b, a creature or a vehicle, behind
  --- a's socket at a fixed length). a may be a vehicle for "ride". opts:
  --- socket, socket2, across, seat, ahead, side, up, hold, lets_go, spares, digest, feeds, shows, damage, shakes, length,
  --- shares (1: b's wounds hurt a as well), rope = { width, color }. False when it can't be.
  function C.link(a, b, type, opts)
    if not TYPES[type] then return C.host.call("link", 'the third value is "held", "pin", "inside", "ride", "cling", "lead" or "tow", not %s', type) end
    if not (somebody(a) and somebody(b)) then
      local wrong = a
      if somebody(a) then wrong = b end
      return C.host.call("link", "the first two values are soldiers, not %s", wrong)
    end
    if not soldier(b) and type ~= "tow" or a.dead == 1 or b.dead ~= 0 or b.health <= 0 or has(a, b) then return false end
    if not (live(a) or type == "ride" and not soldier(a) or type == "cling") then return false end
    if GRIPS[type] and (holder_of(b, GRIPS) or live(b) and Field.kind(b).body.rooted) then return false end
    if type == "tow" then
      if soldier(b) and (not live(b) or Field.kind(b).body.rooted) or holder_of(b, TOW) then return false end
      local up = a
      while up do
        if up == b then return false end
        up = select(2, holder_of(up, TOW))
      end
      local name, K = is_table(opts) and opts.socket, Field.body(a).rig.kind
      if name and not C.Rig.has_socket(K, name) then
        return C.host.call("link", a.creature.kind .. " has no socket %s." .. C.Rig.nearest(tostring(name), C.Rig.socket_names(K)), name)
      end
    end
    if PLACED[type] and above(a) + 1 + below(b) > 3 then return false end
    local l = {}
    if opts ~= nil and not is_table(opts) then return C.host.call("link", "the options are a table, { hold = 5 }, not %s", opts) end
    for k, v in pairs(opts or {}) do
      if NUMBERS[k] and not C.host.number("link", k, v) then return false end
      if SHAPES[k] and not SHAPES[k][2](v) then return C.host.call("link", k .. " is " .. SHAPES[k][1] .. ", not %s", v) end
      l[k] = v
    end
    if type == "ride" and live(a) then
      l.seat = l.seat or free_seat(a)
      if not (Field.kind(a).seats or {})[l.seat] then return false end
    end
    -- Whoever is seized or climbs up lets go of all he has, his seat too.
    if PLACED[type] or type == "pin" then
      Links.free(b, "seized")
      if live(b) then Moves.stop(b, "held") end
    end
    l.type, l.id, l.role, l.t, l.z = type, a.id, "held", 0, live(b) and b.creature.z or 0
    l.health = soldier(a) and a.health or nil
    if type == "inside" then l.digest = l.digest or 10 end
    if not live(b) then l.order = far(b.x, b.y, b.targetx, b.targety) > 10 and type ~= "ride" and { targetx = b.targetx, targety = b.targety } or nil end
    a.creatureLinks, b.creatureLinks = a.creatureLinks or {}, b.creatureLinks or {}
    table.insert(a.creatureLinks, { type = type, id = b.id, role = "holder" })
    table.insert(b.creatureLinks, l)
    b.creatureFall, b.creatureFlight = nil, nil
    if live(b) and GRIPS[type] then b.creature.foe = a.id end
    if PLACED[type] then place(a, b, l, 0) elseif type == "tow" then tow(a, b, l) end
    show_grips(a)
    tell("linked", a, b, type)
    return true
  end
  --- Ends what is between the two; type unset: all of it.
  function C.unlink(a, b, type)
    local n = 0
    if not (is_table(a) and is_table(b)) then
      local wrong = a
      if is_table(a) then wrong = b end
      return C.host.call("unlink", "the first two values are soldiers, not %s", wrong)
    end
    for kind in pairs(TYPES) do
      if not type or kind == type then
        if record(b, a.id, kind, "held") then undo(a, b, kind, kind == "ride" and "dismounted" or "let go") n = n + 1 end
        if record(a, b.id, kind, "held") then undo(b, a, kind, kind == "ride" and "dismounted" or "let go") n = n + 1 end
      end
    end
    return n > 0
  end
  --- Everybody it has such a link with, whichever side it is on, one after the other; nil: nobody. type unset: any.
  function C.linked(s, type)
    local out = {}
    if not is_table(s) then C.host.call("linked", "the first value is a soldier, not %s", s) return nil end
    for _, l in ipairs(s.creatureLinks or {}) do
      if not type or l.type == type then out[#out + 1] = find(l.id) end
    end
    return unpack(out)
  end
  -- The first it has in its grip, and his record.
  local function in_grip(s)
    for _, l in ipairs(s.creatureLinks or {}) do
      if l.role == "holder" and (l.type == "held" or l.type == "pin") then
        local v = find(l.id)
        local own = v and record(v, s.id, l.type, "held")
        if own then return v, own end
      end
    end
  end

  --- What is left of its speed with what it has in its grip, or on its back. One in tow doesn't walk.
  function Links.load(s)
    local k = 1
    for _, l in ipairs(s.creatureLinks or {}) do
      if l.type == "tow" and l.role == "held" then return 0 end
      local v = l.role == "holder" and find(l.id)
      if v then k = min(k, l.type == "held" and (rank(v) < rank(s) and 0.6 or 0.35) or l.type == "cling" and 0.7 or l.type == "pin" and 0 or 1) end
    end
    return k
  end

  -- Off the field without a body --------------------------------------------------------------------------------------

  local function taken(h, v, l)
    undo(h, v, l.type, "taken")
    if l.spares and last_one(v) then return end
    C.emit("taken", v, h)
    Field.off(v)
  end
  -- Eaten, or gone under: he dies of it, and nothing stays of him.
  local function devour(h, v, l, way)
    local weapon = h.creature.kind .. "/" .. (l.move or way)
    if l.spares and last_one(v) then
      undo(h, v, l.type, "spared")
      v.health = 11
      return
    end
    undo(h, v, l.type, "eaten")
    v.creatureFall = nil
    local deco, loot = #player.deco, #player.lootables
    local b = live(v) and Field.body(v)
    if b then v.creature.fall = nil end
    if not QM.Damage.kill(v, { by = h, weapon = weapon, kind = way, sure = true }) then return end
    if b and b.corpse then C.Hosts.burst(v, b.corpse) end
    for i = #player.deco, deco + 1, -1 do
      local name = tostring(player.deco[i].name)
      if name:find("_dead$") or name:find("^side_") then table.remove(player.deco, i) end
    end
    for i = #player.lootables, loot + 1, -1 do table.remove(player.lootables, i) end
    v.x, v.y = 10000, 10000
    if live(h) then
      h.creature.kills, h.creature.fed = (h.creature.kills or 0) + 1, (h.creature.fed or 0) + 1
      C.emit("fed", h, b and v.creature.kind or "man")
    end
  end

  -- While it lasts ------------------------------------------------------------------------------------------------------

  local friend_of
  local near_him
  local function helps(m) if m ~= friend_of and m.health > 10 and (m.confused or 0) <= 0 and not Field.hostile(m, friend_of) and not m.creatureLinks then near_him = true return true end end
  -- Why it ends now, or nil.
  local function ends(h, v, l, dt)
    if h.dead ~= 0 or h.health <= 0 then return "dead" end
    if soldier(h) and l.type ~= "cling" and not live(h) then return "gone" end
    if far(h.x, h.y, v.x, v.y) > 400 + (l.length or 0) then return "gone" end
    if l.type == "ride" then
      if l.free then return end
      if h.onFire == 1 or live(h) and (h.creature.zone == "below" or holder_of(h, GRIPS)) then return "thrown off" end
      local seat = seat_of(h, l)
      if l.seat and not seat then return "gone" end
      if seat and seat.dismount_for == "cover" and v.pinned == 1 then return "dismounted" end
      return
    elseif l.type == "lead" then return
    elseif l.type == "tow" then
      -- the mod its kind came from is gone
      if soldier(v) and not live(v) then return "gone" end
      -- A leap takes it along. Under the ground, or up in the air to stay there, it can't follow.
      local zone, own = h.creature.zone, live(v) and v.creature.zone
      if zone == "below" or zone == "inside" or zone == "air" and Field.kind(h).body.flies and own ~= "air" or own == "below" then return "left behind" end
      return
    end
    if v.onFire == 1 and l.type ~= "inside" then
      if l.type ~= "cling" and random(100) <= 30 then QM.Fire.light(h, v) end
      return "burns"
    end
    if l.type == "cling" then
      l.beat = (l.beat or 0) + dt
      if l.beat < 1 then return end
      l.beat = l.beat - 1
      if random(100) <= (l.shakes or 20) then return "shaken off" end
      local amount = roll(l.damage)
      if l.spares and last_one(h) and h.health - amount <= 10 then return "spared" end
      Field.after_frame(function() if h.dead == 0 then QM.Damage.deal(h, amount, { kind = "melee", by = v, weapon = live(v) and v.creature.kind .. "/cling" or nil }) end end)
      return
    end
    if l.type == "inside" then return end
    if h.confused > 0 then return "stunned" end
    if l.socket and Body.gone(h, l.socket) then return "limb lost" end
    if l.lets_go and (l.health - h.health) / h.maxHealth * 100 > l.lets_go then return "hurt" end
    -- As long as it carries him somewhere it doesn't get tired.
    if l.hold and l.t > l.hold and not (h.creature.move and h.creature.move.type == "drag") then return "tired" end
    if l.type == "pin" and Moves.gap(h, v) > Field.kind(h).body.reach + 20 then return "left" end
    -- A comrade beside him for two seconds gets him free.
    l.look = (l.look or 0) + dt
    if l.look >= 0.25 then
      friend_of, near_him = v, false
      if (l.z or 0) < 40 then C.near(v.x, v.y, 40, nil, helps) end
      l.help, l.look = near_him and (l.help or 0) + l.look or 0, 0
      if l.help >= 2 then return "freed" end
    end
  end

  local function gallop(h, v, l)
    -- He shoots worse while it runs.
    local fast = live(h) and (h.creature.spd or 0) > 1.2 * h.speed
    local at
    for i, b in ipairs(v.buff or {}) do if b.buffType == "gallop" then at = i end end
    if fast and not at then
      buffer(v, "rally")
      local b = v.buff[#v.buff]
      b.buffType, b.buffTimer, b.pinResist, b.skillBonus = "gallop", 999, 0, -20
    elseif at and not fast then table.remove(v.buff, at) end
  end

  local function last(h, v, l, dt)
    l.t = l.t + dt
    local why = ends(h, v, l, dt)
    if why then
      undo(h, v, l.type, why)
      if why == "spared" then h.health = max(11, h.health) end
      -- He gets down beside it.
      if why == "dismounted" then v.x, v.y = v.x - sin(heading(h)) * (Field.kind(h).body.r + 12), v.y + cos(heading(h)) * (Field.kind(h).body.r + 12) end
      return
    end
    if l.type == "pin" then
      if live(v) then Field.body(v).stagger = max(Field.body(v).stagger or 0, 0.2) else keep_down(v) stays(v, l) end
    elseif l.type == "inside" then
      if l.feeds and h.health > 10 then h.health = min(h.maxHealth, h.health + l.feeds * dt / max(l.digest, dt, 0.001)) end
      if l.t >= l.digest and not l.done then
        l.done = true
        Field.after_frame(function() if record(v, h.id, "inside", "held") then devour(h, v, l, "swallowed") end end)
      end
    elseif l.type == "ride" and not live(v) then gallop(h, v, l)
    elseif l.type == "ride" and l.free then
      -- It stands on a tank and goes on when it has no more to do there.
      local foe = v.creature.foe and find(v.creature.foe)
      l.idle = (not foe or foe ~= h and Moves.gap(v, foe) > Field.kind(v).body.reach) and (l.idle or 0) + dt or 0
      if l.idle > 1 then
        undo(h, v, "ride", "dismounted")
      end
    elseif l.type == "tow" then tow(h, v, l)
    elseif l.type == "lead" then
      local d, long = far(h.x, h.y, v.x, v.y), l.length or 60
      if d > long then
        v.x, v.y = h.x + (v.x - h.x) * long / d, h.y + (v.y - h.y) * long / d
        if not live(v) then v.targetx, v.targety = v.x, v.y end
      end
    end
    if l.type == "held" and soldier(v) then
      v.flagged = max(v.flagged, 1)
      if v.faction == "allied" then h.flagged = max(h.flagged, 3) end
    end
  end

  -- Flying through the air, thrown -------------------------------------------------------------------------------------

  local function land(v, f)
    v.creatureFlight = nil
    local by, m = f.by and find(f.by), { id = f.move }
    local k = { damage = f.damage, down = f.down }
    Field.after_frame(function()
      if by and by.creature and C.kinds[by.creature.kind] then
        local list, n = Moves.gather(by, f.targetx, f.targety, f.splash or 15)
        local near = {}
        for i = 1, n do near[i] = list[i] end
        for _, o in ipairs(near) do if o ~= v and Moves.reachable({ creature = { kind = by.creature.kind, z = 0 } }, o) then Moves.hit(by, o, k, m, 1, f.from.x, f.from.y) end end
      end
      if not soldier(v) or v.dead ~= 0 then return end
      if live(v) then Body.put(v, 0) end
      QM.Damage.deal(v, roll(f.damage), { kind = "fall", by = by, weapon = by and by.creature and by.creature.kind .. "/" .. tostring(f.move), link = true })
      if v.dead == 0 and v.health > 10 then
        if live(v) then Field.body(v).stagger = max(Field.body(v).stagger or 0, f.down) else v.creatureFall = { left = 0, down = f.down, hurt = 0 } end
      end
    end)
  end
  -- One step of it. v: who flies, or whatever holds the flight of a thing.
  local function fly(v, f, dt)
    f.t = min(f.len, f.t + dt)
    local p = f.len > 0 and f.t / f.len or 1
    f.x, f.y = f.from.x + (f.targetx - f.from.x) * p, f.from.y + (f.targety - f.from.y) * p
    f.z = f.from.z * (1 - p) + 4 * f.top * p * (1 - p)
    f.turned = f.turned + rad(f.spin) * dt
    return p >= 1
  end
  local function flight(x, y, z, tx, ty, k, by, move)
    local d = far(x, y, tx, ty)
    return { from = { x = x, y = y, z = max(0, z) }, targetx = tx, targety = ty, x = x, y = y, z = max(0, z), t = 0, len = max(0.2, d / k.quick), top = min(60, 10 + d / 6), turned = 0,
      spin = k.spin, damage = roll(k.damage), down = roll(k.down), splash = k.splash, by = by.id, move = move }
  end
  local function soar(v, dt)
    local f = v.creatureFlight
    if v.dead ~= 0 then v.creatureFlight = nil return end
    local done = fly(v, f, dt)
    v.x, v.y = f.x, f.y
    if live(v) then
      Body.put(v, f.z)
      v.creature.h = v.creature.h + rad(f.spin) * dt
      Field.body(v).stagger = max(Field.body(v).stagger or 0, 0.2)
    else
      keep_down(v)
      v.rotation, v.targetx, v.targety = v.rotation + rad(f.spin) * dt, v.x, v.y
    end
    if done then land(v, f) end
  end

  -- The frame --------------------------------------------------------------------------------------------------------------

  --- Creatures.order was called for him: the target he has now is an order, whoever he is.
  function Links.told(v)
    local l = held_in(v, PLACED)
    if l then l.told = true end
  end
  --- Before the game's own update: what the player or another mod told somebody who isn't his own master.
  function Links.hear()
    for _, v in ipairs(player.deployedTroops) do
      local l = v.creatureLinks and v.dead == 0 and holder_of(v, PLACED)
      if l then
        local h, order = find(l.id), QM.AI.orders[v] and QM.AI.order(v)
        if l.type == "ride" and not (order and order.move) then
          -- Only a click or Creatures.order steers a mount by a target. The game writes some of its own, and so does a hold or
          -- a pose of QuarterMaster's, whose last one is still there in the frame after its end.
          local fixed = order and (order.hold or order.state ~= nil) or nil
          if fixed or not l.told and (l.fixed or v.playerControlled ~= 1) then
            l.told = nil
            if live(v) then Field.goal(v, v.x, v.y) else stays(v, l) end
          end
          l.fixed = fixed
        end
        local x, y = v.targetx, v.targety
        if order and order.move then
          x, y = order.move.x, order.move.y
          QM.AI.clear(v)
        elseif live(v) then
          x, y = v.creature.order and l.type == "ride" and v.creature.order.x or nil, v.creature.order and v.creature.order.y
          if x then v.creature.order = nil end
        elseif not l.targetx or x == l.targetx and y == l.targety then x = nil end
        if x and l.type == "ride" then
          if h and (seat_of(h, l) or {}).steered == "rider" then C.order(h, x, y) end
          if not live(v) then stays(v, l) end
        elseif x and not live(v) then l.order = { targetx = x, targety = y } stays(v, l) end
        -- A creature takes it up with its next thought.
        local goal = live(v) and v.creature.goal
        if x or not live(v) or goal and v.targetx == goal.targetx and v.targety == goal.targety then l.told = nil end
      end
    end
  end

  local all = {}
  --- After everybody has moved.
  function Links.step(dt)
    local n = 0
    for _, v in ipairs(player.deployedTroops) do
      if v.creatureLinks then n = n + 1 all[n] = v end
      if v.creatureFlight then soar(v, dt) end
    end
    for _, v in ipairs(player.deployedVehicles) do if v.creatureLinks then n = n + 1 all[n] = v end end
    for i = #all, n + 1, -1 do all[i] = nil end
    for i = 1, n do
      local v = all[i]
      if live(v) and not Field.body(v).holding then show_grips(v) end
      for k = #(v.creatureLinks or {}), 1, -1 do
        local l = (v.creatureLinks or {})[k]
        local o = l and find(l.id)
        if l and not (o and record(o, v.id, l.type, l.role == "held" and "holder" or "held")) then drop(v, l.id, l.type, l.role) if l.role == "held" then release(v, l, "gone") end
        elseif l and l.role == "holder" and o.dead ~= 0 then
          local own = record(o, v.id, l.type, "held")
          undo(v, o, l.type, "dead")
          if l.type == "ride" then riderless(v, own) end
        elseif l and l.role == "held" and v.dead == 0 then last(o, v, l, dt) end
      end
    end
    for i = 1, n do if all[i].creatureLinks and not holder_of(all[i], PLACED) then place_all(all[i], dt) end end
    -- Things that fly.
    for _, s in ipairs(player.deployedTroops) do
      local list = s.creatureThrown
      for i = list and #list or 0, 1, -1 do
        if fly(s, list[i], dt) then land({}, table.remove(list, i)) end
      end
      if list and #list == 0 then s.creatureThrown = nil end
    end
  end

  --- What the picture is told of it.
  function Links.fill(s, c, want)
    want.gripped = c.zone == "held" and not c.rides
    if not s.creatureLinks then return end
    local l, h = holder_of(s, PLACED)
    if l and h and live(h) and Links.high(h) then want.above = true end
    if want.act then return end
    local _, own = in_grip(s)
    if own and own.type then want.act, want.act_with, want.act_in, want.act_phase, want.act_part = own.type == "pin" and "pin" or "carry", nil, -9, 5, 0.99 end
  end

  -- Moves ---------------------------------------------------------------------------------------------------------------------

  -- Whether it can take that one in its grip.
  local function fits(s, v, k)
    return soldier(v) and v.dead == 0 and v.health > 0 and v.onFire ~= 1 and Field.hostile(s, v) and not holder_of(v, GRIPS) and not v.creatureFlight
      and rank(v) <= (k.lifts and RANK[k.lifts] or rank(s)) and not (live(v) and Field.kind(v).body.rooted) and Moves.reachable(s, v)
  end
  -- What it holds with: its plan's own word for it, or the nearest thing it has.
  local function hand(K)
    for _, name in ipairs({ "grip", "hand", "claw", "blade" }) do if K.sockets[name] or K.sockets[name .. "L"] then return name end end
    return "mouth"
  end
  -- The free place in its grip: one or two sockets, or nil.
  local function grip(s, k, m)
    local used, n = {}, 0
    for _, l in ipairs(s.creatureLinks or {}) do
      local v = l.role == "holder" and (l.type == "held" or l.type == "pin") and find(l.id)
      local own = v and record(v, s.id, l.type, "held")
      if own then n = n + 1 used[own.socket or ""] = true end
    end
    if n >= (k.grips or 1) then return nil end
    local with = k.with or m.with
    if with then return with end
    -- Both claws, or one after the other when it can hold more than one.
    local K = Field.body(s).rig.kind
    local name = hand(K)
    local left, right = name .. "L", name .. "R"
    if not (K.sockets[left] and K.sockets[right]) then return name end
    if (k.grips or 1) == 1 then return left, right end
    return used[left] and right or left
  end
  local function seize(s, v, k, m, type, more)
    local a, b = grip(s, k, m)
    if not a then return false end
    local l = { socket = a, socket2 = b, hold = k.hold, lets_go = k.lets_go, spares = k.spares_last, move = m.id }
    if type == "pin" then l.socket, l.socket2 = nil, nil
    else
      -- Before it he lies across, under it along.
      local x, y = socket(s, a)
      l.across = (x - s.x) * cos(looks(s)) + (y - s.y) * sin(looks(s)) > 0.6 * Field.kind(s).body.r
    end
    for key, value in pairs(more or {}) do l[key] = value end
    return C.link(s, v, type, l)
  end
  -- One of a swarm: it is gone at once, its share of the health with it.
  local function one_of_many(s, v, m)
    local pack = live(v) and Field.kind(v).bodies
    if not pack then return nil end
    local share = v.maxHealth / (pack.count + (pack.kind == "self" and 0 or 1))
    return QM.Damage.deal(v, share, { kind = "melee", by = s, weapon = s.creature.kind .. "/" .. m.id })
  end
  -- Whom it can reach: the one it is meant for, else the nearest.
  local function within(s, m, k, right)
    local function good(v) return Moves.gap(s, v) <= k.reach + 0.5 and (not k.arc or Moves.in_arc(s, v, k.arc)) and right(v) end
    local foe = Moves.foe(s, m)
    if foe and good(foe) then return foe end
    local list, n = Moves.gather(s, s.x, s.y, Field.kind(s).body.r + k.reach)
    local best, least
    for i = 1, n do
      local d = Moves.gap(s, list[i])
      if (not best or d < least) and good(list[i]) then best, least = list[i], d end
    end
    return best
  end

  C.register_move("seize", { blow = true,
    start = function(s, m, k) return grip(s, k, m) ~= nil end,
    contact = function(s, m, k)
      local v = within(s, m, k, function(v) return fits(s, v, k) end)
      if not v then return {} end
      m.hit = true
      if random(100) > k.hit then return {} end
      if one_of_many(s, v, m) then return { v } end
      if Moves.hit(s, v, k, m) and v.dead == 0 and v.health > 0 then seize(s, v, k, m, k.link) end
      return { v }
    end })

  local function wet(s) return inWater2(s.x, s.y) end
  -- Where it drags him to.
  local TO = {
    away = function(s, k)
      local x, y, n = 0, 0, 0
      C.near(s.x, s.y, 900, nil, function(v)
        if Field.hostile(s, v) and v.health > 10 and not Links.carried(v) then x, y, n = x + v.x, y + v.y, n + 1 end
      end)
      local a = n > 0 and atan2(s.y - y / n, s.x - x / n) or s.faction == "axis" and 0 or pi
      return s.x + cos(a) * k.far, s.y + sin(a) * k.far
    end,
    post = function(s, k)
      local c = s.creature
      local at = c.post and c.post.id and find(c.post.id) or c.post and c.post.x and c.post or c.home or s
      return at.x, at.y
    end,
  }
  function TO.nest(s, k)
    local best, least
    for _, v in ipairs(player.deployedTroops) do
      if live(v) and v ~= s and not Field.hostile(s, v) and Field.kind(v).body.rooted then
        local d = far(s.x, s.y, v.x, v.y)
        if not best or d < least then best, least = v, d end
      end
    end
    if best then return best.x, best.y end
    return TO.post(s, k)
  end
  C.register_move("drag", { open = true, turns = false, phases = { warn = 0, recover = 0 },
    verb = function(_, _, k) return k.to == "down" and "sink" or "carry" end,
    from = function(c) return c.zone == "ground" or c.zone == "low" or c.zone == "air" end,
    start = function(s, m, k)
      local c, kind = s.creature, Field.kind(s)
      local v, l = in_grip(s)
      if not v or l.type ~= "held" or kind.body.rooted then return false end
      if k.to == "up" then return kind.body.flies == "moves" or kind.body.flies == "always" end
      if k.to == "down" then return kind.moves.burrow ~= nil or kind.body.water == "swim" and wet(s) end
      if k.to == "off" then
        m.x, m.y = s.x, s.y < QM.Camera.height() / 2 and -500 or QM.Camera.height() + 500
        return
      end
      m.walks = true
      local x, y = TO[k.to](s, k)
      m.order = { x = max(20, x), y = max(20, min(QM.Camera.height() - 20, y)) }
      c.order = { x = m.order.x, y = m.order.y, by = "drag" }
      Field.body(s).nearest = nil
    end,
    step = function(s, m, dt, k)
      if m.phase ~= "act" then return end
      local c, body = s.creature, Field.kind(s).body
      local v, l = in_grip(s)
      if not v then return "broken" end
      if k.to == "up" then
        Body.put(s, min(90, c.z + 70 * dt))
        return c.z >= 90 and "next" or nil
      elseif k.to == "down" then
        m.under = (m.under or 0) + dt
        Body.put(s, max(-20, -20 * m.under / 0.8), c.z < DEEP and "below" or nil)
        if m.under >= 3 then
          m.gone = true
          Field.after_frame(function() if record(v, s.id, "held", "held") then devour(s, v, l, "dragged under") end end)
          return "next"
        end
        -- As long as that takes, whatever `act` says.
        m.t = max(m.t, 0.1)
      elseif k.to == "off" then
        Moves.walk(s, m.x, m.y, s.speed * Body.pace(s), dt)
        local out = body.r + 40
        if s.y < -out or s.y > QM.Camera.height() + out then
          Field.after_frame(function()
            if not live(s) then return end
            C.emit("left", s)
            Field.off(s)
          end)
        end
        m.t = max(m.t, 0.1)
      else
        if body.flies == "moves" and c.z < body.height then Body.put(s, min(body.height, c.z + 90 * dt)) end
        if not c.order then return far(s.x, s.y, m.order.x, m.order.y) < max(40, 2 * body.r) and "next" or "broken" end
        if c.order.by ~= "drag" then return "broken" end
      end
    end,
    finish = function(s, _, how, k)
      local c = s.creature
      if c.order and c.order.by == "drag" then c.order = nil Field.goal(s, s.x, s.y) end
      local v, l = in_grip(s)
      if how == "done" and v and k.to == "up" then undo(s, v, l.type, "dropped") end
      if k.to == "down" and how ~= "dead" and c.z < 0 and how ~= "done" then Body.put(s, 0) end
    end })

  -- A picture of the kind's own to throw.
  local picture = C.host.picture
  C.register_move("throw", { release = false, verb = "throw", shape = "spot",
    start = function(s, m, k)
      local c = s.creature
      if k.rounds and (c.thrown or 0) >= k.rounds then return false end
      if k.what ~= "held" then return end
      local v, l = in_grip(s)
      if not v or l.type ~= "held" then return false end
      if m.foe and m.foe ~= v.id then return end
      -- Not at himself: at the next one, or just away.
      local foe, least
      C.near(s.x, s.y, k.far, nil, function(o)
        local d = far(s.x, s.y, o.x, o.y)
        if o ~= v and o.health > 10 and Field.hostile(s, o) and not Links.carried(o) and d > 40 and (not foe or d < least) then foe, least = o, d end
      end)
      m.foe = foe and foe.id
      if foe then m.x, m.y = foe.x, foe.y
      elseif far(m.x, m.y, s.x, s.y) < 60 then m.x, m.y = s.x + cos(c.h) * k.far, s.y + sin(c.h) * k.far end
    end,
    contact = function(s, m, k)
      local c, kind = s.creature, Field.kind(s)
      Moves.aim(s, m, 0.3, k.far)
      local x, y, _, z = socket(s, m.with or hand(Field.body(s).rig.kind))
      if k.what == "held" then
        local v, l = in_grip(s)
        if not v then return false end
        x, y, z = v.x, v.y, l.z
        undo(s, v, l.type, "thrown")
        v.creatureFall = nil
        v.creatureFlight = flight(x, y, z, m.targetx, m.targety, k, s, m.id)
        return { v }
      end
      c.thrown = (c.thrown or 0) + 1
      if k.what:find("%.png$") then
        s.creatureThrown = s.creatureThrown or {}
        local f = flight(x, y, z, m.targetx, m.targety, k, s, m.id)
        f.what = k.what
        table.insert(s.creatureThrown, f)
        return
      end
      local id = C.renamed(C.Keys.creature(kind, k.what))
      local one = id and C.spawn(id, x, y, { side = s.faction == "allied" and "allied" or "axis", pack = c.pack })
      if not (one and live(one)) then return end
      one.faction, one.flagged, one.creature.foe = s.faction, s.flagged, c.foe
      one.creatureFlight = flight(x, y, z, m.targetx, m.targety, k, s, m.id)
      -- It is meant to land on its feet.
      one.creatureFlight.damage, one.creatureFlight.down = 0, 0.2
      return { one }
    end })

  local function engulfs(s)
    -- One that has a pose for it doesn't chew.
    return C.Rig.sets(s.creature.kind).engulf == "engulf" and "engulf" or "eat"
  end
  local function morsel(s, v, k)
    if not (soldier(v) and v.dead == 0 and v.health > 0 and Field.hostile(s, v)) or v.health > k.most or v.onFire == 1 then return false end
    if live(v) and Field.kind(v).bodies then return true end
    local l, h = holder_of(v, GRIPS)
    if l then return h == s and l.type ~= "inside" and rank(v) < rank(s) end
    return v.health <= 10 and rank(v) <= rank(s) and Moves.reachable(s, v)
  end
  C.register_move("swallow", { blow = true, verb = function(s) return engulfs(s) end,
    start = function(s, m, k)
      local n = 0
      for _, l in ipairs(s.creatureLinks or {}) do if l.type == "inside" and l.role == "holder" then n = n + 1 end end
      if n >= k.room then return false end
      local v = in_grip(s)
      if not (v and morsel(s, v, k)) then v = within(s, m, k, function(o) return morsel(s, o, k) end) end
      if not v then return false end
      m.foe = v.id
      if not Links.grips(s, v) then m.x, m.y = v.x, v.y end
    end,
    contact = function(s, m, k)
      local v = Moves.foe(s, m)
      if not v or not morsel(s, v, k) then return {} end
      local eaten = one_of_many(s, v, m)
      if eaten then s.health = min(s.maxHealth, s.health + eaten) return { v } end
      if holder_of(v, GRIPS) then undo(s, v, record(v, s.id, "held", "held") and "held" or "pin", "swallowed") v.creatureFall = nil end
      C.link(s, v, "inside", { digest = k.digest, feeds = k.feeds, shows = k.shows, spares = k.spares_last, move = m.id })
      return { v }
    end })

  C.register_move("tongue", { blow = true, verb = "snatch", shape = "line",
    phases = { act = function(s, m, k) return max(0.05, Moves.aim(s, m, 0.1, k.far) / k.quick) end },
    start = function(s, m, k) return grip(s, k, m) ~= nil end,
    contact = function(s, m, k)
      -- The first on the line.
      local a = atan2(m.targety - s.y, m.targetx - s.x)
      local list, n = Moves.gather(s, s.x, s.y, k.far + Field.kind(s).body.r)
      local v, least
      for i = 1, n do
        local o = list[i]
        local dx, dy = o.x - s.x, o.y - s.y
        local ahead, aside = dx * cos(a) + dy * sin(a), abs(dy * cos(a) - dx * sin(a))
        if ahead > 0 and aside <= 10 + (live(o) and Field.kind(o).body.r or 0) and (not v or ahead < least) and fits(s, o, k) then v, least = o, ahead end
      end
      if not v then return {} end
      if one_of_many(s, v, m) then return { v } end
      if Moves.hit(s, v, k, m) and v.dead == 0 and v.health > 0 then
        local rope = k.rope or not k.with and { width = 3, color = "a0506a" } or nil
        seize(s, v, k, m, "held", { pull = k.with and k.pull / 3 or k.pull, from = { x = v.x, y = v.y }, rope = rope, socket = k.with or "mouth", socket2 = false })
      end
      return { v }
    end })

  local pounce = {}
  for key, v in pairs(Moves.library.leap) do pounce[key] = v end
  function pounce.contact(s, m, k)
    local hits = Moves.library.leap.contact(s, m, k)
    for _, v in ipairs(hits) do
      if soldier(v) and v.dead == 0 and v.health > 0 then
        if k.link == "cling" and not holder_of(v, GRIPS) and not (live(v) and Field.kind(v).bodies) then
          if C.link(v, s, "cling", { damage = k.clings, spares = k.spares_last }) then break end
        elseif k.link ~= "cling" and fits(s, v, k) and not (live(v) and Field.kind(v).bodies) and seize(s, v, k, m, k.link) then break end
      end
    end
    return hits
  end
  C.register_move("pounce", pounce)

  -- In the saddle ------------------------------------------------------------------------------------------------------------------

  local function near_own(s, reach, right)
    local best, least
    C.near(s.x, s.y, reach + 250, nil, function(v)
      if v ~= s and v.health > 10 and not Field.hostile(s, v) and not holder_of(v, PLACED) and right(v) then
        local d = Moves.gap(s, v)
        if d <= reach and (not best or d < least) then best, least = v, d end
      end
    end)
    return best
  end
  -- One with a seat takes up whoever stands beside it, one without climbs up itself.
  C.register_move("mount", { turns = false, verb = "leap",
    from = function(c) return c.zone == "ground" or c.zone == "low" end,
    start = function(s, m, k)
      local v
      if free_seat(s) then v = near_own(s, k.within, function(o) return not live(o) or rank(o) < rank(s) end)
      else v = near_own(s, k.within, function(o) return live(o) and free_seat(o) and rank(o) > rank(s) end) m.up = true end
      if not v then return false end
      m.foe, m.x, m.y = v.id, v.x, v.y
    end,
    contact = function(s, m)
      local v = Moves.foe(s, m)
      if not v or Field.hostile(s, v) then return {} end
      if m.up then C.link(v, s, "ride") else C.link(s, v, "ride") end
      return { v }
    end })
  local function get_down(h, v)
    undo(h, v, "ride", "dismounted")
    local out = (live(h) and Field.kind(h).body.r or 30) + 12
    v.x, v.y = v.x - sin(heading(h)) * out, max(10, min(QM.Camera.height() - 10, v.y + cos(heading(h)) * out))
    if not live(v) then v.targetx, v.targety = v.x, v.y end
  end
  C.register_move("dismount", { turns = false, phases = { warn = 0 },
    from = function(c) return c.zone == "ground" or c.zone == "low" or c.rides end,
    start = function(s) return s.creatureLinks ~= nil and C.linked(s, "ride") ~= nil end,
    contact = function(s)
      local out = {}
      for _, v in ipairs({ C.linked(s, "ride") }) do
        if record(v, s.id, "ride", "held") then get_down(s, v) out[#out + 1] = v else get_down(v, s) end
      end
      return out
    end })

  --- Those who come with it, one for each seat that names somebody. opts.crew = false: nobody.
  function Links.crew(s, opts)
    local c, seats = s.creature, Field.kind(s).seats
    if opts.crew == false or not seats then return end
    Field.after_frame(function()
      if s.creature ~= c or not Field.live(s) then return end
      for i, seat in ipairs(seats) do
        if seat.rider then
          local v
          local side = s.faction == "allied" and "allied" or "axis"
          if seat.rider ~= "man" then
            local id = C.renamed(C.Keys.creature(Field.kind(s), seat.rider))
            v = id and C.spawn(id, s.x, s.y, { side = side, control = s.playerControlled == 1 })
          elseif side == "axis" then
            spawnAxisTroops(s.x, s.y, "")
            v = player.deployedTroops[#player.deployedTroops]
          else
            v = {}
            createAlliedSoldier(v)
            v.x, v.y, v.playerControlled, v.npc = s.x, s.y, s.playerControlled, 1 - s.playerControlled
            table.insert(player.deployedTroops, v)
          end
          if v then
            v.faction, v.flagged, v.creatureAsked = s.faction, s.flagged, true
            C.link(s, v, "ride", { seat = i })
          end
        end
      end
    end)
  end

  -- What is drawn of it ---------------------------------------------------------------------------------------------------------------

  -- How high a man is above the ground.
  local function up(v)
    if v.creatureFlight then return v.creatureFlight.z end
    if v.creatureFall then return max(0, v.creatureFall.left) * 100 / 0.6 end
    local l = holder_of(v, PLACED)
    return l and l.type == "held" and l.z or 0
  end
  --- The shadows of men who aren't on the ground.
  function Links.shadows()
    for _, v in ipairs(player.deployedTroops) do
      if v.dead == 0 and (v.creatureLinks or v.creatureFlight or v.creatureFall) and not live(v) then
        local z = up(v)
        if z > 8 and (v.faction == "allied" or v.flagged > 0) then
          lg.setColor(0, 0, 0, 0.3)
          lg.push()
          lg.translate(v.x + 1.5 + 0.42 * z, v.y + 1.5 + 0.42 * z)
          lg.rotate(v.rotation)
          lg.ellipse("fill", 0, 0, 8, 14)
          lg.pop()
        end
      end
    end
    lg.setColor(1, 1, 1, 1)
  end
  local function hex(c) return tonumber(c:sub(1, 2), 16) / 255, tonumber(c:sub(3, 4), 16) / 255, tonumber(c:sub(5, 6), 16) / 255 end
  local function rope(r, x1, y1, x2, y2)
    lg.setLineWidth((r.width or 3) + 2)
    lg.setColor(0, 0, 0, 0.6)
    lg.line(x1, y1, x2, y2)
    lg.setLineWidth(r.width or 3)
    lg.setColor(hex(r.color or "3a2c1c"))
    lg.line(x1, y1, x2, y2)
    lg.setLineWidth(1)
  end
  local function sky()
    for _, list in ipairs({ player.deployedTroops, player.deployedVehicles }) do
      for _, s in ipairs(list) do
        for _, l in ipairs(s.creatureLinks or {}) do
          local h = l.rope and l.role == "held" and find(l.id)
          if h and live(h) and (not l.pull or l.t < l.pull) then
            local x, y = h.x, h.y
            if l.pull then x, y = socket(h, "mouth") elseif l.type == "tow" then x, y = hitch(h, l) end
            rope(l.rope, x, y, s.x, s.y)
          end
        end
      end
    end
    for _, s in ipairs(player.deployedTroops) do
      local m = live(s) and s.creature.move
      if m and m.type == "tongue" and m.phase == "act" then
        local k = Moves.running(s.creature, m)
        if k and (k.rope or not k.with) then
          local x, y = socket(s, "mouth")
          local p = max(0, min(1, 1 - m.t / max(0.001, m.len)))
          rope(k.rope or { width = 3, color = "a0506a" }, x, y, x + (m.targetx - x) * p, y + (m.targety - y) * p)
        end
      elseif m and m.type == "throw" and (m.phase == "warn" or m.phase == "act") then
        local k = Moves.running(s.creature, m)
        local image = k and k.what:find("%.png$") and picture(Field.kind(s), k.what)
        if image then
          local x, y, a = socket(s, m.with or hand(Field.body(s).rig.kind))
          lg.setColor(1, 1, 1, 1)
          lg.draw(image, x, y, a, 0.5, 0.5, image:getWidth() / 2, image:getHeight() / 2)
        end
      end
      for _, f in ipairs(s.creatureThrown or {}) do
        local kind = s.creature and C.kinds[s.creature.kind]
        local image = kind and picture(kind, f.what)
        if image then
          local o = 1.5 + 0.42 * f.z
          lg.setColor(0, 0, 0, 0.3)
          lg.draw(image, f.x + o, f.y + o, f.turned, 0.5, 0.5, image:getWidth() / 2, image:getHeight() / 2)
          lg.setColor(1, 1, 1, 1)
          lg.draw(image, f.x, f.y, f.turned, 0.5, 0.5, image:getWidth() / 2, image:getHeight() / 2)
        end
      end
    end
    lg.setColor(1, 1, 1, 1)
  end
  -- Whoever sits on a vehicle is drawn after all of them.
  local one = {}
  local function vehicles(list, _, _, pass)
    pass(list)
    for _, v in ipairs(list) do
      for _, l in ipairs(v.creatureLinks or {}) do
        local s = l.role == "holder" and find(l.id)
        if s and live(s) then C.Hosts.draw_one(s)
        elseif s and s.dead == 0 then
          one[1] = s
          QM.Draw.run("soldiers", one)
        end
      end
    end
  end

  -- What the game asks ----------------------------------------------------------------------------------------------------------------------

  local function wound(v, amount, source)
    if source.sure or not v.creatureLinks and not source.link and source.kind ~= "fall" then return end
    local l, h = holder_of(v, GRIPS)
    if l and Links.hidden(v) then return 0 end
    local by = source.by
    if l and h and l.type == "held" and by ~= h and not source.lethal and (source.kind == "shot" or source.kind == "vehicle_gun" or source.kind == "melee") then
      -- Whoever shoots at him hits the one that holds him as well.
      amount = amount / 2
      QM.Damage.deal(h, amount, { kind = source.kind, by = by, weapon = source.weapon })
    end
    for _, o in ipairs(v.creatureLinks or {}) do
      local other = o.role == "held" and o.shares and find(o.id)
      if other and other.dead == 0 then QM.Damage.deal(other, amount * o.shares, { kind = source.kind, by = by, weapon = source.weapon }) end
    end
    -- What holds the player's last man doesn't kill him.
    if (source.link or source.kind == "fall" or l and l.spares and by == h) and last_one(v) and v.health - amount <= 10 then return max(0, v.health - 11) end
    return amount
  end

  -- game(who) as if some were far away: those nobody can see, and whoever he rides.
  local gone, back = {}, {}
  local function without(game, who, ...)
    local n = 0
    for i = 1, #all do
      local v = all[i]
      if v ~= who and soldier(v) and v.dead == 0 and Links.hidden(v) then n = n + 1 gone[n] = v end
    end
    local _, mount = nil, nil
    if type(who) == "table" and who.creatureLinks then _, mount = holder_of(who, PLACED) end
    if mount then n = n + 1 gone[n] = mount end
    if n == 0 then return game(who, ...) end
    for i = 1, n do back[i], gone[i].x = gone[i].x, 1e6 end
    local ok, out = pcall(game, who, ...)
    for i = 1, n do gone[i].x, gone[i], back[i] = back[i], nil, nil end
    if not ok then error(out, 0) end
    return out
  end

  function Links.install()
    Field, Body = C.Field, C.Body
    QM.Damage.on(function(v, amount, source)
      local ok, left = pcall(wound, v, amount, source)
      if ok then return left end
      C.host.failed("a wound of somebody who is held wasn't worked out, so it counts as it came", left)
    end, C.MOD .. ":links")
    local pace, sized = Body.pace, Body.sized
    function Body.pace(s) return pace(s) * (s.creatureLinks and Links.load(s) or 1) end
    -- A mount isn't clicked: its rider is.
    function Body.sized(s, c)
      sized(s, c)
      for _, l in ipairs(s.creatureLinks or {}) do
        local v = l.type == "ride" and l.role == "holder" and find(l.id)
        local own = v and record(v, s.id, "ride", "held")
        if own and (seat_of(s, own) or {}).steered == "rider" then QM.Bodies.set(s, { click = 0 }, C.MOD) end
      end
    end
    for _, name in ipairs({ "enemyCqc", "friendliesCloseToTarget", "checkObstruction" }) do
      local game = _G[name]
      _G[name] = function(who, ...)
        -- Whoever is about his mount's feet doesn't keep him from his rifle.
        if name == "enemyCqc" and who.creatureLinks and (holder_of(who, PLACED) or {}).type == "ride" then return 0 end
        return without(game, who, ...)
      end
    end
    for _, name in ipairs({ "los2", "los3" }) do
      local game = _G[name]
      _G[name] = function(from, to, ...)
        if from.creatureLinks and Links.hidden(from) or to.creatureLinks and Links.hidden(to) then return false end
        return game(from, to, ...)
      end
    end
    -- Whoever leaves the map takes along what it holds.
    C.on("left", function(s)
      for _, v in ipairs({ C.linked(s) }) do
        local l = soldier(v) and (record(v, s.id, "held", "held") or record(v, s.id, "inside", "held"))
        if l then taken(s, v, l) end
      end
    end, C.MOD .. ":links")
    QM.Draw.at("sky", sky, C.MOD .. ":links")
    QM.Draw.take("vehicles", vehicles, C.MOD .. ":links")
    -- In the file a man in its grip is only a man.
    local P = require("includes/particlePersistence")
    local snapshot = P.snapshot
    function P.snapshot(...)
      local copy, stats = snapshot(...)
      for _, v in ipairs(copy.deployedTroops or {}) do
        if (v.creatureLinks or v.creatureFlight) and not v.creature then
          local l = holder_of(v, PLACED)
          v.pinned, v.state, v.temporaryStop = 0, "idle", 0
          Links.steady(v)
          if l and l.bridge then v.bridgeSoldier = 0 end
        end
      end
      return copy, stats
    end
  end
end
