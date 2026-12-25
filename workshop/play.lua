-- Playing a set as the game does: the rules' side of the rig, told what the set is for.
local lg = require("screen")
local pi = math.pi

return function(A)
  local MOVES = { walk = 1, run = 1, crawl = 1, swim = 1, fly = 1, burn = 1 }
  local STANDS = { idle = 1, alert = 1, sleep = 1, hover = 1, cower = 1, stun = 1, held = 1, down = 1, stand = 1 }

  -- A blow or another action, which lies over the way it stands or walks.
  function A.over_set()
    local s = A.set
    return not (MOVES[s] or STANDS[s] or s == "hurt" or s:find("^dead"))
  end

  local function fresh()
    local p = A.playing
    p.rig, p.want, p.t, p.act_until = A.Rig.new(A.id, A.look), A.Rig.want(), 0, nil
    p.rig.light = 0
    p.want.x, p.want.y = p.x or 0, p.y or 0
  end

  -- again: go on where it was, with what was changed.
  function A.play(again)
    if A.playing and not again then A.playing = nil A.show() return end
    if not A.K then return end
    local old = A.playing
    A.playing = { x = old and old.x, y = old and old.y, id = old and old.id or 0, flash = 0 }
    fresh()
  end

  function A.play_on(real)
    local p, set = A.playing, A.set
    local dt = math.min(real, 0.1) * A.speed
    local want, K = p.want, A.K
    p.t = p.t + dt
    p.flash = math.max(0, p.flash - real)
    local speed = 0
    if MOVES[set] or A.over_set() and A.over == "walk" then speed = K.speed * (set == "run" and K.run_from * 1.3 or 1) end
    want.y = want.y + speed * dt
    p.x, p.y = want.x, want.y
    want.height = (set == "fly" or set == "hover") and 24 or 0
    want.ground = set == "swim" and "water" or "earth"
    want.mood = set == "sleep" and "asleep" or set == "cower" and "afraid" or set == "alert" and "alert" or "calm"
    want.stunned, want.gripped, want.burning = set == "stun", set == "held", set == "burn"
    if set == "crawl" then want.act, want.act_id = "down", 1
    elseif set == "down" or set == "stand" then
      if not p.act_until or p.t > p.act_until then p.id, p.act_until = p.id + 1, p.t + 2.5 end
      want.act, want.act_id, want.act_in = set, p.id, 0
    elseif set == "hurt" then
      if p.t > (p.act_until or 0) then p.act_until = p.t + 1.2 want.hurt_id, want.hurt_dx, want.hurt_dy = want.hurt_id + 1, 0, -1 end
    elseif set:find("^dead") then
      want.dead = set:match("^dead_(.+)") or true
      if p.done and p.t > p.done then p.done = nil fresh() return A.play_on(0) end
    elseif A.over_set() then
      if not p.act_until or p.t > p.act_until then
        local wind, strike, recover = A.Rig.natural(A.id, set)
        local own = K.sets[A.shown]
        local loops = own and (own.every or own.step)
        p.id, p.lands = p.id + 1, p.t + wind + strike
        p.act_ends = loops and p.t + math.max(1.2, own.n * (own.every or 0.1) * 3) or p.lands + recover
        p.act_until = p.act_ends + 0.5
      end
      want.act, want.act_id = p.t < p.act_ends and set or nil, p.id
      want.act_in, want.act_phase = p.lands - p.t, 0
    end
    A.Rig.step(p.rig, dt, want)
    if want.dead and not p.done and A.Rig.over(p.rig) and p.t > 0.2 then p.done = p.t + 1.2 end
    local n, list = A.Rig.events(p.rig)
    for i = 1, n do
      if list[i].what == "contact" then
        p.flash = 0.35
        local with = A.raw and A.raw.with or "front"
        p.hit_x, p.hit_y = A.Rig.socket(p.rig, with)
      end
    end
    local rig = p.rig
    p.frame = rig.over_set and rig.over_set.name == A.shown and rig.over_frame or rig.under and rig.under.name == A.shown and rig.under_frame or nil
  end

  -- Where and when the blow lands.
  function A.play_marks(View)
    local p = A.playing
    if p.flash <= 0 or not p.hit_x then return end
    local x, y = View.to_screen(p.hit_x - p.rig.x, p.hit_y - p.rig.y)
    lg.setLineWidth(3)
    lg.setColor(1, 0.35, 0.25, math.min(1, p.flash * 4))
    lg.circle("line", x, y, 12 + (0.35 - p.flash) * 60)
    lg.setLineWidth(1)
    require("ui").text("HIT", x - 30, y - 34, 60, { 1, 0.9, 0.8 }, "center")
  end

  -- Names of skins: those the creature lists and the sheets painted for one.
  function A.skins()
    local found, out = {}, {}
    local function add(name) if not found[name] then found[name] = true out[#out + 1] = name end end
    if not A.K then return out end
    for name in pairs(type(A.K.look.skins) == "table" and A.K.look.skins or {}) do add(tostring(name)) end
    for _, s in ipairs(A.doc.sheets) do for name in s.files:gmatch("parts@([^|]+)%.png") do add(name) end end
    table.sort(out)
    return out
  end
end
