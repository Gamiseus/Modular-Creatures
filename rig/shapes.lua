-- The plain shapes that stand in for parts nobody has painted: where their joints are, and their picture.
return function(Rig)
  local min, max, floor, ceil, sqrt, pi, sin, cos = math.min, math.max, math.floor, math.ceil, math.sqrt, math.pi, math.sin, math.cos

  -- A closed curve through points given as x in halves of the width, y in shares of the length.
  local function curve(w, l, p)
    local out, n = {}, #p / 2
    local function at(i) i = (i - 1) % n return p[i * 2 + 1] * w / 2, p[i * 2 + 2] * l end
    for i = 1, n do
      local ax, ay = at(i - 1) local bx, by = at(i) local cx, cy = at(i + 1) local dx, dy = at(i + 2)
      for s = 0, 5 do
        local t = s / 6
        local a, b, c, d = -t * (1 - t) ^ 2 / 2, 1 - 2.5 * t * t + 1.5 * t ^ 3, t / 2 + 2 * t * t - 1.5 * t ^ 3, (t ^ 3 - t * t) / 2
        out[#out + 1] = a * ax + b * bx + c * cx + d * dx
        out[#out + 1] = a * ay + b * by + c * cy + d * dy
      end
    end
    return out
  end
  -- The same with corners.
  local function edges(w, l, p)
    local out = {}
    for i = 1, #p, 2 do out[i], out[i + 1] = p[i] * w / 2, p[i + 1] * l end
    return out
  end
  local function both(half)
    local out = {}
    for i = 1, #half do out[i] = half[i] end
    for i = #half - 1, 1, -2 do if half[i] ~= 0 then out[#out + 1] = -half[i] out[#out + 1] = half[i + 1] end end
    return out
  end
  -- Two half circles, the upper one of radius r1, the lower one of r2.
  local function capsule(w, l, r1, r2)
    local out = {}
    for i = 0, 10 do local a = pi + i * pi / 10 out[#out + 1] = cos(a) * r1 out[#out + 1] = r1 + sin(a) * r1 end
    for i = 0, 10 do local a = i * pi / 10 out[#out + 1] = cos(a) * r2 out[#out + 1] = l - r2 + sin(a) * r2 end
    return out
  end
  local function arc(w, l, y, half, dip)
    local out = {}
    for i = -3, 3 do out[#out + 1] = i / 3 * half * w / 2 out[#out + 1] = y * l + (1 - (i / 3) ^ 2) * dip * l end
    return out
  end

  -- Each gives its outline and its lines: { points, width, light } with light 1 as the ground, or { points, width, r, g, b }.
  -- role: the creature's colour it takes. color: the one it has without. thin: share of the usual outline, for small shapes.
  local shapes = {
    plate = { role = "shell", color = "6b7550", joint = "middle", draw = function(w, l)
      return curve(w, l, both({ 0, 0, .62, .06, .96, .32, .92, .64, .55, .94, 0, 1 })),
        { { arc(w, l, .26, .62, .07), 1, .72 }, { arc(w, l, .48, .7, .08), 1, .72 }, { arc(w, l, .7, .58, .07), 1, .72 } }
    end },
    blob = { role = "skin", color = "7c7f58", joint = "middle", draw = function(w, l)
      return curve(w, l, { -.1, 0, .6, .07, .98, .38, .8, .78, .25, 1, -.45, .93, -.98, .62, -.82, .2 }),
        { { { -.3 * w / 2, .3 * l, -.25 * w / 2, .31 * l }, w * .16, .8 }, { { .35 * w / 2, .6 * l, .36 * w / 2, .62 * l }, w * .2, .8 }, { { -.4 * w / 2, .7 * l, -.38 * w / 2, .7 * l }, w * .1, .8 } }
    end },
    eye = { thin = .7, color = "e8c84a", joint = "middle", draw = function(w, l)
      return curve(w, l, { 0, 0, .7, .15, 1, .5, .7, .85, 0, 1, -.7, .85, -1, .5, -.7, .15 }), { { { 0, .34 * l, 0, .72 * l }, w * .26, .1, .08, .07 } }
    end },
    head = { role = "shell", color = "78825a", joint = "head", draw = function(w, l)
      local lines = { { { 0, .16 * l, 0, .5 * l }, 1, .74 }, { { -.22 * w / 2, .87 * l, -.22 * w / 2, .89 * l }, 1, .45 }, { { .22 * w / 2, .87 * l, .22 * w / 2, .89 * l }, 1, .45 } }
      for s = -1, 1, 2 do
        local x, y, r = s * .56 * w / 2, .56 * l, max(1.6, w * .15)
        lines[#lines + 1] = { { x, y, x, y + .02 * l }, r + 1, .09, .07, .06 }
        lines[#lines + 1] = { { x, y, x, y + .02 * l }, r, .94, .8, .3 }
      end
      return curve(w, l, both({ 0, 0, .6, .05, .97, .32, .84, .62, .5, .86, .3, .99, 0, 1 })), lines
    end },
    limb = { role = "shell", color = "69734e", draw = function(w, l)
      return capsule(w, l, min(w / 2, l / 3), min(w * .38, l / 3)), { { { -.12 * w, l * .22, -.08 * w, l * .74 }, w * .13, 1.14 } }
    end },
    link = { role = "shell", color = "69734e", draw = function(w, l)
      return curve(w, l, both({ 0, 0, .72, .05, .92, .3, .98, .66, .7, .95, 0, 1 })), { { arc(w, l, .5, .66, .1), 1, .72 } }
    end },
    jaw = { thin = .6, role = "skin", color = "9a8a62", draw = function(w, l)
      return edges(w, l, both({ 0, 0, .7, .04, 1, .3, .96, .68, .62, 1, .42, .74, .3, .82, .16, .66, 0, .7 })), { { { 0, .1 * l, 0, .5 * l }, 1, .72 } }
    end },
    hand = { thin = .55, role = "skin", color = "9a8a62", draw = function(w, l)
      return curve(w, l, { 0, 0, .55, .06, .72, .32, 1, .42, .92, .62, .66, .6, .62, .92, .36, .96, .3, .7, .12, 1, -.12, 1, -.18, .7, -.4, .97, -.62, .9, -.6, .55, -.86, .66, -1, .5, -.72, .28, -.55, .06 }), {}
    end },
    claw = { thin = .55, role = "claw", color = "b7a67c", tip = true, draw = function(w, l)
      return edges(w, l, both({ 0, 0, .5, .03, .72, .22, .92, .5, 1, .74, .84, .92, .6, .7, .4, .54, .34, .84, 0, 1 })), { { { 0, .22 * l, 0, .7 * l }, 1, 1.15 } }
    end },
    blade = { role = "claw", color = "d6c79c", tip = true, draw = function(w, l)
      return curve(w, l, both({ 0, 0, .6, .02, .74, .12, .95, .3, .74, .6, .36, .86, 0, 1 })), { { { .1 * w, .1 * l, .2 * w, .34 * l, .1 * w, .7 * l, 0, .9 * l }, max(1, w * .13), 1.18 } }
    end },
    spike = { thin = .75, role = "claw", color = "d6c79c", tip = true, draw = function(w, l)
      return edges(w, l, both({ 0, 0, .7, .02, 1, .12, .62, .5, 0, 1 })), { { { -.14 * w, .12 * l, -.06 * w, .6 * l }, max(.8, w * .12), 1.18 } }
    end },
    gun = { color = "5d5f63", draw = function(w, l)
      return edges(w, l, both({ 0, 0, .7, 0, 1, .06, 1, .46, .52, .52, .42, .92, .6, .93, .6, 1, 0, 1 })), { { { -.7 * w / 2, .24 * l, .7 * w / 2, .24 * l }, 1, .62 }, { { 0, .5 * l, 0, .92 * l }, max(1, w * .14), 1.25 } }
    end },
    -- Its front edge is on the side of -x: hung out to the left it points ahead.
    wing = { role = "skin", color = "7a6b80", draw = function(w, l)
      local lines, x, y = {}, -.62 * w / 2, .16 * l
      for _, to in ipairs({ { .86, .3 }, { .84, .56 }, { .46, .8 }, { -.06, .98 } }) do lines[#lines + 1] = { { x, y, to[1] * w / 2, to[2] * l }, 1.2, .5 } end
      return edges(w, l, { 0, 0, -.6, .04, -1, .22, -.78, .62, -.1, 1, .02, .84, .5, .82, .46, .64, .9, .58, .66, .42, .94, .3, .56, .2, .3, .04 }), lines
    end },
    mound = { color = "5a4a35", joint = "middle", draw = function(w, l)
      local out, lines = {}, { { { -.1 * w, .5 * l, .1 * w, .5 * l }, w * .34, .45 } }
      for i = 0, 17 do local a, r = i * pi / 9, i % 2 == 0 and 1 or .8 out[#out + 1] = cos(a) * r out[#out + 1] = .5 + sin(a) * r / 2 end
      for i = 0, 5 do local a = i * pi / 3 + .4 lines[#lines + 1] = { { cos(a) * .36 * w, (.5 + sin(a) * .36) * l, cos(a) * .37 * w, (.5 + sin(a) * .37) * l }, w * .09, 1.25 } end
      return curve(w, l, out), lines
    end },
    -- The same in water: dark in the middle, with foam round it.
    pool = { thin = 0, color = "3d6073", joint = "middle", draw = function(w, l)
      local out, lines = {}, {}
      for i = 0, 17 do local a, r = i * pi / 9, i % 3 == 0 and .9 or 1 out[#out + 1] = cos(a) * r out[#out + 1] = .5 + sin(a) * r / 2 end
      for i, foam in ipairs({ { .46, 0, 1.1 }, { .44, 1.7, .7 }, { .46, 3, 1.2 }, { .43, 4.8, .9 }, { .34, .7, .8 }, { .31, 2.6, .5 }, { .35, 4.2, .7 }, { .22, 5.6, .6 } }) do
        local line = {}
        for t = 0, 5 do local a, r = foam[2] + t / 5 * foam[3], foam[1] + .025 * sin(t * 2 + i) line[#line + 1] = cos(a) * r * w line[#line + 1] = (.5 + sin(a) * r) * l end
        lines[#lines + 1] = { line, w * (i < 5 and .05 or .025), .78, .88, .92 }
      end
      return curve(w, l, out), lines
    end },
    -- What is seen of one that swims below: nothing but where it is.
    shade = { thin = 0, color = "081420", joint = "middle", draw = function(w, l)
      local out = {}
      for i = 0, 17 do local a = i * pi / 9 out[#out + 1] = cos(a) out[#out + 1] = .5 + sin(a) / 2 end
      return curve(w, l, out), {}
    end },
  }

  -- Its joint and far joint, from the upper left corner of its box.
  function Rig.shape_joints(shape, w, l)
    local s = shapes[shape] or shapes.limb
    if s.joint == "middle" then return w / 2, l / 2, w / 2, l end
    if s.joint == "head" then return w / 2, l / 5, w / 2, l end
    local d = min(w / 2, l / 4)
    return w / 2, d, w / 2, s.tip and l or l - d
  end

  -- The creature's colour for it: a colour, or the name of one of its roles.
  function Rig.shape_color(shape, color, roles)
    local s = shapes[shape] or shapes.limb
    local role = color or s.role
    color = role and roles and roles[role] or color
    return type(color) == "string" and color:match("^#?(%x%x%x%x%x%x)$") or s.color
  end

  local function near(p, x, y, closed)
    local best, n = 1e9, #p
    local ax, ay = p[1], p[2]
    if closed then ax, ay = p[n - 1], p[n] end
    for i = closed and 1 or 3, n, 2 do
      local bx, by = p[i], p[i + 1]
      local dx, dy = bx - ax, by - ay
      local t = ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy + 1e-9)
      if t < 0 then t = 0 elseif t > 1 then t = 1 end
      dx, dy = x - ax - dx * t, y - ay - dy * t
      best = min(best, dx * dx + dy * dy)
      ax, ay = bx, by
    end
    return sqrt(best)
  end
  local function inside(p, x, y)
    local odd, n = false, #p
    local ax, ay = p[n - 1], p[n]
    for i = 1, n, 2 do
      local bx, by = p[i], p[i + 1]
      if (ay > y) ~= (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax then odd = not odd end
      ax, ay = bx, by
    end
    return odd
  end

  -- An ImageData of w by l at px painted pixels for each, with an outline `ink` wide.
  function Rig.shape_picture(shape, w, l, px, color, ink)
    local W, H = max(1, ceil(w * px)), max(1, ceil(l * px))
    local s = shapes[shape] or shapes.limb
    -- Half a painted pixel stays free all round, or the edge is cut hard.
    local free = .5 / px
    local outline, lines = s.draw(max(w - free * 2, free), max(l - free * 2, free))
    local r, g, b = tonumber(color:sub(1, 2), 16) / 255, tonumber(color:sub(3, 4), 16) / 255, tonumber(color:sub(5, 6), 16) / 255
    ink = min(ink * (s.thin or 1), w / 5, l / 5)
    local depth, deepest = {}, 0
    for i = 0, W * H - 1 do
      local x, y = (i % W + .5) / px - w / 2, (floor(i / W) + .5) / px - free
      local d = near(outline, x, y, true)
      depth[i] = inside(outline, x, y) and d or -d
      deepest = max(deepest, depth[i])
    end
    local image = love.image.newImageData(W, H)
    image:mapPixel(function(ix, iy)
      local d = depth[iy * W + ix]
      local a = min(1, max(0, d * px + .5))
      if a == 0 then return 0, 0, 0, 0 end
      local t = min(1, max(0, (d - ink) / max(deepest * .8 - ink, .01)))
      local light = .66 + .44 * t * t * (3 - 2 * t)
      local cr, cg, cb = r * light, g * light, b * light
      local x, y = (ix + .5) / px - w / 2, (iy + .5) / px - free
      for i = 1, #lines do
        local line = lines[i]
        local k = min(1, max(0, (line[2] / 2 - near(line[1], x, y)) * px + .5))
        if k > 0 then
          if line[4] then cr, cg, cb = cr + (line[3] - cr) * k, cg + (line[4] - cg) * k, cb + (line[5] - cb) * k
          else local m = 1 + (line[3] - 1) * k cr, cg, cb = cr * m, cg * m, cb * m end
        end
      end
      local k = min(1, max(0, (ink - d) * px + .5))
      return min(1, cr + (.09 - cr) * k), min(1, cg + (.075 - cg) * k), min(1, cb + (.06 - cb) * k), a
    end)
    return image
  end
  Rig.shape_names = { "plate", "limb", "blade", "head", "jaw", "link", "wing", "claw", "hand", "gun", "blob", "spike", "eye" }
end
