-- With an order from the command line no window is needed: it is made small and put off the screen.
local ORDERS = { ["--sheet"] = true, ["--template"] = true, ["--check"] = true, ["--help"] = true, ["--new-pack"] = true, ["--new-creature"] = true, ["--new-plan"] = true, ["--sheet-of"] = true }

function love.conf(t)
  t.identity = "modular-creatures-workshop"
  t.version = "11.5"
  t.window.title = "Modular Creatures workshop"
  t.window.width, t.window.height = 1280, 800
  t.window.minwidth, t.window.minheight = 1080, 680
  t.window.resizable = true
  t.modules.audio, t.modules.sound, t.modules.physics, t.modules.video, t.modules.joystick, t.modules.touch = false, false, false, false, false, false
  local order, script = false, false
  for _, a in ipairs(arg or {}) do order, script = order or ORDERS[a], script or a == "--script" end
  if order then
    t.window.width, t.window.height, t.window.minwidth, t.window.minheight = 64, 64, 1, 1
    t.window.borderless = true
  end
  if order or script then t.window.x, t.window.y = -4000, -4000 return end
  -- On a scaled screen Windows would stretch the window and blur it. It is drawn as large as the screen says instead.
  pcall(function()
    local ffi = require("ffi")
    if ffi.os ~= "Windows" then return end
    ffi.cdef("int SetProcessDpiAwarenessContext(void *); unsigned int GetDpiForSystem(void); int GetSystemMetrics(int);")
    ffi.C.SetProcessDpiAwarenessContext(ffi.cast("void *", -4))
    local k = tonumber(ffi.C.GetDpiForSystem()) / 96
    WINDOW_SCALE = k
    t.window.width = math.min(math.floor(1280 * k), ffi.C.GetSystemMetrics(0) - 40)
    t.window.height = math.min(math.floor(800 * k), ffi.C.GetSystemMetrics(1) - 120)
  end)
end
