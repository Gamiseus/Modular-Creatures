-- Looks through a pack: everything that is misspelt, missing or can't be, with its file and what to do.
return function(Rig)
  -- What a creature.lua may hold besides what a plan has.
  local CREATURE = { plan = true, body = true, brain = true, moves = true, weapons = true, seats = true, voice = true, spawn = true,
    hold = true, was = true, rules = true, forms = true, bodies = true, on_think = true, on_hurt = true }

  -- Values that hang on a setting, at their default.
  local function plain(v)
    if type(v) ~= "table" then return v end
    if type(v.option) == "string" then return plain(v.default) end
    local new = {}
    for k, x in pairs(v) do new[k] = plain(x) end
    return new
  end

  -- What lies under every creature of a pack, and what a creature says itself, as the game puts them together.
  Rig.DEFAULTS = "creatures/defaults.lua"
  local function copy(v)
    if type(v) ~= "table" then return v end
    local new = {}
    for k, x in pairs(v) do new[k] = copy(x) end
    return new
  end
  -- Keys one by one, a list as a whole.
  local function lay(base, over)
    for k, v in pairs(over) do
      if type(v) == "table" and type(base[k]) == "table" and #v == 0 and #base[k] == 0 then lay(base[k], v)
      else base[k] = copy(v) end
    end
    return base
  end
  -- brain = "hunter" and { "hunter", nerve = 50 } become { preset = "hunter", nerve = 50 }.
  local function brain_named(t)
    if type(t.brain) == "string" then t.brain = { preset = t.brain }
    elseif type(t.brain) == "table" and t.brain[1] then t.brain.preset, t.brain[1] = t.brain[1], nil end
    return t
  end
  -- A new table: `t`, a creature as it is written, over `defaults` or over nothing. Settings are at their default.
  function Rig.laid(defaults, t)
    return brain_named(plain(lay(brain_named(copy(defaults or {})), brain_named(copy(t)))))
  end
  -- The file a key of a creature is written in. layers: { file, table }, the uppermost first; nil: in none of them.
  function Rig.source_of(layers, section, key)
    if section and section:find("%.lua$") then return section end      -- known already
    for _, layer in ipairs(layers) do
      local v = layer[2][section or ""]
      if key and type(v) == "table" and #v == 0 then v = v[key] end
      if v ~= nil then return layer[1] end
    end
    for _, layer in ipairs(layers) do if layer[1]:find("creature.lua", 1, true) then return layer[1] end end
  end

  -- The rules ----------------------------------------------------------------------------------------------------------

  local heard                -- function(text, section, key) while a creature is looked at
  -- The keys of the rules from lua/keys.lua: `make` is what that file returns. It needs no game, only somebody to tell.
  function Rig.read_keys(make)
    local C = { Rig = Rig, host = { warn = function() end } }
    make(C)
    function C.Keys.say(_, text, section, key) if heard then heard(text, section, key) end end
    return C.Keys
  end

  --- Whether a compiled creature has that part, limb or group.
  function Rig.has_limb(K, name)
    return K.index[name] ~= nil or K.limbs[name] ~= nil or K.groups[name] ~= nil or K.named[name] ~= nil or Rig.parse(K.defs, name) ~= nil
  end

  -- The text of every Lua file of a pack.
  local function lua_of(pack)
    local texts = {}
    local function look(folder, deep)
      for _, name in ipairs(Rig.host.list(pack, folder) or {}) do
        local path = folder == "" and name or folder .. "/" .. name
        if name:sub(-1) == "/" then
          if deep < 6 then look(path:sub(1, -2), deep + 1) end
        elseif name:find("%.lua$") then texts[#texts + 1] = Rig.host.read(pack, path) end
      end
    end
    look("", 0)
    return texts
  end
  -- What a pack makes in code, moves with register_move and creatures with define, by the names in these calls; no data file
  -- says so. Second: whether there is a call whose name can't be read there.
  local function made_in_code(pack, call)
    local names, unread = {}, false
    for _, text in ipairs(lua_of(pack)) do
      for at, after in text:gmatch("()%f[%w_]" .. call .. "()%f[^%w_]") do
        -- not in a line that is a note
        if not text:sub(1, at - 1):match("[^\n]*$"):find("--", 1, true) then
          local _, move = text:match("^%s*%(%s*([\"'])([^\"'\n]+)%1%s*,", after)
          if move then names[move] = true else unread = true end
        end
      end
    end
    return names, unread
  end

  local function names_of(t)
    local names = {}
    for name in pairs(type(t) == "table" and t or {}) do if type(name) == "string" then names[#names + 1] = name end end
    table.sort(names)
    return names
  end

  -- What a creature has itself, for Keys.names: goes into `world`. of(kind) gives the compiled creature.
  function Rig.own_names(world, of)
    local function joined(...)
      local all = {}
      for _, t in ipairs({ ... }) do for name in pairs(t) do all[name] = true end end
      return all
    end
    function world.limb(name, kind) return Rig.has_limb(of(kind), name) end
    function world.names.limb(kind) local K = of(kind) return joined(K.limbs, K.groups, K.named) end
    function world.set(name, kind) return Rig.has_set(of(kind), name) end
    function world.names.set(kind, but)
      local names = Rig.set_names(of(kind))
      if but then names[but], names[but .. "2"] = nil, nil end
      return names
    end
    function world.socket(name, kind) return Rig.has_socket(of(kind), name) end
    function world.names.socket(kind) return Rig.socket_names(of(kind)) end
    function world.picture(name, kind)
      return kind.folder ~= nil and Rig.host.read(kind.pack, kind.folder .. "/" .. name) ~= nil and not Rig.spelled(kind.pack, kind.folder, name)
    end
    function world.names.picture(kind)
      local names = {}
      for _, name in ipairs(kind.folder and Rig.host.list(kind.pack, kind.folder) or {}) do if name:find("%.png$") then names[name] = true end end
      return names
    end
    -- Sets under names that nothing shows by itself, and that stand in quotes nowhere in the pack.
    function world.loose_sets(kind)
      local K, loose, texts = of(kind), {}, nil
      for _, name in ipairs(names_of(K.sets)) do
        local set, stem = K.sets[name], name:match("^(.+)2$") or name
        local own = set.file == (K.folder or K.id) .. "/creature.lua" or K.folder and set.file == K.folder .. "/poses.lua"
        if own and not set.made and not set.over and not Rig.FALL[stem] and stem ~= "hurt" and not stem:find("^dead") and not stem:find("^fire%d$") then
          texts = texts or lua_of(K.pack)
          -- "howl", and "howl:1" in a pose; "howl2" is the same turned round.
          local asked, quoted = not K.folder, "[\"']" .. stem:gsub("%p", "%%%0") .. "2?[\"':]"
          for _, text in ipairs(texts) do asked = asked or text:find(quoted) end
          if not asked then loose[#loose + 1] = { name, set.file } end
        end
      end
      return loose
    end
  end

  -- ' It belongs in body.' for a key of one of these, or nil.
  local function home(key, keys)
    local places = {}
    for _, section in ipairs({ "body", "brain", "spawn" }) do
      if keys and keys[section] and keys[section][key] then places[#places + 1] = section end
    end
    return #places > 0 and (" It belongs in %s."):format(table.concat(places, " or ")) or nil
  end

  -- Names that are no settings, at the top of a creature and in body, brain, spawn and voice: tell(text, section, key) for each.
  function Rig.unknown(all, keys, tell)
    local known = Rig.copy(CREATURE)
    for key in pairs(Rig.KEYS.plan) do if key ~= "like" then known[key] = true end end
    for _, key in ipairs(names_of(all)) do
      if not known[key] then tell(('"%s" is not a setting.%s'):format(key, home(key, keys) or Rig.nearest(key, known)), key) end
    end
    if not keys then return end
    local voices = Rig.copy(keys.voices or {})
    for name in pairs(keys.move or {}) do voices[name] = true end
    for _, m in ipairs(type(all.moves) == "table" and all.moves or {}) do
      local name = type(m) == "table" and (m.id or m.type or m[1])
      if type(name) == "string" then voices[name] = true end
    end
    local sections = { body = keys.body, brain = keys.brain, spawn = keys.spawn, voice = keys.voices and voices }
    for _, section in ipairs(names_of(sections)) do
      for _, key in ipairs(names_of(all[section])) do
        if sections[section][key] == nil and not (section == "brain" and key == "preset") then
          local where = section ~= "voice" and (home(key, keys) or known[key] and (" It belongs beside %s, not in it."):format(section))
          tell(('"%s.%s" is not a setting.%s'):format(section, key, where or Rig.nearest(key, sections[section])), section, key)
        end
      end
    end
  end

  -- What there is by name, as far as the files of the open packs tell. Sounds, explosions and buffs only the game knows.
  local function names_in(K, forms)
    forms = type(forms) == "table" and forms or {}
    local world, open = { names = {} }, {}
    for _, p in ipairs(Rig.host.packs()) do open[p.id] = true end
    function world.pack(id) return open[id] end
    function world.creature(id)
      local pack, name, form = id:match("^([^:]+):([^/]+)/?(.*)$")
      if not open[pack] then return nil end
      if id:match("^[^/]+") == K.id:match("^[^/]+") and forms[form] then return true end
      local t = Rig.data(pack, "creatures/" .. name .. "/creature.lua")
      if t then return form == "" or type(t.forms) == "table" and t.forms[form] ~= nil end
      local made, unread = made_in_code(pack, "define")
      if made[id] or Rig.host.read(pack, "creatures/" .. name .. "/creature.lua") then return true end
      if unread then return nil end
      return false
    end
    function world.names.creature()
      local names = {}
      for _, entry in ipairs(Rig.host.list(K.pack, "creatures") or {}) do if entry:sub(-1) == "/" then names[entry:sub(1, -2)], names[K.pack .. ":" .. entry:sub(1, -2)] = true, true end end
      for form in pairs(forms) do names[form] = true end
      return names
    end
    Rig.own_names(world, function() return K end)
    return world
  end
  Rig.names_in = names_in

  -- Values that hang on an option which the mod doesn't have: tell(text, section, key) for each.
  function Rig.no_option(pack, t, tell)
    local known
    local function walk(v, path, section, key, listed)
      if type(v) ~= "table" then return end
      if type(v.option) == "string" then
        if not known then
          known = {}
          for id in ("\n" .. (Rig.host.read(pack, "config.toml") or "")):gmatch("\n%s*id%s*=%s*[\"']([^\"'\r\n]+)") do known[id] = true end
        end
        if not known[v.option] then tell(('"%s": there is no option "%s" in config.toml.%s'):format(path, v.option, Rig.nearest(v.option, known)), section, key) end
        return
      end
      for i, x in ipairs(v) do
        local name = type(x) == "table" and (x.id or x[1])
        walk(x, type(name) == "string" and name or path .. " " .. i, section, nil, true)
      end
      for _, name in ipairs(names_of(v)) do
        walk(v[name], path == "" and name or path .. "." .. name, section or name, section and not listed and (key or name) or nil, listed)
      end
    end
    walk(t, "")
  end

  -- What compiling said. A name and sides that can't be used are left to the rules, which say it with more words.
  local function pass_on(messages, say, keys)
    for _, m in ipairs(messages) do
      if not (keys and keys.fill and (m.text:find('^"name" needs') or m.text:find('^"sides" needs'))) then say(m.level, m.file, m.text) end
    end
  end

  -- One creature or form: `all` is everything it has, `file` gives the file a section or key of it stands in.
  local function rules(K, all, keys, say, file, forms)
    if not keys.fill then return end

    -- The values, looked at by the very code that does it in the game.
    local kind = copy(all)
    kind.id, kind.pack, kind.folder, kind.facts = K.id, K.pack, K.folder, copy(K.facts)
    local made, unread
    function heard(text, section, key)
      local level, move = "warning", text:match('^there is no move "(.-)"%.')
      if move and not made then made, unread = made_in_code(K.pack, "register_move") end
      if move and unread and not made[move] and not text:find("Did you mean", 1, true) then
        level, text = "note", text .. " This pack makes moves in code, so it may be one of those."
      end
      if not (move and made[move]) then say(level, file(section, key), text) end
    end
    local ok, err = pcall(function()
      keys.moves(kind)
      keys.fill(kind)
      keys.limit(kind)
      keys.names(kind, names_in(K, forms))
    end)
    heard = nil
    if not ok then say("error", file(), "its rules can't be used: " .. tostring(err):gsub("^[^:]*:%d+: ", "")) end
    return ok and kind or nil
  end

  -- The rules of a creature and of its forms. K: the compiled creature, nil when it can't live. t: as it is written. defaults: what the pack lays
  -- under it, or nil. keys: from Rig.read_keys; without `fill` in it only names are looked at. Gives back the creature with all its rules.
  function Rig.check_rules(K, folder, t, defaults, keys, say)
    local all = Rig.laid(defaults, t)
    local layers = { { folder .. "/creature.lua", Rig.laid(nil, t) }, defaults and { Rig.DEFAULTS, Rig.laid(nil, defaults) } }
    local function file(section, key) return Rig.source_of(layers, section, key) end
    local told = {}
    local function unknown(t)
      Rig.unknown(t, keys, function(text, section, key)
        if not told[text] then told[text] = true say("warning", file(section, key), text) end
      end)
    end
    unknown(all)
    if not (K and keys) then return end
    for _, layer in ipairs({ { folder .. "/creature.lua", t }, defaults and { Rig.DEFAULTS, defaults } }) do
      Rig.no_option(K.pack, layer[2], function(text) say("warning", layer[1], text) end)
    end
    local lives = rules(K, all, keys, say, file, all.forms)
    for _, name in ipairs(names_of(all.forms)) do
      local form = all.forms[name]
      if type(form) ~= "table" then say("warning", file("forms"), ('"forms.%s" needs a table.'):format(name))
      else
        form = lay(copy(all), brain_named(copy(form)))
        form.forms, form.was = nil, nil
        unknown(form)
        local F, messages = Rig.compile(K.id .. "/" .. name, form, K.folder)
        pass_on(messages, say, F and keys)
        if F then rules(F, form, keys, say, file, all.forms) end
      end
    end
    return lives
  end

  -- The names on the sheets of a creature, with the general ones they also stand for: "tail3L", "tail3", "tail".
  local function painted(K)
    local stems, any = {}, false
    for _, sheet in ipairs(K.sheets) do
      local t = Rig.data(sheet.pack, sheet.folder .. "/parts.lua")
      for name in pairs(t and type(t.pieces) == "table" and t.pieces or {}) do
        if type(name) == "string" then
          any = true
          local stem = Rig.side_of(name)
          stems[name] = true
          for n = 0, #stem:match("%d*$") do stems[stem:sub(1, #stem - n)] = true end
        end
      end
    end
    return stems, any
  end

  local function paintings(K, file, say)
    local stems, any = painted(K)
    if not any then
      say("note", file, "nothing is painted yet. Plain shapes stand in.")
      return
    end
    local known = {}
    for _, p in ipairs(K.parts) do
      known[p.art], known[p.base] = true, true
      if not stems[p.art] and p.art ~= p.base and not p.art:find("^top_") then      -- top_: the game's own guns
        say("warning", file, ('no sheet has a painting "%s" for "%s".%s A plain shape stands in.'):format(p.art, p.base, Rig.nearest(p.art, stems)))
      elseif not stems[p.art] and not K.rest[p.index].hide then
        say("note", file, ('no painting for "%s" yet. A plain shape stands in.'):format(p.base))
      end
    end
    for _, a in ipairs(K.arts) do
      known[a.art] = true
      local found = stems[a.art]
      for _, i in ipairs(a.parts) do found = found or stems[K.parts[i].art .. "@" .. a.art] or stems[K.parts[i].art .. a.art] end
      if not found and not a.art:find("^top_") then
        say("warning", a.file, ('%s: no sheet has a painting "%s".%s'):format(a.where, a.art, Rig.nearest(a.art, stems)))
      end
    end
    -- Names on its own sheet that nothing asks for.
    local own = K.sheets[1]
    local path = own.folder .. "/parts.lua"
    local t, err, missing = Rig.data(own.pack, path)
    if not t and not missing then say("error", path, err) end
    for name in pairs(t and type(t.pieces) == "table" and t.pieces or {}) do
      local whole = tostring(name)
      local stem = Rig.side_of(whole:match("^([^@]+)") or whole)
      if not (known[whole] or known[stem] or known[stem:match("^(.-)%d*$")] or Rig.parse(K.defs, stem)) then
        say("warning", path, ('nothing asks for the painting "%s".%s'):format(whole, Rig.nearest(whole, known)))
      end
    end
  end

  -- A list of { level, file, text }: "error" can't be used, "warning" takes its default, "note" is only not done yet.
  -- keys: those of the rules (Rig.read_keys), when they are to be looked at too.
  function Rig.check(pack, keys)
    local list, say = Rig.messages()
    local function folders(kind)
      local names = {}
      for _, entry in ipairs(Rig.host.list(pack, kind) or {}) do
        if entry:sub(-1) == "/" then names[#names + 1] = entry:sub(1, -2) end
      end
      table.sort(names)
      return names
    end
    local function compiled(id, t, folder)
      local K, messages = Rig.compile(id, t, folder)
      pass_on(messages, say, folder and K and keys)
      return K
    end

    for _, name in ipairs(folders("plans")) do compiled(pack .. ":" .. name, { plan = name }) end

    local defaults, wrong, missing = Rig.data(pack, Rig.DEFAULTS)
    if not defaults and not missing then say("error", Rig.DEFAULTS, wrong) end
    for _, name in ipairs(folders("creatures")) do
      local folder = "creatures/" .. name
      local file = folder .. "/creature.lua"
      local t, err = Rig.data(pack, file)
      if not t then say("error", file, err)
      else
        local K = compiled(pack .. ":" .. name, Rig.laid(defaults, t), folder)
        local lives = Rig.check_rules(K, folder, t, defaults, keys, say)
        if K then
          for _, base in ipairs({ "idle", "walk", "strike", "dead" }) do
            local set = Rig.find_set(K, base)
            local blow = base == "strike" and K.attacks[1][1] ~= "strike"
            local never = base == "walk" and lives and lives.body.rooted
            if (set.made or set.name ~= base) and not blow and not never then
              say("note", file, ('there is no set "%s" yet. %s'):format(base, ({ idle = "It stands at rest.", walk = "It slides along as it stands.",
                strike = "The body jumps at its foe.", dead = "Its corpse stands." })[base]))
            end
          end
          paintings(K, file, say)
        end
      end
    end
    return list
  end
end
