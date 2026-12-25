-- Draws the bodies: every part through one batch, bent ones through a mesh, shadows on a canvas of their own.
return function(Rig)
  local lg = love and love.graphics      -- creatures are also compiled where there is no LOVE
  local min, max, floor, ceil, abs, sin, cos, sqrt, pi = math.min, math.max, math.floor, math.ceil, math.abs, math.sin, math.cos, math.sqrt, math.pi
  local UNDER, FEET, BODY, FRONT, OVER, GLOW = 1, 2, 3, 4, 5, 6
  local PASS = { under = UNDER, body = BODY, front = FRONT, over = OVER, glow = GLOW }
  local TALL, LOW, HIGH = 26, 14, 45        -- from this height on a body is cut: what lies lowest and below LOW is under the men, what lies on top and above HIGH over the roofs
  local SHADE, DROP, FALL = .39, 1.5, .42   -- how dark a shadow is, and how far from a part: DROP + FALL * height

  -- ---------------------------------------------------------------- buffers
  -- A page has a buffer for each use: a batch for straight parts and a mesh for bent ones. Bodies over the roofs are in "sky".
  local open = { live = { n = 0 }, sky = { n = 0 }, ground = { n = 0 }, high = { n = 0 }, dead = { n = 0 }, dead_ground = { n = 0 } }
  -- Bent parts throw their shadow from the same corners: Shade is how far away it falls and how solid it is.
  local BODIES = { ground = "live", high = "sky", dead_ground = "dead" }
  local FORMAT = { { "VertexPosition", "float", 2 }, { "VertexTexCoord", "float", 2 }, { "VertexColor", "byte", 4 }, { "Shade", "float", 2 } }
  local shade_shader

  local function buffer(page, use)
    local b = page[use]
    if not b then
      b = { page = page, batch = lg.newSpriteBatch(page.image, 1000, "stream"), rows = {}, room = 0, n = 0, m = 0 }
      page[use] = b
    end
    if not b.open then
      b.open, b.n, b.m = true, 0, 0
      b.batch:clear()
      b.batch:setColor(1, 1, 1, 1)
      b.r, b.g, b.b, b.a = 1, 1, 1, 1
      local list = open[use]
      list.n = list.n + 1
      list[list.n] = b
    end
    return b
  end
  local function clear(use)
    local list = open[use]
    for i = 1, list.n do list[i].open = nil list[i] = nil end
    list.n = 0
  end
  local function send(use)
    local list = open[use]
    for i = 1, list.n do
      local b = list[i]
      if b.m > b.room then
        b.room = max(2048, b.m * 2)
        if b.mesh then b.mesh:release() end
        b.mesh = lg.newMesh(FORMAT, b.room, "strip", "stream")
        b.mesh:setTexture(b.page.image)
      end
      if b.m > 0 then b.mesh:setVertices(b.rows, 1, b.m) end
    end
  end
  local function color(b, r, g, bl, a)
    if b.r ~= r or b.g ~= g or b.b ~= bl or b.a ~= a then
      b.r, b.g, b.b, b.a = r, g, bl, a
      b.batch:setColor(r, g, bl, a)
    end
  end

  -- What a pass of a body is: pieces of the buffers one after the other.
  local function ranges() return { n = 0, buffer = {}, bent = {}, first = {}, count = {} } end
  local live, dead = ranges(), ranges()
  local function put(R, b, bent, first, count, fresh)
    local n = R.n
    if fresh or n == 0 or R.buffer[n] ~= b or R.bent[n] ~= bent then
      n = n + 1
      R.n, R.buffer[n], R.bent[n], R.first[n], R.count[n] = n, b, bent, first, 0
    end
    R.count[n] = R.count[n] + count
  end
  local function draw_ranges(R, from, to)
    for i = from, to do
      local b = R.buffer[i]
      local what = R.bent[i] and b.mesh or b.batch
      what:setDrawRange(R.first[i], R.count[i])
      lg.draw(what)
    end
  end

  -- ---------------------------------------------------------------- one body, worked out when its frame changes
  local line, fine = {}, {}      -- the middle line of a painting at its cuts, and in finer steps

  -- How far from x, y one can go along dx, dy and still be in the box, `free` more allowed.
  local function reach(x, y, dx, dy, w, h, free)
    local t = 1e9
    if dx > 1e-6 then t = min(t, (w + free - x) / dx) elseif dx < -1e-6 then t = min(t, (-free - x) / dx) end
    if dy > 1e-6 then t = min(t, (h + free - y) / dy) elseif dy < -1e-6 then t = min(t, (-free - y) / dy) end
    return max(0, t)
  end
  -- How far the paint goes along dx, dy, a step of one painted pixel. shortcut: a gap of 6 painted pixels ends it; widen it if a claw with loose barbs is ever cut.
  local function paint(p, x, y, dx, dy)
    local far = reach(x, y, dx, dy, p.w, p.h, 0)
    local t, last, gap, data = 0, 0, 0, p.page.data
    while t < far and gap <= 6 do
      local px, py = floor(x + dx * t), floor(y + dy * t)
      if px >= 0 and py >= 0 and px < p.w and py < p.h then
        local _, _, _, a = data:getPixel(p.x + px, p.y + py)
        if a > .02 then last, gap = t, 0 else gap = gap + 1 end
      end
      t = t + 1
    end
    return last + 2
  end

  local FINE = 4
  -- How far the paint of a curved painting goes to both sides of its middle line, at n * FINE steps, and beyond its ends. In
  -- painted pixels, with the direction it was measured in. Measured once for each painting.
  local function edges(p, n)
    local E = p.edges
    if E and E.n == n then return E end
    E = { n = n, left = {}, right = {}, c = {}, s = {} }
    p.edges = E
    Rig.middle(p.spine, p.length, p.px, p.px, n * FINE, fine)
    for f = 0, n * FINE do
      local x, y, a = fine[f * 3 + 1] + p.ox, fine[f * 3 + 2] + p.oy, fine[f * 3 + 3]
      local c, s = cos(a), sin(a)
      E.c[f], E.s[f], E.left[f], E.right[f] = c, s, paint(p, x, y, -c, -s), paint(p, x, y, c, s)
      if f == 0 then E.above = paint(p, x, y, s, -c) end
      if f == n * FINE then E.below = paint(p, x, y, -s, c) end
    end
    return E
  end

  local function corner(B, k, p, mx, my, dx, dy, sign, ux, uy)
    local v, size = B.v + 1, p.page.size
    local x, y, a = B.x[k], B.y[k], B.a[k]
    local c, s = cos(a), sin(a)
    dx = dx * sign
    x, y = x + dx * c - dy * s, y + dx * s + dy * c
    B.v, B.vx[v], B.vy[v], B.vu[v], B.vv[v] = v, x, y, (p.x + p.ox + mx * ux) / size, (p.y + p.oy + my * uy) / size
    return x * x + y * y
  end

  -- Adds a bent part to the corners of B: the painting is cut across its middle line, and each cut is laid across the curve.
  -- Cut -1 lies above the joint, cut n + 1 beyond the far one. Gives how far it reaches from the body's middle.
  local function strip(B, k, p, curve, sx, sy, sign)
    local n, spine = curve.n, p.spine
    Rig.middle(spine, p.length, sx, sy, n, line)
    local E = spine and edges(p, n)
    local ux, uy = p.px / sx, p.px / sy      -- painted pixels for one of the stretched part
    -- Only as many cuts as it takes to stay within a fifth of a pixel of the curve.
    local most, length = 0, 0
    for j = 1, n do
      local e = j * 3
      most = max(most, abs(curve[e + 3] - curve[e]), abs(line[e + 3] - line[e]))
      length = length + sqrt((curve[e + 1] - curve[e - 2]) ^ 2 + (curve[e + 2] - curve[e - 1]) ^ 2)
    end
    local cuts = min(n, max(1, ceil(sqrt(length * most * n / 1.6))))
    while n % cuts > 0 do cuts = cuts + 1 end
    local step = n / cuts
    B.strip[k], B.corners[k] = B.v + 1, 2 * (cuts + 3) + 2
    local far = 0
    for cut = -1, cuts + 1 do
      local j = cut < 0 and -1 or cut > cuts and n + 1 or cut * step
      local e = min(n, max(0, j)) * 3
      local mx, my, ma = line[e + 1], line[e + 2], line[e + 3]
      local cx, cy, ca = curve[e + 1] * p.hand, curve[e + 2], curve[e + 3] * p.hand
      local nx, ny, left, right = cos(ma), sin(ma), 0, 0
      local dx, dy = cos(ca), sin(ca)
      local way = 0
      if j < 0 then way = E and -E.above * sqrt((E.s[0] / ux) ^ 2 + (E.c[0] / uy) ^ 2) or -(p.oy + 1) / uy
      elseif j > n then way = E and E.below * sqrt((E.s[n * FINE] / ux) ^ 2 + (E.c[n * FINE] / uy) ^ 2) or max(0, p.h - p.oy - my * uy + 1) / uy end
      mx, my, cx, cy = mx - ny * way, my + nx * way, cx - dy * way, cy + dx * way
      if spine then
        -- As wide as the paint is anywhere near this cut.
        for f = max(0, (e / 3 - step) * FINE + 1), min(n, e / 3 + step) * FINE - (e < n * 3 and 1 or 0) do
          local k = sqrt((E.c[f] / ux) ^ 2 + (E.s[f] / uy) ^ 2)
          left, right = max(left, E.left[f] * k), max(right, E.right[f] * k)
        end
        left = min(left, reach(mx * ux + p.ox, my * uy + p.oy, -nx * ux, -ny * uy, p.w, p.h, 6))
        right = min(right, reach(mx * ux + p.ox, my * uy + p.oy, nx * ux, ny * uy, p.w, p.h, 6))
      else
        left, right = (p.ox + 1) / ux, (p.w - p.ox + 1) / ux
      end
      -- The first and last corner are there twice, so strips can follow each other in one mesh.
      for _ = 0, j < 0 and 1 or 0 do far = max(far, corner(B, k, p, mx - nx * left, my - ny * left, cx - dx * left, cy - dy * left, sign, ux, uy)) end
      for _ = 0, j > n and 1 or 0 do far = max(far, corner(B, k, p, mx + nx * right, my + ny * right, cx + dx * right, cy + dy * right, sign, ux, uy)) end
    end
    return sqrt(far)
  end

  local function body_of()
    return { from = {}, to = {}, first = {}, last = {}, part = {}, piece = {}, x = {}, y = {}, a = {}, kx = {}, ky = {}, h = {}, al = {}, shadow = {}, limb = {}, strip = {}, corners = {}, vx = {}, vy = {}, vu = {}, vv = {}, pass = {}, v = 0, n = 0, reach = 0 }
  end
  local function kind_of(rig) return type(rig.kind) == "table" and rig.kind or Rig.kinds[rig.kind] end
  local function share(v) return v == true and 1 or tonumber(v) or 0 end

  -- The part under the highest seat, or nil: only what lies over that one is drawn after the riders.
  local function seat_of(K)
    local seat
    for name, socket in pairs(K.facts and (K.facts.seats or 0) > 0 and K.sockets or {}) do
      local part = name:find("^seat") and K.parts[socket.part]
      if part and (not seat or part.order > seat.order) then seat = part end
    end
    return seat
  end
  -- Which pass each part belongs to. A body is only cut between what lies lower and what lies higher in this frame, never
  -- through its layers: runs from the bottom and from the top of the drawing order, by height and layer at rest.
  local function passes(K, rig, seat, pass)
    local parts, show, bottom, top = K.parts, rig.show, 1, rig.n
    local tall = (K.facts and K.facts.tall or 0) >= TALL
    for k = 1, top do pass[show[k]] = rig.above and OVER or BODY end
    -- Whoever it holds lies under the limb that holds him, as the layers are in this frame.
    local holds = rig.holds
    for k = 1, holds and top or 0 do
      if holds[show[k]] then
        for i = k, top do pass[show[i]] = FRONT end
        top, seat, tall = k - 1, nil, false
        break
      end
    end
    -- Under a seat over the roofs lies the rest of what is up there; above any other seat it lies over what is before the rider.
    local seat_high = seat and (seat.h or 4) > HIGH
    for run = 1, 2 do
      local front = seat_high == (run == 1)
      while top > 0 do
        local part = parts[show[top]]
        if front and part.order > seat.order then pass[show[top]] = FRONT
        elseif not front and tall and (part.h or 4) > HIGH then pass[show[top]] = OVER
        else break end
        top = top - 1
      end
    end
    while tall and not rig.above and bottom <= top and (parts[show[bottom]].h or 4) < LOW do pass[show[bottom]] = FEET bottom = bottom + 1 end
  end
  -- Which joined limb each part belongs to, by a number.
  local function joints(K, limb)
    for i = 1, #K.parts do limb[i] = 0 end
    local number = 0
    for _, name in ipairs(type(K.look.joined) == "table" and K.look.joined or {}) do
      for _, side in ipairs({ "", "L", "R" }) do
        number = number + 1
        for _, i in ipairs(K.limbs and K.limbs[name .. side] or {}) do limb[i] = number end
      end
      for _, i in ipairs(K.named and K.named[name] and K.groups[name] or {}) do limb[i] = number end
    end
  end

  -- Adds part i to the pieces of B, in the painting p.
  local function add(rig, B, i, p, alpha, shadow)
    local k = B.n + 1
    B.n = k
    local sx, sy = rig.sx[i] * p.hand, rig.sy[i]
    B.part[k], B.piece[k], B.x[k], B.y[k], B.a[k], B.h[k] = i, p, rig.px[i], rig.py[i], rig.pa[i], rig.ph[i]
    B.kx[k], B.ky[k] = sx / p.px, sy / p.px
    B.al[k], B.shadow[k], B.strip[k] = alpha, shadow, 0
    local far
    if rig.curve[i] and abs(sx) > .001 and abs(sy) > .001 then
      far = strip(B, k, p, rig.curve[i], abs(sx), abs(sy), sx < 0 and -1 or 1)
    else
      local w, h = max(p.ox, p.w - p.ox) * abs(B.kx[k]), max(p.oy, p.h - p.oy) * abs(B.ky[k])
      far = sqrt(rig.px[i] ^ 2 + rig.py[i] ^ 2) + sqrt(w * w + h * h)
    end
    B.reach = max(B.reach, far)
  end
  -- Parts of joined limbs that lie over each other with nothing else between: each limb whole, then again without its outlines,
  -- which covers those that run across a joint.
  local waiting, waits = {}, 0
  local function add_joined(rig, B, K)
    for first = 1, waits do
      local limb, many = waiting[first] and B.limb[waiting[first]], 0
      if limb then
        for k = first, waits do
          local i = waiting[k]
          if i and B.limb[i] == limb then
            add(rig, B, i, Rig.piece(K, rig.look, i, rig.art[i]), rig.al[i], K.parts[i].shadow ~= false)
            many = many + 1
          end
        end
        for k = first, waits do
          local i = waiting[k]
          if i and B.limb[i] == limb then
            local inner = many > 1 and Rig.inside(K, Rig.piece(K, rig.look, i, rig.art[i]))
            if inner then add(rig, B, i, inner, rig.al[i], false) end
            waiting[k] = false
          end
        end
      end
    end
    waits = 0
  end

  local function work_out(rig, B)
    local K = kind_of(rig)
    -- Nothing may still point to pages that were given up.
    if B.painted ~= Rig.painted then B.piece = {} end
    B.stamp, B.painted, B.v, B.n, B.reach = rig.stamp, Rig.painted, 0, 0, 0
    if B.kind ~= K then
      B.kind, B.seat = K, seat_of(K)
      joints(K, B.limb)
    end
    passes(K, rig, B.seat, B.pass)
    local sunk = share(rig.sunk or rig.depth)
    for pass = FEET, GLOW do
      B.first[pass] = B.n + 1
      for s = 1, rig.n do
        local i = rig.show[s]
        local part = K.parts[i]
        local glow = share(rig.gl[i])
        if (pass == GLOW and glow > 0 or B.pass[i] == pass) and (sunk <= 0 or (part.h or 4) >= sunk) then
          if pass ~= GLOW and B.limb[i] > 0 and rig.al[i] >= 1 then
            waits = waits + 1
            waiting[waits] = i
          else
            add_joined(rig, B, K)
            add(rig, B, i, Rig.piece(K, rig.look, i, pass == GLOW and "@glow" or rig.art[i]), rig.al[i] * (pass == GLOW and glow or 1), pass ~= GLOW and part.shadow ~= false)
          end
        end
      end
      add_joined(rig, B, K)
      B.last[pass] = B.n
    end
  end

  -- ---------------------------------------------------------------- filling the buffers
  local function rows_of(b, count)
    local rows, m = b.rows, b.m
    for v = #rows + 1, m + count do rows[v] = { 0, 0, 0, 0, 1, 1, 1, 1, 0, 0 } end
    b.m = m + count
    return rows, m
  end

  -- Turned pieces of a body into its buffers and its shadow's. alone: each pass is drawn by itself; dead ones run on.
  local function fill(rig, B, R, use, shade, alone, dim, flat)
    local turn = rig.heading - pi / 2
    local c, s, X, Y = cos(turn), sin(turn), rig.x, rig.y
    local up = rig.height or 0
    local g = 1 + min(.25, up * .0025)
    local light = dim * min(1, 1 + share(rig.light) - share(B.kind.look.individuals and B.kind.look.individuals.light))
    local cold, burnt = share(rig.frozen), share(rig.burnt)
    local r = light * (1 - .4 * cold) * (1 - .74 * burnt)
    local gr = light * (1 - .16 * cold) * (1 - .78 * burnt)
    local bl = light * (1 - .8 * burnt)
    local dark = min(1, rig.alpha or 1)
    B.from[UNDER], B.to[UNDER] = 1, 0
    if alone and share(rig.depth) > 0 then
      local p = Rig.mound(rig.ground)
      local b = buffer(p.page, use)
      local r = (B.kind.facts and B.kind.facts.r or 12) * (rig.scale or 1) / (B.kind.scale or 1)
      local k = r * 2.6 / p.w * min(1, share(rig.depth) / 6)
      -- With all of the body under it, how far the picture reaches is how far this does.
      B.reach = max(B.reach, r * 1.3)
      if rig.ground == "deep" then
        -- a dark shape under the water, as long as itself
        local long = max(r * 2.2, (B.kind.size or 0) * (rig.scale or 1) / (B.kind.scale or 1) * .85)
        B.reach = max(B.reach, long / 2)
        color(b, .3, .3, .3, .3)
        b.batch:add(p.quad, X, Y, turn, r * 2.2 / p.w, long / p.h, p.w / 2, p.h / 2)
      else
        color(b, 1, 1, 1, 1)
        b.batch:add(p.quad, X, Y, turn, k, k, p.w / 2, p.h / 2)
      end
      b.n = b.n + 1
      put(R, b, false, b.n, 1, true)
      B.from[UNDER], B.to[UNDER] = R.n, R.n
    end
    for pass = FEET, alone and GLOW or OVER do
      B.from[pass] = R.n + 1
      local fresh = alone
      for k = B.first[pass], B.last[pass] do
        local p, al = B.piece[k], B.al[k]
        local b = buffer(p.page, use)
        local pr, pg, pb = r * al, gr * al, bl * al
        if pass == GLOW then pr, pg, pb = al, al, al end
        local o = flat and DROP + FALL or DROP + FALL * (B.h[k] + up)
        if B.strip[k] == 0 then
          local under = B.shadow[k] and buffer(p.page, shade)
          local x, y, a = B.x[k] * g, B.y[k] * g, turn + B.a[k]
          x, y = X + x * c - y * s, Y + x * s + y * c
          local kx, ky = B.kx[k] * g, B.ky[k] * g
          color(b, pr, pg, pb, al)
          b.batch:add(p.quad, x, y, a, kx, ky, p.ox, p.oy)
          b.n = b.n + 1
          put(R, b, false, b.n, 1, fresh)
          if under then
            color(under, 0, 0, 0, al * dark)
            under.batch:add(p.quad, x + o, y + o, a, kx, ky, p.ox, p.oy)
            under.n = under.n + 1
          end
        else
          local first, count = B.strip[k], B.corners[k]
          local rows, m = rows_of(b, count)
          put(R, b, true, m + 1, count, fresh)
          local solid = B.shadow[k] and al * dark or 0
          for v = 0, count - 1 do
            local x, y, tu, tv = B.vx[first + v] * g, B.vy[first + v] * g, B.vu[first + v], B.vv[first + v]
            x, y = X + x * c - y * s, Y + x * s + y * c
            local row = rows[m + v + 1]
            row[1], row[2], row[3], row[4], row[5], row[6], row[7], row[8], row[9], row[10] = x, y, tu, tv, pr, pg, pb, al, o, solid
          end
        end
        fresh = false
      end
      B.to[pass] = R.n
    end
  end

  -- ---------------------------------------------------------------- the frame
  local shown, count, painted_live = {}, 0, 0
  function Rig.frame(list, n, x0, y0, x1, y1, zoom)
    if painted_live ~= Rig.painted then live.buffer, painted_live = {}, Rig.painted end
    live.n = 0
    clear("live") clear("sky") clear("ground") clear("high")
    for i = n + 1, count do shown[i] = nil end
    count = n
    local fresh = 0
    for i = 1, n do
      local rig = list[i]
      shown[i] = rig
      local B = rig.drawn
      if not B then B = body_of() rig.drawn = B end
      B.on = false
      rig.seen = false
      if (rig.alpha or 1) > 0 then
        if B.stamp ~= rig.stamp or B.painted ~= Rig.painted then
          -- Painting a new look takes a while: two in a frame, the others wait for the next one.
          local new = not Rig.has_look(kind_of(rig), rig.look)
          if not new or fresh < 2 then
            work_out(rig, B)
            -- The pages were full on the way and are begun anew.
            if B.painted ~= Rig.painted then work_out(rig, B) end
            if new then fresh = fresh + 1 end
          end
        end
        local r = B.reach * 1.25 + 4
        local o = DROP + FALL * ((rig.height or 0) + (B.kind and B.kind.facts and B.kind.facts.tall or 30))
        if B.painted == Rig.painted and rig.x + r + o >= x0 and rig.x - r <= x1 and rig.y + r + o >= y0 and rig.y - r <= y1 then
          B.on, rig.seen = true, true
          fill(rig, B, live, rig.above and "sky" or "live", rig.above and "high" or "ground", true, 1)
        end
      end
    end
    Rig.settle_pages()
    send("live") send("sky")
  end

  -- One canvas as large as what is drawn on, for the shadows and then for bodies that are faded.
  local canvas, cw, ch, cs
  local function scratch()
    local target = lg.getCanvas()
    local w, h, scale
    if target then w, h = target:getDimensions() scale = target:getDPIScale() else w, h = lg.getDimensions() scale = lg.getDPIScale() end
    if not canvas or cw ~= w or ch ~= h or cs ~= scale then
      if canvas then canvas:release() end
      canvas, cw, ch, cs = lg.newCanvas(max(1, w), max(1, h), { dpiscale = scale }), w, h, scale
    end
    return canvas
  end
  -- Shadows drawn solid onto the canvas, the darker one winning, and laid down once: nothing adds up where they overlap.
  -- LOVE takes a clip back while the canvas is still on, where up is down: it is set again on what is drawn to now.
  local function clip_again() lg.setScissor(lg.getScissor()) end

  local function shadows(use)
    local list, bodies = open[use], open[BODIES[use]]
    if list.n + bodies.n == 0 then return end
    shade_shader = shade_shader or lg.newShader([[
      attribute vec2 Shade;
      vec4 position(mat4 transform, vec4 place) {
        VaryingColor = vec4(0.0, 0.0, 0.0, Shade.y);
        return transform * (place + vec4(Shade.x, Shade.x, 0.0, 0.0));
      }]])
    local c = scratch()
    lg.push("all")
    lg.setCanvas(c)
    lg.setScissor()
    lg.setShader()
    lg.clear(0, 0, 0, 0)
    lg.setBlendMode("lighten", "premultiplied")
    lg.setColor(1, 1, 1, 1)
    for i = 1, list.n do lg.draw(list[i].batch) end
    lg.setShader(shade_shader)
    for i = 1, bodies.n do
      local b = bodies[i]
      if b.m > 0 then b.mesh:setDrawRange(1, b.m) lg.draw(b.mesh) end
    end
    lg.pop()
    clip_again()
    lg.push("all")
    lg.origin()
    lg.setBlendMode("alpha", "premultiplied")
    lg.setColor(SHADE, SHADE, SHADE, SHADE)
    lg.draw(c)
    lg.pop()
  end

  local function draw_pass(rig, pass)
    local B = rig.drawn
    if not B or not B.on or B.to[pass] < B.from[pass] then return end
    local mode = pass == GLOW and "add" or "alpha"
    if (rig.alpha or 1) >= 1 then
      lg.setBlendMode(mode, "premultiplied")
      lg.setColor(1, 1, 1, 1)
      draw_ranges(live, B.from[pass], B.to[pass])
      lg.setBlendMode("alpha")
      return
    end
    -- A faded body is put together first, or its insides would show through.
    local c = scratch()
    local x, y = lg.transformPoint(rig.x, rig.y)
    local ex, ey = lg.transformPoint(rig.x + B.reach * 1.25 + 4, rig.y)
    local r = sqrt((ex - x) ^ 2 + (ey - y) ^ 2)
    local left, top = floor(x - r), floor(y - r)
    local size = ceil(r * 2) + 2
    lg.push("all")
    lg.setCanvas(c)
    lg.setScissor(left, top, size, size)
    lg.clear(0, 0, 0, 0)
    lg.setBlendMode("alpha", "premultiplied")
    lg.setColor(1, 1, 1, 1)
    draw_ranges(live, B.from[pass], B.to[pass])
    lg.pop()
    clip_again()
    lg.push("all")
    lg.origin()
    lg.intersectScissor(left, top, size, size)
    lg.setBlendMode(mode, "premultiplied")
    lg.setColor(rig.alpha, rig.alpha, rig.alpha, rig.alpha)
    lg.draw(c)
    lg.pop()
    lg.setColor(1, 1, 1, 1)
  end
  -- Names the sockets that hold somebody, or nil: those parts and what lies over them come in the pass "front".
  function Rig.holding(rig, names)
    local K = kind_of(rig)
    rig.holds = nil
    for _, name in ipairs(names or {}) do
      rig.holds = rig.holds or {}
      rig.holds[Rig.find_socket(K, name).part] = true
    end
    rig.stamp = rig.stamp + 1
  end
  function Rig.draw(rig, pass) draw_pass(rig, PASS[pass]) end

  function Rig.shadows(which)
    shadows(which)
    -- After the shadows, or each foot would lie under its own.
    if which == "ground" then for i = 1, count do draw_pass(shown[i], FEET) end end
  end

  -- ---------------------------------------------------------------- the dead
  local corpses
  local painted_dead
  -- How many parts out from the trunk each one is.
  local function outwards(K)
    local out = {}
    for i, part in ipairs(K.parts) do out[i] = part.parent == 0 and 0 or part.core and 0 or out[part.parent] + 1 end
    return out
  end
  -- Bodies that lie already, by entry.key: the next time only what is new has to be worked out.
  local laid = setmetatable({}, { __mode = "k" })
  function Rig.corpses(list)
    corpses = list
    dead.n, dead.buffer = 0, {}
    clear("dead") clear("dead_ground")
    for _, entry in ipairs(list) do
      local was = entry.key and laid[entry.key]
      if was and (was.painted ~= Rig.painted or was.kind ~= Rig.kinds[entry.kind] or was.pose ~= entry.pose or was.left ~= entry.left) then was = nil end
      local rig = not was and Rig.posed(entry.kind, entry.look, entry.pose)
      if rig then
        local show, n = rig.show, rig.n
        local left = entry.left or 1
        if left < 1 then
          local far, order = outwards(kind_of(rig)), {}
          for k = 1, n do order[k] = show[k] end
          table.sort(order, function(a, b) if far[a] ~= far[b] then return far[a] < far[b] end return a < b end)
          local keep = {}
          for k = 1, ceil(n * left) do keep[order[k]] = true end
          rig.show, rig.n = {}, 0
          for k = 1, n do if keep[show[k]] then rig.n = rig.n + 1 rig.show[rig.n] = show[k] end end
        end
        local B = body_of()
        work_out(rig, B)
        rig.show, rig.n = show, n
        was = { body = B, height = 0, alpha = 1, light = rig.light, kind = Rig.kinds[entry.kind], painted = Rig.painted, pose = entry.pose, left = entry.left }
        if entry.key then laid[entry.key] = was end
      end
      if was then
        was.x, was.y, was.heading, was.burnt = entry.x, entry.y, entry.rotation + pi / 2, entry.burnt or 0
        fill(was, was.body, dead, "dead", "dead_ground", false, .82, true)
      end
    end
    painted_dead = Rig.painted
    Rig.settle_pages()
    send("dead")
  end
  function Rig.draw_corpses()
    if not corpses then return end
    if painted_dead ~= Rig.painted then Rig.corpses(corpses) end
    if dead.n == 0 then return end
    shadows("dead_ground")
    lg.setBlendMode("alpha", "premultiplied")
    lg.setColor(1, 1, 1, 1)
    draw_ranges(dead, 1, dead.n)
    lg.setBlendMode("alpha")
  end

  -- Every part of a body to throw about, or those meant by `name` with all that hangs on them.
  function Rig.pieces(rig, name)
    local K, out, chosen = kind_of(rig), {}, {}
    if name then
      for _, i in ipairs(K.losing and K.losing[name] or K.index[name] and { K.index[name] } or K.groups and K.groups[name] or K.limbs and K.limbs[name] or {}) do chosen[i] = true end
      for i, part in ipairs(K.parts) do chosen[i] = chosen[i] or chosen[part.parent] end
    else
      for k = 1, rig.n do chosen[rig.show[k]] = true end
    end
    local turn = rig.heading - pi / 2
    local c, s = cos(turn), sin(turn)
    for i, part in ipairs(K.parts) do
      if chosen[i] and not (name and K.rest and K.rest[i].hide) then
        local p = Rig.piece(K, rig.look, i, rig.art[i])
        local x, y, a = rig.px[i], rig.py[i], rig.pa[i]
        local kx, ky = rig.sx[i] * p.hand / p.px, rig.sy[i] / p.px
        -- Turned about their middle, or they would swing round their joint in the air.
        local mx, my = (p.w / 2 - p.ox) * kx, (p.h / 2 - p.oy) * ky
        x, y = x + mx * cos(a) - my * sin(a), y + mx * sin(a) + my * cos(a)
        local wx, wy = x * c - y * s, x * s + y * c
        local d = sqrt(wx * wx + wy * wy)
        local way = d > .5 and math.atan2(wy, wx) or i * 2.4
        local v = 70 + (i * 37 + (rig.seed or 0)) % 90
        out[#out + 1] = { name = part.name, image = p.page.image, quad = p.quad, ox = p.w / 2, oy = p.h / 2, sx = kx, sy = ky, r = 1, g = 1, b = 1,
          x = rig.x + wx, y = rig.y + wy, angle = turn + a, height = rig.ph[i] + (rig.height or 0), vx = cos(way) * v, vy = sin(way) * v, vh = 40 + (i * 53 + (rig.seed or 0)) % 60 }
      end
    end
    Rig.settle_pages()
    return out
  end

  -- ---------------------------------------------------------------- pictures by themselves
  -- What `paint` draws, as an ImageData with its colours no longer multiplied by their alpha.
  local function picture(w, h, r, g, b, a, paint)
    local c = lg.newCanvas(w, h, { dpiscale = 1 })
    lg.push("all")
    lg.reset()
    lg.setCanvas(c)
    lg.clear(r, g, b, a)
    local ok, err = pcall(paint)
    lg.pop()
    local data = ok and c:newImageData()
    c:release()
    if not ok then error(err, 0) end
    clip_again()
    if a < 1 then data:mapPixel(function(_, _, pr, pg, pb, pa) if pa == 0 then return 0, 0, 0, 0 end return min(1, pr / pa), min(1, pg / pa), min(1, pb / pa), pa end) end
    return data
  end
  -- A body by itself in the middle of a picture. It takes the place of the frame.
  local one = {}
  local function alone(rig, x, y, zoom)
    lg.push()
    lg.translate(x, y)
    lg.scale(zoom)
    one[1] = rig
    Rig.frame(one, 1, -1e6, -1e6, 1e6, 1e6, zoom)
    Rig.draw(rig, "under")
    Rig.shadows("ground")
    Rig.draw(rig, "body")
    Rig.draw(rig, "front")
    Rig.shadows("high")
    Rig.draw(rig, "over")
    Rig.draw(rig, "glow")
    lg.pop()
  end
  local function standing(id, look)
    local rig = Rig.new(id, look)
    local want = Rig.want()
    want.x, want.y, want.face = 0, 0, pi / 2
    Rig.step(rig, 0, want)
    rig.x, rig.y, rig.heading, rig.alpha = 0, 0, pi / 2, 1
    return rig
  end

  -- Head and shoulders, facing down.
  function Rig.portrait(id, look, w, h)
    local rig = standing(id, look)
    local K = kind_of(rig)
    local head
    for i, part in ipairs(K.parts) do if part.shape == "head" then head = i break end end
    return lg.newImage(picture(w, h, 0, 0, 0, 0, function()
      if head then
        local p = Rig.piece(K, rig.look, head)
        local size = max(p.w * abs(rig.sx[head]), p.h * abs(rig.sy[head])) / p.px
        local zoom = min(w, h) / (size * 1.9)
        alone(rig, w / 2 - rig.px[head] * zoom, h * .52 - rig.py[head] * zoom, zoom)
      else
        alone(rig, w / 2, h / 2, 1)
        lg.clear(0, 0, 0, 0)
        alone(rig, w / 2, h / 2, min(w, h) / 2 / rig.drawn.reach)
      end
    end))
  end
  -- The whole body in the frame in which a set strikes, as large as the picture allows.
  function Rig.icon(id, name, size)
    local rig = standing(id, {})
    local set = Rig.find_set(kind_of(rig), name)
    Rig.dev.show(rig, set.name, set.hit and set.hit[1] or set.n)
    local _, x0, y0, x1, y1 = Rig.bounds(rig, true)
    local zoom = size / max(x1 - x0, y1 - y0)
    return lg.newImage(picture(size, size, 0, 0, 0, 0, function()
      alone(rig, (size - (x0 + x1) * zoom) / 2, (size - (y0 + y1) * zoom) / 2, zoom)
    end))
  end
  Rig.dev.picture, Rig.dev.alone, Rig.dev.standing = picture, alone, standing

  -- ---------------------------------------------------------------- sheets to look at and to paint on
  local font
  local function text(s, x, y, r, g, b)
    font = font or lg.newFont(12)
    lg.setFont(font)
    lg.setColor(r, g, b)
    lg.print(s, floor(x), floor(y))
    lg.setColor(1, 1, 1)
  end
  local function cross(x, y, r, g, b)
    lg.setColor(r, g, b)
    lg.setLineWidth(1)
    lg.line(x - 4, y, x + 4, y)
    lg.line(x, y - 4, x, y + 4)
    lg.setColor(1, 1, 1)
  end

  -- One part for each painting: both sides and all links of one box share it.
  local function fields(K)
    local list, seen = {}, {}
    for i, part in ipairs(K.parts) do
      if not (K.rest and K.rest[i].hide) then
        local name = part.art or part.base
        local as = part.shape .. part.box[1] .. " " .. part.box[2] .. tostring(part.color)
        for _, own in ipairs({ name, name .. (part.link or "") .. (part.side == 1 and "L" or part.side == -1 and "R" or "") }) do
          if not seen[own] then
            seen[own] = as
            list[#list + 1] = { name = own, i = i, part = part }
            break
          elseif seen[own] == as then break end
        end
      end
    end
    return list
  end

  -- Where a body lies now, shadow included, from its middle.
  local function box_of(rig)
    local B = rig.drawn or body_of()
    rig.drawn = B
    work_out(rig, B)
    local x0, y0, x1, y1 = 0, 0, 0, 0
    local function point(x, y, o) x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x + o), max(y1, y + o) end
    for k = 1, B.n do
      local p, o = B.piece[k], DROP + FALL * B.h[k]
      if B.strip[k] > 0 then
        for v = B.strip[k], B.strip[k] + B.corners[k] - 1 do point(B.vx[v], B.vy[v], o) end
      else
        local c, s = cos(B.a[k]), sin(B.a[k])
        for corner = 0, 3 do
          local x, y = ((corner % 2) * p.w - p.ox) * B.kx[k], (floor(corner / 2) * p.h - p.oy) * B.ky[k]
          point(B.x[k] + x * c - y * s, B.y[k] + x * s + y * c, o)
        end
      end
    end
    return x0, y0, x1, y1
  end

  local FIRST = { idle = 1, walk = 2, run = 3, strike = 4 }
  -- Every set of a creature on one picture. opts: sets (a list of names), skin, zoom, dark, soldier (an ImageData), parts
  -- (true: each painting by itself with its joints).
  function Rig.dev.sheet(id, opts)
    opts = opts or {}
    local K = Rig.kinds[id]
    local look = { skin = opts.skin }
    local zoom = opts.zoom or 3
    local ground = opts.dark and { .16, .17, .14 } or { .44, .47, .31 }
    local title = ("%s   %s   size %g%s"):format(K.name, id, K.size, opts.skin and "   skin " .. opts.skin or "")
    local function limit(size) return size > min(16000, lg.getSystemLimits().texturesize) end

    if opts.parts then
      local list, x, y, row, wide = fields(K), 10, 30, 0, 0
      for _, f in ipairs(list) do
        f.p = Rig.piece(K, look, f.i)
        local k = zoom * K.scale / f.p.px
        f.k, f.w, f.h = k, max(f.p.w * k + 20, 130), f.p.h * k + 60
        if x + f.w > 1200 and x > 10 then x, y, row = 10, y + row, 0 end
        f.x, f.y = x, y
        x, row, wide = x + f.w, max(row, f.h), max(wide, x + f.w)
      end
      Rig.settle_pages()
      return picture(ceil(wide), ceil(y + row), ground[1], ground[2], ground[3], 1, function()
        text(title, 10, 8, 1, 1, 1)
        for _, f in ipairs(list) do
          local p, k = f.p, f.k
          text(f.name, f.x, f.y, 1, 1, 1)
          text(p.name and ("%s, %d x %d"):format(p.name, p.w, p.h) or "stand-in: " .. f.part.shape, f.x, f.y + 14, .8, .8, .7)
          lg.setBlendMode("alpha", "premultiplied")
          lg.draw(p.page.image, p.quad, f.x, f.y + 34, 0, k, k)
          lg.setBlendMode("alpha")
          local jx, jy = f.x + p.ox * k, f.y + 34 + p.oy * k
          local L = Rig.layout(K, f.i)
          local one = p.px * k
          if L.spine then
            local points = {}
            for n = 1, #L.spine, 2 do points[n], points[n + 1] = jx + L.spine[n] * p.hand * one, jy + L.spine[n + 1] * one end
            lg.setColor(.3, .6, 1)
            lg.line(points)
          end
          cross(jx + L.ex * p.hand * one, jy + L.ey * one, 1, .7, .1)
          cross(jx, jy, 1, .1, .1)
        end
      end)
    end

    local shows, names, falls = Rig.sets(id), {}, {}
    local function made(name) return K.sets[name] and not K.sets[name].made end
    if opts.sets then names = opts.sets else
      for name, shown in pairs(shows) do
        if made(name) then names[#names + 1] = name
        else falls[#falls + 1] = name .. (shown == "jump" and " shows a jump" or shown == name and " is made from " .. tostring(K.sets[name].made) or " shows " .. shown) end
      end
      table.sort(names, function(a, b)
        local p, q = FIRST[a] or a:find("^dead") and 9 or 5, FIRST[b] or b:find("^dead") and 9 or 5
        if p ~= q then return p < q end
        return a < b
      end)
      table.sort(falls)
    end
    local rig = standing(id, look)
    local x0, y0, x1, y1 = box_of(rig)
    local most = 3
    for _, name in ipairs(names) do
      local set = Rig.find_set(K, name)
      most = max(most, set.n)
      for f = 1, set.n do
        Rig.dev.show(rig, name, f)
        local a, b, c, d = box_of(rig)
        x0, y0, x1, y1 = min(x0, a), min(y0, b), max(x1, c), max(y1, d)
      end
    end
    -- The soldier has to fit in, too.
    x0, y0, x1, y1 = min(x0 - 2, -16), min(y0 - 2, -16), max(x1 + 2, 18), max(y1 + 2, 18)
    local lines = ceil(#falls / 4)
    local cw, ch, W, H
    repeat
      cw, ch = ceil((x1 - x0) * zoom), ceil((y1 - y0) * zoom) + 18
      W, H = max(20 + most * cw, 800), 30 + (#names + 1) * (ch + 18) + 24 + lines * 16
      if limit(W) or limit(H) then zoom = zoom * .8 end
    until not limit(W) and not limit(H)
    local soldier = opts.soldier and lg.newImage(opts.soldier)
    local function man(x, y, k)
      if not soldier then return end
      local w, h = soldier:getDimensions()
      lg.setColor(0, 0, 0, SHADE)
      lg.draw(soldier, x + 2 * k, y + 2 * k, 0, k / 2, k / 2, w / 2, h / 2)
      lg.setColor(1, 1, 1)
      lg.draw(soldier, x, y, 0, k / 2, k / 2, w / 2, h / 2)
    end
    return picture(W, H, ground[1], ground[2], ground[3], 1, function()
      text(title, 10, 8, 1, 1, 1)
      local function show(name, f, x, y, k)
        Rig.dev.show(rig, name, f)
        rig.x, rig.y, rig.heading, rig.alpha = 0, 0, pi / 2, 1
        alone(rig, x, y, k)
      end
      local top = 30
      local cx, cy = 10 - x0 * zoom, top + 18 - y0 * zoom
      show("idle", 1, cx, cy, zoom)
      man(cx + cw, cy, zoom)
      text("a soldier", 10 + cw, top, .85, .85, .75)
      text("in the game's size", 10 + cw * 2, top, .85, .85, .75)
      local one = 10 + cw * 2 - x0 + 4
      show("idle", 1, one, cy, 1)
      man(one + x1 - x0 + 10, cy, 1)
      for r, name in ipairs(names) do
        local set, y = Rig.find_set(K, name), 30 + r * (ch + 18)
        local how = set.every and ("every %g s"):format(set.every) or set.step and ("a step of %g pixels"):format(set.step) or ""
        text(name .. (set.name ~= name and ", shows " .. set.name or "") .. "   " .. how, 10, y, 1, .9, .5)
        for f = 1, set.n do
          local x = 10 + (f - 1) * cw
          local label = tostring(f) .. (set.times and ("  %g s"):format(set.times[f]) or "")
          for _, h in ipairs(set.hit or {}) do if h == f then label = label .. "  hit" end end
          text(label, x, y + 16, .85, .85, .75)
          show(name, f, x - x0 * zoom, y + 18 + 14 - y0 * zoom, zoom)
        end
      end
      for n, line in ipairs(falls) do text(line, 10 + (n - 1) % 4 * floor((W - 20) / 4), H - 16 - (lines - 1 - floor((n - 1) / 4)) * 16, .85, .85, .75) end
    end)
  end

  -- A blank sheet to paint on, for a creature or a plan ("my-beasts:strider"): the ImageData of parts.png and guides.png, and
  -- the text of parts.lua. art: painted pixels for one pixel of the plan.
  function Rig.dev.template(id, art)
    art = art or 2
    local usual = art
    local K, _, messages = Rig.kinds[id]
    if not K then
      _, messages = Rig.kind(id, { plan = id })
      K = Rig.kinds[id]
      Rig.kinds[id], Rig.sources[id] = nil, nil
      if not K then return nil, messages end
    end
    font = font or lg.newFont(12)
    local list = fields(K)
    local x, y, row, wide = 10, 28, 0, 0
    local widest = 512
    local rest = Rig.bare(K)
    Rig.pose_rest(rest)
    for _, f in ipairs(list) do
      -- What is drawn larger than its box is painted finer, in halves.
      f.art = max(art, ceil(art * math.sqrt(math.abs(rest.sx[f.i] * rest.sy[f.i])) * 2 - .01) / 2)
      widest = max(widest, ceil(f.part.box[1] * f.art) + 20)
    end
    for _, f in ipairs(list) do
      f.w, f.h = ceil(f.part.box[1] * f.art), ceil(f.part.box[2] * f.art)
      local cell = max(f.w, font:getWidth(f.name)) + 14
      if x + cell > widest and x > 10 then x, y, row = 10, y + row + 28, 0 end
      f.x, f.y = x, y
      x, row, wide = x + cell, max(row, f.h), max(wide, x + cell)
    end
    local W, H = ceil(wide), ceil(y + row + 10)
    local function boxes()
      for _, f in ipairs(list) do
        text(f.name, f.x, f.y - 18, .5, .5, .5)
        lg.setColor(.5, .5, .5)
        lg.setLineWidth(1)
        lg.rectangle("line", f.x - .5, f.y - .5, f.w + 1, f.h + 1)
        lg.setColor(1, 1, 1)
      end
    end
    local parts = picture(W, H, 0, 0, 0, 0, boxes)
    local lines = { "-- The paintings on parts.png. Each: { x, y, width, height, joint x, joint y, far joint x, far joint y }.",
      "-- The joints are counted from the upper left corner of the box: where the part hangs, and where the next one hangs on it.",
      "-- art: painted pixels for one pixel of the plan, of the sheet and of a painting that differs. Everything faces down.", ("return { art = %g, pieces = {"):format(art) }
    for _, f in ipairs(list) do
      local part = f.part
      local w, l, art = part.box[1], part.box[2], f.art
      parts:paste(Rig.shape_picture(part.shape, w, l, art, Rig.shape_color(part.shape, part.color, K.look.roles), 1.1 / K.scale), f.x, f.y)
      local ax, ay, fx, fy = Rig.shape_joints(part.shape, w, l)
      f.ax, f.ay, f.fx, f.fy = ax * art, ay * art, fx * art, fy * art
      lines[#lines + 1] = ("  %s = { %d, %d, %d, %d, %.4g, %.4g, %.4g, %.4g%s },"):format(f.name:find("^[%a_][%w_]*$") and f.name or ("[%q]"):format(f.name), f.x, f.y, f.w, f.h, f.ax, f.ay, f.fx, f.fy,
        art ~= usual and (", art = %g"):format(art) or "")
    end
    lines[#lines + 1] = "} }\n"
    local guides = picture(W, H, 0, 0, 0, 0, function()
      boxes()
      for _, f in ipairs(list) do
        local x, y = f.x + f.w / 2, f.y + f.h / 2
        local l = min(12, f.h / 3)
        lg.setColor(.2, .45, 1)
        lg.line(x, y - l, x, y + l)
        lg.line(x - 3, y + l - 4, x, y + l, x + 3, y + l - 4)
        cross(f.x + f.fx, f.y + f.fy, 1, .6, .1)
        cross(f.x + f.ax, f.y + f.ay, 1, .1, .1)
      end
    end)
    return parts, guides, table.concat(lines, "\n")
  end
end
