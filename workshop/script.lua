-- --script <file.lua>: plays mouse and keys in the window and takes pictures of it, for tests.
-- The file is a program with the calls below; --out says where its pictures go.
local Files, UI = require("files"), require("ui")
local lg = love.graphics

return function(app, o)
  local FRAME = 1 / 60
  local out = Files.absolute(o.out or ".")
  app.clock, app.keys = 0, {}
  local x, y = 10, 300

  local function frame(n) for _ = 1, n or 1 do coroutine.yield() end end
  local function place(where)
    if type(where) == "table" then return where[1], where[2] end
    for i = #UI.hot, 1, -1 do
      local h = UI.hot[i]
      if h.label == where then return h.x + h.w * 0.8, h.y + h.h / 2 end
    end
    error("nothing on the window is called " .. tostring(where), 3)
  end

  local api = setmetatable({ app = app, files = Files, out = out }, { __index = _G })
  function api.wait(seconds) frame(math.ceil((seconds or 0) / FRAME) + 1) end
  function api.move(where) frame() x, y = place(where) app.mousemoved(x, y) frame() end
  function api.click(where, button)
    api.move(where)
    app.mousepressed(x, y, button or 1)
    app.mousereleased(x, y, button or 1)
    frame(2)
  end
  local function hold(keys, on) for k in (keys or ""):gmatch("%a+") do app.keys[k] = on or nil end end
  -- from, to: a name on the window or { x, y }; keys: "shift", "ctrl", "alt"; stop: stays down
  function api.drag(from, to, keys, stop)
    api.move(from)
    hold(keys, true)
    app.mousepressed(x, y, 1)
    local fx, fy = x, y
    local tx, ty = place(to)
    for i = 1, 12 do
      x, y = fx + (tx - fx) * i / 12, fy + (ty - fy) * i / 12
      app.mousemoved(x, y)
      frame()
    end
    if stop then return end
    app.mousereleased(x, y, 1)
    hold(keys, false)
    frame()
  end
  function api.wheel(d, keys)
    hold(keys, true)
    app.wheelmoved(0, d)
    hold(keys, false)
    frame()
  end
  -- "ctrl+s", "shift+m", "space"
  function api.key(text)
    local keys, key = text:match("^(.-)%+?([^+]+)$")
    hold(keys, true)
    app.keypressed(key)
    hold(keys, false)
    frame()
  end
  function api.letters(text) for c in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do app.textinput(c) end frame() end
  -- Where a part is on the window: its joint, "middle" or "end".
  function api.at(name, where)
    local i = app.K.index[name] or error("no part " .. name, 2)
    local l, c = app.lies[i], app.rig.curve[i]
    if c and where == "middle" then
      local n = math.floor(c.n / 2) * 3
      local px, py, cos, sin = c[n + 1] * (l.sx < 0 and -1 or 1), c[n + 2], math.cos(l.angle), math.sin(l.angle)
      return { app.View.to_screen(l.x + px * cos - py * sin, l.y + px * sin + py * cos) }
    end
    local u = where == "end" and 1 or where == "middle" and 0.5 or 0
    return { app.View.to_screen(l.x + (l.end_x - l.x) * u, l.y + (l.end_y - l.y) * u) }
  end
  -- The middle of something on the window.
  function api.middle(label)
    frame()
    for i = #UI.hot, 1, -1 do local h = UI.hot[i] if h.label == label then return { h.x + h.w / 2, h.y + h.h / 2 } end end
    error("nothing on the window is called " .. tostring(label), 2)
  end
  function api.off(p, dx, dy) return { p[1] + dx, p[2] + dy } end
  function api.shot(name)
    frame()
    local canvas = lg.newCanvas(lg.getDimensions())
    lg.setCanvas(canvas)
    app.draw()
    lg.setCanvas()
    assert(Files.save(out .. "/" .. name .. ".png", canvas:newImageData():encode("png"):getString()))
    canvas:release()
    print("shot " .. name)
  end
  function api.size(w, h) love.window.setMode(w, h, { resizable = true, x = -4000, y = -4000 }) frame(2) end

  local folder, name = Files.absolute(o.script):match("^(.*)/([^/]+)$")
  local f = assert(io.open(folder .. "/" .. name, "rb"))
  local text = f:read("*a")
  f:close()
  local run = coroutine.create(setfenv(assert(loadstring(text, "@" .. name)), api))
  function love.update()
    app.clock = app.clock + FRAME
    app.update(FRAME)
    -- the window has to be drawn once before anything on it can be clicked
    if app.clock < 3 * FRAME then return end
    local ok, err = coroutine.resume(run)
    if not ok then print("FAILED " .. debug.traceback(run, tostring(err))) app.sure = true love.event.quit(1) return end
    if coroutine.status(run) == "dead" then print("script done") app.sure = true love.event.quit(0) end
  end
  if love.window.getVSync() ~= 0 then love.window.setVSync(0) end
end
