-- The command line: pictures, blank sheets and messages, without a window. Gives the exit code.
local Files, New, app = require("files"), require("new"), require("app")

local function write(path, bytes)
  local ok, err = Files.save(path, bytes)
  print(ok and "wrote " .. path or path .. " can't be written: " .. err)
  return ok
end

-- Opens what --creature or --plan names, or the only one there is.
local function open(o)
  local pack, err = Files.open(o.pack or Files.packs[1].folder)
  if not pack then print(err) return false end
  app.pack = pack
  local list, name = app.contents(pack), o.creature or o.plan
  local found, names = nil, {}
  for _, c in ipairs(list) do
    names[#names + 1] = c.what .. " " .. c.name
    -- a plan's name is fine where a creature's was asked for, when no creature has it
    if c.name == name and (not found or c.what == (o.plan and "plan" or "creature")) then found = c end
  end
  if not name and #list == 1 then found = list[1] end
  if not found then
    print((name and ("%s has no creature or plan \"%s\"."):format(pack.name, name) or "Say which one with --creature or --plan.") .. " There is: " .. (#names > 0 and table.concat(names, ", ") or "nothing yet"))
    return false
  end
  if app.open(pack, found.what, found.name) then return true end
  print(app.message.text)
  for _, n in ipairs(app.notes) do print(n.level .. ": " .. n.text) end
  return false
end

-- A number above 0 as it was typed, or nil: "nan" and "inf" are none.
local function positive(text)
  local v = tonumber(text)
  return v and v > 0 and v < 1e6 and v or nil
end

local function has(list, name) for _, v in ipairs(list) do if v == name then return true end end end

local function sheet(o)
  if not open(o) then return 1 end
  local zoom = positive(o.zoom or 3)
  if not zoom then print("--zoom needs a number above 0") return 2 end
  local sets
  if o.sets then
    sets = {}
    for name in o.sets:gmatch("[^,%s]+") do
      sets[#sets + 1] = name
      if not app.falls[name] then
        local made = {}
        for _, l in ipairs(app.doc:sets()) do for set in pairs(l) do if type(set) == "string" then made[set] = true end end end
        print(('There is no set "%s". Made are: %s'):format(name, table.concat(require("posefile").names(made), ", ")))
        return 1
      end
    end
  end
  if o.skin and not has(app.skins(), o.skin) then print(('There is no skin "%s". There is: %s'):format(o.skin, table.concat(app.skins(), ", "))) return 1 end
  local ok, data = pcall(app.Rig.dev.sheet, app.id, { sets = sets, skin = o.skin, zoom = zoom, dark = o.dark, parts = o.parts, soldier = app.View.soldier_image() })
  app.collect(app.doc.messages)
  for _, n in ipairs(app.notes) do print(n.level .. ": " .. n.text) end
  if not ok then print("It can't be drawn: " .. tostring(data)) return 1 end
  return write(o.sheet, data:encode("png"):getString()) and 0 or 1
end

local function template(o)
  local art = positive(o.art or 2)
  if not art then print("--art needs a number above 0") return 2 end
  if o["sheet-of"] then
    local pack, wrong = Files.open(o.pack or Files.packs[1].folder)
    if not pack then print(wrong) return 1 end
    local done, notes = require("sheetof")(app, pack, o["sheet-of"], Files.absolute(o.template), art, o.force)
    if not done then print(notes) return 1 end
    for _, path in ipairs(done) do print("wrote " .. path) end
    for _, text in ipairs(notes) do print(text) end
    return 0
  end
  if not open(o) then return 1 end
  local done, err = New.template(app, Files.absolute(o.template), art, o.force)
  if not done then print(err .. (err:find("already") and " Add --force to write over it." or "")) return 1 end
  for _, path in ipairs(done) do print("wrote " .. path) end
  return 0
end

local function told(err, path) print(err .. (path and " " .. path or "")) end

-- What is made is what the other orders on the same line are about.
local function make(o)
  if o["new-pack"] then
    local folder, err, path = New.pack(unpack(o["new-pack"]))
    if not folder then told(err, path) return 1 end
    print("made " .. folder)
    o.pack = folder
  end
  if not (o["new-creature"] or o["new-plan"]) then return 0 end
  local pack, err = Files.open(o.pack or Files.packs[1].folder)
  if not pack then print(err) return 1 end
  local function plans()
    local names = {}
    for i, p in ipairs(New.plans(pack)) do names[i] = p.name end
    return " Plans: " .. (#names > 0 and table.concat(names, ", ") or "none yet") .. "."
  end
  if o["new-plan"] then
    local name, wrong, path = New.plan(pack, o["new-plan"], o.like)
    if not name then told(wrong .. (wrong:find("no plan") and plans() or ""), path) return 1 end
    print("made " .. pack.folder .. "/plans/" .. name)
    o.plan = o.plan or name
  end
  if o["new-creature"] then
    local size = positive(o.size or "")
    if o.size and not size then print("--size needs a number above 0") return 2 end
    if not o.plan then print("--new-creature needs --plan." .. plans()) return 1 end
    local name, wrong, path = New.creature(pack, o["new-creature"], o.plan, size)
    if not name then told(wrong .. (wrong:find("no plan") and plans() or ""), path) return 1 end
    print("made " .. pack.folder .. "/creatures/" .. name)
    o.creature, o.plan = name, nil
  end
  return 0
end

local function check(o)
  local pack, err = Files.open(o.pack or Files.packs[1].folder)
  if not pack then print(err) return 1 end
  local wrong = 0
  local list = app.Rig.check(pack.id, app.rule_keys)
  local function pictures(folder)
    for _, name in ipairs(Files.list(pack, folder)) do
      local path = folder .. "/" .. name
      if name:sub(-1) == "/" then pictures(path:sub(1, -2))
      elseif name:lower():find("%.png$") and Files.damaged(pack, path) then list[#list + 1] = { level = "warning", file = path, text = Files.DAMAGED } end
    end
  end
  for _, folder in ipairs({ "creatures", "plans", "sheets" }) do pictures(folder) end
  for _, text in ipairs(Files.messages) do list[#list + 1] = { level = "warning", text = text } end
  for _, m in ipairs(list) do
    if m.level ~= "note" then wrong = wrong + 1 end
    print(m.level .. ": " .. (m.file and m.file .. ": " or "") .. m.text)
  end
  print(wrong == 0 and pack.name .. ": nothing is wrong" or ("%s: %d to mend"):format(pack.name, wrong))
  return wrong == 0 and 0 or 1
end

return function(o)
  app.quiet = true
  app.recent = {}
  require("ui").start(Files.load)
  app.load_rig()
  local code = make(o)
  if code > 0 then return code end
  if o.check then code = check(o) end
  if o.template then code = math.max(code, template(o)) end
  if o.sheet then code = math.max(code, sheet(o)) end
  return code
end
