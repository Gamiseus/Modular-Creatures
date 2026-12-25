-- The keys of a creature's rules: default, least, most, what it is. A default can be worked out from the kind, and
-- where there is none the key may stay empty. Values that aren't numbers have in place of the least: "flag", a list
-- of the words there are, or a function(value, kind) that gives the value back in order, or nil and what it should be.
-- The workshop checks creatures with this file without the game, so it uses nothing but C.host.warn and C.Rig.nearest.
return function(C)
  local Keys = {}
  C.Keys = Keys

  --- What is wrong with a creature. section and key: where it is written, "body" and "speed", when that is known. The
  --- game and the workshop put functions of their own here that name the file as well.
  function Keys.say(kind, text) C.host.warn(kind.id .. ": " .. text) end

  -- A value as somebody would write it.
  local function shown(v, deep)
    if type(v) == "string" then return '"' .. v .. '"' end
    if type(v) == "function" then return "a function" end
    if v ~= v then return "0/0" elseif v == math.huge then return "1/0" elseif v == -math.huge then return "-1/0" end
    if type(v) == "number" and v % 1 ~= 0 then return ("%.4g"):format(v) end
    if type(v) ~= "table" then return tostring(v) end
    if deep then return "{ ... }" end
    local out, n = {}, #v
    for i = 1, math.min(n, 4) do out[i] = shown(v[i], true) end
    local names = {}
    for k in pairs(v) do if type(k) == "string" then names[#names + 1] = k end end
    table.sort(names)
    for i = 1, math.min(#names, 4) do out[#out + 1] = names[i] .. " = " .. shown(v[names[i]], true) end
    if n > 4 or #names > 4 then out[#out + 1] = "..." end
    return #out > 0 and "{ " .. table.concat(out, ", ") .. " }" or "{}"
  end
  function Keys.shown(v) return shown(v) end
  -- 0/0 is in no limits.
  local function within_limits(v, least, most) return type(v) == "number" and v >= least and v <= most end
  -- The words of a list, "a", "b" or "c".
  local function either(words)
    local out = {}
    for i, word in ipairs(words) do out[i] = '"' .. word .. '"' end
    local last = table.remove(out)
    return #out > 0 and table.concat(out, ", ") .. " or " .. last or last
  end
  local function instead(v)
    if v == nil then return "; it is left out" end
    return type(v) == "table" and next(v) == nil and "; it gets the usual" or "; it gets " .. shown(v)
  end

  -- Names every key of t that `keys` doesn't have and takes it out; how many there were. at: where t stands, "leap.use";
  -- section and name: what of the creature it belongs to, "moves" and "leap".
  local function strangers(t, keys, at, kind, section, name)
    local n = 0
    for key in pairs(t) do
      if not keys[key] and key ~= "type" and key ~= "id" then
        local place = keys.use and Keys.use[key] and "use" or keys.gives and Keys.gives[key] and "gives"
        Keys.say(kind, ('"%s.%s" is not a setting.%s'):format(at, tostring(key), place and (" It belongs in %s."):format(place) or C.Rig.nearest(tostring(key), keys)), section, name)
        t[key], n = nil, n + 1
      end
    end
    return n
  end
  local settle               -- below
  -- How a value is typed in, by the function that checks it: "number", "range" (one or two numbers), "colour", "name", "names",
  -- "code" (in rules.lua only), or for tables { keys, one: a number stands for all of them, first: what it begins with, since the others
  -- mean nothing without it, ids: names of creatures too, list } or { words }.
  -- For whoever makes fields of them; what isn't here is typed as it stands in the file.
  local how = {}
  function Keys.how(check) return how[check] end

  local SIDES = { front = { 0, 0, 95, "Percent taken off a wound from the front" }, flank = { 0, 0, 95, "Percent taken off a wound from the side" }, rear = { 0, 0, 95, "Percent taken off a wound from behind" } }
  local function armour(v, kind, at)
    if within_limits(v, 0, 95) then return { front = v, flank = v, rear = v } end
    if type(v) ~= "table" or #v > 0 then return nil, "0 to 95, or { front = 40, flank = 20, rear = 0 }" end
    settle(v, SIDES, at.at, kind, false, at.section, at.name)
    for side in pairs(SIDES) do v[side] = v[side] or 0 end
    return v
  end
  how[armour] = { keys = SIDES, one = true }
  -- A table of numbers from 0 to most, with those of `known` it lacks. more: what else it can hold.
  local function numbers(known, most, shape, more)
    local keys = { side = more }
    for k, d in pairs(known) do keys[k] = { d, 0, most } end
    local function check(v, kind, at)
      if type(v) ~= "table" then return nil, shape end
      settle(v, keys, at.at, kind, false, at.section, at.name)
      for k, d in pairs(known) do if v[k] == nil then v[k] = d end end
      return v
    end
    how[check] = { keys = keys }
    return check
  end
  local BY_SIDE = { axis = { nil, 0, 100, "Times a wound the Axis gives it" }, allied = { nil, 0, 100, "Times a wound the Allies give it" } }
  local function by_side(v, kind, at)
    if type(v) ~= "table" then return nil, "{ axis = 1, allied = 1 }" end
    return (settle(v, BY_SIDE, at.at, kind, true, at.section, at.name))
  end
  how[by_side] = { keys = BY_SIDE }
  local HURT = numbers({ shot = 1, blast = 1, fire = 1, gas = 1, melee = 1, mine = 1, wire = 1 }, 10, "{ shot = 1, fire = 0.5, ... }, each 0 to 10",
    { nil, by_side, nil, "Times a wound from that side" })
  local function hurt(v, kind, at)
    local ok, shape = HURT(v, kind, at)
    if ok then ok.side = ok.side or {} end
    return ok, shape
  end
  how[hurt] = how[HURT]
  local function parts(v, kind, at)
    if type(v) ~= "table" or #v > 12 or #v == 0 and next(v) ~= nil then return nil, "a list of up to 12, each { id = \"tail\", health = 80, share = 20 }" end
    for i = #v, 1, -1 do
      local p, where = v[i], at.at .. " " .. i
      if type(p) ~= "table" or type(p.id) ~= "string" then
        Keys.say(kind, ('"%s" needs a name and its health, { id = "tail", health = 80 }, not %s; it is left out.'):format(where, shown(p)), at.section, at.name)
        table.remove(v, i)
      else
        local _, slips = settle(p, Keys.part, where, kind, false, at.section, at.name)
        if p.health == nil then
          p.health = Keys.part.health[1]
          -- Else its misspelt name was just said.
          if slips == 0 then Keys.say(kind, ('"%s" doesn\'t say its health, health = 80; it gets %d.'):format(where, p.health), at.section, at.name) end
        end
        p.at, p.share = p.at or { p.id }, p.share or Keys.part.share[1]
      end
    end
    return v
  end
  local SHIELD = { { nil, 0.01, 100000, "Health the shield has" }, regrow = { 0, 0, 100000, "Seconds without a wound until it is whole again" } }
  local function shield(v, kind, at)
    if type(v) ~= "table" or not within_limits(v[1], 0.01, 100000) then return nil, "{ 40, regrow = 5 }, each up to 100000" end
    settle(v, SHIELD, at.at, kind, false, at.section, at.name)
    v.regrow = v.regrow or 0
    return v
  end
  how[shield] = { keys = SHIELD, first = { 40 } }
  -- A number, or the least and the most.
  local function many(v)
    if within_limits(v, 0, 100000) then return v end
    if type(v) == "table" and within_limits(v[1], 0, 100000) and within_limits(v[2], v[1], 100000) then return v end
    return nil, "a number, or { least, most }, from 0 to 100000"
  end
  how[many] = "range"
  local function tread(v, kind, at)
    if type(v) ~= "table" or not many(v.damage) then return nil, "{ damage = { 10, 30 }, vehicle = 0 }, each from 0 to 100000" end
    return (settle(v, Keys.tread, at.at, kind, true, at.section, at.name))
  end
  local function height(v, k)
    local low = k.body.flies == "low"
    if within_limits(v, low and 8 or 60, low and 40 or 400) then return v end
    return nil, low and "8 to 40 for one that hovers" or "60 to 400"
  end
  local function click(v)
    if v == 0 or within_limits(v, 10, 400) then return v end
    return nil, "0, or 10 to 400"
  end
  how[height], how[click] = "number", "number"
  local function blood(v)
    if v == "red" or v == "none" or type(v) == "string" and v:find("^%x%x%x%x%x%x$") then return v end
    return nil, "\"red\", \"none\" or a colour, \"7fae3c\""
  end
  how[blood] = "colour"
  local function plan(k) return type(k.plan) == "string" and k.plan:match("[^:]+$") end
  local function r(k) return within_limits(k.body.r, 3, 200) and k.body.r or k.facts.r end

  Keys.body = {
    health = { function(k) return math.max(20, math.min(300, math.floor(6 * r(k) + 20.5))) end, 11, 100000, "Health" },
    r = { function(k) return math.max(3, math.min(200, k.facts.r + (k.bodies and k.bodies.radius or 0))) end, 3, 200, "Radius in the rules, pixels" },
    length = { function(k) return k.facts.length or 0 end, 0, 800, "Length of a long body along its heading" },
    tall = { function(k) return k.facts.tall end, 2, 400, "Height; a man is 20" },
    weight = { function(k) return k.facts.weight end, 0.05, 1000, "How heavy it is; a man is 1. Steps, shaking and how fast it turns" },
    speed = { 85, 0, 600, "Pixels a second" },
    turn = { function(k) return 286 / k.facts.T ^ 2 end, 5, 720, "Degrees it turns in a second" },
    skill = { 40, 0, 100, "How well it aims" },
    morale = { 100, 0, 100, "Morale" },
    reach = { 12, 0, 200, "Pixels a blow reaches beyond its edge" },
    frail = { 150, 0, 100000, "Below this much maximum health an explosion under it tears it apart" },
    worth = { 200, 0, 100000, "Wounding it gives experience for no more health than this" },
    crosses = { false, "flag", nil, "In Classic it counts as a German who got through when it passes the left edge, and is sent to the far end" },
    fright_on_death = { 0, 0, 100, "Morale the death of an Allied creature takes from Allied soldiers within 350 pixels. The Axis has no morale" },
    chain = { false, "flag", nil, "A long body lies along the way its head went, not along its heading" },
    bulk = { nil, { "light", "man", "heavy", "huge" }, nil, "Unset: by r, light under 7, man to 15, heavy to 29" },
    run = { 1.5, 1, 4, "Times its speed when it runs" },
    quickens = { function(k) return 4 * (within_limits(k.body.speed, 0, 600) and k.body.speed or 85) end, 0, 100000, "Pixels a second it gains in a second" },
    guard = { 10, 0, 100, "How well it wards off a man's blade" },
    hit = { nil, 0.1, 5, "Times the chance to hit it. Unset: by r, a man 1, 40 pixels 2" },
    cover = { nil, 0, 2, "How much of the cover helps it. Unset: by r, a man 1, from 30 pixels none" },
    click = { nil, click, nil, "Side of the square it is clicked in. Unset: twice r" },
    ring = { nil, 0.5, 10, "Size of the circle under it when it is picked, times a man's. Unset: by r" },
    armour = { 0, armour, nil, "Percent taken off a wound, or by side: { front = 40, flank = 20, rear = 0 }" },
    parts = { nil, parts, nil, "Limbs and plates with health of their own" },
    shield = { nil, shield, nil, "{ 40, regrow = 5 }: takes wounds first and grows back after 5 quiet seconds" },
    heals = { function() return {} end, numbers({ rest = 0, medic = 0, between = 1 }, 100, "{ rest = 0, medic = 0, between = 1 }"), nil,
      "Percent a second after 10 quiet seconds; what a medic beside it gives a second; share of what is missing that comes back between missions" },
    hurt = { function() return {} end, hurt, nil, "Times a wound of each kind, and side = { axis = 4 }: times one from that side" },
    burns = { 8, 0, 600, "Seconds it burns at most; 0: never" },
    stun = { 1, 0, 10, "Times the seconds it is stunned" },
    flies = { function(k) return ({ floater = "low", flyer = "moves" })[plan(k)] end, { "low", "moves", "always" }, nil,
      "low: hovers over wire and mud. moves: takes off and lands. always: never lands" },
    height = { function(k) return k.body.flies == "low" and 14 or 90 end, height, nil, "How high it flies" },
    climbs = { false, "flag", nil, "One that hovers goes up to a foe in the air" },
    seen = { nil, { "spotted", "always" }, nil, "always: drawn though nobody spotted it" },
    water = { "wade", { "wade", "swim", "avoid" }, nil, "wade: walks through at half speed. swim: as fast as on land, and low in the water. avoid: goes round it and over bridges, and wades only where there is no other way" },
    digs = { nil, { "earth", "water" }, nil, "What it goes down through when it burrows. water: it splashes and leaves no earth, as through a hole in ice. Unset: water where there is some, else earth" },
    houses = { nil, { "enter", "avoid", "smash" }, nil, "Unset: enter under 16 pixels, else avoid" },
    trees = { nil, { "push" }, nil, "push: breaks the trees it walks through" },
    wire = { nil, { "hurts", "tears", "ignore" }, nil, "Unset: it tears wire down from 24 pixels on" },
    tread = { nil, tread, nil, "What a heavy one's steps do to enemies under it: { damage = { 10, 30 }, vehicle = 0 }" },
    solid = { true, "flag", nil, "Bodies and vehicles push it aside" },
    rooted = { function(k) return plan(k) == "rooted" end, "flag", nil, "Never moves" },
    ignored = { false, "flag", nil, "Nobody aims at it" },
    at_target = { nil, "flag", nil, "Anti-tank men fire at it. Unset: from 400 health and 24 pixels" },
    downed = { false, "flag", nil, "Lies wounded before it dies, and a medic can raise it" },
    mourned = { false, "flag", nil, "One of the player's is mourned like a man, with a letter and a place on the memorial" },
    loot = { false, "flag", nil, "Leaves a man's loot" },
    blood = { "red", blood, nil, "red, none or a colour" },
    prints = { nil, function(v) if type(v) == "string" and v:find("%.png$") then return v end return nil, "a picture in its folder, \"print.png\"" end, nil,
      "The picture its feet leave on the ground, painted at twice the size of the game" },
    meat = { nil, 0, 1000, "What eats it gains; a man is 1. Unset: a hundredth of its health" },
  }
  -- A temperament's number.
  local function of(key) return function(k) return Keys.temper[k.brain.preset][key] end end
  local KNOWN = { man = 1, creature = 1, vehicle = 0.5, downed = 0, fire = 0 }
  local function prey(v, kind, at)
    if type(v) == "function" then return v end
    if type(v) ~= "table" then return nil, "{ man = 1, creature = 1, [\"example_mod:hen\"] = 2 } or a function(soldier, other)" end
    local keys, wish = {}, { nil, 0, 100000 }
    for name in pairs(KNOWN) do keys[name] = wish end
    for name in pairs(v) do
      if type(name) ~= "string" then return nil, "man, creature, vehicle, downed, fire or a creature's id, each with a number" end
      if name:find(":", 1, true) then keys[name] = wish
      elseif not keys[name] then
        Keys.say(kind, ('"%s.%s" is neither man, creature, vehicle, downed or fire nor the whole id of a creature, ["%s:%s"] = 1.%s'):format(at.at, name, kind.pack, name, C.Rig.nearest(name, KNOWN)), at.section, at.name)
        v[name] = nil
      end
    end
    return (settle(v, keys, at.at, kind, true, at.section, at.name))
  end
  Keys.prey = KNOWN
  how[prey] = { ids = true, keys = { man = { 1, 0, 100000, "Soldiers" }, creature = { 1, 0, 100000, "Other creatures" }, vehicle = { 0.5, 0, 100000, "Vehicles" },
    downed = { 0, 0, 100000, "Men who lie wounded" }, fire = { 0, 0, 100000, "Burning ground" } } }
  local function words(v)
    if type(v) == "string" then v = { v } end
    for _, w in ipairs(type(v) == "table" and v or { 0 }) do if type(w) ~= "string" then return nil, "{ \"classic\", \"campaign\" }" end end
    return v
  end
  -- One number, or the least and the most, always as two.
  local function pair(v)
    if type(v) ~= "table" then v = { v } end
    if many(v[1]) and many({ v[1], v[2] or v[1] }) then return { v[1], v[2] or v[1] } end
    return nil, "a number, or { least, most }, from 0 to 100000"
  end
  how[pair], how[words] = "range", "names"
  local PLACES = { "front", "flank", "rear", "water", "house", "trees", "edge", "grave" }
  local function where(v)
    if type(v) == "function" then return v end
    for _, w in ipairs(PLACES) do if v == w then return v end end
    return nil, table.concat(PLACES, ", ") .. " or a function(kind, side) that gives x, y"
  end
  how[where] = { words = PLACES }

  Keys.brain = {
    aggression = { of("aggression"), 0, 1, "How far it goes for a foe: 1 to the end, 0 only for what comes into reach" },
    nerve = { of("nerve"), 0, 100, "100: bullets never stop it" },
    slowed = { 0, 0, 1, "How much of its speed being shot at takes" },
    flee_at = { of("flee_at"), 0, 1, "Share of its health from which on it runs from an enemy; 1: always" },
    alarm = { 400, 0, 5000, "How near an enemy has to be to make it run, pixels" },
    focus = { of("focus"), 0, 600, "Seconds it keeps to a foe" },
    pack = { of("pack"), 0, 1, "How close it keeps to its leader; 0: it follows nobody" },
    space = { of("space"), 0, 400, "Pixels between it and the next of its side. In a fight half of it, and fewer go at the same foe" },
    patience = { of("patience"), 0, 600, "Seconds it lies in wait for a foe to come nearer" },
    flank = { of("flank"), 0, 1, "How far it goes round to come from the side" },
    roam = { of("roam"), 0, 5000, "How far it wanders, pixels" },
    leash = { of("leash"), 0, 100000, "How far from its post it goes for a foe, pixels" },
    range = { of("range"), 0, 2000, "Pixels it keeps from its foe; 0: it goes as near as it can" },
    finishes = { of("finishes"), "flag", nil, "Strikes a man who is down until he is dead, while nobody standing is in its reach" },
    stroll = { 0.5, 0, 2, "Times its speed when it wanders" },
    sight = { 900, 0, 5000, "How far it sees, pixels; half as far at night" },
    hearing = { 500, 0, 5000, "How far it hears shots and explosions, pixels" },
    smell = { 0, 0, 5000, "How far it smells blood and bodies, pixels" },
    sees_hidden = { false, "flag", nil, "Sees those who hide" },
    prey = { function() return {} end, prey, nil, "How much it wants a man, a creature, a vehicle, a downed man, a fire or a creature by its id" },
    fears = { nil, prey, nil, "Whom it runs from, by the names of prey, and from how near in pixels. Or function(soldier, other)" },
    obey = { "yes", { "yes", "loose", "no" }, nil, "loose: goes where it is told, but not past prey. no: takes no orders" },
    leaderless = { nil, { "flee", "rage", "scatter" }, nil, "What its pack does without its leader. Unset: the next one leads" },
    rate = { 4, 1, 10, "Thoughts a second" },
  }
  Keys.spawn = {
    side = { nil, { "axis", "allied" }, nil, "Whose it is" },
    modes = { nil, words, nil, "The game's modes it comes in, { \"classic\", \"campaign\" }. Unset: all" },
    waves = { nil, pair, nil, "{ 5, 999 }: comes with these waves; in modes without waves once, with the mission" },
    count = { 1, pair, nil, "How many come at once, or { 2, 4 }" },
    chance = { 1, 0, 1, "How likely it comes, each time" },
    pack = { true, "flag", nil, "Those who come together are a pack" },
    where = { nil, where, nil, "Where it comes from. Unset: from where the wave comes" },
    arrive = { "walk", { "walk", "ground", "sky", "asleep" }, nil, "How it comes" },
    near = { 200, 0, 5000, "How near an enemy wakes it when it comes asleep, pixels" },
    goes = { nil, { "edge" }, nil, "edge: once it runs it leaves the map" },
  }
  -- What the temperaments are.
  Keys.temper = {
    --          how far, courage, runs from, keeps to a foe, to its leader, apart, waits, from the side, wanders, from its post, distance, no mercy
    hunter =   { aggression = 1,   nerve = 100, flee_at = 0,    focus = 4,  pack = 0.3, space = 10, patience = 0,  flank = 0.3, roam = 300, leash = 100000, range = 0, finishes = true },
    swarm =    { aggression = 1,   nerve = 100, flee_at = 0,    focus = 2,  pack = 0.8, space = 2,  patience = 0,  flank = 0.6, roam = 150, leash = 100000, range = 0, finishes = true },
    brute =    { aggression = 0.8, nerve = 100, flee_at = 0,    focus = 8,  pack = 0,   space = 20, patience = 0,  flank = 0,   roam = 200, leash = 100000, range = 0, finishes = true },
    stalker =  { aggression = 0.6, nerve = 60,  flee_at = 0.35, focus = 10, pack = 0,   space = 60, patience = 20, flank = 1,   roam = 500, leash = 900,    range = 0, finishes = true },
    shooter =  { aggression = 0.5, nerve = 80,  flee_at = 0.2,  focus = 5,  pack = 0.4, space = 30, patience = 0,  flank = 0,   roam = 100, leash = 400,    range = 350, finishes = false },
    grazer =   { aggression = 0,   nerve = 20,  flee_at = 1,    focus = 0,  pack = 0.7, space = 25, patience = 0,  flank = 0,   roam = 400, leash = 100000, range = 0, finishes = false },
    guardian = { aggression = 0.4, nerve = 100, flee_at = 0,    focus = 3,  pack = 0.5, space = 20, patience = 0,  flank = 0,   roam = 80,  leash = 250,    range = 0, finishes = false },
    nest =     { aggression = 0,   nerve = 100, flee_at = 0,    focus = 5,  pack = 0,   space = 0,  patience = 0,  flank = 0,   roam = 0,   leash = 0,      range = 0, finishes = false },
    -- No wishes at all, only orders.
    drone =    { aggression = 0,   nerve = 100, flee_at = 0,    focus = 0,  pack = 0,   space = 0,  patience = 0,  flank = 0,   roam = 0,   leash = 0,      range = 0, finishes = true },
  }

  -- What a creature holds in tables, each with one that is right.
  local TABLES = { body = "{ health = 200 }", brain = "{ \"hunter\", nerve = 50 }", spawn = "{ waves = { 5, 999 } }", weapons = "{ { gun = \"mg42\" } }",
    forms = "{ ball = { body = { armour = 80 } } }", sides = "{ axis = \"red\" }", rules = "{ class = \"my_class\" }" }
  local RULES = { class = true }
  local MOVES = "{ \"strike\", { \"leap\", far = 200 } }"

  --- Puts the short ways of writing in order: moves = { "strike", { "leap", every = 8 } } becomes a list of { id, type, ... }.
  --- What is no table where one belongs is named and left out.
  function Keys.moves(kind)
    for section, right in pairs(TABLES) do
      if kind[section] ~= nil and type(kind[section]) ~= "table" then
        Keys.say(kind, ('"%s" needs a table, %s, not %s.'):format(section, right, shown(kind[section])), section)
        kind[section] = nil
      end
    end
    if kind.rules then strangers(kind.rules, RULES, "rules", kind, "rules") end
    if kind.name ~= nil and type(kind.name) ~= "string" then
      Keys.say(kind, ('"name" needs a text in quotes, not %s.'):format(shown(kind.name)), "name")
      kind.name = nil
    end
    for name, form in pairs(kind.forms or {}) do
      if type(form) ~= "table" then
        Keys.say(kind, ('"forms.%s" needs a table.'):format(tostring(name)), "forms")
        kind.forms[name] = nil
      end
    end
    for i = #(kind.weapons or {}), 1, -1 do
      if type(kind.weapons[i]) ~= "table" then
        Keys.say(kind, ('weapon %d needs a table, { gun = "mg42" }, not %s; it is left out.'):format(i, shown(kind.weapons[i])), "weapons")
        table.remove(kind.weapons, i)
      end
    end
    if kind.moves ~= nil and (type(kind.moves) ~= "table" or #kind.moves == 0 and next(kind.moves) ~= nil) then
      Keys.say(kind, ('"moves" needs a list, %s, not %s; it gets { "strike" }.'):format(MOVES, shown(kind.moves)), "moves")
      kind.moves = nil
    end
    if kind.moves == nil then kind.moves = { "strike" } end
    for i = #kind.moves, 1, -1 do
      local m = kind.moves[i]
      if type(m) == "string" then m = { type = m } kind.moves[i] = m end
      if type(m) == "table" and m[1] then m.type, m[1] = m[1], nil end
      if type(m) ~= "table" or type(m.type) ~= "string" then
        Keys.say(kind, ('"moves": number %d has no name. A move is "strike" or { "strike", damage = 20 }.'):format(i), "moves")
        table.remove(kind.moves, i)
      else m.id = type(m.id) == "string" and m.id or m.type end
    end
    return kind
  end

  -- voice = { hurt = "dogBark", idle = { "horseSound", 0.6, pitch = { 0.4, 0.5 }, every = 10, chance = 0.3 }, strike = ... }
  -- by occasion or by a move's id: { sound, volume, pitch = { least, most }, every (seconds), chance (0 to 1) }.
  Keys.voices = {
    idle = { every = 8, chance = 0.5, "Now and then, while it has no foe; one voice for a whole pack" },
    alert = { "It finds a foe" },
    hurt = { every = 1, "A wound" },
    death = { "It dies" },
    step = { "Each step" },
    spotted = { every = 20, "The player's men see it; what they say" },
  }
  local VOICE = { true, true, sound = true, volume = true, pitch = true, every = true, chance = true }
  function Keys.voice(kind)
    if kind.voice == nil then return end
    local shape = "a sound's name, or { \"dogBark\", 0.8, pitch = { 0.9, 1.1 }, every = 6, chance = 0.5 }"
    if type(kind.voice) ~= "table" then
      Keys.say(kind, ('"voice" needs a table, { hurt = "dogBark" }, not %s; it is left out.'):format(shown(kind.voice)), "voice")
      kind.voice = nil
      return
    end
    for what, v in pairs(kind.voice) do
      local usual = Keys.voices[what] or {}
      if type(v) == "string" then v = { v } end
      local ok, was = type(v) == "table", v
      if ok then
        strangers(v, VOICE, "voice." .. tostring(what), kind, "voice", what)
        local pitch = v.pitch or 1
        if type(pitch) == "number" then pitch = { pitch, pitch } end
        v = { sound = v.sound or v[1], volume = v.volume or v[2] or 1, pitch = pitch, every = v.every or usual.every or 0, chance = v.chance or usual.chance or 1 }
        ok = type(v.sound) == "string" and type(pitch) == "table"
        for _, n in ipairs({ v.volume, v.every, v.chance, ok and pitch[1] or false, ok and pitch[2] or false }) do ok = ok and within_limits(n, 0, 36000) end
        ok = ok and pitch[1] > 0 and pitch[2] >= pitch[1]
      end
      if not ok then
        Keys.say(kind, ('"voice.%s" needs %s, not %s; it is left out.'):format(tostring(what), shape, shown(was)), "voice", what)
        v = nil
      end
      kind.voice[what] = v
    end
  end

  -- bodies = { kind = "self", count = 6, radius = 40 }: several bodies that share one health. With "self" count is all
  -- of them, with another creature's id so many go round the one.
  local BODIES = { kind = true, count = true, radius = true }
  function Keys.bodies(kind)
    local v = kind.bodies
    if v == nil then return end
    if type(v) == "table" then strangers(v, BODIES, "bodies", kind, "bodies") end
    local function number(key, usual, least, most)
      if v[key] == nil then v[key] = usual end
      return within_limits(v[key], least, most)
    end
    if type(v) ~= "table" or not number("count", 6, 1, 60) or not number("radius", 40, 5, 190) or type(v.kind or "") ~= "string" then
      Keys.say(kind, ('"bodies" needs { kind = "self", count = 6, radius = 40 }: kind "self" or a creature, count 1 to 60, radius 5 to 190; not %s. It is left out.'):format(shown(v)), "bodies")
      kind.bodies = nil
      return
    end
    v.kind, v.count = v.kind or "self", math.floor(v.count)
    if v.kind ~= "self" and not v.kind:find(":") then v.kind = kind.pack .. ":" .. v.kind end
  end

  local PARTS = { "body", "brain", "spawn" }
  local function default(d, kind)
    if type(d[1]) == "function" then return d[1](kind) end
    return d[1]
  end

  local function known_brain(kind)
    local name = kind.brain.preset
    if name ~= nil and not Keys.temper[name] then
      Keys.say(kind, ('there is no brain %s.%s It gets "hunter".'):format(shown(name), C.Rig.nearest(tostring(name), Keys.temper)), "brain", "preset")
      kind.brain.preset = nil
    end
    kind.brain.preset = kind.brain.preset or plan(kind) == "rooted" and "nest" or "hunter"
  end

  -- A number within its limits, or the nearest that is.
  local function within(kind, part, key, d, v)
    if v >= d[2] and v <= d[3] then return v end
    local to = v == v and math.max(d[2], math.min(d[3], v)) or d[2]
    Keys.say(kind, ('"%s.%s" goes from %s to %s, not %s; it gets %s.'):format(part, key, d[2], d[3], shown(v), shown(to)), part, key)
    return to
  end

  function Keys.fill(kind)
    kind.body, kind.brain, kind.spawn = kind.body or {}, kind.brain or {}, kind.spawn or {}
    kind.name = kind.name or kind.id
    known_brain(kind)
    Keys.bodies(kind)
    for _, part in ipairs(PARTS) do
      -- A default may ask for another key before its turn comes: that one is worked out then.
      setmetatable(kind[part], { __index = function(t, key)
        local d = (Keys[part] or {})[key]
        if d and d[1] ~= nil then
          local v = default(d, kind)
          rawset(t, key, v)
          return v
        end
      end })
      for key, d in pairs(Keys[part] or {}) do
        local v = rawget(kind[part], key)
        local wrong = v ~= nil and type(d[2]) == "number" and type(v) ~= "number"
        local usual = (wrong or v == nil) and default(d, kind) or nil
        if wrong then
          Keys.say(kind, ('"%s.%s" needs a number, not %s%s.'):format(part, key, shown(v), instead(usual)), part, key)
          v = nil
        end
        if v == nil then v = default(d, kind) end
        kind[part][key] = type(d[2]) == "number" and type(v) == "number" and within(kind, part, key, d, v) or v
      end
      setmetatable(kind[part], nil)
    end
    Keys.fill_seats(kind)
    Keys.fill_moves(kind)
  end

  -- true and the value, or false and what it should be. at: where it stands, for what lies in it.
  local function checked(d, v, kind, at)
    if d == "flag" then
      if type(v) == "boolean" then return true, v end
      return false, "true or false"
    end
    if type(d) == "function" then
      local ok, shape = d(v, kind, at)
      return ok ~= nil, ok == nil and shape or ok
    end
    for _, word in ipairs(d) do if v == word then return true, v end end
    return false, either(d)
  end

  function Keys.limit(kind)
    known_brain(kind)
    Keys.bodies(kind)
    Keys.voice(kind)
    for _, part in ipairs(PARTS) do
      for key, d in pairs(Keys[part] or {}) do
        local v = kind[part][key]
        if v == nil then v = default(d, kind) end
        if v == nil then -- empty on purpose
        elseif type(d[2]) ~= "number" then
          local at = { at = part .. "." .. key, section = part, name = key }
          local ok, now = checked(d[2], v, kind, at)
          if not ok then
            local usual = default(d, kind)
            Keys.say(kind, ('"%s.%s" needs %s, not %s%s.'):format(part, key, now, shown(v), instead(usual)), part, key)
            now = nil
            if usual ~= nil then ok, now = checked(d[2], usual, kind, at) end
          end
          kind[part][key] = now
        elseif type(v) ~= "number" then
          local usual = default(d, kind)
          Keys.say(kind, ('"%s.%s" needs a number, not %s%s.'):format(part, key, shown(v), instead(usual)), part, key)
          kind[part][key] = usual
        else kind[part][key] = within(kind, part, key, d, v)
        end
      end
    end
    Keys.limit_moves(kind)
    Keys.limit_seats(kind)
  end

  -- Moves -------------------------------------------------------------------------------------------------------

  local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
  end
  local function code(v) if type(v) == "function" then return v end return nil, "a function in rules.lua" end
  local function name(v) if type(v) == "string" and v ~= "" then return v end return nil, "a name in quotes" end
  local function colour(v) if type(v) == "string" and v:find("^%x%x%x%x%x%x$") then return v end return nil, "a colour, \"7fae3c\"" end
  local function span(v)
    if type(v) == "table" and within_limits(v[1], 0, 100000) and within_limits(v[2], v[1], 100000) then return v end
    return nil, "two numbers from 0 to 100000, { least, most }"
  end
  how[code], how[name], how[colour], how[span] = "code", "name", "colour", "range"
  -- Puts the values of t in order by `keys`, naming what is wrong. bare: what can't be used stays empty. The rest as for
  -- `strangers`, whose number comes second.
  function settle(t, keys, at, kind, bare, section, name)
    local slips = strangers(t, keys, at, kind, section, name)
    for key, d in pairs(keys) do
      local v = t[key]
      if v ~= nil then
        local ok, now, range
        if type(d[2]) == "number" then
          range = type(v) == "number"
          ok = within_limits(v, d[2], d[3])
          now = ok and v or range and d[2] .. " to " .. d[3] or "a number"
        else ok, now = checked(d[2], v, kind, { at = at .. "." .. key, section = section, name = name }) end
        if not ok then
          local usual
          if not bare then usual = default(d, kind) end
          Keys.say(kind, ('"%s.%s" %s %s, not %s%s.'):format(at, key, range and "goes from" or "needs", tostring(now), shown(v), instead(usual)), section, name)
          now = usual
        end
        t[key] = now
      end
    end
    return t, slips
  end
  local function table_of(keys, right)
    local function check(v, kind, at)
      if type(v) ~= "table" then return nil, "a table, " .. right end
      return settle(v, keys, at.at, kind, true, at.section, at.name)
    end
    how[check] = { keys = keys }
    return check
  end

  -- What a contact does to whom it hits; also on a gun and on what is left on the ground.
  Keys.gives = {
    root = { nil, 0, 600, "Seconds he can't walk" },
    slow = { nil, 0, 1, "Share of his speed that is gone" },
    seconds = { nil, 0, 600, "How long he is slow; unset: 4" },
    buff = { nil, name, nil, "A buff, by its name in [buffs] or the game's" },
    drops_gun = { nil, "flag", nil, "His gun is jammed for 4 seconds" },
  }
  Keys.leaves = {
    color = { nil, colour, nil, "Its colour on the ground" },
    radius = { nil, 5, 400, "Pixels; unset: 40" },
    seconds = { nil, 1, 600, "How long it lies there; unset: 20" },
    gives = { nil, table_of(Keys.gives, "{ slow = 0.5 }"), nil, "What enemies in it get" },
  }
  local CARRIED = {
    damage = { nil, many, nil, "Health it takes, or { least, most }" },
    vehicle = { nil, many, nil, "What a vehicle takes; unset: nothing" },
    push = { nil, many, nil, "Pixels it throws him back" },
    down = { nil, many, nil, "Seconds he lies on the ground" },
    bleed = { nil, many, nil, "Health a second he loses for 5 seconds" },
    burn = { nil, 0, 100, "Percent that he catches fire" },
    drain = { nil, 0, 10, "Share of the damage it heals itself with" },
    gives = { nil, table_of(Keys.gives, "{ slow = 0.3, seconds = 6 }"), nil, "{ root = 2, slow = 0.3, seconds = 6, buff = \"example_mod_poison\", drops_gun = true }" },
    leaves = { nil, table_of(Keys.leaves, "{ radius = 40, seconds = 20 }"), nil, "{ color = \"5a7a2c\", radius = 40, seconds = 20, gives = { slow = 0.5 } } on the ground" },
    friends = { nil, 0, 1, "Share of it all its own side gets; unset: none" },
  }
  Keys.tread = CARRIED
  how[tread] = { keys = CARRIED, first = { damage = { 10, 30 } } }
  -- One name or several, as a list.
  local function names(v)
    if type(v) == "string" then v = { v } end
    if type(v) ~= "table" or #v == 0 then return nil, "a name in quotes, or a list of them" end
    for _, w in ipairs(v) do if type(w) ~= "string" then return nil, "a name in quotes, or a list of them" end end
    return v
  end
  how[names] = "names"
  -- Of body.parts.
  Keys.part = {
    id = { nil, name, nil, "Its name" },
    at = { nil, names, nil, "The parts of the picture it stands for; unset: the one with its name" },
    health = { 50, 0.01, 100000, "Its own health" },
    share = { 20, 0, 100, "Percent of a wound it takes" },
    side = { nil, { "front", "flank", "rear" }, nil, "Only wounds from there meet it" },
    speed = { nil, 0, 10, "Times the creature's speed once it is lost" },
    moves = { nil, names, nil, "Moves that are lost with it" },
    regrow = { nil, 0, 36000, "Seconds until it is back" },
    vital = { nil, "flag", nil, "When all vital parts are lost, the creature dies" },
  }
  how[parts] = { list = Keys.part }
  Keys.button = {
    name = { nil, name, nil, "What it is called" },
    text = { nil, name, nil, "What it does" },
    icon = { nil, name, nil, "A picture of the game or of a mod, by its name. Unset: the creature itself, as it strikes" },
    cooldown = { nil, 0, 3600, "Seconds between two uses; unset: 20" },
    unlock = { nil, 1, 20, "The skill level it comes with; unset: 1, from the start" },
    aim = { nil, { "none", "foe", "spot" }, nil, "none: at once. foe: at the nearest. spot: where the player clicks" },
  }
  Keys.use = {
    range = { nil, span, nil, "How far its foe is from its edge, { least, most } in pixels" },
    foes = { nil, 1, 100, "So many enemies in that range" },
    every = { nil, 0, 36000, "Seconds since the last time" },
    chance = { nil, 0, 1, "How likely, at each thought" },
    hurt = { nil, "flag", nil, "It was wounded in the last 3 seconds" },
    health = { nil, span, nil, "Its share of health, { 0, 0.5 }" },
    pressed = { nil, 0, 1, "It is shot at that much" },
    burning = { nil, "flag", nil, "It burns, or doesn't" },
    night = { nil, "flag", nil, "It is night, or day" },
    held = { nil, "flag", nil, "Somebody holds it" },
    alone = { nil, 0, 5000, "No friend within so many pixels" },
    fed = { nil, 1, 1000, "So many meals" },
    dying = { nil, "flag", nil, "It dies of a wound: for burst, spawn and cloud, at once and without a warning" },
  }
  -- What any move can say.
  local ANY = {
    warn = { nil, 0, 60, "Seconds of warning; unset: as its set has them" },
    act = { nil, 0, 600, "Seconds from there to the contact; unset: as its set" },
    recover = { nil, 0, 60, "Seconds after the contact; unset: as its set" },
    verb = { nil, name, nil, "The set of poses it shows" },
    with = { nil, name, nil, "The limb that does it" },
    mark = { false, "flag", nil, "Its place is shown on the ground while it warns" },
    caption = { nil, name, nil, "What a player reads who has captions on, when it warns" },
    break_at = { 15, 1, 100, "Percent of its health one wound takes to break it off before the act" },
    use = { function() return {} end, table_of(Keys.use, "{ every = 8 }"), nil, "When it does it by itself, { range = { 80, 300 }, every = 8 }: all of it has to hold" },
    button = { nil, table_of(Keys.button, "{ name = \"Roar\" }"), nil, "A button for the player" },
    when = { nil, code, nil, "function(soldier, foe): false: not now" },
    on_warn = { nil, code, nil, "function(soldier)" },
    on_contact = { nil, code, nil, "function(soldier, victims, x, y)" },
    on_end = { nil, code, nil, "function(soldier, how): done, missed, broken or dead" },
  }
  for key, d in pairs(CARRIED) do ANY[key] = d end

  Keys.move = {}             -- by type: all it can say
  function Keys.add_move(type, own)
    local all = {}
    for key, d in pairs(ANY) do all[key] = d end
    for key, d in pairs(own or {}) do all[key] = d end
    Keys.move[type] = all
    return all
  end
  local function uses(t) return { function() return copy(t) end, ANY.use[2], nil, ANY.use[4] } end
  local function secs(v, line) return { v, 0, 600, line } end
  local function pixels(v, line) return { v, 0, 5000, line } end
  -- What a blow does and how soon the next one comes, unless the creature says so: by the body one sees, not by the room a
  -- swarm takes. A rat nips quickly and does little, a bull does much and is slow.
  local function damage(share)
    return function(k)
      local middle = math.min(90, k.facts.r ^ 2 / 8) * share
      return { math.max(1, math.floor(middle * 0.55 + 0.5)), math.max(2, math.floor(middle * 1.45 + 0.5)) }
    end
  end
  local function pace(k)
    local size = k.facts.r
    return size > 6 and math.floor(math.min(3, 0.7 + 0.06 * size, 0.4 + 0.25 * (size - 6)) * 10 + 0.5) / 10 or nil
  end
  local function blow(more)
    local t = {
      damage = { damage(1), many, nil, CARRIED.damage[4] },
      arc = { function(k) return (k.body.rooted or k.facing == "none") and 360 or 70 end, 1, 360, "Degrees in front of it that are in reach" },
      reach = { function(k) return k.body.reach end, 0, 400, "Pixels beyond its edge" },
      hit = { 85, 0, 100, "Percent that a blow lands" },
      victims = { 1, 1, 60, "How many at once" },
      parry = { function(k) return k.body.r < 7 end, "flag", nil, "A man can ward it off, by half his skill" },
      use = uses({}),
    }
    for key, d in pairs(more or {}) do t[key] = d end
    return t
  end
  local FASTER = "Times its speed"

  local one_by_one = { function(k) return { every = pace(k) } end, ANY.use[2], nil, ANY.use[4] }
  Keys.add_move("strike", blow({ use = one_by_one }))
  Keys.add_move("bite", blow({ verb = { "bite", name, nil, ANY.verb[4] }, use = one_by_one }))
  Keys.add_move("flurry", blow({
    damage = { damage(0.5), many, nil, CARRIED.damage[4] },
    blows = { 4, 1, 30, "How many blows" }, every = { 0.2, 0.05, 10, "Seconds between two" }, use = uses({ every = 5 }),
  }))
  Keys.add_move("sweep", blow({
    verb = { "sweep", name, nil, ANY.verb[4] }, arc = { 180, 1, 360, "Degrees in front of it that are in reach" }, victims = { 6, 1, 60, "How many at once" },
    push = { 40, many, nil, CARRIED.push[4] }, use = uses({ foes = 2, every = 4 }),
  }))
  Keys.add_move("slam", {
    damage = { { 30, 60 }, many, nil, CARRIED.damage[4] }, down = { 1.5, many, nil, CARRIED.down[4] }, radius = { 70, 1, 500, "Pixels round the spot" },
    ahead = { function(k) return k.body.r end, 0, 400, "How far ahead of its middle the spot is" }, shake = { 6, 0, 60, "How much the ground shakes" },
    use = uses({ every = 6 }),
  })
  Keys.add_move("charge", {
    warn = secs(1.2, ANY.warn[4]), act = secs(2.5, "Seconds it runs at most"), recover = secs(0.8, ANY.recover[4]),
    recover_miss = secs(2, "Seconds it needs when it hit nobody"), damage = { { 40, 80 }, many, nil, CARRIED.damage[4] },
    push = { 60, many, nil, CARRIED.push[4] }, down = { 2, many, nil, CARRIED.down[4] }, far = pixels(600, "How far it runs"),
    faster = { 3, 1, 10, FASTER }, through = { true, "flag", nil, "Runs on through those it hits; false: stops at the first" },
    arc = { 20, 1, 360, "Degrees within which it has to face its foe before the warning" }, mark = { true, "flag", nil, ANY.mark[4] },
    use = uses({ range = { 150, 500 }, every = 10 }),
  })
  Keys.add_move("leap", {
    warn = secs(0.4, ANY.warn[4]), recover = secs(0.4, ANY.recover[4]), damage = { damage(1), many, nil, CARRIED.damage[4] },
    reach = { 15, 0, 400, "Pixels beyond its edge, where it lands" }, victims = { 3, 1, 60, "How many at once" },
    far = pixels(400, "How far it leaps"), quick = { 450, 50, 3000, "Pixels a second in the air" }, high = { { 30, 90 }, span, nil, "Pixels above the ground, for a short leap and a long one" },
    mark = { true, "flag", nil, ANY.mark[4] }, use = uses({ range = { 60, 300 }, every = 6 }),
  })
  Keys.add_move("rush", {
    act = secs(4, "Seconds it runs at most"), faster = { 1.6, 1, 10, FASTER }, use = uses({ range = { 150, 700 }, every = 12 }),
  })
  Keys.add_move("burrow", {
    act = secs(0.8, "Seconds until it is under; a long body takes its length by its speed"), use = uses({ range = { 200, 900 }, every = 20 }),
  })
  Keys.add_move("tunnel", {
    act = secs(12, "Seconds it stays under at most"), far = pixels(500, "How far it goes"), faster = { 0.8, 0.1, 10, FASTER },
    trace = { false, "flag", nil, "Leaves a faint ridge above it" },
  })
  Keys.add_move("surface", {
    warn = secs(4, "Seconds the ground cracks before"), act = secs(0.5, "Seconds it takes to come up"), recover = secs(0.5, ANY.recover[4]),
    damage = { { 30, 60 }, many, nil, CARRIED.damage[4] }, push = { 50, many, nil, CARRIED.push[4] }, reach = { 20, 0, 400, "Pixels beyond its edge" },
    through_floor = { true, "flag", nil, "Comes up through floors and stone" }, leave_hole = { false, "flag", nil, "A hole stays, for others of its side" },
    shake = { 4, 0, 60, "How much the ground shakes" }, mark = { true, "flag", nil, ANY.mark[4] },
  })
  Keys.add_move("take_off", { act = secs(0.7, "Seconds until it is up"), recover = secs(0.2, ANY.recover[4]) })
  Keys.add_move("land", {
    act = secs(0.7, "Seconds until it is down"), recover = secs(0.2, ANY.recover[4]), damage = { 20, many, nil, CARRIED.damage[4] }, down = { 1, many, nil, CARRIED.down[4] },
  })
  Keys.add_move("hover", { act = secs(3, "Seconds it stays there"), drift = pixels(8, "How far it sways") })
  Keys.add_move("dive", {
    warn = secs(0.7, ANY.warn[4]), recover = secs(0.6, ANY.recover[4]), damage = { { 30, 60 }, many, nil, CARRIED.damage[4] }, down = { 1.5, many, nil, CARRIED.down[4] },
    reach = { 20, 0, 400, "Pixels beyond its edge" }, quick = { 220, 20, 3000, "Pixels a second it comes down" }, shake = { 3, 0, 60, "How much the ground shakes" },
    pull_up = { function(k) return k.body.flies == "always" end, "flag", nil, "Doesn't land, but climbs again" }, mark = { true, "flag", nil, ANY.mark[4] },
    use = uses({ range = { 0, 400 }, every = 6 }),
  })
  Keys.add_move("spit", {
    warn = secs(0.4, ANY.warn[4]), recover = secs(0.4, ANY.recover[4]), damage = { { 15, 40 }, many, nil, CARRIED.damage[4] }, splash = pixels(25, "Who is that near to where it lands is hit"),
    far = pixels(400, "How far it spits"), quick = { 500, 50, 5000, "Pixels a second it flies" }, color = { nil, colour, nil, "Its colour; unset: that of its blood" },
    size = { 5, 1, 60, "Pixels across" }, explosion = { nil, name, nil, "An explosion instead, by its id" }, fire = { nil, 0.1, 20, "A fire of that size where it lands" },
    cloud = { nil, function(v, kind, at)
      if v == true then return {} end
      if type(v) == "table" then return settle(v, Keys.move.cloud, at.at, kind, true, at.section, at.name) end
      return nil, "true, or a table with the keys of the move cloud"
    end, nil, "A cloud where it lands" },
    verb = { "spit", name, nil, ANY.verb[4] }, use = uses({ range = { 80, 400 }, every = 4 }),
  })
  Keys.add_move("spray", {
    warn = secs(0.5, ANY.warn[4]), act = secs(1.5, "Seconds it sprays"), recover = secs(0.6, ANY.recover[4]), every = { 0.2, 0.05, 10, "Seconds between two wounds" },
    damage = { { 2, 6 }, many, nil, CARRIED.damage[4] }, far = pixels(180, "How far it reaches"), width = { 25, 1, 180, "Degrees across" },
    fire = { false, "flag", nil, "Flame: whoever it reaches catches fire" }, color = { nil, colour, nil, "Its colour; unset: that of its blood" }, use = uses({ range = { 0, 160 }, every = 6 }),
  })
  Keys.add_move("brace", {
    warn = secs(0.8, "Seconds it takes to stand fast"), hold = secs(6, "Seconds it stands"), recover = secs(0.8, ANY.recover[4]),
    armour = { 20, 0, 95, "Percent taken off its wounds meanwhile" }, volley = { nil, name, nil, "Ordnance it calls in at the end, by its id" },
    volleys = { 1, 1, 100, "How often, each after another hold" }, use = uses({ range = { 150, 800 }, every = 15 }),
  })
  Keys.add_move("launch", {
    warn = secs(0.6, ANY.warn[4]), act = secs(0.2, ANY.act[4]), recover = secs(0.6, ANY.recover[4]), kind = { nil, name, nil, "The creature it throws out" },
    n = { 3, 1, 30, "How many" }, most = { 12, 1, 200, "How many of its own may live at once" }, use = uses({ range = { 80, 350 }, every = 15 }),
  })
  Keys.add_move("roar", {
    warn = secs(0.5, ANY.warn[4]), act = secs(1, ANY.act[4]), recover = secs(0.4, ANY.recover[4]), radius = pixels(300, "How far it is heard"),
    fright = { 25, 0, 100, "Morale it takes from enemies" }, helps = { nil, name, nil, "A buff for its own side" }, use = uses({ range = { 0, 300 }, every = 20 }),
  })
  Keys.add_move("cloud", {
    warn = secs(0.4, ANY.warn[4]), act = secs(0.4, ANY.act[4]), recover = secs(0.4, ANY.recover[4]), radius = pixels(90, "Pixels round it nobody sees through"),
    seconds = secs(12, "How long it stays"), damage_per_second = { 0, 0, 1000, "What enemies in it lose" }, heals = { 0, 0, 1000, "What its own side in it gains, a second" },
    color = { nil, colour, nil, "Its colour; unset: that of its blood" }, use = uses({ range = { 0, 300 }, every = 20 }),
  })
  Keys.add_move("spawn", {
    warn = secs(1, ANY.warn[4]), act = secs(0.6, ANY.act[4]), recover = secs(0.8, ANY.recover[4]), kind = { nil, name, nil, "The creature it gives birth to" },
    n = { 3, 1, 30, "How many" }, most = { 12, 1, 200, "How many of its own may live at once" }, socket = { nil, name, nil, "Where they come out; unset: behind it" },
    use = uses({ every = 20 }),
  })
  Keys.add_move("burst", {
    warn = secs(0.6, ANY.warn[4]), act = secs(0, ANY.act[4]), recover = secs(0, ANY.recover[4]), damage = { { 30, 60 }, many, nil, CARRIED.damage[4] },
    radius = pixels(60, "Pixels beyond its edge"), explosion = { nil, name, nil, "An explosion instead, by its id" }, use = uses({ range = { 0, 25 }, every = 1 }),
  })
  Keys.add_move("feed", {
    time = secs(8, "Seconds it eats"), recover = secs(0.3, ANY.recover[4]), feeds = { 40, 0, 100000, "Health a body gives" }, use = uses({ health = { 0, 0.9 }, every = 5 }),
  })
  Keys.add_move("guard", {
    warn = secs(0.3, ANY.warn[4]), hold = secs(5, "Seconds it stands"), recover = secs(0.3, ANY.recover[4]), armour = { 80, 0, 95, "Percent taken off wounds from the front" },
    cover = pixels(60, "Friends so near behind it aren't hit; it is"), use = uses({ pressed = 0.4, every = 8 }),
  })
  Keys.add_move("hide", {
    warn = secs(1, ANY.warn[4]), hold = secs(600, "Seconds it lies there at most"), recover = secs(0, ANY.recover[4]), found = pixels(80, "An enemy so near finds it"), use = uses({ every = 30 }),
  })
  local function becomes(v)
    if type(v) == "string" or type(v) == "table" and names(v) then return v end
    return nil, "a form of this creature, a creature, or a list of creatures"
  end
  how[becomes] = "names"
  Keys.add_move("change", {
    warn = secs(0.3, ANY.warn[4]), act = secs(2, "Seconds it changes"), recover = secs(0.3, ANY.recover[4]), to = { nil, becomes, nil, "What it becomes; of a list it splits" },
    back = { nil, 0, 36000, "Seconds until it changes back" }, use = uses({ every = 20 }),
  })
  Keys.add_move("grow", {
    to = { nil, becomes, nil, "What it becomes" }, fed = { nil, 1, 1000, "After so many meals" }, kills = { nil, 1, 1000, "After so many kills" },
    seconds = { nil, 1, 36000, "At that age" }, act = secs(2, "Seconds it changes"),
  })
  Keys.add_move("hatch", {
    to = { nil, becomes, nil, "What comes out" }, n = { 1, 1, 30, "How many" }, after = { nil, 0, 36000, "Seconds after it was laid" }, near = { nil, 0, 5000, "When an enemy is so near" },
    wounded = { false, "flag", nil, "At its first wound" }, act = secs(1, "Seconds it shakes"),
  })
  Keys.add_move("revive", {
    after = secs(4, "Seconds it lies dead"), act = secs(1.5, "Seconds it takes to stand up"), chance = { 50, 0, 100, "Percent that it stands up again, once" }, share = { 0.5, 0.01, 1, "Share of its health it has then" },
  })

  -- Holding. What a hold can say, whichever move begins it.
  local BULK = { "light", "man", "heavy", "huge" }
  local function hold(more)
    local t = {
      hold = secs(8, "Seconds it holds him at most"), lets_go = { 25, 1, 100, "Percent of its health it can lose before it lets go" },
      lifts = { nil, BULK, nil, "The biggest it can hold; unset: as big as itself" }, spares_last = { true, "flag", nil, "Lets the player's last man live" },
    }
    for key, d in pairs(more) do t[key] = d end
    return t
  end
  local ROPE = table_of({ width = { nil, 0.5, 20, "Pixels" }, color = { nil, colour, nil, "Its colour" } }, "{ width = 3 }")
  local seize = blow(hold({
    damage = { nil, many, nil, CARRIED.damage[4] }, verb = { "grab", name, nil, ANY.verb[4] }, 
    link = { "held", { "held", "pin" }, nil, "held: in its grip, and it can carry him. pin: under it, on the ground" },
    grips = { 1, 1, 4, "How many it can hold at once" }, use = uses({ every = 8 }),
  }))
  seize.victims = nil
  Keys.add_move("seize", seize)
  Keys.add_move("drag", {
    to = { "away", { "away", "post", "nest", "up", "down", "off" }, nil, "up: a flyer lets go at the top. down: under the ground if it has the move burrow, or into water if it swims. off: over the edge of the map" },
    far = pixels(300, "How far away"), act = secs(20, "Seconds it takes at most"), spares_last = { true, "flag", nil, "Lets the player's last man live" }, use = uses({ every = 1 }),
  })
  Keys.add_move("throw", {
    warn = secs(0.5, ANY.warn[4]), act = secs(0.2, ANY.act[4]), recover = secs(0.5, ANY.recover[4]),
    what = { "held", name, nil, "held: whom it holds; a creature's id; or a picture in its folder, \"barrel.png\"" }, rounds = { nil, 1, 1000, "How often it can; unset: always" },
    far = pixels(250, "How far it throws"), quick = { 350, 50, 3000, "Pixels a second it flies" }, spin = { 540, -3600, 3600, "Degrees a second it turns in the air" },
    splash = pixels(15, "Who is that near to where it lands is hit as well"), damage = { { 30, 60 }, many, nil, CARRIED.damage[4] }, down = { 2, many, nil, CARRIED.down[4] },
    use = uses({ range = { 0, 250 }, every = 6 }),
  })
  Keys.add_move("swallow", {
    warn = secs(0.6, ANY.warn[4]), act = secs(0.3, ANY.act[4]), recover = secs(1, ANY.recover[4]), reach = { function(k) return k.body.reach end, 0, 400, "Pixels beyond its edge" },
    spares_last = { true, "flag", nil, "Lets the player's last man live" }, most = { 60, 1, 100000, "Health he may have left" }, digest = secs(10, "Seconds until nothing is left of him"), feeds = { 100, 0, 100000, "Health it gains by then" },
    room = { 1, 1, 60, "How many fit in" }, shows = { nil, 0, 1, "How clearly he is seen in there; unset: not at all" }, use = uses({ every = 4 }),
  })
  Keys.add_move("tongue", hold({
    warn = secs(0.6, ANY.warn[4]), recover = secs(0.5, ANY.recover[4]), far = pixels(200, "How far it reaches"), quick = { 700, 50, 5000, "Pixels a second" },
    damage = { nil, many, nil, CARRIED.damage[4] }, pull = secs(0.5, "Seconds until he is there"), rope = { nil, ROPE, nil, "{ width = 3, color = \"a0506a\" }: how it looks where no part of the body is painted as one" },
    mark = { true, "flag", nil, ANY.mark[4] }, use = uses({ range = { 50, 200 }, every = 10 }),
  }))
  local pounce = hold({
    link = { "pin", { "pin", "held", "cling" }, nil, "What it does with whom it lands on. cling: it rides on him and bites, until he shakes it off" },
    clings = { { 1, 4 }, many, nil, "Health a second it takes while it clings" },
  })
  for key, d in pairs(Keys.move.leap) do if not ANY[key] or d ~= ANY[key] then pounce[key] = pounce[key] or d end end
  Keys.add_move("pounce", pounce)
  Keys.add_move("mount", {
    warn = secs(0.3, ANY.warn[4]), act = secs(0.5, ANY.act[4]), recover = secs(0.2, ANY.recover[4]), within = pixels(40, "Pixels beyond its edge"), use = uses({ every = 5 }),
  })
  Keys.add_move("dismount", { act = secs(0.4, ANY.act[4]), recover = secs(0.2, ANY.recover[4]) })

  Keys.seat = {
    at = { nil, name, nil, "A socket. Unset: seat1, seat2 ..., or its back" },
    x = { 0, -400, 400, "Pixels from there to its left" },
    y = { 0, -400, 400, "Pixels from there ahead" },
    h = { nil, 0, 400, "Pixels above the ground; unset: the socket's" },
    rider = { nil, name, nil, "Who comes with it: \"man\", a plain soldier of its side, or a creature's id" },
    steered = { "rider", { "rider", "mount" }, nil, "rider: his orders move it. mount: it goes where it wants" },
    riderless = { "fights", { "fights", "flees", "waits" }, nil, "What it does when he is dead" },
    dismount_for = { nil, { "cover" }, nil, "cover: he gets off when he is pinned" },
  }

  -- Weapons: blows with a limb of their own, and guns.
  Keys.blow = { verb = ANY.verb }
  for key, d in pairs(blow()) do if key ~= "use" then Keys.blow[key] = d end end
  for key, d in pairs(CARRIED) do Keys.blow[key] = d end
  Keys.weapon = {
    with = ANY.with,
    blow = { nil, table_of(Keys.blow, "{ damage = 30 }"), nil, "Its numbers as a blow; what isn't there is the move's" },
    gun = { nil, function(v)
      local fits = type(v) == "string" or type(v) == "table" and type(v.like) == "string"
      for _, n in pairs(fits and type(v) == "table" and v or {}) do fits = fits and (type(n) ~= "number" or within_limits(n, -100000, 100000)) end
      if fits then return v end
      return nil, "a gun of the game, \"mg42\", or { like = \"mg42\", damage = 30 }, with numbers up to 100000"
    end, nil, "A gun of the game or of a mod, or one like it with other numbers" },
    socket = { "muzzle", name, nil, "Where its shots leave the body" },
    arc = { 60, 1, 360, "Degrees within which it can fire; the body turns for the rest" },
    turns = { false, "flag", nil, "Its joint turns by itself, all round" },
    burst = { 1, 1, 200, "Shots one after another" },
    every = { 3, 0.05, 600, "Seconds between two bursts" },
    range = { 700, 10, 3000, "Pixels at which it opens fire" },
    closest = { nil, 0, 3000, "Pixels from its edge within which it doesn't fire, for a gun whose shots burst" },
    braced = { false, "flag", nil, "Fires only while it stands fast (the move brace)" },
    rounds = { nil, 1, 100000, "Shots before it has to reload; unset: endless" },
    reload = { 5, 0, 600, "Seconds that takes" },
  }
  for key, d in pairs(CARRIED) do if key ~= "damage" and key ~= "vehicle" then Keys.weapon[key] = d end end

  -- What one creature can say of a gun of its own; the picture shows its kind's limbs.
  local OWN_GUN = copy(Keys.weapon)
  OWN_GUN.blow, OWN_GUN.with = nil, nil
  --- A gun for one creature, a name or { gun = "mg42", burst = 8 }, as what is laid over the weapon of its kind; and what
  --- was wrong with it, a list of texts.
  function Keys.own_gun(v, kind)
    local slips, say = {}, Keys.say
    local own = type(v) == "table" and copy(v) or { gun = v }
    own.id, own.type = nil, nil
    Keys.say = function(_, text) slips[#slips + 1] = text end
    settle(own, OWN_GUN, "gun", kind, true)
    Keys.say = say
    return own, slips
  end

  -- Moves that do nothing without one of their keys.
  local NEEDS = { grow = { "to", "what it becomes", 'to = "big"' }, hatch = { "to", "what comes out", 'to = "chick"' },
    spawn = { "kind", "which creature it brings", 'kind = "chick"' }, launch = { "kind", "which creature it throws out", 'kind = "chick"' } }

  local UNDYING = { hatch = true, grow = true, change = true }

  -- By move: which of its numbers nobody has said, and come from the body.
  local worked_out = setmetatable({}, { __mode = "k" })
  local function fill(t, keys, kind)
    for key, d in pairs(keys) do
      if t[key] == nil then
        t[key] = copy(default(d, kind))
        if type(d[1]) == "function" and type(t[key]) ~= "table" then
          worked_out[t] = worked_out[t] or {}
          worked_out[t][key] = true
        end
      end
    end
  end
  --- After a change of the body: what its moves have from there is worked out again.
  function Keys.refill_moves(kind)
    for _, m in ipairs(kind.moves) do
      for key in pairs(worked_out[m] or {}) do m[key] = nil end
    end
    Keys.fill_moves(kind)
  end
  -- Blows whose pace is only that of their size. They stay the plain ones, which come after every rarer move.
  local paced = setmetatable({}, { __mode = "k" })
  function Keys.plain(m) return paced[m] == true end
  --- These numbers of a move are said now.
  function Keys.said(m, keys)
    if keys and type(keys.use) == "table" and keys.use.every ~= nil then paced[m] = nil end
    for key in pairs(worked_out[m] and keys or {}) do worked_out[m][key] = nil end
  end
  function Keys.fill_moves(kind)
    local list = kind.moves
    kind.no_moves = kind.no_moves or {}        -- by id: those that were named and left out
    for i = #list, 1, -1 do
      local m = list[i]
      local keys = Keys.move[m.type]
      if not keys then
        Keys.say(kind, ('there is no move "%s".%s'):format(m.type, C.Rig.nearest(m.type, Keys.move)), "moves", m.id)
        kind.no_moves[m.id], list[m.id] = true, nil
        table.remove(list, i)
      else
        local use = keys.use[1](kind)
        if (m.type == "strike" or m.type == "bite") and (type(m.use) ~= "table" or m.use.every == nil) then paced[m] = true end
        if type(m.use) == "table" then for key, v in pairs(m.use) do use[key] = v end m.use = use end
        fill(m, keys, kind)
      end
    end
    -- By id as well: Creatures.tune reaches them so.
    for _, m in ipairs(list) do list[m.id] = m end
    for i, w in ipairs(kind.weapons or {}) do
      w.id = w.id or tostring(i)
      fill(w, Keys.weapon, kind)
    end
  end
  local function seats(kind)
    if kind.seats ~= nil and (type(kind.seats) ~= "table" or #kind.seats > 8) then
      Keys.say(kind, ('"seats" needs a list of up to 8, { { at = "seat1", rider = "man" } }, not %s; it is left out.'):format(shown(kind.seats)), "seats")
      kind.seats = nil
    end
    for i = #(kind.seats or {}), 1, -1 do
      if type(kind.seats[i]) ~= "table" then
        Keys.say(kind, ('seat %d needs a table, { at = "seat1", rider = "man" }, not %s; it is left out.'):format(i, shown(kind.seats[i])), "seats")
        table.remove(kind.seats, i)
      end
    end
    return kind.seats or {}
  end
  function Keys.fill_seats(kind) for _, seat in ipairs(seats(kind)) do fill(seat, Keys.seat, kind) end end
  function Keys.limit_seats(kind) for i, seat in ipairs(seats(kind)) do settle(seat, Keys.seat, "seat " .. i, kind, false, "seats") end end
  function Keys.limit_moves(kind)
    for i = #kind.moves, 1, -1 do
      local m = kind.moves[i]
      settle(m, Keys.move[m.type], m.id, kind, false, "moves", m.id)
      if m.use.dying and UNDYING[m.type] then
        Keys.say(kind, ('"%s.use.dying" does nothing: only burst, spawn and cloud are done while it dies.'):format(m.id), "moves", m.id)
      end
      local needs = NEEDS[m.type]
      if needs and m[needs[1]] == nil then
        Keys.say(kind, ('"%s" doesn\'t say %s, %s. It is left out.'):format(m.id, needs[2], needs[3]), "moves", m.id)
        table.remove(kind.moves, i)
        kind.moves[m.id], kind.no_moves[m.id] = nil, true
      end
    end
    for _, w in ipairs(kind.weapons or {}) do settle(w, Keys.weapon, "weapon " .. w.id, kind, false, "weapons") end
  end

  -- Names ---------------------------------------------------------------------------------------------------------

  --- The id a creature means by a name: "chick" is one of its own pack, "example_mod:chick" that mod's. With `known`, a
  --- function(id), a form of its own comes first.
  function Keys.creature(kind, name, known)
    if name:find(":", 1, true) then return name end
    local own = known and kind.id:match("^[^/]+") .. "/" .. name
    return own and known(own) and own or kind.pack .. ":" .. name
  end

  local MOVE_NAMES = { spawn = { kind = "creature" }, launch = { kind = "creature" }, change = { to = "form" }, grow = { to = "form" }, hatch = { to = "form" },
    throw = { what = "creature" }, spit = { explosion = "explosion" }, burst = { explosion = "explosion" }, roar = { helps = "buff" }, brace = { volley = "ordnance" } }
  --- Names in a creature that lead nowhere. world has a function(name, kind) for each sort of name: creature, pack, sound,
  --- explosion, buff, ordnance, gun, gun_key (a number of a gun), held (the picture of a gun), icon, mode, limb, set, socket, picture. It gives false when there is none, and nil when that can't be told.
  --- world.names[sort], a set or function(kind), is what there is, for a guess; world.loose_sets(kind) are the sets of
  --- its own that nothing shows, { name, file }.
  function Keys.names(kind, world)
    local function look(sort, name, at, section, key)
      if type(name) ~= "string" then return end
      local word, id, hint = sort, name, ""
      if sort == "part" then sort = "limb" elseif sort == "held" then word = "gun" elseif sort == "icon" then word = "picture" end
      if sort == "form" then id, sort, word = Keys.creature(kind, name, world.creature), "creature", "form or creature"
      elseif sort == "creature" then id = Keys.creature(kind, name) end
      if not world[sort] or world[sort](id, kind) ~= false then return end
      local pack = sort == "creature" and id:match("^([^:]+):")
      if pack and world.pack(pack) == false then hint = (' The mod "%s" isn\'t in the game.'):format(pack)
      else
        local names = world.names[sort]
        if type(names) == "function" then names = names(kind) end
        hint = C.Rig.nearest(name, names or {})
      end
      Keys.say(kind, ('"%s": there is no %s "%s".%s'):format(at, word, name, hint), section, key)
    end
    local function carried(t, at, section, key)
      look("limb", t.with, at .. ".with", section, key)
      look("buff", t.gives and t.gives.buff, at .. ".gives.buff", section, key)
      local left = t.leaves and t.leaves.gives
      look("buff", left and left.buff, at .. ".leaves.gives.buff", section, key)
    end
    for _, m in ipairs(kind.moves) do
      carried(m, m.id, "moves", m.id)
      look("set", m.verb, m.id .. ".verb", "moves", m.id)
      look("socket", m.socket, m.id .. ".socket", "moves", m.id)
      look("icon", m.button and m.button.icon, m.id .. ".button.icon", "moves", m.id)
      if m.type == "drag" and m.to == "down" and not kind.moves.burrow and kind.body.water ~= "swim" then
        Keys.say(kind, ('"%s.to": it can take nobody down, for that it needs the move "burrow", or water = "swim" in body.'):format(m.id), "moves", m.id)
      elseif m.type == "drag" and m.to == "up" and kind.body.flies ~= "moves" and kind.body.flies ~= "always" then
        Keys.say(kind, ('"%s.to": only a creature that flies can take somebody up.'):format(m.id), "moves", m.id)
      end
      for key, sort in pairs(MOVE_NAMES[m.type] or {}) do
        for _, name in ipairs(type(m[key]) == "table" and m[key] or { m[key] }) do
          if key == "what" and name == "held" then -- whom it holds
          else look(key == "what" and name:find("%.png$") and "picture" or sort, name, m.id .. "." .. key, "moves", m.id) end
        end
      end
    end
    for _, w in ipairs(kind.weapons or {}) do
      local at = "weapon " .. w.id
      carried(w, at, "weapons")
      if w.blow then
        carried(w.blow, at .. ".blow", "weapons")
        look("set", w.blow.verb, at .. ".blow.verb", "weapons")
      end
      look("socket", w.socket, at .. ".socket", "weapons")
      look("gun", type(w.gun) == "table" and w.gun.like or w.gun, at .. ".gun", "weapons")
      if type(w.gun) == "table" and world.gun_key then
        for key in pairs(w.gun) do
          if key ~= "like" and not world.gun_key(key) then
            Keys.say(kind, ('"%s.gun.%s" is not a setting.%s'):format(at, tostring(key), C.Rig.nearest(tostring(key), world.names.gun_key())), "weapons")
          end
        end
      end
    end
    for i, seat in ipairs(kind.seats or {}) do
      look("socket", seat.at, "seat " .. i .. ".at", "seats")
      if seat.rider ~= "man" then look("creature", seat.rider, "seat " .. i .. ".rider", "seats") end
    end
    for i, p in ipairs(kind.body.parts or {}) do
      local at = "body.parts " .. i
      for _, name in ipairs(p.at) do look("part", name, at .. (name == p.id and ".id" or ".at"), "body", "parts") end
      for _, move in ipairs(p.moves or {}) do
        -- A form can have other moves than the creature whose parts it shares.
        if not (kind.moves[move] or kind.no_moves[move] or kind.id:find("/", 1, true)) then
          Keys.say(kind, ('"%s.moves": it has no move "%s".%s'):format(at, move, C.Rig.nearest(move, kind.moves)), "body", "parts")
        end
      end
    end
    look("held", type(kind.hold) == "table" and kind.hold.gun, "hold.gun", "hold")
    for _, set in ipairs(world.loose_sets(kind)) do
      Keys.say(kind, ('nothing asks for the set "%s".%s A move shows it with verb = "%s".'):format(set[1], C.Rig.nearest(set[1], world.names.set(kind, set[1])), set[1]), set[2])
    end
    if kind.bodies and kind.bodies.kind ~= "self" then look("creature", kind.bodies.kind, "bodies.kind", "bodies") end
    for what, voice in pairs(kind.voice or {}) do if Keys.voices[what] or kind.moves[what] then look("sound", voice.sound, "voice." .. tostring(what), "voice", what) end end
    for _, mode in ipairs(kind.spawn.modes or {}) do look("mode", mode, "spawn.modes", "spawn", "modes") end
    look("picture", kind.body.prints, "body.prints", "body", "prints")
    -- Whom it eats or fears may be of a mod that isn't there.
    for _, key in ipairs({ "prey", "fears" }) do
      for name in pairs(type(kind.brain[key]) == "table" and kind.brain[key] or {}) do
        local pack = tostring(name):match("^([^:]+):")
        if pack and world.pack(pack) then look("creature", name, "brain." .. key, "brain", key) end
      end
    end
  end
end
