-- The workshop inside QM Engine (editor/plugin.toml names this file). The body, its frames and the windows in which something is
-- made are drawn here as in the program of its own; the lists and numbers beside them are described, and QM Engine shows them.
local UI, Files, screen, D = require("ui"), require("files"), require("screen"), require("describe")
local C = UI.C

local function mixed(c, by) return { c[1] + (0.5 - c[1]) * by, c[2] + (0.5 - c[2]) * by, c[3] + (0.5 - c[3]) * by } end
local function look()
  local t = qm.theme
  screen.wanted = qm.scale or 1
  if package.loaded.app then package.loaded.app.painter = qm.painter end
  if not t.panel then return end
  for name, c in pairs({ panel = t.panel, raised = t.raised, over = mixed(t.raised, 0.2), line = t.border, text = t.text, dim = t.dim, set = t.warn, bad = t.danger, good = t.ok, field = t.field, on = mixed(t.raised, 0.35), ground = t.canvas or t.panel }) do
    C[name] = C[name] or {}
    -- the same table, for everybody holds on to it
    C[name][1], C[name][2], C[name][3] = c[1], c[2], c[3]
  end
end
look()

Files.start()
if not Files.open(qm.own) then error("The mod Modular Creatures can't be opened: " .. qm.own) end
local app = require("app")
app.usual_letters = qm.scale or 1
app.start({ pack = qm.project, quiet = true })
for _, name in ipairs({ "draw", "keypressed", "textinput", "wheelmoved" }) do love[name] = app[name] end
for _, name in ipairs({ "mousepressed", "mousemoved", "mousereleased" }) do
  love[name] = function(x, y, ...) return app[name](x / screen.letters, y / screen.letters, ...) end
end

-- What only QM Engine can do.
function app.open_outside(path) qm.open_outside(path) end
function app.choose_painter() qm.choose_painter() end
function app.show_text(path) qm.show(path) end

-- A mod with its first creature needs Modular Creatures in the game.
function app.on_made()
  if Files.packs[1].folder ~= Files.absolute(qm.project) then qm.need("modular-creatures", ">=" .. app.version) end
end

-- A window in the middle of the view is about what is open: nothing beside it changes that meanwhile, and it goes when
-- something else is opened.
local function busy()
  if not (app.form or app.modal) then return false end
  app.say("Finish or close the window in the middle first.", "bad")
  return true
end
local function close() app.form, app.modal, app.help, app.reading, UI.open, UI.focus = nil end

local asked        -- what QM Engine wants open: done in the next frame, when the window is there
local function open(what, name)
  local here = app.pack and app.pack.folder == Files.absolute(qm.project)
  if here and app.doc and app.doc.what == what and app.doc.name == name then return end
  close()
  app.leave(function()
    if not here then app.open_pack(qm.project, name) else app.list = app.contents(app.pack) end
    if not (app.doc and app.doc.what == what and app.doc.name == name) then app.open(app.pack, what, name) end
  end)
end
function qm.on.open(kind, id) asked = function() open(kind, id) end end
function qm.on.new(kind) asked = function() close() app.leave(function() app.new_form(kind) end) end end
function qm.on.theme() look() app.thumbs_old = true end
function qm.on.undo() if not busy() then app.undo() end end
function qm.on.redo() if not busy() then app.redo() end end
function qm.on.save()
  if not (app.doc and app.doc.changed) then return true end
  local ok = app.save()
  return ok, not ok and app.message and app.message.text or nil
end
function qm.on.drop()
  if not app.doc then return end
  close()
  -- one whose files can't be read any more is let go
  if not app.open(app.pack, app.doc.what, app.doc.name) then app.open_pack(app.pack.folder) end
end

