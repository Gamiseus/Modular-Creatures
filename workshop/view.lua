-- The middle of the window: the body on its ground, and the mouse on its parts.
local UI, Edit = require("ui"), require("edit")
local lg = require("screen")
local pi, floor, abs, max, min, sqrt = math.pi, math.floor, math.abs, math.max, math.min, math.sqrt
local C = UI.C

return function(A)
  local View = { zoom = 6, dx = 0, dy = 0, ground = 1, ghosts = true, joints = false, soldier = true, w = 100, h = 100, x = 0, y = 0 }
  View.GROUNDS = { { "Grass", { 0.36, 0.38, 0.30 } }, { "Light", { 0.74, 0.70, 0.58 } }, { "Dark", { 0.15, 0.155, 0.14 } } }

  -- Places ---------------------------------------------------------------------------------------------------------

  local function turn(x, y, a)
    local c, s = math.cos(a), math.sin(a)
    return x * c - y * s, x * s + y * c
  end
  -- From a part's own axes, in pixels of the plan, to the body's.
  local function out_of(rig, i, x, y)
    x, y = turn(x * rig.sx[i], y * rig.sy[i], rig.pa[i])
    return rig.px[i] + x, rig.py[i] + y
  end
  local function layout(rig, i) return A.Rig.layout(rig.kind, i, rig.art[i]) end

  -- The far end of a part, where the next one hangs.
  function View.far(i) return A.lies[i].end_x, A.lies[i].end_y end

  local function near_line(px, py, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / max(dx * dx + dy * dy, 1e-6)))
    return sqrt((px - ax - t * dx) ^ 2 + (py - ay - t * dy) ^ 2)
  end

  function View.covers(rig, i, x, y)
    local l, curve, slack = layout(rig, i), rig.curve[i], 2 / View.zoom
    x, y = turn(x - rig.px[i], y - rig.py[i], -rig.pa[i])
    if curve then
      if rig.sx[i] < 0 then x = -x end
      local half = (l.x1 - l.x0) / 2 * abs(rig.sx[i]) + slack
      for k = 0, curve.n - 1 do
        if near_line(x, y, curve[k * 3 + 1], curve[k * 3 + 2], curve[k * 3 + 4], curve[k * 3 + 5]) < half then return true end
      end
      return false
    end
    local w, h = abs(rig.sx[i]), abs(rig.sy[i])
    if rig.sx[i] < 0 then x = -x end
    -- the corners of a box are never painted
    local cx, cy, rw, rh = (l.x0 + l.x1) / 2 * w, (l.y0 + l.y1) / 2 * h, (l.x1 - l.x0) / 2 * w + slack, (l.y1 - l.y0) / 2 * h + slack
    return abs((x - cx) / rw) ^ 3 + abs((y - cy) / rh) ^ 3 <= 1
  end

  -- The part that is seen at a place, or nil.
  function View.part_at(x, y)
    local rig = A.rig
    for k = rig.n, 1, -1 do if View.covers(rig, rig.show[k], x, y) then return rig.show[k] end end
  end

  function View.to_body(mx, my) return (mx - View.cx) / View.zoom, (my - View.cy) / View.zoom end
  function View.to_screen(x, y) return View.cx + x * View.zoom, View.cy + y * View.zoom end

  -- Whether a part has handles: hidden ones have none, unless it is the one that is picked.
  local function in_sight(i)
    if i == A.part then return true end
    for k = 1, A.rig.n do if A.rig.show[k] == i then return true end end
    return false
  end
  -- A limb has as long as one of its parts does.
  local function limb_in_sight(limb)
    for _, i in ipairs(limb) do if in_sight(i) then return true end end
    return false
  end

  function View.limb_at(mx, my)
    local best, least = nil, 10
    for name, limb in pairs(A.K.limbs) do
      local x, y = View.to_screen(View.far(limb[#limb]))
      local d = sqrt((x - mx) ^ 2 + (y - my) ^ 2)
      -- of a pair's name and its side's the longer one is meant
      if (name:match("[LR]$") or not A.K.limbs[name .. "L"]) and limb_in_sight(limb) and (d < least or d == least and best and name > best) then best, least = name, d end
    end
    return best
  end

  function View.fit()
    if not A.rig then return end
    local _, x0, y0, x1, y1 = A.Rig.bounds(A.rig, true)
    -- for the small pictures below, whatever is drawn round it here
    View.own_middle, View.wide, View.tall = { (x0 + x1) / 2, (y0 + y1) / 2 }, (x1 - x0) / 2 + 14, y1 - y0
    if A.mode == "rules" then
      local far = A.farthest()
      x0, y0, x1, y1 = min(x0, -far), min(y0, -far), max(x1, far), max(y1, far)
    end
    View.middle = { (x0 + x1) / 2, (y0 + y1) / 2 }
    local zoom = min(View.w / (x1 - x0 + 56), View.h / (y1 - y0 + 6))
    View.zoom = max(0.2, min(16, zoom < 1 and zoom or floor(zoom * 4) / 4))
    View.dx, View.dy = 0, 0
  end

  -- Drawing --------------------------------------------------------------------------------------------------------

  -- A man from above in plain shapes, 20 wide and 36 long with his rifle; two pixels to one of the map, as the game's own.
  function View.soldier_image()
    if View.man_data then return View.man_data end
    local canvas = lg.newCanvas(48, 112, { dpiscale = 1, msaa = 4 })
    lg.push("all")
    lg.reset()
    lg.setCanvas(canvas)
    lg.translate(24, 56)
    lg.scale(2)
    -- each shape in ink first and a little larger, then in its colour
    local cloth, skin, wood, steel, felt = { 0.45, 0.46, 0.35 }, { 0.80, 0.62, 0.47 }, { 0.45, 0.32, 0.20 }, { 0.30, 0.30, 0.31 }, { 0.36, 0.40, 0.29 }
    local function inked(c, draw)
      lg.setColor(0.12, 0.11, 0.09)
      draw(1)
      lg.setColor(c)
      draw(0)
    end
    local function limb(c, wide, ...)
      local p = { ... }
      inked(c, function(ink)
        lg.setLineWidth(wide + ink * 2)
        lg.line(p)
        lg.circle("fill", p[1], p[2], wide / 2 + ink)
        lg.circle("fill", p[#p - 1], p[#p], wide / 2 + ink)
      end)
    end
    local function oval(c, x, y, rx, ry) inked(c, function(ink) lg.ellipse("fill", x, y, rx + ink, ry + ink) end) end
    oval(cloth, 0, -1, 8.6, 4)
    limb(steel, 0.8, -3.4, 10, -3.4, 25)
    limb(wood, 1.8, -3.4, 0, -3.4, 12)
    limb(cloth, 3, -7.2, 0, -7.6, 4.6, -4.8, 6)
    limb(cloth, 3, 7.2, 0, 5.6, 6.6, -1, 10.6)
    oval(skin, -4, 6.4, 1.3, 1.3)
    oval(skin, -2.2, 11.2, 1.3, 1.3)
    oval(felt, 0, 0, 4.4, 5)
    lg.setColor(0.44, 0.48, 0.36)
    lg.ellipse("fill", -0.8, -1, 2.4, 2.8)
    lg.pop()
    View.man_data = canvas:newImageData()
    View.man_picture = lg.newImage(View.man_data)
    return View.man_data
  end
  function View.man(x, y, z)
    View.soldier_image()
    for k = 1, 2 do
      lg.setColor(k - 1, k - 1, k - 1, k == 1 and 0.39 or 1)
      lg.draw(View.man_picture, x + (2 - k) * 2 * z, y + (2 - k) * 2 * z, 0, z / 2, z / 2, 24, 56)
    end
  end

  -- One body at 0, 0 of the current axes, `zoom` screen pixels to one of the map.
  function View.body(rig, zoom)
    local r = 400
    A.Rig.frame({ rig }, 1, rig.x - r, rig.y - r, rig.x + r, rig.y + r, zoom)
    lg.setColor(1, 1, 1)
    A.Rig.draw(rig, "under")
    A.Rig.shadows("ground")
    A.Rig.draw(rig, "body")
    A.Rig.draw(rig, "front")
    A.Rig.shadows("high")
    A.Rig.draw(rig, "over")
    A.Rig.draw(rig, "glow")
    lg.setColor(1, 1, 1)
  end

  local function grid(ox, oy)
    local z = View.zoom
    local dark = View.ground == 3
    for step = 10, 50, 40 do
      if step * z >= 8 then
        lg.setColor(dark and 1 or 0, dark and 1 or 0, dark and 1 or 0, step == 50 and 0.22 or 0.09)
        for x = View.cx - (ox % step) * z - floor((View.cx - View.x) / z / step + 1) * step * z, View.x + View.w, step * z do lg.line(x, View.y, x, View.y + View.h) end
        for y = View.cy - (oy % step) * z - floor((View.cy - View.y) / z / step + 1) * step * z, View.y + View.h, step * z do lg.line(View.x, y, View.x + View.w, y) end
      end
    end
  end

  local function outline(rig, i, color)
    UI.color(color, 0.9)
    lg.setLineWidth(1.5)
    local l, curve = layout(rig, i), rig.curve[i]
    if curve then
      local pts, half = {}, (l.x1 - l.x0) / 2 * abs(rig.sx[i])
      local side = rig.sx[i] < 0 and -1 or 1
      for _, edge in ipairs({ 1, -1 }) do
        for k = edge == 1 and 0 or curve.n, edge == 1 and curve.n or 0, edge do
          local x, y, a = curve[k * 3 + 1], curve[k * 3 + 2], curve[k * 3 + 3]
          x, y = turn((x + half * edge * math.cos(a)) * side, y + half * edge * math.sin(a), rig.pa[i])
          pts[#pts + 1], pts[#pts + 2] = View.to_screen(rig.px[i] + x, rig.py[i] + y)
        end
      end
      lg.polygon("line", pts)
    else
      local pts = {}
      for _, c in ipairs({ { l.x0, l.y0 }, { l.x1, l.y0 }, { l.x1, l.y1 }, { l.x0, l.y1 } }) do
        pts[#pts + 1], pts[#pts + 2] = View.to_screen(out_of(rig, i, c[1], c[2]))
      end
      lg.polygon("line", pts)
    end
    lg.setLineWidth(1)
  end

  local function dot(x, y, r, color, square)
    lg.setColor(0, 0, 0, 0.8)
    if square then lg.rectangle("fill", x - r - 1.5, y - r - 1.5, r * 2 + 3, r * 2 + 3) else lg.circle("fill", x, y, r + 1.5) end
    UI.color(color)
    if square then lg.rectangle("fill", x - r, y - r, r * 2, r * 2) else lg.circle("fill", x, y, r) end
  end
  local LEFT, RIGHT, MIDDLE = { 0.35, 0.80, 1 }, { 1, 0.62, 0.25 }, { 1, 0.95, 0.4 }
  local function side_color(p) return p.side == 1 and LEFT or p.side == -1 and RIGHT or MIDDLE end

  -- The frame before and the one after, as shades of the whole body, without its shadow.
  local SHADE = lg.newShader([[vec4 effect(vec4 tint, Image image, vec2 at, vec2 screen) {
    vec4 c = Texel(image, at);
    float a = smoothstep(0.5, 0.8, c.a) * tint.a;
    return vec4((tint.rgb * 0.7 + c.rgb * 0.5) * a, a);
  }]])
  local function shade(rig, color)
    if not View.canvas or View.canvas:getWidth() ~= View.w or View.canvas:getHeight() ~= View.h then
      if View.canvas then View.canvas:release() end
      View.canvas = lg.newCanvas(View.w, View.h)
    end
    lg.push("all")
    lg.reset()
    lg.setCanvas(View.canvas)
    lg.clear(0, 0, 0, 0)
    lg.translate(View.cx - View.x, View.cy - View.y)
    lg.scale(View.zoom)
    View.body(rig, View.zoom)
    lg.pop()
    lg.setScissor(lg.getScissor())
    lg.setColor(color)
    lg.setBlendMode("alpha", "premultiplied")
    lg.setShader(SHADE)
    lg.draw(View.canvas, View.x, View.y)
    lg.setShader()
    lg.setBlendMode("alpha")
  end

  -- Beside wide circles the body is a speck: it is shown large in the corner as well.
  local function large(rig)
    local s = 158
    local z, m = min((s - 12) / (View.wide * 2 - 22), (s - 12) / (View.tall + 8)), View.own_middle
    if View.zoom * 1.8 > z then return end
    local x, y = View.x + 8, View.y + View.h - s - 8
    lg.setScissor(x, y, s, s)
    UI.color(View.GROUNDS[View.ground][2])
    lg.rectangle("fill", x, y, s, s)
    lg.push()
    lg.translate(x + s / 2 - m[1] * z, y + s / 2 - m[2] * z)
    lg.scale(z)
    lg.translate(-rig.x, -rig.y)
    View.body(rig, z)
    lg.pop()
    UI.color(C.line)
    lg.rectangle("line", x + 0.5, y + 0.5, s - 1, s - 1)
    lg.setScissor(View.x, View.y, View.w, View.h)
  end

  function View.draw(x, y, w, h)
    if w ~= View.w or h ~= View.h then A.fit_next = true end
    View.x, View.y, View.w, View.h = x, y, w, h
    if A.fit_next and A.rig then View.fit() A.fit_next = nil end
    local m = View.middle or { 0, 0 }
    View.cx, View.cy = floor(x + w / 2 - m[1] * View.zoom + View.dx), floor(y + h / 2 - m[2] * View.zoom + View.dy)
    lg.setScissor(x, y, w, h)
    UI.color(View.GROUNDS[View.ground][2])
    lg.rectangle("fill", x, y, w, h)
    if A.mode == "paint" and A.K then lg.setScissor() A.draw_paintings(x, y, w, h) return end
    local play = A.playing
    grid(play and play.rig.x or 0, play and play.rig.y or 0)
    if not A.rig then lg.setScissor() return end

    local z = View.zoom
    if View.soldier then
      local mx = m[1] + min(w / 2 / z - 14, View.wide or 50)
      View.man(View.cx + mx * z, View.cy + m[2] * z, z)
    end
    if play then
      lg.push()
      lg.translate(View.cx, View.cy)
      lg.scale(z)
      lg.translate(-play.rig.x, -play.rig.y)
      View.body(play.rig, z)
      lg.pop()
      if A.mode == "rules" then A.draw_ranges() large(play.rig) end
      A.play_marks(View)
    else
      if View.ghosts and A.before then shade(A.before, { 0.35, 0.60, 0.95, 0.38 }) end
      if View.ghosts and A.after then shade(A.after, { 0.95, 0.45, 0.25, 0.38 }) end
      lg.push()
      lg.translate(View.cx, View.cy)
      lg.scale(z)
      View.body(A.rig, z)
      lg.pop()
      if A.mode == "rules" then A.draw_ranges() large(A.rig) else View.handles() end
    end
    lg.setScissor()
  end

  function View.handles()
    local rig, K = A.rig, A.K
    if View.joints then
      for i, p in ipairs(K.parts) do
        if in_sight(i) then
          local x, y = View.to_screen(rig.px[i], rig.py[i])
          local ex, ey = View.to_screen(View.far(i))
          UI.color(side_color(p), 0.8)
          lg.line(x, y, ex, ey)
          dot(x, y, 2.5, side_color(p))
        end
      end
    end
    local part = A.part and K.parts[A.part]
    if part then
      local all = (A.row or A.mode == "rest") and K.groups[A.name] or { A.part }
      for _, i in ipairs(all) do outline(rig, i, { 1, 1, 1 }) end
      local x, y = View.joint()
      if A.mode == "rest" then
        -- it can be dragged here
        lg.setColor(0, 0, 0, 0.8)
        lg.circle("line", x, y, 10)
        lg.setColor(1, 1, 1)
        lg.circle("line", x, y, 9)
      end
      dot(x, y, 4, side_color(part))
    end
    local over = not View.drag and not UI.at(UI.x, UI.y) and View.limb_at(UI.x, UI.y)
    for name, limb in pairs(K.limbs) do
      if (name:match("[LR]$") or not K.limbs[name .. "L"]) and limb_in_sight(limb) then
        local x, y = View.to_screen(View.far(limb[#limb]))
        dot(x, y, (over == name or A.limb == name) and 5 or 3.5, side_color(K.parts[limb[#limb]]), true)
      end
    end
  end

  -- Where the picked part hangs, on the window; of a row at rest its first link.
  function View.joint()
    local i = A.mode == "rest" and A.row and A.first_link(A.part) or A.part
    return View.to_screen(A.rig.px[i], A.rig.py[i])
  end

  -- The mouse --------------------------------------------------------------------------------------------------------

  local function angle(x, y) return math.atan2(y, x) end
  local function wrap(a) return (a + pi) % (2 * pi) - pi end
  local function degrees(part, a) return -(part.side == -1 and -1 or 1) * math.deg(a) end

  function View.press(mx, my, button)
    if button > 1 or not A.rig or A.playing or A.mode == "rules" then
      View.drag = { pan = true, mx = mx, my = my, dx = View.dx, dy = View.dy }
      return
    end
    local x, y = View.to_body(mx, my)
    local limb = View.limb_at(mx, my)
    local top = View.part_at(x, y)
    local d = { mx = mx, my = my, x = x, y = y, limb = limb }
    if A.mode == "rest" and A.part then
      local jx, jy = View.joint()
      if (jx - mx) ^ 2 + (jy - my) ^ 2 < 100 then d.joint, d.limb, limb = true, nil, nil end
    end
    d.part = d.joint and A.part or limb and A.K.limbs[limb][#A.K.limbs[limb]] or (A.part and View.covers(A.rig, A.part, x, y) and A.part) or top
    d.top = limb and d.part or top
    if not d.part then
      A.pick(nil)
      d.pan, d.dx, d.dy = true, View.dx, View.dy
    elseif limb then A.pick(d.part, limb)
    elseif d.part ~= A.part then A.pick(d.part) end
    View.drag = d
  end

  -- What the drag is, from the keys held when it begins.
  local function begin(d)
    local rig, i = A.rig, d.part
    local part = A.K.parts[i]
    local shift, ctrl, alt = A.held("shift"), A.held("ctrl"), A.held("alt")
    if not A.can_change() then View.drag = nil return end
    d.values = A.values(A.name)
    d.jx, d.jy = rig.px[i], rig.py[i]
    if A.mode == "rest" and A.row then d.jx, d.jy = rig.px[A.first_link(i)], rig.py[A.first_link(i)] end
    d.from = angle(d.x - d.jx, d.y - d.jy)
    if d.limb and not shift and not ctrl then
      local leg = d.limb:lower():find("leg") ~= nil
      d.way = leg ~= alt and "to" or "turns"
      d.ex, d.ey = View.far(i)
    elseif shift or d.joint then
      d.way = "move"
      -- how far one step of x and of y goes on the screen depends on what the part hangs on: tried out once
      local x0, y0 = rig.px[i], rig.py[i]
      local probe = {}
      for _, k in ipairs({ "x", "y" }) do
        local undo = A.try(function(put) put(k, (d.values[k] or 0) + 10) end)
        probe[k] = { (A.rig.px[i] - x0) / 10, (A.rig.py[i] - y0) / 10 }
        undo()
      end
      d.probe = probe
    elseif ctrl then
      d.way = "bend"
      if part.link and not A.row then A.pick_row() d.values = A.values(A.name) end
      local first = A.first_link(i)
      d.jx, d.jy = rig.px[first], rig.py[first]
      d.from = angle(d.x - d.jx, d.y - d.jy)
    elseif alt then
      d.way = "stretch"
      -- Along: from the joint, of a row the first link's, to its far end. Where most of the part lies on one side of its
      -- joint that side counts, also for a grip on the short end.
      local first = A.row and A.first_link(i) or i
      local l, ux, uy = layout(rig, i), turn(0, 1, rig.pa[i])
      d.jx, d.jy = rig.px[first], rig.py[first]
      if first ~= i then
        local far = sqrt((d.x - d.jx) ^ 2 + (d.y - d.jy) ^ 2)
        ux, uy = (d.x - d.jx) / far, (d.y - d.jy) / far
      end
      local along = (d.x - d.jx) * ux + (d.y - d.jy) * uy
      local up, down = abs(l.y0), abs(l.y1)
      if up * 0.6 > down or along < 0 and up > down * 0.6 then ux, uy, along = -ux, -uy, -along end
      -- Across: from the part's own middle, to whichever side it was gripped.
      local across, sx, sy = turn(d.x - rig.px[i], d.y - rig.py[i], -rig.pa[i]), turn(1, 0, rig.pa[i])
      if across < 0 then across, sx, sy = -across, -sx, -sy end
      -- a grip near the joint would make each pixel count for too much: it counts as one in the middle of that side
      local least = 6 / View.zoom
      d.long, d.wide = { ux, uy, max(along, least, first == i and max(up, down) / 2 or 0) }, { sx, sy, max(across, least) }
    else d.way = "turn" end
  end

  function View.moved(mx, my)
    local d = View.drag
    if not d then return end
    if d.pan then View.dx, View.dy = d.dx + mx - d.mx, d.dy + my - d.my return end
    if not d.way then
      if abs(mx - d.mx) + abs(my - d.my) < 4 then return end
      begin(d)
      if not d.way or not View.drag then return end
    end
    local x, y = View.to_body(mx, my)
    local part, v = A.K.parts[d.part], d.values
    local function swing() return degrees(part, wrap(angle(x - d.jx, y - d.jy) - d.from)) end
    if d.way == "turn" then
      A.change(d, function(put) put("turn", Edit.round("turn", (v.turn or 0) + swing())) end)
    elseif d.way == "bend" then
      A.change(d, function(put) put("bend", Edit.round("bend", (v.bend or 0) + 2 * swing())) end)
    elseif d.way == "move" then
      local a, b = d.probe.x, d.probe.y
      local det = a[1] * b[2] - a[2] * b[1]
      if abs(det) < 1e-6 then return end
      local dx, dy = x - d.x, y - d.y
      A.change(d, function(put)
        put("x", Edit.round("x", (v.x or 0) + (dx * b[2] - dy * b[1]) / det))
        put("y", Edit.round("y", (v.y or 0) + (dy * a[1] - dx * a[2]) / det))
      end)
    elseif d.way == "stretch" then
      local function way(axis) return (x - d.x) * axis[1] + (y - d.y) * axis[2] end
      d.key = d.key or (abs(way(d.long)) >= abs(way(d.wide)) and "long" or "wide")
      -- past the joint there is nothing left to shorten
      A.change(d, function(put) put(d.key, max(0.1, Edit.round(d.key, (v[d.key] or 1) * (1 + way(d[d.key]) / d[d.key][3])))) end)
    else
      A.reach(d, d.limb, d.ex + x - d.x, d.ey + y - d.y, d.way)
    end
  end

  function View.release()
    local d = View.drag
    View.drag = nil
    if d and not d.pan and not d.way and d.top then A.pick(d.top, d.limb) end
  end

  function View.wheel(steps, mx, my)
    if A.held("ctrl") or not A.part or A.playing then
      local x, y = View.to_body(mx, my)
      View.zoom = max(0.2, min(24, View.zoom * (steps > 0 and 1.15 or 1 / 1.15)))
      local m = View.middle or { 0, 0 }
      View.dx = mx - x * View.zoom - (View.x + View.w / 2 - m[1] * View.zoom)
      View.dy = my - y * View.zoom - (View.y + View.h / 2 - m[2] * View.zoom)
      return
    end
    if not A.can_change() then return end
    local v = A.values(A.name).turn or 0
    A.change("wheel " .. A.name, function(put) put("turn", v + steps * (A.held("shift") and 5 or 1)) end)
  end

  return View
end
