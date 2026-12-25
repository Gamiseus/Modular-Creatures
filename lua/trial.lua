-- For people who make creatures, while the option test_panel is on: a panel over the battle that calls creatures in and has
-- them do their moves, and a look at the packs' files, so a saved one counts at once. While it is off nothing of this runs.
return function(C)
  local Field, host = C.Field, C.host
  local lg = love.graphics
  local min, max, floor, cos, sin, pi = math.min, math.max, math.floor, math.cos, math.sin, math.pi
  local ID = C.MOD .. ":trial"
  local on, ready = false, false

  -- The files. ----------------------------------------------------------------------------------------
  local keys, at, due, last = {}, 0, 0, 0
  local changed = {}               -- by "pack:path": what stands there now, and since when it does
  local function stands(key)
    local pack, path = key:match("^([^:]+):(.*)$")
    if path == "creatures/" then return host.names(pack) end
    return QM.Files.read(pack, path) or false
  end
  local list_them, read_again
  -- A few files a frame, all of them in about 0.8 seconds.
  local function look()
    local files, t = host.files, love.timer.getTime()
    due, last = min(6, due + min(0.1, t - last) * #keys / 0.8), t
    while due >= 1 or #keys == 0 do
      due, at = max(0, due - 1), at + 1
      if at > #keys then
        at, keys = 1, {}
        for key in pairs(files) do keys[#keys + 1] = key end
        if #keys == 0 then return end
      end
      local key = keys[at]
      if files[key] == true then files[key] = stands(key)
      elseif not changed[key] and files[key] ~= nil then
        local text = stands(key)
        if text ~= files[key] then changed[key] = { text = text, t = t } end
      end
    end
    if next(changed) == nil then return end
    -- A program may still be writing it: it counts once it has stayed the same for a moment.
    local still = true
    for key, c in pairs(changed) do
      if t - c.t < 0.2 then still = false
      elseif not c.sure then
        local text = stands(key)
        if text == files[key] then changed[key] = nil
        elseif text == c.text then c.sure = true
        else c.text, c.t, still = text, t, false end
      end
    end
    if not still or next(changed) == nil then return end
    -- By pack: true for all of it, or the folders of the creatures whose own files changed. A few of them take a tenth of the time.
    local packs, same_paintings = {}, true
    for key in pairs(changed) do
      local pack, path = key:match("^([^:]+):(.*)$")
      local name, file = path:match("^creatures/([^/]+)/(.+)$")
      if not name then packs[pack] = true
      elseif packs[pack] ~= true then
        packs[pack] = packs[pack] or {}
        packs[pack][name] = true
      end
      same_paintings = same_paintings and name ~= nil and (file == "creature.lua" or file == "poses.lua" or file == "rest.lua" or file == "rules.lua")
    end
    -- Those who use a plan or a sheet of that pack as well.
    for id, K in pairs(C.Rig.kinds) do
      for _, sheet in ipairs(K.sheets) do if packs[sheet.pack] == true then packs[id:match("^[^:]+")] = true break end end
    end
    for pack, only in pairs(packs) do C.reload(pack, only ~= true and only or nil, same_paintings) end
    -- What nobody read this time isn't new a second time.
    for key, c in pairs(changed) do
      files[key] = c.text
      changed[key] = nil
    end
    list_them()
  end

  -- What the panel knows. -------------------------------------------------------------------------------
  local rows, top = {}, 0          -- the list: { name, id } or, for a pack, { name }; how many are scrolled away
  local chosen, faces = nil, {}
  local tab, side, count = 1, "axis", 1
  local aiming, latest, answer     -- "call" or "targets"; the last one called in; what a move said
  local circles, pointed = false, nil
  local lines_top = 0

  function list_them()
    rows, faces = {}, {}
    local names, ids = {}, {}
    for _, m in ipairs(host.packs()) do names[m.id] = m.name end
    for id in pairs(C.kinds) do ids[#ids + 1] = id end
    table.sort(ids)
    local pack
    for _, id in ipairs(ids) do
      local kind, first, form = C.kinds[id], id:match("^([^/]+)/?(.*)$")
      local name = (C.kinds[first] or kind).name
      if name == first then name = first:match(":(.+)$") end
      if kind.pack ~= pack then
        pack = kind.pack
        rows[#rows + 1] = { name = names[pack] or pack }
      end
      rows[#rows + 1] = { name = form ~= "" and name .. " / " .. form or name, id = id }
    end
    if not C.kinds[chosen] then chosen = ids[1] end
  end
  function read_again()
    C.reload()
    list_them()
  end

  -- The selected creature, else the last one called in, else any the panel called in.
  local function living()
    local best
    for _, s in ipairs(C.list()) do
      if s.selected == true then return s end
      if s == latest or best ~= latest and s.creatureTrial then best = s end
    end
    return best
  end
  local function nearest_foe(s)
    local best, least
    C.near(s.x, s.y, 3000, nil, function(m, d)
      if m ~= s and Field.hostile(s, m) and (not least or d < least) then best, least = m, d end
    end)
    return best
  end
  local PHASES = { go = "%s: on its way", face = "%s: it turns", warn = "%s: it warns", act = "%s: it acts", recover = "%s: it recovers" }
  local function doing(s)
    local c, b = s.creature, Field.body(s)
    if c.move then return (PHASES[c.move.phase] or "%s"):format(c.move.id) end
    if c.freeze then return "Frozen" end
    if c.rides then return "Riding" end
    if c.zone == "held" or c.zone == "inside" then return "Held" end
    if s.confused > 0 or b.stagger then return "Stunned" end
    if b.cower then return "Cowering under fire" end
    if c.asleep then return "Asleep" end
    if b.mood == "afraid" then return "Running away" end
    if c.order then return "Going where it was sent" end
    if c.foe then
      for _, m in ipairs(player.deployedTroops) do if m.id == c.foe then return ("After %s"):format(m.name) end end
      return "After a foe"
    end
    return "At rest"
  end

  -- What it does. -----------------------------------------------------------------------------------------
  -- fn puts soldiers into the battle: they are the panel's to clear away, and seen at once.
  local function put(fn)
    local troops = player.deployedTroops
    local n = #troops
    fn()
    for i = n + 1, #troops do troops[i].creatureTrial, troops[i].flagged = true, 999 end
    return troops[n + 1]
  end
  local function call_in(x, y)
    latest, answer = put(function()
      C.spawn(chosen, x, y, { side = side, control = side == "allied" or nil, n = count > 1 and count or nil, pack = count == 6 })
    end), nil
  end
  -- Five soldiers of the other side who stay where they are.
  local function targets(x, y)
    for i = 0, 4 do
      local tx, ty = x + cos(i * 2 * pi / 5) * 35, max(10, y + sin(i * 2 * pi / 5) * 35)
      local s = put(function() if side == "axis" then createGrunt(tx, ty) else spawnAxisTroops(tx, ty, "") end end)
      if s then
        s.x, s.y, s.targetx, s.targety, s.creatureAsked = tx, ty, tx, ty, true
        QM.AI.plan(s, { { hold = 1e6 } }, { contact = "hold" })
      end
    end
  end
  local function clear()
    if aiming then QM.Hud.cancel() end
    local ours, more = {}, true
    -- What they brought into the world goes with them.
    while more do
      more = false
      for _, s in ipairs(player.deployedTroops) do
        if not ours[s.id] and (s.creatureTrial or s.creature and s.creature.mother and ours[s.creature.mother]) then ours[s.id], more = s, true end
      end
    end
    for _, s in pairs(ours) do if s.dead == 0 then Field.off(s) end end
    local corpses = {}
    for _, d in ipairs(QM.Decals.list()) do if d.trial then corpses[#corpses + 1] = d end end
    for _, d in ipairs(corpses) do QM.Decals.remove(d) end
    latest, answer = nil, nil
  end
  -- Every click on the ground does it once more, until it is called off.
  local function aim(what)
    if what == "call" and not C.kinds[chosen] then aiming = nil return end
    local radius = what == "call" and C.kinds[chosen].body.r or 40
    local ok = QM.Hud.aim(ID, { kind = "spot", radius = radius }, function(t)
      if not t then aiming = nil return end
      if what == "call" then call_in(t.x, t.y) else targets(t.x, t.y) end
      aim(what)
    end)
    aiming = ok and what or nil
  end
  local function act(s, id)
    C.stop(s)
    answer = not C.act(s, id, nil, nil, nearest_foe(s)) and ("%s: it can't do that now"):format(id) or nil
  end
  local function heal(s)
    local c, b = s.creature, Field.body(s)
    s.health = s.maxHealth
    c.parts, c.regrow, c.fallen, b.legs, b.members = nil, nil, nil, nil, nil
  end

  -- The panel. ---------------------------------------------------------------------------------------------
  local X, Y, W, H, ROW, ROWS = 884, 36, 330, 612, 19, 8
  local function choice(label, x, y, w, picked, run)
    QM.UI.button(label, x, y, w, 28, { state = picked and "main" or nil, run = run })
  end
  local function draw_list(U, x, y, w)
    U.panel(x, y, w, ROWS * ROW + 6)
    top = max(0, min(top, #rows - ROWS))
    for i = 1, ROWS do
      local r, ry = rows[top + i], y + 3 + (i - 1) * ROW
      if r and r.id then
        local hot = U.hit(x + 2, ry, w - 12, ROW, { run = function() chosen = r.id if aiming == "call" then aim("call") end end })
        U.text(r.name, x + 22, ry, w - 36, 15, r.id == chosen and U.colors.link or hot and U.colors.text or U.colors.label)
      elseif r then U.text(r.name, x + 8, ry, w - 22, 15, U.colors.dim) end
    end
    if #rows > ROWS then
      local c, whole = U.colors.line, ROWS * ROW
      lg.setColor(c[1] / 255, c[2] / 255, c[3] / 255)
      lg.rectangle("fill", x + w - 7, y + 3 + whole * top / #rows, 4, whole * ROWS / #rows)
    end
    return y + ROWS * ROW + 6
  end
  local function draw_call(U, x, y, w)
    local half, third = (w - 8) / 2, (w - 16) / 3
    choice("ENEMY SIDE", x, y, half, side == "axis", function() side = "axis" end)
    choice("YOUR SIDE", x + half + 8, y, half, side == "allied", function() side = "allied" end)
    for i, one in ipairs({ { "ONE", 1 }, { "THREE", 3 }, { "PACK OF SIX", 6 } }) do
      choice(one[1], x + (i - 1) * (third + 8), y + 36, third, count == one[2], function() count = one[2] end)
    end
    local function starts(what) return function() if aiming == what then QM.Hud.cancel() else aim(what) end end end
    U.button(aiming == "call" and "STOP" or "CALL IN", x, y + 80, w, 34, { state = aiming == "call" and "danger" or "main", run = starts("call") })
    choice(aiming == "targets" and "STOP" or "FIVE TARGETS", x, y + 122, half, false, starts("targets"))
    choice("CLEAR THE FIELD", x + half + 8, y + 122, half, false, clear)
    U.paragraph(aiming and "Click on the ground, as often as you like. The right mouse button ends it."
      or "Targets are five soldiers of the other side. They stay where they are.", x, y + 162, w, 16, U.colors.label)
  end
  local function draw_moves(U, x, y, w, h)
    local s = living()
    pointed = nil
    if not s then return U.paragraph("Call in a creature first, or select one of yours.", x, y, w, 16, U.colors.label) end
    local moves, half = Field.kind(s).moves, (w - 16) / 3
    U.row(s.name, ("%d of %d"):format(s.health, s.maxHealth), x, y, w, 17)
    U.bar(x, y + 23, w, 8, s.health / s.maxHealth)
    U.text(doing(s), x, y + 34, w, 16, U.colors.label)
    -- shortcut: a creature with more than 18 moves shows the first 18; let the wheel turn them if one ever has so many.
    local columns = #moves > 12 and 3 or 2
    local wide = (w - 8 * (columns - 1)) / columns
    for i = 1, min(#moves, columns * 6) do
      local m, column = moves[i], (i - 1) % columns
      if U.button(m.id, x + column * (wide + 8), y + 58 + floor((i - 1) / columns) * 26, wide, 23, { run = function() act(s, m.id) end }) then pointed = m end
    end
    if answer then U.text(answer, x, y + h - 54, w, 15, U.colors.bad)
    elseif circles then U.paragraph("White is its body, yellow its reach, red the range of the move under the mouse.", x, y + h - 70, w, 15, U.colors.label) end
    choice("KILL", x, y + h - 30, half, false, function() QM.Damage.kill(s, { kind = "shot", sure = true }) end)
    choice("HEAL", x + half + 8, y + h - 30, half, false, function() heal(s) end)
    choice("CIRCLES", x + 2 * (half + 8), y + h - 30, half, circles, function() circles = not circles end)
  end
  local function draw_files(U, x, y, w, h, told)
    choice("READ THE FILES AGAIN", x, y, w, false, read_again)
    U.row("Last read at", host.read_at or "", x, y + 36, w, 16)
    if #told == 0 then return U.paragraph("Nothing is wrong. A file you save is read again by itself.", x, y + 62, w, 16, U.colors.label) end
    local font, lines = U.font(15, true), {}
    for _, text in ipairs(told) do
      local _, cut = font:getWrap(U.shown(text), w - 12)
      for i, line in ipairs(cut) do lines[#lines + 1] = { line, i == 1 } end
    end
    local high = font:getHeight() + 1
    local fit = floor((h - 64) / high)
    lines_top = max(0, min(lines_top, #lines - fit))
    lg.setFont(font)
    for i = 1, min(fit, #lines) do
      local line, c = lines[lines_top + i], U.colors.text
      lg.setColor(c[1] / 255, c[2] / 255, c[3] / 255)
      lg.print(line[1], floor(x + 10), floor(y + 62 + (i - 1) * high))
      c = U.colors.bad
      lg.setColor(c[1] / 255, c[2] / 255, c[3] / 255)
      if line[2] then lg.rectangle("fill", x, y + 62 + (i - 1) * high + floor(high / 2) - 2, 5, 5) end
    end
    if #lines > fit then
      local c = U.colors.line
      lg.setColor(c[1] / 255, c[2] / 255, c[3] / 255)
      lg.rectangle("fill", x + w - 4, y + 62 + fit * high * lines_top / #lines, 4, fit * high * fit / #lines)
    end
  end
  local function draw(x, y, w, h)
    local U, bottom = QM.UI, y + h
    -- One whose files are gone goes when the last of it has died.
    for _, r in ipairs(rows) do if r.id and not C.kinds[r.id] then list_them() break end end
    y = draw_list(U, x, y, w) + 10
    local kind = C.kinds[chosen]
    if not kind then return U.paragraph("There are no creatures in the game.", x, y, w, 16, U.colors.label) end
    U.panel(x, y, 56, 56)
    if faces[chosen] then
      lg.setColor(1, 1, 1)
      lg.draw(faces[chosen], x + 2, y + 2)
    end
    U.text(kind.name, x + 66, y + 4, w - 66, 20)
    U.text(chosen, x + 66, y + 31, w - 66, 14, U.colors.dim)
    y = y + 64
    local told = host.told(kind.pack)
    for i, name in ipairs({ "CALL IN", "MOVES", #told > 0 and ("FILES (%d)"):format(#told) or "FILES" }) do
      U.link(name, x + w * (2 * i - 1) / 6, y, "center", { state = tab == i and "on" or nil, run = function() tab = i end }, 17)
    end
    y = y + 36
    if tab == 1 then draw_call(U, x, y, w) elseif tab == 2 then draw_moves(U, x, y, w, bottom - y) else draw_files(U, x, y, w, bottom - y, told) end
  end
  local function wheel(dy)
    local _, y = QM.Camera.mouse()
    if y < Y + 46 + ROWS * ROW + 6 then top = top - dy elseif tab == 3 then lines_top = lines_top - dy end
  end

  -- Round a body, so far from its edge.
  local function outline(s, d)
    local body, h = Field.kind(s).body, s.creature.h
    local r, half = body.r + d, body.chain and 0 or max(0, body.length / 2 - body.r)
    local dx, dy = cos(h) * half, sin(h) * half
    lg.arc("line", "open", s.x + dx, s.y + dy, r, h - pi / 2, h + pi / 2)
    lg.arc("line", "open", s.x - dx, s.y - dy, r, h + pi / 2, h + 3 * pi / 2)
    if half > 0 then
      local ax, ay = -sin(h) * r, cos(h) * r
      lg.line(s.x - dx + ax, s.y - dy + ay, s.x + dx + ax, s.y + dy + ay)
      lg.line(s.x - dx - ax, s.y - dy - ay, s.x + dx - ax, s.y + dy - ay)
    end
  end
  local function draw_circles()
    if not (on and circles and tab == 2 and QM.Hud.is_open(ID)) then return end
    local s = living()
    if not s then return end
    lg.setLineWidth(1.5)
    lg.setColor(1, 1, 1, 0.8)
    outline(s, 0)
    lg.setColor(1, 0.75, 0.3, 0.8)
    outline(s, Field.kind(s).body.reach)
    if pointed then
      local range = pointed.use.range
      lg.setColor(1, 0.3, 0.25, 0.9)
      if range and range[1] > 0 then outline(s, range[1]) end
      outline(s, range and range[2] or pointed.far or Field.kind(s).body.reach)
    end
    lg.setColor(1, 1, 1)
  end

  local function toggle()
    if QM.Hud.is_open(ID) then return QM.Hud.close(ID) end
    list_them()
    QM.Hud.panel(ID, { title = "Test panel", x = X, y = Y, w = W, h = H, draw = draw, wheel = wheel, on_close = function() if aiming then QM.Hud.cancel() end end })
    QM.Hud.open(ID)
  end
  -- The first time it is switched on.
  local function make_ready()
    ready = true
    local tick = QM.Events.tick
    function QM.Events.tick(...)
      if on then
        look()
        -- Painting one reads the picture back, which is not for the middle of a frame.
        if chosen and not faces[chosen] and C.kinds[chosen] and QM.Hud.is_open(ID) then
          local ok, face = pcall(C.Rig.portrait, chosen, { side = side, seed = 1 }, 52, 52)
          faces[chosen] = ok and face or Field.empty
        end
      end
      return tick(...)
    end
    C.on("died", function(s, _, _, corpse) if corpse and s.creatureTrial then corpse.trial = true end end, ID)
    QM.Camera.on_map(draw_circles, C.MOD)
    QM.Input.registerAction({ id = "modular_creatures_test_panel", name = "Test Panel", category = "Creatures", tab = C.MOD, tabName = "Modular Creatures",
      default = "f8", description = "Opens and closes the panel for trying out creatures in a battle.",
      on_trigger = toggle, when = function() return on and player.gameState == 0 end })
  end
  local function switch(value, first)
    if value == on then return end
    on, host.keeps = value, value
    if on and not ready then make_ready() end
    if on then
      last = love.timer.getTime()
      -- What was saved before it was switched on.
      if C.finished and not first then read_again() end
      return
    end
    if QM.Hud.is_open(ID) then QM.Hud.close(ID) end
    for key in pairs(host.files) do host.files[key] = true end
    changed = {}
  end
  -- The option of config.toml is there once the game is loaded.
  host.later(function()
    for _, o in ipairs(QM.Menu.optionsByMod[C.MOD].options) do if o.id == "test_panel" then o.set = function(v) switch(v) end end end
    switch(host.option(C.MOD, "test_panel"), true)
  end)
end