local shown, acts, stale, next_look = {}, {}, false, 0
-- What a panel looks like, in short: writing it out for QM Engine costs more than putting it together.
local KEYS, signs = { "kind", "id", "text", "label", "value", "right", "note", "unit", "tone", "tip", "on", "off", "dim", "deep", "changed", "clear", "counts", "options" }, {}
local function sign(rows)
  local t = {}
  for _, r in ipairs(rows) do
    for _, key in ipairs(KEYS) do t[#t + 1] = tostring(r[key]) end
    for _, b in ipairs(r.items or {}) do t[#t + 1] = b.id .. "\1" .. b.label .. "\1" .. tostring(b.on) .. tostring(b.off) .. tostring(b.tip) end
  end
  return table.concat(t, "\0")
end
local function describe()
  if stale then D.forget() end
  stale = false
  for _, name in ipairs({ "top", "side", "inspector" }) do
    shown[name], acts[name] = D.describe(function() app.panels.describe(name) end)
    local now = sign(shown[name])
    if now ~= signs[name] then signs[name] = now qm.panel(name, shown[name]) end
  end
end
-- Two clicks can come at once, and the first may have changed what the second one means.
local function act(panel, id)
  if stale then describe() end
  return acts[panel] and acts[panel][id]
end
local function enter(a, value)
  if value == "" and a.clear then return a.clear() end
  if not a.number then return a.set(value) end
  local v = tonumber((value:gsub(",", ".")))
  if v and math.abs(v) < 1e6 then a.set(v) end
end

-- A click into the view ends what is being typed beside it, and that value comes when the click has already picked something
-- else. It is for what was picked before.
local PICKED = { "mode", "set", "frame", "section", "move", "weapon", "part", "name", "limb", "row", "one", "piece" }
local clicked
local function picked() local p = {} for _, key in ipairs(PICKED) do p[key] = app[key] end return p end
local function pick(p) for _, key in ipairs(PICKED) do app[key] = p[key] end app.refresh() end
local pressed = love.mousepressed
function love.mousepressed(...)
  if stale then describe() end
  clicked = { at = love.timer.getTime(), doc = app.doc, picked = picked(), side = acts.side, inspector = acts.inspector }
  return pressed(...)
end
local function late(panel, id, value)
  local c = clicked
  clicked = nil
  if not (c and c.doc and c.doc == app.doc and love.timer.getTime() - c.at < 0.5) then return false end
  local now, other = picked(), false
  for _, key in ipairs(PICKED) do other = other or now[key] ~= c.picked[key] end
  local a = other and c[panel] and c[panel][id]
  if not (a and a.set) then return false end
  local part, parts = now.part and app.K.parts[now.part].name, #app.K.parts
  pick(c.picked)
  enter(a, value)
  -- a row with fewer links has other numbers for its parts
  if #app.K.parts ~= parts then app.View.drag = nil end
  now.part = part and app.K.index[part]
  if not now.part then now.name, now.limb, now.row, now.one = nil end
  pick(now)
  return true
end

function qm.on.press(panel, id, button)
  if busy() then return end
  local a = act(panel, id)
  if not a then return end
  UI.open, stale = nil, true
  if button == 2 and a.clear then a.clear() elseif a.click then a.click(button or 1, UI.x, UI.y) end
end
function qm.on.set(panel, id, value)
  -- What stands in the field now. When it isn't taken, the old one is another value and is sent.
  for _, r in ipairs(shown[panel] or {}) do
    if r.id == id and (r.value or r.kind == "check") then
      if r.kind == "check" then r.on = value == "on" else r.value = value end
      signs[panel] = nil
      qm.panel(panel, shown[panel])
    end
  end
  if busy() then return end
  if not late(panel, id, value) then
    local a = act(panel, id)
    if a and a.set then enter(a, value) end
  end
  stale = true
end
function qm.on.step(panel, id, steps)
  if busy() then return end
  local a = act(panel, id)
  if not (a and a.number) then return end
  stale = true
  a.set((a.value or 0) + steps * a.step)
end

local function problems()
  local list = {}
  for i, n in ipairs(app.notes) do
    local path, line, rest = n.text:match("^([%w_%-/]+%.%w+):(%d+): (.+)$")
    if not path then path, rest = n.text:match("^([%w_%-/]+%.%w+): (.+)$") end
    list[i] = { severity = n.level == "error" and "error" or "warning", text = rest or n.text, path = path, line = tonumber(line) }
  end
  qm.problems(list)
end
qm.on.check = problems

function love.update(dt)
  app.update(dt)
  if asked then
    local go = asked
    asked = nil
    go()
    -- at once, or a click would still go to what was open before
    next_look = 0
  end
  next_look = next_look - dt
  if (next_look > 0 and not stale) or UI.held then return end
  -- quickly while a part is dragged and its numbers run along
  next_look = app.View.drag and 0.05 or 0.15
  describe()
  local doc, m = app.doc, app.message
  local said = m and app.now() - m.at < (m.tone == "bad" and 20 or 5)
  qm.state({ title = doc and app.K and app.K.name or nil, open = doc and { kind = doc.what, id = doc.name } or nil, dirty = doc ~= nil and doc.changed and true or false,
    undo = doc ~= nil and #doc.undo > 0, redo = doc ~= nil and #doc.redo > 0, hint = said and m.text or UI.tip or app.panels.hint(), tone = said and m.tone or nil })
  problems()
end

-- QM Engine ends a plugin that fails. What wasn't saved is kept.
local function failed(message)
  print(debug.traceback(tostring(message), 2))
  local folder = app.rescue()
  return tostring(message) .. (folder and "\n\nWhat wasn't saved is in " .. folder or "")
end
local function guarded(t, names)
  for _, name in ipairs(names) do
    local f = t[name]
    t[name] = function(...)
      local ok, a, b = xpcall(f, failed, ...)
      if not ok then error(a, 0) end
      return a, b
    end
  end
end
guarded(qm.on, { "open", "new", "theme", "undo", "redo", "save", "drop", "press", "set", "step", "check" })
guarded(love, { "update", "draw", "keypressed", "textinput", "wheelmoved", "mousepressed", "mousemoved", "mousereleased" })
