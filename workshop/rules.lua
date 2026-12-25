-- How it lives: creature.lua with fields in place of a text editor. What there is to say, its limits and what it means come from
-- lua/keys.lua, so a key that is new there is here as well.
local UI, File, Edit, Words, Files = require("ui"), require("posefile"), require("edit"), require("rulewords"), require("files")
local lg = require("screen")
local C, floor, max, min = UI.C, math.floor, math.max, math.min

return function(A, View)
  A.unfolded = {}            -- groups of keys that are open or closed by hand, by where they stand
  local SECTIONS = { { "general", "General", "Its name, its size and how many bodies it has" }, { "body", "Body", "Health, speed, armour, size, and what it can cross" },
    { "brain", "Brain", "Its temperament, whom it goes for and what it fears" }, { "moves", "Moves", "What it can do" }, { "weapons", "Weapons", "Guns, and blows of single limbs" },
    { "voice", "Voice", "Its sounds" }, { "spawn", "When it comes", "With the waves, or with a mission" } }

  -- Reading and writing ------------------------------------------------------------------------------------------------

  local function raw() return A.doc.ruled.sets end
  -- Short forms and how deep they lie: brain = "hunter", moves = { "strike" }, voice = { hurt = "dogBark" }.
  local SHORT = { brain = 1, moves = 2, voice = 2 }

  -- What stands at a place of a table; a short form counts as the long one.
  local function at(t, path)
    for i, key in ipairs(path) do
      if type(t) == "string" and SHORT[path[1]] == i - 1 and key == 1 then return t end
      if type(t) ~= "table" then return nil end
      t = t[key]
    end
    return t
  end

  local function put(t, path, v)
    local up = {}
    for i = 1, #path - 1 do
      local key, x = path[i], t[path[i]]
      if type(x) ~= "table" then
        x = type(x) == "string" and SHORT[path[1]] == i and { x } or {}
        t[key] = x
      end
      up[i] = { t, key }
      t = x
    end
    local last = path[#path]
    if v == nil and type(last) == "number" and last <= #t then table.remove(t, last) else t[last] = v end
    if v ~= nil then return end
    -- what is empty now goes, and what has only its name left is the name again
    for i = #path - 1, 1, -1 do
      local x = up[i][1][up[i][2]]
      if next(x) == nil and type(up[i][2]) ~= "number" then up[i][1][up[i][2]] = nil
      elseif SHORT[path[1]] == i and type(x[1]) == "string" and next(x, next(x)) == nil then up[i][1][up[i][2]] = x[1] end
    end
  end

  -- One step: change(t) on what the file says. What can't be written or shown is taken back, and why is said.
  local function step(tag, change)
    local file = A.doc.ruled
    if A.playing then A.playing = nil end
    A.doc:step(tag, A.now(), A.where())
    change(file.sets)
    file.stuck = nil
    local ok = A.refresh() and not file.stuck
    if not ok then
      local why = file.stuck and ("creature.lua can't be changed here: %s. Change it in a text editor."):format(file.stuck) or A.notes[1] and A.notes[1].text or "That can't be done."
      A.doc:back()
      A.doc.redo = {}
      A.refresh()
      A.say(why, "bad")
    end
    A.show_move()
    return ok
  end

  -- What the pack's defaults.lua says at a place.
  local function under(path) return A.doc.defaults and at(A.doc.defaults, path) end

  function A.rule(path, v, tag)
    if Edit.same(at(raw(), path), v) then return end
    return step(tag, function(t)
      -- a list takes the place of the one under it, so it begins as that
      for n = 1, #path - 1 do
        local up = { unpack(path, 1, n) }
        if at(t, up) == nil then
          local list = under(up) or path[1] == "moves" and n == 1 and { "strike" }
          if path[1] == "voice" and type(list) == "string" then list = { list } end
          if type(list) == "table" and #list > 0 and path[1] ~= "brain" then put(t, up, Edit.copy(list)) end
        end
      end
      put(t, path, v)
    end)
  end

  -- Rows ---------------------------------------------------------------------------------------------------------------

  local function short(v) return v == nil and "" or type(v) == "string" and v or File.value(v) end
  local function join(path, key) local out = {} for i, k in ipairs(path) do out[i] = k end out[#out + 1] = key return out end

  -- What isn't right about a value, as the check says it: with its place in quotes.
  local function wrong(place)
    for _, m in ipairs(A.doc.rules or {}) do if m.level ~= "note" and m.text:find('"' .. place .. '"', 1, true) then return m.text end end
  end

  local function step_for(d)
    local wide = d[3] - d[2]
    return wide <= 2 and 0.05 or wide <= 20 and 0.1 or wide <= 700 and (d[3] <= 100 and 1 or 5) or 10
  end

  -- What there is by name for a key: parts, sets, sockets, creatures, sounds this pack uses, guns.
  local SORTS = { with = "limb", at = "limb", verb = "set", socket = "socket", kind = "creature", to = "creature", what = "creature", rider = "creature", moves = "move" }
  local function names_for(key)
    local out, seen = {}, {}
    local function add(name, tip) if type(name) == "string" and not seen[name] then seen[name] = true out[#out + 1] = { name, nil, nil, tip } end end
    if key == "gun" then for _, name in ipairs(Words.GUNS) do add(name) end
    elseif key == "attacks" then for name, set in pairs(A.K.sets) do if set.hit and not set.made then add(name) end end
    elseif key == "sound" then
      for _, s in ipairs(Words.SOUNDS) do add(s[1], s[2]) end
      for _, c in ipairs(A.list) do
        local t = c.what == "creature" and File.load(Files.read(A.pack, "creatures/" .. c.name .. "/creature.lua") or "", "creature.lua")
        for _, v in pairs(t and type(t.voice) == "table" and t.voice or {}) do add(type(v) == "table" and (v[1] or v.sound) or v) end
      end
    elseif key == "move" or key == "moves" then for _, m in ipairs(A.doc.lives and A.doc.lives.moves or {}) do add(m.id) end
    else
      local world = A.Rig.names_in(A.K, A.doc.data.forms)
      local names = world.names[SORTS[key] or key]
      if type(names) == "function" then names = names(A.K) end
      for _, name in ipairs(File.names(names or {})) do add(name) end
    end
    table.sort(out, function(a, b) return a[1]:lower() < b[1]:lower() end)
    return out
  end

  -- The keys of a table, those one asks for first at the top.
  local RANK = {}
  for name in Words.FIRST:gmatch("%S+") do RANK[#RANK + 1] = name RANK[name] = #RANK end
  local function sorted(keys)
    local list = File.sorted(keys)
    table.sort(list, function(a, b) local x, y = RANK[a] or 999, RANK[b] or 999 if x ~= y then return x < y end return a < b end)
    return list
  end

  local fields
  -- One key as one or more rows. place: its name in messages, "leap.use.every"; live: its value in the game; set: in place of writing
  -- it at path; about: what is said of the table it stands in.
  local function field(out, label, path, place, d, live, deep, set, about)
    local v, check = at(raw(), path), d[2]
    local sort = type(check) == "number" and "number" or check == "flag" and "flag" or type(check) == "table" and "words" or A.rule_keys.how(check) or "text"
    if sort == "code" then return end
    if type(sort) == "table" and sort.words then sort, check = "words", sort.words end
    local key = path[#path]
    local r = { label = label, name = place, id = place, deep = deep, changed = v ~= nil, bad = wrong(place) }
    local usual = v == nil and under(path) ~= nil and "From creatures/defaults.lua, for the whole pack. " or ""
    r.tip = usual .. (d[4] or about or "")
    if not r.tip:find("[%.%?!]%s*$") then r.tip = r.tip .. "." end
    set = set or function(new, tag) A.rule(path, new, tag and "rule " .. place) end
    if v ~= nil then r.clear = function() set(nil) end end
    local now = v
    if now == nil then now = live end

    if type(sort) == "table" then
      local whole = type(now) == "table" and type(now.option) ~= "string" and now or nil
      local open = A.unfolded[place]
      if open == nil then open = (key == "use" or key == "blow") and #path == 3 end
      r.kind, r.right = "item", v ~= nil and short(v) or "usual"
      if v == nil and not (whole and next(whole)) then r.right = "unset" end
      r.click = function() A.unfolded[place] = not open UI.show_row = place end
      r.label = (open and "- " or "+ ") .. label
      out[#out + 1] = r
      if not open then return end
      if sort.list then
        local list = v
        if list == nil then list = under(path) end
        if type(list) ~= "table" then list = {} end
        for i, p in ipairs(list) do
          local name = place .. " " .. i
          local own = A.unfolded[name] == nil or A.unfolded[name]
          out[#out + 1] = { kind = "item", label = (own and "- " or "+ ") .. (type(p) == "table" and tostring(p.id) or "?"), name = name, deep = deep + 1, changed = true, right = lg.inside and "" or "right click takes it out", bad = wrong(name),
            click = function() A.unfolded[name] = not own end, clear = function() set((function() local t = Edit.copy(list) table.remove(t, i) return #t > 0 and t or nil end)()) end }
          if own and type(p) == "table" then fields(out, sort.list, sorted(sort.list), join(path, i), name, type(live) == "table" and live[i] or {}, deep + 2) end
        end
        out[#out + 1] = { kind = "buttons", deep = deep + 1, { "Add a part", { name = "add " .. place, tip = "A limb or a plate with health of its own", click = function()
          local t, free = Edit.copy(list), names_for("limb")[1]
          t[#t + 1] = { id = free and free[1] or "tail", health = 50 }
          A.unfolded[place .. " " .. #t] = true
          set(t)
        end } } }
        return
      end
      local keys, order = sort.keys, {}
      if sort.ids then
        keys = {}
        for k, x in pairs(sort.keys) do keys[k] = x end
        for k in pairs(whole or {}) do if not keys[k] then keys[k] = { nil, 0, 100000, "Creatures of this id" } end end
      end
      for i = 1, #keys do order[i] = i end
      for _, k in ipairs(sorted(keys)) do order[#order + 1] = k end
      -- one number that stood for all of them becomes one for each; and some mean nothing without another one
      local all, base = v, nil
      if all == nil then all = under(path) end
      if all == nil then base = sort.first
      elseif sort.one and type(all) == "number" then
        base = {}
        for side in pairs(keys) do base[side] = all end
      end
      local spread = base and function(k) return function(n)
        local t = Edit.copy(base)
        t[k] = n
        set(t)
      end end
      local lives = type(live) == "table" and Edit.copy(live) or {}
      if key == "prey" then for k, x in pairs(sort.keys) do if lives[k] == nil then lives[k] = x[1] end end end
      fields(out, keys, order, path, place, lives, deep + 1, spread or nil, d[4] or about)
      if sort.ids then
        out[#out + 1] = { kind = "field", label = "+ a creature", name = "add " .. place, deep = deep + 1, value = "", tip = "The whole id of a creature, my-beasts:fen_hound",
          names = function() local l = {} for _, c in ipairs(names_for("creature")) do if c[1]:find(":", 1, true) then l[#l + 1] = c end end return l end,
          set = function(text) if text:find("^[%w_%-]+:[%w_%-/]+$") then A.rule(join(path, text), 1) elseif text ~= "" then A.say("The whole id is needed, like my-beasts:fen_hound.", "bad") end end }
      end
      return
    end

    if sort == "number" and (now == nil or type(now) == "number") then
      local least, most = type(check) == "number" and d[2] or -1e5, type(check) == "number" and d[3] or 1e5
      if type(check) == "number" then r.tip = ("%s %s to %s."):format(r.tip, UI.shown(least), UI.shown(most)) end
      r.kind, r.value, r.step = "number", now, type(check) == "number" and step_for(d) or 1
      r.set = function(n) set(max(least, min(most, tonumber(("%.3f"):format(n)))), true) end
    elseif sort == "flag" and (now == nil or type(now) == "boolean") or sort == "words" and (now == nil or type(now) == "string") then
      r.kind, r.value, r.options = "choice", v == nil and "" or tostring(v), { { "", live == nil and "unset" or "usual: " .. (live == true and "yes" or live == false and "no" or tostring(live)) } }
      for _, word in ipairs(sort == "flag" and { "true", "false" } or check) do r.options[#r.options + 1] = { word, sort == "flag" and (word == "true" and "yes" or "no") or word } end
      r.set = function(word) if word == "" then set(nil) elseif sort == "flag" then set(word == "true") else set(word) end end
    elseif sort == "range" and (now == nil or type(now) == "number" or type(now) == "table" and #now == 2 and type(now[1]) == "number" and type(now[2]) == "number") then
      local a, b = type(now) == "table" and now[1] or now, type(now) == "table" and now[2] or now
      r.kind, r.value, r.step = "range", now ~= nil and { a, b } or nil, (b or 0) > 20 and 5 or (b or 0) > 4 and 1 or 0.25
      r.set = function(i, n)
        n = max(0, tonumber(("%.3f"):format(n)))
        local t = { a or n, b or n }
        t[i] = n
        -- the other one goes along rather than being passed
        if t[1] > t[2] then t[3 - i] = n end
        set((t[1] ~= t[2] or key == "range" or key == "health" or key == "high") and t or t[1], true)
      end
    else
      local as_names = sort == "names" and (now == nil or type(now) == "string" or type(now) == "table" and next(now, #now > 0 and #now or nil) == nil)
      local text = (sort == "name" or sort == "colour" or key == "gun") and (now == nil or type(now) == "string")
      r.kind = "field"
      r.value = text and (now or "") or as_names and (type(now) == "table" and table.concat(now, ", ") or now or "") or now ~= nil and File.value(now) or ""
      if sort == "colour" then
        r.swatch = UI.rgb(now)
        if text then r.names = function() return Words.COLOURS end end
      end
      if text and sort == "name" and (SORTS[key] or key == "sound") or as_names and (SORTS[key] or key == "attacks") or key == "gun" then r.names = function() return names_for(key) end end
      -- of several names one more, or one less
      if as_names and r.names then
        local list = type(now) == "table" and now or { now }
        local function without(name) local t = {} for _, x in ipairs(list) do if x ~= name then t[#t + 1] = x end end return t end
        r.names = function()
          local out = names_for(key)
          for _, c in ipairs(out) do if #without(c[1]) < #list then c[4] = "is in" end end
          return out
        end
        r.pick = function(name)
          local t = without(name)
          if #t == #list then t[#t + 1] = name end
          set(#t > 1 and t or t[1])
        end
      end
      if not (text or as_names) then r.tip = r.tip .. " Typed as it stands in the file." end
      local before = r.value
      r.set = function(new)
        new = new:match("^%s*(.-)%s*$")
        if new == before then return end
        if new == "" then return set(nil) end
        if text and not new:find("^{") then return set((new:gsub('^"(.*)"$', "%1"))) end
        if as_names then
          local t = {}
          for name in new:gmatch("[^,]+") do t[#t + 1] = name:match('^%s*"?(.-)"?%s*$') end
          return set(#t == 1 and t[1] or t)
        end
        local t = File.load("return { " .. new .. " }", "it")
        -- a word without its quotes is still a word
        if (not t or t[1] == nil) and new:find("^[%w_%-:%.]+$") then t = { new } end
        if not t or t[1] == nil then return A.say(new .. " isn't a value. Write it as in the file: 20, \"name\" or { 1, 2 }", "bad") end
        set(t[1])
      end
    end
    out[#out + 1] = r
  end

  function fields(out, keys, order, path, place, live, deep, spread, about)
    for _, key in ipairs(order) do
      if keys[key] then
        field(out, type(key) == "number" and "strength" or tostring(key), join(path, key), place .. "." .. tostring(key), keys[key], live[key], deep, spread and spread(key), about)
      end
    end
  end

  -- The keys of a section under their headings. use: which of them; the rest comes under "More".
  local function headed(out, keys, order, path, place, live, first)
    local told = {}
    for _, name in ipairs(first or {}) do told[name] = true end
    for _, g in ipairs(order) do
      local names = {}
      for name in g[2]:gmatch("%S+") do if keys[name] and not told[name] then told[name], names[#names + 1] = true, name end end
      if #names > 0 then
        out[#out + 1] = { kind = "head", text = g[1]:upper() }
        fields(out, keys, names, path, place, live, 0)
      end
    end
    local rest = {}
    for _, name in ipairs(File.sorted(keys)) do if not told[name] then rest[#rest + 1] = name end end
    if #rest > 0 then
      out[#out + 1] = { kind = "head", text = "MORE" }
      fields(out, keys, rest, path, place, live, 0)
    end
  end

  -- The sections -------------------------------------------------------------------------------------------------------

  local ROWS = {}

  function ROWS.general(out)
    local t, K = raw(), A.K
    out[#out + 1] = { kind = "field", label = "name", name = "name", value = tostring(A.doc.data.name or ""), changed = t.name ~= nil, tip = "What players read", set = function(text) if text ~= "" and text ~= A.doc.data.name then A.rule({ "name" }, text) end end }
    out[#out + 1] = { kind = "number", label = "size", name = "size", id = "size", value = t.size or K.size, step = 1, unit = " px", changed = t.size ~= nil, tip = "Nose to tail in pixels of the game. A soldier is 36 long with his rifle.",
      set = function(n) A.rule({ "size" }, max(4, min(600, tonumber(("%.1f"):format(n)))), "rule size") end, clear = t.size ~= nil and function() A.rule({ "size" }, nil) end or nil }
    out[#out + 1] = { kind = "text", text = "Its plan is " .. tostring(A.doc.data.plan) .. ". Another one would leave its poses without their parts, so the plan is changed in creature.lua itself." }
    -- The sets that strike shows, each { "bite", with = "head" } once the picture is made of them.
    local blows = {}
    for i, a in ipairs(K.attacks or {}) do blows[i] = type(a) == "table" and a[1] or a end
    field(out, "attacks", { "attacks" }, "attacks", { nil, A.rule_keys.part.at[2], nil, "The sets it strikes with, one or several. It takes turns with them. Unset: those of its plan" }, blows, 0,
      function(v) A.rule({ "attacks" }, type(v) == "string" and { v } or v) end)
    out[#out + 1] = { kind = "buttons", { "Copy it", { tip = "The same once more under another name, to change it", click = function() A.leave(function() A.new_form("copy") end) end } },
      { "Rename", { tip = "Another name and another folder. Saved battles still find it", click = function() A.leave(function() A.new_form("rename") end) end } },
      { "Delete", { name = "delete creature", tip = "Its whole folder. A copy is kept", click = function() A.delete_creature() end } } }
    -- The colours its plain shapes ask for, by the names they ask with.
    local asked, names = {}, {}
    for i, part in ipairs(K.parts) do
      if A.Rig.layout(K, i).standin then
        A.Rig.shape_color(part.shape, part.color, setmetatable({}, { __index = function(_, role)
          if not asked[role] then asked[role] = A.Rig.shape_color(part.shape, part.color, K.look.roles) names[#names + 1] = role end
        end }))
      end
    end
    if #names > 0 then
      table.sort(names)
      out[#out + 1] = { kind = "head", text = "COLOURS UNTIL IT IS PAINTED" }
      for _, role in ipairs(names) do
        local own = t.roles and t.roles[role]
        out[#out + 1] = { kind = "field", label = role, name = "roles." .. role, value = asked[role], swatch = UI.rgb(asked[role]), changed = own ~= nil, names = function() return Words.COLOURS end,
          tip = "The colour of its parts of this sort, as six digits, 8c2f24. The arrow lists some", clear = own ~= nil and function() A.rule({ "roles", role }, nil) end or nil,
          set = function(new)
            new = new:gsub("^#", ""):lower()
            if new == "" then return A.rule({ "roles", role }, nil) end
            if not UI.rgb(new) then return A.say('A colour has six digits from 0 to f, such as 8c2f24, not "' .. new .. '".', "bad") end
            if new ~= asked[role] then A.rule({ "roles", role }, new) end
          end }
      end
    end
    out[#out + 1] = { kind = "head", text = "SEVERAL BODIES WITH ONE HEALTH" }
    local bodies = A.doc.lives and A.doc.lives.bodies
    if not bodies and not t.bodies then
      out[#out + 1] = { kind = "buttons", { "Make it a swarm", { name = "swarm", tip = "Several bodies that share its health. One falls for each part of it that is lost", click = function() A.rule({ "bodies" }, { count = 6, radius = 40 }) end } } }
    else
      fields(out, { count = { 6, 1, 60, "How many there are, with the first" }, radius = { 40, 5, 190, "Pixels round the middle in which they run" },
        kind = { "self", A.rule_keys.part.id[2], nil, "Unset, all of them are this creature. Else the creature of which so many go round this one" } }, { "count", "radius", "kind" }, { "bodies" }, "bodies", bodies or {}, 0)
      out[#out + 1] = { kind = "buttons", { "A single one again", { name = "no swarm", click = function() A.rule({ "bodies" }, nil) end } } }
    end
  end

  function ROWS.body(out) headed(out, A.rule_keys.body, Words.ORDER.body, { "body" }, "body", A.doc.lives and A.doc.lives.body or {}) end

  function ROWS.brain(out)
    local now, lives = at(raw(), { "brain" }), A.doc.lives and A.doc.lives.brain or {}
    local own = type(now) == "table" and (now[1] or now.preset) or type(now) == "string" and now or nil
    local options = { { "", "usual: " .. tostring(lives.preset) } }
    for _, t in ipairs(Words.TEMPER) do options[#options + 1] = { t[1], t[1], t[2] } end
    for _, t in ipairs(Words.TEMPER) do if t[1] == lives.preset then out[#out + 1] = { kind = "text", text = t[2] .. "." } end end
    table.insert(out, 1, { kind = "choice", label = "temperament", name = "brain.preset", value = own or "", options = options, changed = own ~= nil, bad = wrong("brain.preset"), tip = "What it is like. The numbers below begin as this one has them",
      set = function(name)
        if type(now) == "table" and now.preset then return A.rule({ "brain", "preset" }, name ~= "" and name or nil) end
        if name == "" and type(now) == "table" then return A.say("Take the numbers below out first. Without a temperament they stand alone.", "bad") end
        if name == "" then return A.rule({ "brain" }, nil) end
        if type(now) == "table" then return A.rule({ "brain", 1 }, name) end
        A.rule({ "brain" }, name)
      end })
    headed(out, A.rule_keys.brain, Words.ORDER.brain, { "brain" }, "brain", lives)
  end

  function ROWS.spawn(out)
    if type(raw().spawn) ~= "table" and not (A.doc.under and A.doc.under.spawn) then
      out[#out + 1] = { kind = "text", text = "It never comes by itself. Another mod or a few lines of code can call it in, or it comes with the waves:" }
      out[#out + 1] = { kind = "buttons", { "Let it come with the waves", { name = "waves", tip = "From wave 5 on, about every third wave brings one", click = function() A.rule({ "spawn" }, { waves = { 5, 999 }, chance = 0.33 }) end } } }
      return
    end
    headed(out, A.rule_keys.spawn, Words.ORDER.spawn, { "spawn" }, "spawn", A.doc.lives and A.doc.lives.spawn or {})
    out[#out + 1] = { kind = "buttons", { "It doesn't come by itself", { name = "no waves", click = function() A.rule({ "spawn" }, nil) end } } }
  end

  function ROWS.voice(out)
    out[#out + 1] = { kind = "text", text = "By occasion, or by the name of a move. A sound of the game by its name, or one a mod brings, my-beasts:howl." }
    local lives, names, more = A.doc.lives and A.doc.lives.voice or {}, { "idle", "alert", "hurt", "death", "step", "spotted" }, {}
    local function add(what, line)
      local place = "voice." .. what
      local own = at(raw(), { "voice", what })
      local live, usual = lives[what], A.rule_keys.voices[what] or {}
      local shown = type(own) == "table" and (own[1] or own.sound) or type(own) == "string" and own or live and live.sound or ""
      out[#out + 1] = { kind = "field", label = what, name = place, value = tostring(shown), changed = own ~= nil, bad = wrong(place), tip = line, names = function() return names_for("sound") end,
        clear = own ~= nil and function() A.rule({ "voice", what }, nil) end or nil,
        set = function(text)
          text = text:match("^%s*(.-)%s*$")
          if text == shown then return end
          if text == "" then return A.rule({ "voice", what }, nil) end
          if type(own) == "table" then return A.rule({ "voice", what, own.sound and "sound" or 1 }, text) end
          A.rule({ "voice", what }, text)
        end }
      if not (own or live) then return end
      local open = A.unfolded[place]
      out[#out + 1] = { kind = "item", deep = 1, name = place .. " more", label = (open and "- " or "+ ") .. "how it sounds", right = type(own) == "table" and "its own" or "usual", tip = "How loud, how high, how often", click = function() A.unfolded[place] = not open end }
      if not open then return end
      live = live or {}
      local volume = type(own) == "table" and (own.volume or own.sound) and "volume" or 2
      field(out, "volume", { "voice", what, volume }, place .. ".volume", { 1, 0, 4, "How loud, 1 is as recorded" }, live.volume, 2)
      field(out, "pitch", { "voice", what, "pitch" }, place .. ".pitch", { nil, A.any_range, nil, "How high, 1 is as recorded. Of two numbers it takes one between them each time" }, live.pitch, 2)
      field(out, "every", { "voice", what, "every" }, place .. ".every", { usual.every or 0, 0, 36000, "Seconds between two" }, live.every, 2)
      field(out, "chance", { "voice", what, "chance" }, place .. ".chance", { usual.chance or 1, 0, 1, "How likely, each time" }, live.chance, 2)
    end
    for _, what in ipairs(names) do add(what, A.rule_keys.voices[what][1]) end
    out[#out + 1] = { kind = "head", text = "WITH A MOVE" }
    for _, m in ipairs(A.doc.lives and A.doc.lives.moves or {}) do add(m.id, "When it warns before " .. m.id) more[m.id] = true end
    for what in pairs(type(raw().voice) == "table" and raw().voice or {}) do if not (A.rule_keys.voices[what] or more[what]) then add(tostring(what), "No move has this name") end end
  end

  local function entry(list, i, name) local m = list and list[i] return type(m) == "table" and (m.id or m[1] or m.type) or type(m) == "string" and m or name end
  local function moves_now() return raw().moves or under({ "moves" }) or { "strike" } end
  local function weapons_now() return raw().weapons or under({ "weapons" }) or {} end
  local function weapon_says(w)
    local gun = type(w) == "table" and w.gun
    return gun and "gun " .. (type(gun) == "table" and tostring(gun.like) or tostring(gun)) or type(w) == "table" and "blow with " .. tostring(w.with or "?") or "?"
  end
  local LINE = {}
  for _, g in ipairs(Words.MOVES) do for _, m in ipairs(g[2]) do LINE[m[1]] = m[2] end end

  local function type_of(m) return type(m) == "table" and (m[1] or m.type) or m end
  local function live_move(id) for _, m in ipairs(A.doc.lives and A.doc.lives.moves or {}) do if m.id == id then return m end end end

  -- The set of poses that move m shows.
  local function shown_by(m, live)
    local type, first = type_of(m), A.K.attacks and A.K.attacks[1]
    if live.verb then return live.verb end
    if type == "strike" or type == "flurry" then return first and first[1] or "strike" end
    return type == "drag" and live.to == "down" and "sink" or Words.SHOWS[type] or type
  end

  -- Moves another one up or down, copies it or takes it out: of moves or of weapons.
  local function list_buttons(out, what, i, now)
    local n = #now
    local function pick(k) if what == "moves" then A.move = k else A.weapon = k end end
    local function change(how, k) return function()
      step(nil, function(t) t[what] = t[what] or Edit.copy(now) how(t[what]) if #t[what] == 0 then t[what] = nil end end)
      pick(k)
      A.show_move()
    end end
    out[#out + 1] = { kind = "buttons",
      { "Up", { off = i == 1, tip = "Those further up are asked first", click = change(function(l) l[i], l[i - 1] = l[i - 1], l[i] end, i - 1) } },
      { "Down", { off = i == n, click = change(function(l) l[i], l[i + 1] = l[i + 1], l[i] end, i + 1) } },
      { "Copy", { tip = "The same once more, under a name of its own", click = change(function(l)
        local new = type(l[i]) == "table" and Edit.copy(l[i]) or { l[i] }
        if what == "moves" then
          local id, k = entry(l, i), 2
          local function taken(name) for j in ipairs(l) do if entry(l, j) == name then return true end end end
          while taken(id .. k) do k = k + 1 end
          new.id = id .. k
        end
        table.insert(l, i + 1, new)
      end, i + 1) } },
      { "Take out", { name = "take out", off = what == "moves" and n == 1, tip = n == 1 and "A creature has at least one move" or nil, click = change(function(l) table.remove(l, i) end, nil) } } }
  end

  function ROWS.moves(out)
    local list = moves_now()
    local i = A.move
    if not (i and list[i]) then
      out[#out + 1] = { kind = "text", text = "It tries them by itself, those further up first. When it does which one stands with each move, under use." }
      for k in ipairs(list) do
        local id, type = entry(list, k), type_of(list[k])
        out[#out + 1] = { kind = "item", label = id, right = LINE[type] or "made in code", name = "open " .. id, bright = true, bad = wrong(id), tip = LINE[type], click = function() A.move = k A.show_move() end }
      end
      out[#out + 1] = { kind = "buttons", { "Add a move", { name = "add move", on = true, click = function() A.new_form("move") end } } }
      return
    end
    local id, type = entry(list, i), type_of(list[i])
    local keys, any = A.rule_keys.move[type], A.any_move
    out[#out + 1] = { kind = "text", text = (LINE[type] or "This move is made in code. Its own keys stand in the code that makes it") .. "." }
    list_buttons(out, "moves", i, list)
    local live, path = live_move(id) or {}, { "moves", i }
    local set = shown_by(list[i], live)
    if A.falls[set] then
      out[#out + 1] = { kind = "item", label = "Its poses: " .. set, right = A.falls[set] ~= set and "not made, shows " .. A.falls[set] or "go there", name = "poses of " .. id, bright = true,
        tip = "The set of poses this move shows. A click opens it", click = function() A.choose(set) end }
    end
    local twice = false
    for k in ipairs(list) do twice = twice or k ~= i and type_of(list[k]) == type end
    if twice or id ~= type then
      out[#out + 1] = { kind = "field", label = "id", name = id .. ".id", value = id, changed = id ~= type, tip = "Its name where several of a kind have to be told apart, for voices and code",
        set = function(text)
          for k in ipairs(list) do if entry(list, k) == text and text ~= id then return A.say(("There is a move called %s already."):format(text), "bad") end end
          if text ~= "" and text ~= id then A.rule({ "moves", i, "id" }, text ~= type and text or nil) end
        end }
    end
    -- its own keys first, then those that every move has
    local own = {}
    for _, name in ipairs(sorted(keys or {})) do if not any[name] or name == "damage" and keys[name][1] then own[#own + 1] = name end end
    if #own > 0 then
      out[#out + 1] = { kind = "head", text = type:upper() }
      fields(out, keys, own, path, id, live, 0)
    end
    headed(out, keys or any, Words.ORDER.any, path, id, live, own)
  end

  function ROWS.weapons(out)
    local list = weapons_now()
    local i = A.weapon
    if not (i and list[i]) then
      out[#out + 1] = { kind = "text", text = "A gun fires beside whatever else it does. A blow gives strike other numbers for one limb." }
      for k, w in ipairs(list) do
        out[#out + 1] = { kind = "item", label = "weapon " .. k, right = weapon_says(w), name = "open weapon " .. k, bright = true, bad = wrong("weapon " .. k),
          click = function() A.weapon = k A.show_move() end }
      end
      local function add(new) return function()
        local n = #list + 1
        step(nil, function(t) t.weapons = t.weapons or Edit.copy(list) t.weapons[n] = new end)
        A.weapon = n
        A.show_move()
      end end
      out[#out + 1] = { kind = "buttons", { "Add a gun", { name = "add gun", on = true, off = #list >= 8, click = add({ gun = "mg42", burst = 5, every = 3 }) } }, { "Add a blow", { name = "add blow", off = #list >= 8, click = add({ blow = { damage = { 15, 40 } } }) } } }
      return
    end
    list_buttons(out, "weapons", i, list)
    -- a gun has no use for the numbers of a blow, nor a blow for those of a gun
    local w, keys = type(list[i]) == "table" and list[i] or {}, {}
    for key, d in pairs(A.rule_keys.weapon) do if not w.blow and not w.gun or w.gun and key ~= "blow" or w.blow and (key == "blow" or key == "with") then keys[key] = d end end
    headed(out, keys, Words.ORDER.weapon, { "weapons", i }, "weapon " .. (type(list[i]) == "table" and list[i].id or i), A.doc.lives and A.doc.lives.weapons and A.doc.lives.weapons[i] or {})
  end

  -- The screen ---------------------------------------------------------------------------------------------------------

  function A.open_rules(section)
    if not A.doc.ruled then return end
    A.section, A.move, A.weapon = section, nil, nil
    if A.mode ~= "rules" then A.go("rules") else A.show_move() end
  end

  function A.move_names()
    local out = {}
    for i in ipairs(moves_now()) do out[i] = tostring(entry(moves_now(), i)) end
    return out
  end

  -- For the list on the left: the sections, and the moves and weapons of the one that is open.
  function A.rule_list()
    local rows = {}
    for _, s in ipairs(SECTIONS) do
      local on = A.section == s[1]
      local what = s[1] == "moves" and moves_now() or s[1] == "weapons" and weapons_now() or nil
      rows[#rows + 1] = { text = s[2], deep = 1, on = on and not (A.move or A.weapon), right = what and #what > 0 and tostring(#what) or nil, name = "rules " .. s[1], tip = s[3], click = function() A.open_rules(s[1]) end }
      if on and what then
        for i in ipairs(what) do
          local name = s[1] == "moves" and tostring(entry(what, i)) or "weapon " .. i
          rows[#rows + 1] = { text = name, deep = 2, right = s[1] == "weapons" and weapon_says(what[i]) or nil, on = (s[1] == "moves" and A.move or A.weapon) == i, name = s[1] .. " " .. name, color = wrong(name) and C.bad or nil,
            click = function() if s[1] == "moves" then A.move = i else A.weapon = i end A.show_move() end }
        end
      end
    end
    return rows
  end

  -- The move that is open is played in the middle, as its set has it.
  local shown_as
  function A.show_move()
    local list = A.mode == "rules" and A.section == "moves" and A.move and moves_now()
    local m = list and list[A.move]
    local id = m and entry(list, A.move)
    -- another circle round it needs another size of the picture
    local as = tostring(A.section) .. tostring(id or A.weapon)
    if A.mode == "rules" and as ~= shown_as then A.fit_next = true end
    shown_as = as
    A.playing = nil
    if A.mode ~= "rules" then return end
    A.set, A.frame = "idle", 1
    if m then
      local verb = shown_by(m, live_move(id) or {})
      A.set = A.falls[verb] and verb or "idle"
    end
    A.raw, A.shown = A.doc:expanded(A.set), A.falls[A.set] or A.set
    A.count = (A.K.sets[A.shown] or A.K.sets.strike).n
    A.show()
    if m then A.play(true) end
  end

  local go = A.go
  function A.go(mode)
    go(mode)
    if mode == "rules" then
      A.section = A.section or "body"
      A.show_move()
    end
  end

  function A.draw_rules(x, y, w, h)
    local title, back = "Rules", nil
    for _, s in ipairs(SECTIONS) do if s[1] == A.section then title = s[2] end end
    if A.section == "moves" and A.move and moves_now()[A.move] then title, back = tostring(entry(moves_now(), A.move)), "All moves" end
    if A.section == "weapons" and A.weapon and weapons_now()[A.weapon] then title, back = "weapon " .. A.weapon, "All weapons" end
    UI.text(title, x, y, w - 110, nil, nil, UI.big)
    if back then UI.button(back, x + w - 104, y - 1, 100, { click = function() A.move, A.weapon = nil, nil A.show_move() end }) end
    y, h = y + 28, h - 28
    local file = A.doc.ruled
    local rows = {}
    if file.locked then
      rows[1] = { kind = "text", color = C.set, text = ("creature.lua can't be changed here, for %s. You see what it comes to. Change it in a text editor: the workshop reads it again when you save."):format(file.locked) }
    end
    local as_text = A.show_text and { kind = "buttons", { "Open creature.lua as text", { name = "as text", tip = "In QM Engine's text editor. What you save there is read again here", click = function() A.show_text(file.path) end } } }
    if file.locked then rows[#rows + 1] = as_text end
    if A.doc.coded then rows[#rows + 1] = { kind = "text", text = "It has code in rules.lua as well. What that says isn't shown here, and counts before what stands here." } end
    local told = #rows
    ROWS[A.section or "body"](rows)
    if file.locked then
      local function dead() A.say("creature.lua can't be changed here: " .. file.locked .. ".", "bad") end
      for i = told + 1, #rows do
        local r = rows[i]
        if r.set then r.set = dead end
        if r.clear then r.clear = dead end
        if r.kind == "buttons" then for _, b in ipairs(r) do b[2].off = true end end
      end
    end
    if lg.inside then
      if not file.locked and (A.section or "body") == "general" then rows[#rows + 1] = as_text end
      return UI.rows("rules", x, y, w, h, rows)
    end
    -- What the key under the mouse means, in full, at the foot.
    local foot = 74
    A.over_key = nil
    UI.rows("rules " .. tostring(A.section) .. tostring(A.move or A.weapon or ""), x, y, w, h - foot, rows)
    local over = UI.at(UI.x, UI.y)
    local tip = "Bright is what creature.lua says itself. The rest is as it usually is."
    for _, r in ipairs(rows) do
      if over and r.name and (over.label == r.name or r.kind == "range" and over.label and over.label:sub(1, -2) == r.name) then tip, A.over_key = r.tip or tip, r end
    end
    UI.color(C.line)
    lg.rectangle("fill", x - 2, y + h - foot + 6, w + 4, 1)
    for i, line in ipairs(select(2, UI.small:getWrap(UI.readable(tip), w))) do
      if i <= 4 then UI.text(line, x, y + h - foot + 10 + (i - 1) * 15, nil, A.over_key and A.over_key.bad and C.bad or C.text, nil, UI.small) end
    end
  end

  -- What a number means on the ground -----------------------------------------------------------------------------------

  -- { radius, what, tone, arc in degrees or nil, ahead }: circles round the body, those of the move that is open or of the brain.
  local function rings()
    local lives, out = A.doc and A.doc.lives, {}
    if not lives then return out end
    local r = lives.body.r
    local function ring(radius, text, tone, arc, ahead) if type(radius) == "number" and radius > 0 then out[#out + 1] = { radius, text, tone, arc, ahead or 0 } end end
    ring(r, nil, C.text)
    local m = A.section == "moves" and A.move and live_move(entry(moves_now(), A.move))
    if m then
      local range = m.use and m.use.range
      if range then
        if range[1] > 0 then ring(r + range[1], "from " .. UI.shown(range[1]), C.good) end
        ring(r + range[2], "it does it up to " .. UI.shown(range[2]), C.good)
      end
      if m.reach then ring(r + m.reach, "reach " .. UI.shown(m.reach), C.bad, m.arc) end
      if m.radius then ring(m.type == "burst" and r + m.radius or m.radius, "radius " .. UI.shown(m.radius), C.bad, nil, m.type == "slam" and m.ahead) end
      -- some reach that far from the edge of the body, the rest from its middle
      if m.far then ring((m.type == "tongue" or m.type == "spray" or m.type == "charge") and r + m.far or m.far, "far " .. UI.shown(m.far), C.set, m.width) end
    elseif A.section == "body" then ring(r + lives.body.reach, "reach " .. UI.shown(lives.body.reach), C.bad)
    elseif A.section == "brain" and lives.brain.range > 0 then ring(lives.brain.range, "it keeps " .. UI.shown(lives.brain.range) .. " away", C.set)
    elseif A.section == "weapons" and A.weapon and lives.weapons and lives.weapons[A.weapon] and lives.weapons[A.weapon].gun then
      local w = lives.weapons[A.weapon]
      ring(w.range, "it fires up to " .. UI.shown(w.range), C.bad, not w.turns and w.arc or nil)
      if w.closest and w.closest > 0 then ring(r + w.closest, "from " .. UI.shown(w.closest), C.good) end
    end
    -- the number under the mouse, when it is one of pixels
    local k = A.over_key
    if k and k.kind == "number" and type(k.value) == "number" and k.tip:find("[Pp]ixels") and not k.tip:find("a second") and k.value > 0 then
      ring(k.tip:find("edge") and r + k.value or k.value, k.label .. " " .. UI.shown(k.value), C.set)
    end
    return out
  end

  -- How far the picture has to reach: over the circles that are always there.
  function A.farthest()
    A.over_key = nil
    local far = 0
    for _, c in ipairs(rings()) do far = max(far, c[1] + math.abs(c[5])) end
    return far + 12
  end

  function A.draw_ranges()
    local z, x, y = View.zoom, View.to_screen(0, 0)
    lg.setLineWidth(1.5)
    for i, c in ipairs(rings()) do
      local cx, cy, radius = x, y + c[5] * z, c[1] * z
      UI.color(c[3], i == 1 and 0.5 or 0.85)
      if c[4] and c[4] < 360 then
        local half = math.rad(c[4]) / 2
        lg.arc("line", "pie", cx, cy, radius, math.pi / 2 - half, math.pi / 2 + half, 48)
        UI.color(c[3], 0.10)
        lg.arc("fill", "pie", cx, cy, radius, math.pi / 2 - half, math.pi / 2 + half, 48)
      else
        lg.circle("line", cx, cy, radius, 72)
      end
      if c[2] then
        -- on the ring's right shoulder, each a little further round than the last
        local a = -math.pi / 4 + (i - 2) * 0.32
        local tx, ty = cx + math.cos(a) * radius + 6, cy + math.sin(a) * radius - 8
        local wide = UI.width(c[2], UI.small)
        tx, ty = max(View.x + 6, min(tx, View.x + View.w - wide - 8)), max(View.y + 42, min(ty, View.y + View.h - 18))
        lg.setColor(0, 0, 0, 0.55)
        lg.rectangle("fill", tx - 4, ty - 1, wide + 8, 16, 3)
        UI.text(c[2], tx, ty, nil, c[3], nil, UI.small)
      end
    end
    lg.setLineWidth(1)
  end

  -- A new move, picked from all there are -------------------------------------------------------------------------------

  function A.add_move(type)
    local list = moves_now()
    local n, new, twice = #list + 1, { type }, 0
    for k in ipairs(list) do if type_of(list[k]) == type then twice = twice + 1 end end
    if twice > 0 then new.id = type .. twice + 1 end
    -- what it can't do without
    if type == "spawn" or type == "launch" then
      for _, c in ipairs(A.list) do if c.what == "creature" and c.name ~= A.doc.name then new.kind = c.name break end end
      new.kind = new.kind or A.doc.name
    elseif type == "grow" or type == "hatch" or type == "change" then new.to = next(A.doc.data.forms or {}) or A.doc.name end
    local ok = step(nil, function(t)
      t.moves = t.moves or Edit.copy(list)
      t.moves[n] = next(new, 1) and new or type
    end)
    if ok then
      A.section, A.move = "moves", n
      A.show_move()
      A.reveal = true
    end
    return ok
  end

  -- The keys every move has: those of one that has none of its own.
  local function read_any()
    A.any_move = A.rule_keys.add_move("(none)")
    A.rule_keys.move["(none)"] = nil
    A.any_range = A.any_move.damage[2]
  end
  local load_rig = A.load_rig
  function A.load_rig(...)
    local rig = load_rig(...)
    read_any()
    return rig
  end
end
