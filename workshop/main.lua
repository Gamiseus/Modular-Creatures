-- The workshop of Modular Creatures: poses set with the mouse, and pictures of them for scripts.
-- love workshop                                   the window, with the pack used last. build.py makes a program of it
-- love workshop --pack <folder> --help            what the command line can do
local HELP = [[
love workshop [--pack <folder>] [--creature <name> | --plan <name>]        opens the window

With one of these it writes files or prints, and opens no window:
  --sheet <out.png>       every set of the creature or plan, each frame with its number and time
      --sets idle,slash   only these sets
      --skin red          in this skin
      --zoom 4            screen pixels to a pixel of the game (3)
      --dark              on dark ground
      --parts             its paintings one by one, with their joints, in place of the sets
  --template <folder>     a sheet to paint on: parts.png, guides.png and parts.lua
      --art 4             painted pixels to a pixel of the plan (2)
      --force             begin anew, over a parts.png or parts.lua that is there already
      --sheet-of a,b,c    one sheet for these creatures of the pack, or for all of them (--sheet-of all): each painting once,
                          large enough for the creature that draws it largest. What a sheet there has already stays as it
                          is and only what it lacks is added, so it can be done again when creatures are added
  --new-pack <folder> <id> <name>      a pack: mod.json and qm.toml, right in this folder
  --new-creature <name> --plan <plan>  a creature with this plan, in the pack
      --size 54           nose to tail in pixels of the game (as the plan)
  --new-plan <name>       a plan of its own, a single body to begin with
      --like <plan>       or one that starts from another plan
  --check                 everything that isn't right in the pack. Exit code 1 when something can't be used or is misspelt

Without --pack, all of this is about Modular Creatures itself. Paths start at the folder you are in.]]

local BUILT = love.filesystem.isFused()
if BUILT then HELP = HELP:gsub("love workshop", "workshop-cmd") end

local TAKES = { pack = 1, creature = 1, plan = 1, sheet = 1, sets = 1, skin = 1, zoom = 1, template = 1, art = 1, script = 1, out = 1, ["new-pack"] = 3, ["new-creature"] = 1, ["new-plan"] = 1, size = 1, like = 1, ["sheet-of"] = 1 }
local FLAGS = { dark = 1, parts = 1, check = 1, help = 1, force = 1, plain = 1 }

local function options(args)
  local o, i = {}, 1
  while i <= #args do
    local name = args[i]:match("^%-%-(.+)$")
    if name and TAKES[name] then
      local n = TAKES[name]
      if not args[i + n] then return nil, "--" .. name .. (n == 1 and " needs something after it" or " needs a folder, an id and a name after it") end
      o[name] = n == 1 and args[i + 1] or { args[i + 1], args[i + 2], args[i + 3] }
      i = i + n
    elseif name and FLAGS[name] then o[name] = true
    elseif not name and not o.pack then o.pack = args[i]
    else return nil, 'I don\'t know "' .. args[i] .. '"' end
    i = i + 1
  end
  return o
end

function love.load(args)
  io.stdout:setvbuf("line")
  local o, err = options(args)
  if not o then
    print(err .. "\n\n" .. HELP)
    return love.event.quit(2)
  end
  if o["sheet-of"] and not o.template then
    print("--sheet-of needs --template <folder>, the folder of the sheet")
    return love.event.quit(2)
  end
  if o.help then
    print(HELP)
    return love.event.quit(0)
  end
  local files = require("files")
  files.start(o.plain)
  local order = o.sheet or o.template or o.check or o["new-pack"] or o["new-creature"] or o["new-plan"]
  local home = love.filesystem.getSourceBaseDirectory() .. (BUILT and "/Modular-Creatures" or "")
  if not files.open(home) then
    local text = "The folder Modular-Creatures is missing beside the program. Unpack the whole zip and start it from there."
    print(text)
    if not (order or o.script) then love.window.showMessageBox("Modular Creatures workshop", text, "error") end
    return love.event.quit(2)
  end
  if order then return love.event.quit(require("orders")(o)) end

  local app = require("app")
  o.quiet = o.script ~= nil
  app.start(o)
  for _, name in ipairs({ "update", "draw", "keypressed", "textinput", "mousepressed", "mousemoved", "mousereleased", "wheelmoved", "directorydropped", "filedropped", "quit" }) do
    love[name] = app[name]
  end
  -- the mouse counts in pixels of the window
  local screen = require("screen")
  for _, name in ipairs({ "mousepressed", "mousemoved", "mousereleased" }) do
    love[name] = function(x, y, ...) return app[name](x / screen.letters, y / screen.letters, ...) end
  end
  if o.script then require("script")(app, o) end
end

function love.errorhandler(message)
  print(debug.traceback(tostring(message), 2))
  local app = package.loaded.app
  local kept = type(app) == "table" and app.rescue and app.rescue()
  if kept then print("Changes that weren't saved are in " .. kept) end
  if type(app) ~= "table" or app.quiet then return function() return 1 end end
  pcall(love.window.showMessageBox, "The workshop had to stop", tostring(message) .. (kept and "\n\nWhat wasn't saved is in\n" .. kept or ""), "error")
  return function() return 1 end
end
