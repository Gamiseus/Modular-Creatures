-- Buttons, lists and number fields. Everything is drawn anew each frame and leaves behind where it is;
-- the mouse then asks that list, the last one drawn first.
local lg, readable = require("screen"), require("letters")
local UI = { hot = {}, scroll = {}, x = -1, y = -1 }

UI.ROW = 23
local C = {
  panel = { 0.125, 0.13, 0.125 }, raised = { 0.21, 0.22, 0.21 }, over = { 0.28, 0.295, 0.28 }, on = { 0.62, 0.42, 0.13 }, line = { 0.30, 0.31, 0.30 },
  text = { 0.93, 0.93, 0.90 }, dim = { 0.66, 0.67, 0.64 }, set = { 1, 0.80, 0.42 }, bad = { 1, 0.55, 0.48 }, good = { 0.62, 0.86, 0.60 },
  field = { 0.075, 0.08, 0.075 },
}
UI.C = C

function UI.color(c, a) lg.setColor(c[1], c[2], c[3], a or 1) end

-- LOVE's own font knows western letters only; one of the system's helps out with the others.
local SYSTEM = { "C:/Windows/Fonts/segoeui.ttf", "/System/Library/Fonts/Supplemental/Arial Unicode.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "/usr/share/fonts/TTF/DejaVuSans.ttf" }

local more
function UI.start(read)
  if more == nil then
    for _, path in ipairs(SYSTEM) do more = more or read(path) end
    more = more and love.filesystem.newFileData(more, "more.ttf") or false
  end
  -- Inside QM Engine the letters are those of its page.
  local own = lg.inside and read("C:/Windows/Fonts/segoeui.ttf")
  own = own and love.filesystem.newFileData(own, "own.ttf")
  UI.higher = {}
  for name, size in pairs({ font = 13, small = 11, big = 16 }) do
    UI[name] = own and lg.newFont(own, size) or lg.newFont(size)
    -- every place was measured with LOVE's own letters, which are less high
    UI.higher[UI[name]] = own and math.ceil((UI[name]:getHeight() - lg.newFont(size):getHeight()) / 2) or 0
    if more then pcall(function() UI[name]:setFallbacks(lg.newFont(more, size)) end) end
  end
end

function UI.begin(x, y)
  UI.hot, UI.x, UI.y, UI.tip = {}, x, y, nil
  if UI.tab then UI.tab.begun, UI.tab = true, not UI.tab.begun and UI.tab or nil end
  lg.setFont(UI.font)
end

local function inside(h, x, y) return x >= h.x and y >= h.y and x < h.x + h.w and y < h.y + h.h end

-- Tab goes to the field that is drawn after the one that was open: UI.tab = { its id }, for one picture.
local function tabbed(id, click)
  local t = UI.tab
  if t and t.past then
    UI.tab = nil
    click(1)
  elseif t and t[1] == id then t.past = true end
end

local clip
-- Places from now on answer inside these heights only; without them everywhere. wheel: of those that have none.
function UI.clip(y, h, wheel) clip = y and { y = y, h = h, wheel = wheel } or nil end
-- A place that answers the mouse: click(button, x, y), wheel(d), drag(steps), move(x, y, from x, from y) and tip.
function UI.place(h)
  if clip then
    local top, bottom = math.max(h.y, clip.y), math.min(h.y + h.h, clip.y + clip.h)
    if bottom <= top then return false end
    h.y, h.h, h.wheel = top, bottom - top, clip.wheel or h.wheel
  end
  UI.hot[#UI.hot + 1] = h
  local over = inside(h, UI.x, UI.y) and not UI.held
  if over then UI.tip = h.tip end
  return over
end

function UI.at(x, y)
  for i = #UI.hot, 1, -1 do if inside(UI.hot[i], x, y) then return UI.hot[i] end end
end

-- Any text as one that can be drawn.
function UI.readable(text) return (readable(tostring(text))) end

-- The first n bytes, never ending in the middle of a letter.
local function cut(text, n)
  while n > 0 and (text:byte(n + 1) or 0) >= 128 and text:byte(n + 1) < 192 do n = n - 1 end
  return text:sub(1, n)
end
local MOST = 400      -- bytes that are looked at of a line: more than fit on any window

function UI.width(text, font) return font:getWidth(cut(UI.readable(text), MOST)) end

-- Text cut to a width, with dots for what didn't fit.
function UI.fit(text, w, font)
  font = font or lg.getFont()
  text = UI.readable(text)
  if #text <= MOST and font:getWidth(text) <= w then return text end
  local fits, over = 0, math.min(#text, MOST) + 1
  while over - fits > 1 do
    local n = math.floor((fits + over) / 2)
    if font:getWidth(cut(text, n) .. "...") <= w then fits = n else over = n end
  end
  return fits > 0 and cut(text, fits) .. "..." or font:getWidth("...") <= w and "..." or ""
end

-- The last n bytes, never beginning in the middle of a letter.
local function tail(text, n) return n < #text and (text:sub(#text - n + 1):gsub("^[\128-\191]+", "")) or text end

-- A path cut to a width in its middle, for its end says most.
function UI.middle(text, w, font)
  text = UI.readable(text)
  if #text <= MOST and (font or UI.font):getWidth(text) <= w then return text end
  local fits, over = 0, math.min(#text, MOST)
  while over - fits > 1 do
    local n = math.floor((fits + over) / 2)
    if (font or UI.font):getWidth(cut(text, math.floor(n / 3)) .. "..." .. tail(text, math.ceil(n * 2 / 3))) <= w then fits = n else over = n end
  end
  return cut(text, math.floor(fits / 3)) .. "..." .. tail(text, math.ceil(fits * 2 / 3))
end

function UI.text(text, x, y, w, color, align, font)
  font = font or UI.font
  lg.setFont(font)
  UI.color(color or C.text)
  text = w and UI.fit(text, w, font) or UI.readable(text)
  if align == "right" then x = x + w - font:getWidth(text) elseif align == "center" then x = x + (w - font:getWidth(text)) / 2 end
  lg.print(text, math.floor(x), math.floor(y) - (UI.higher[font] or 0))
  lg.setFont(UI.font)
end

function UI.panel(x, y, w, h)
  UI.color(C.panel)
  lg.rectangle("fill", x, y, w, h)
  UI.place({ x = x, y = y, w = w, h = h })
end

-- The word that a pose or part has in its file, before what the mouse is told about it.
local function tip_of(o, usual) return (o.file and "In the file: " .. o.file .. ". " or "") .. (o.tip or usual or "") end

function UI.button(label, x, y, w, o)
  local h = o.h or UI.ROW
  local over = UI.place({ x = x, y = y, w = w, h = h, label = o.name or label, tip = (o.tip or o.file) and tip_of(o), click = not o.off and o.click or nil })
  UI.color(o.on and C.on or (over and not o.off and C.over or C.raised), o.off and 0.5 or 1)
  lg.rectangle("fill", x, y, w, h, 3)
  UI.text(label, x + 5, y + (h - UI.font:getHeight()) / 2, w - 10, o.off and C.dim or o.color or C.text, o.align or "center")
end

-- What is typed into the field that is open: its end where it is too long, all of it marked after Ctrl+A.
function UI.edited(x, y, w, color)
  local f = UI.focus
  local text = tail(UI.readable(f.text), MOST)
  while UI.font:getWidth(text .. "|") > w do text = text:gsub("^[%z\1-\127\194-\244][\128-\191]*", "") end
  if f.all then
    UI.color(C.on)
    lg.rectangle("fill", x - 2, y, UI.font:getWidth(text) + 4, UI.font:getHeight() + 1)
  end
  UI.text(f.all and text or text .. "|", x, y, nil, color)
end

-- Buttons side by side over a width; each entry is { label, options }.
function UI.row(x, y, w, buttons)
  local each = (w - 4 * (#buttons - 1)) / #buttons
  for i, b in ipairs(buttons) do UI.button(b[1], math.floor(x + (i - 1) * (each + 4)), y, math.floor(each), b[2]) end
  return y + UI.ROW + 4
end

-- rows: { text, right, on, dim, head, click, tip, color, name, deep }
function UI.list(id, x, y, w, h, rows)
  local rh, most = 21, math.max(0, #rows * 21 - h)
  local s = math.min(UI.scroll[id] or 0, most)
  UI.scroll[id] = s
  UI.place({ x = x, y = y, w = w, h = h, wheel = function(d) UI.scroll[id] = math.max(0, math.min(most, s - d * rh * 2)) end })
  lg.setScissor(x, y, w, h)
  clip = { y = y, h = h }
  local bar = most > 0 and 8 or 0
  for i, r in ipairs(rows) do
    local ry, in_by = y + (i - 1) * rh - s, (r.deep or 0) * 9
    if ry > y - rh and ry < y + h then
      local over = r.click and UI.place({ x = x, y = ry, w = w - bar, h = rh, label = r.name or r.text, tip = r.tip, click = r.click,
        wheel = function(d) UI.scroll[id] = math.max(0, math.min(most, s - d * rh * 2)) end })
      if r.on or over then
        UI.color(r.on and C.on or C.over)
        lg.rectangle("fill", x, ry, w - bar, rh, 3)
      end
      local right = r.right and math.min(UI.width(r.right, UI.small) + 6, w * 0.62) or 0
      UI.text(r.text, x + (r.head and 2 or 8) + in_by, ry + 3, w - bar - 12 - right - in_by, r.head and C.dim or r.color or (r.dim and not r.on and C.dim) or C.text, nil, r.head and UI.small)
      if r.right then UI.text(r.right, x + w - bar - right - 2, ry + 4, right, r.on and C.text or C.dim, "right", UI.small) end
      if r.swatch then lg.setColor(r.swatch) lg.rectangle("fill", x + w - bar - 34, ry + 3, 30, rh - 6, 2) end
    end
  end
  clip = nil
  lg.setScissor()
  if most > 0 then
    UI.color(C.line)
    local part = h / (#rows * rh)
    lg.rectangle("fill", x + w - 5, y + s * part, 4, h * part, 2)
  end
end

-- Scrolls a list so that row i is seen.
function UI.reveal(id, i, h)
  local s = UI.scroll[id] or 0
  UI.scroll[id] = math.max(math.min(s, (i - 1) * 21), i * 21 - h)
end

function UI.shown(v) return v == nil and "" or type(v) ~= "number" and tostring(v) or (("%.2f"):format(v):gsub("%.?0+$", "")) end

-- A number: the wheel and sideways dragging change it, a click types it, a right click takes it out.
-- o: value, step, set(v), clear(), changed (differs from rest), unit, tip, color, file (its word in the file, shown under the mouse), beside (a few words before the value), counts (they are in force)
function UI.number(label, x, y, w, o)
  local bw = o.box or 74
  local bx = x + w - bw
  local id = o.id or label
  local editing = UI.focus and UI.focus.id == id
  local function click(button)
    if button == 2 then if o.clear then o.clear() end return end
    UI.focus = { id = id, text = UI.shown(o.value), fresh = true, done = function(text)
      if text == "" and o.clear then return o.clear() end
      local v = tonumber((text:gsub(",", ".")))
      -- no nan and nothing the game wouldn't take
      if v and math.abs(v) < 1e6 then o.set(v) end
    end }
  end
  tabbed(id, click)
  local over = UI.place({ x = x, y = y, w = w, h = UI.ROW, label = o.name or label, tip = tip_of(o, "Wheel or drag sideways: change. Click: type. Right click: back to unset."), click = click,
    wheel = function(d) o.set((o.value or 0) + d * o.step) end,
    drag = function(steps) o.set((o.value or 0) + steps * o.step) end })
  UI.text(over and o.file or label, x + 2, y + 4, w - bw - 6, o.color or over and o.file and C.set or o.changed and C.text or C.dim)
  if o.beside then
    local lw = UI.font:getWidth(label) + 12
    UI.text(o.beside, x + lw, y + 5, w - bw - lw - 8, o.counts and C.set or C.dim, "right", UI.small)
  end
  UI.color(over and C.over or C.field)
  lg.rectangle("fill", bx, y + 1, bw, UI.ROW - 2, 3)
  if editing then
    UI.color(C.on)
    lg.rectangle("line", bx, y + 1, bw, UI.ROW - 2, 3)
    UI.edited(bx + 5, y + 4, bw - 8, UI.focus.fresh and not UI.focus.all and C.set or C.text)
  else
    UI.text(UI.shown(o.value) .. (o.value and o.unit or ""), bx + 5, y + 4, bw - 10, o.changed and C.set or C.dim, "right")
  end
  return y + UI.ROW + 2
end

-- The colour a text such as "8c2f24" names, else nil.
function UI.rgb(text)
  local r, g, b = tostring(text):match("^#?(%x%x)(%x%x)(%x%x)$")
  return r and { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 } or nil
end

-- A line of text to type into; set(text) is called with every letter.
-- o: value, set(text), tip, label (its width), name; late: only what is entered counts; clear(), changed and color as for a number;
-- swatch: a colour shown beside it; names: a function that gives what there is, { { value, label, tip }, ... }, for a list to pick from,
-- and pick(value) what is done with it, if not set
function UI.field(label, x, y, w, o)
  local lw = o.label or 70
  local id = "field " .. (o.name or label)
  local editing = UI.focus and UI.focus.id == id
  local list = o.names and 20 or 0
  local function click(button)
    if button == 2 and o.clear then return o.clear() end
    if UI.focus and UI.focus.id == id then UI.focus.all = nil
    else UI.focus = { id = id, text = o.value, live = not o.late and o.set or nil, done = o.set, all = o.late and o.value ~= "" or nil } end
  end
  tabbed(id, click)
  UI.place({ x = x, y = y, w = w - list, h = UI.ROW, label = o.name or label, tip = o.tip, click = click, keep = editing })
  UI.text(label, x, y + 4, lw - 6, o.color or o.changed and C.text or C.dim)
  UI.color(C.field)
  lg.rectangle("fill", x + lw, y, w - lw, UI.ROW, 3)
  UI.color(editing and C.on or C.line)
  lg.rectangle("line", x + lw, y, w - lw, UI.ROW, 3)
  local from = x + lw + 6
  if o.swatch then
    lg.setColor(o.swatch)
    lg.rectangle("fill", x + lw + 4, y + 4, UI.ROW - 8, UI.ROW - 8, 2)
    from = from + UI.ROW - 4
  end
  local room = x + w - list - 6 - from
  if editing then UI.edited(from, y + 4, room) else UI.text((o.value:find("/", 1, true) and UI.middle or UI.fit)(o.value, room), from, y + 4, nil, o.late and (o.changed and C.set or C.dim) or nil) end
  if list > 0 then
    local bx = x + w - list
    UI.button("v", bx, y + 1, list - 1, { name = "names " .. (o.name or label), h = UI.ROW - 2, tip = o.pick and "Puts a name in, or takes it out" or "What there is to pick from", click = function()
      UI.open = { x = x + lw, y = y + UI.ROW + 2, w = w - lw, value = o.value, set = o.pick or o.set, find = "", options = o.names() }
    end })
  end
  return y + UI.ROW + 6
end

-- One of several words. options: { { value, label, tip, words at its right }, ... }; the list opens below it, and typing narrows it.
function UI.choice(label, x, y, w, o)
  local bw = o.box or 130
  local bx, shown = x + w - bw, tostring(o.value)
  for _, c in ipairs(o.options) do if c[1] == o.value then shown = c[2] or c[1] end end
  local over = UI.place({ x = x, y = y, w = w, h = UI.ROW, label = o.name or label, tip = o.tip, click = function(button)
    if button == 2 then if o.clear then o.clear() end return end
    UI.open = { x = bx, y = y + UI.ROW, w = bw, value = o.value, set = o.set, find = "", options = o.options }
  end })
  UI.text(label, x + 2, y + 4, w - bw - 6, o.color or o.changed and C.text or C.dim)
  UI.color(over and C.over or C.field)
  lg.rectangle("fill", bx, y + 1, bw, UI.ROW - 2, 3)
  UI.text(shown, bx + 6, y + 4, bw - 24, o.changed and C.set or C.dim)
  UI.text("v", bx + bw - 14, y + 4, nil, C.dim)
  return y + UI.ROW + 2
end

-- The list that is open, over everything else.
local function found(m)
  local out, told = {}, {}
  for _, c in ipairs(m.options) do
    local name, look = (tostring(c[2] or c[1])):lower(), m.find:lower()
    -- those that begin so come first
    if look ~= "" and name:sub(1, #look) == look then table.insert(out, (out.first or 0) + 1, c) out.first = (out.first or 0) + 1
    elseif (name .. " " .. tostring(c[1]) .. " " .. (c[4] or "")):lower():find(look, 1, true) then out[#out + 1] = c
    elseif m.prompt and c[3] and c[3]:lower():find(look, 1, true) then told[#told + 1] = c end
  end
  -- those that only speak of it come last
  for _, c in ipairs(told) do out[#out + 1] = c end
  return out
end
function UI.draw_open(w, h)
  local m = UI.open
  if not m then return end
  UI.place({ x = 0, y = 0, w = w, h = h, click = function() UI.open = nil end })
  local list, widest = found(m), m.w
  for _, c in ipairs(m.options) do widest = math.max(widest, UI.width(tostring(c[2] or c[1]), UI.font) + 30 + (c[4] and UI.width(c[4], UI.small) + 10 or 0)) end
  widest = math.min(widest, 360)
  -- one that begins with typing says so
  local head = (m.find ~= "" or m.prompt) and 21 or 0
  local x = math.max(4, math.min(m.x + m.w - widest, w - widest - 4))
  local tall = math.min(#list * 21 + 8 + head, h - (m.prompt and m.y + 40 or 16))
  if #list == 0 then tall = 50 end
  local y = m.y + tall > h - 8 and math.max(8, m.y - UI.ROW - tall) or m.y
  UI.panel(x, y, widest, tall)
  UI.color(C.on)
  lg.rectangle("line", x, y, widest, tall)
  y = y + 4
  if head > 0 then UI.text(m.find ~= "" and m.find .. "|" or m.prompt, x + 10, y + 3, widest - 20, m.find ~= "" and C.set or C.dim) y, tall = y + 21, tall - 21 end
  if #list == 0 then UI.text(#m.options == 0 and "There is none yet." or "Nothing is called that.", x + 10, y + 3, widest - 20, C.dim) return end
  local rows = {}
  for i, c in ipairs(list) do
    rows[i] = { text = tostring(c[2] or c[1]), name = "pick " .. tostring(c[1]), tip = c[3], right = c[4], swatch = UI.rgb(c[1]), on = c[1] == m.value, click = function() UI.open = nil m.set(c[1]) end }
  end
  UI.list("open", x + 4, y, widest - 8, tall - 8, rows)
end

-- Rows of all kinds, scrolled together: { kind, label, name, deep, value, ... } with what the function of that name takes.
-- kind: "head", "text", "item" (a line to click), "buttons", "number", "range" (two numbers), "field" or "choice"
function UI.rows(id, x, y, w, h, rows)
  local all = 0
  for _, r in ipairs(rows) do
    if r.kind == "text" then
      r.lines = select(2, UI.small:getWrap(UI.readable(r.text), w - 14 - (r.deep or 0) * 12))
      r.tall = #r.lines * 15 + 5
    else r.tall = r.kind == "head" and 25 or UI.ROW + 3 end
    r.at, all = all, all + r.tall
  end
  if UI.show_row then
    for _, r in ipairs(rows) do
      if r.name == UI.show_row then UI.scroll[id] = math.max(math.min(UI.scroll[id] or 0, r.at - 4), r.at + r.tall + 90 - h) end
    end
    UI.show_row = nil
  end
  local most = math.max(0, all - h)
  local s = math.max(0, math.min(UI.scroll[id] or 0, most))
  UI.scroll[id] = s
  local function wheel(d) UI.scroll[id] = math.max(0, math.min(most, s - d * 60)) end
  UI.place({ x = x, y = y, w = w, h = h, wheel = wheel })
  lg.setScissor(x, y, w, h)
  UI.clip(y, h, wheel)
  local wide = w - (most > 0 and 10 or 0)
  for _, r in ipairs(rows) do
    local ry = y + r.at - s
    if ry + r.tall > y and ry < y + h then
      local rx = x + (r.deep or 0) * 12
      local rw = x + wide - rx
      if r.bad then r.color, r.tip = C.bad, r.bad end
      if r.kind == "head" then UI.text(r.text, rx, ry + 8, rw, C.dim, nil, UI.small)
      elseif r.kind == "text" then for i, line in ipairs(r.lines) do UI.text(line, rx + 2, ry + 1 + (i - 1) * 15, nil, r.color or C.dim, nil, UI.small) end
      elseif r.kind == "item" then
        local over = UI.place({ x = rx, y = ry, w = rw, h = UI.ROW, label = r.name or r.label, tip = r.tip, click = function(b) if b == 2 and r.clear then r.clear() else r.click() end end })
        if over or r.on then UI.color(r.on and C.on or C.over) lg.rectangle("fill", rx, ry, rw, UI.ROW, 3) end
        local right = r.right and math.min(UI.width(r.right, UI.small) + 6, math.max(rw * 0.6, rw - UI.width(r.label, UI.font) - 14)) or 0
        UI.text(r.label, rx + 2, ry + 4, rw - right - 6, r.color or (r.changed or r.bright) and C.text or C.dim)
        if r.right then UI.text(r.right, rx + rw - right - 2, ry + 5, right, r.changed and C.set or C.dim, "right", UI.small) end
      elseif r.kind == "buttons" then UI.row(rx, ry, rw, r)
      elseif r.kind == "range" then
        UI.text(r.label, rx + 2, ry + 4, rw - 130, r.color or r.changed and C.text or C.dim)
        for i = 1, 2 do
          UI.number("", rx + rw - (i == 1 and 128 or 62), ry, 62, { box = 62, id = r.name .. i, name = r.name .. i, value = r.value and r.value[i], step = r.step, changed = r.changed, tip = (i == 1 and "The least. " or "The most. ") .. r.tip,
            clear = r.clear, set = function(v) r.set(i, v) end })
        end
      elseif r.kind == "field" then
        r.label_wide = math.min(130, math.max(96, UI.width(r.label, UI.font) + 12))
        UI.field(r.label, rx + 2, ry, rw - 2, { label = r.label_wide, name = r.name, value = r.value, set = r.set, late = true, tip = r.tip, clear = r.clear, changed = r.changed, color = r.color, swatch = r.swatch, names = r.names, pick = r.pick })
      else UI[r.kind](r.label, rx, ry, rw, r) end
    end
  end
  UI.clip()
  lg.setScissor()
  if most > 0 then
    UI.color(C.line)
    lg.rectangle("fill", x + w - 5, y + s * h / all, 4, h * h / all, 2)
  end
end

-- A field for a word, open until Enter or Escape.
function UI.ask(id, done, text) UI.focus = { id = id, text = text or "", done = done } end

function UI.typed(text)
  if UI.open then UI.open.find = UI.open.find .. text UI.scroll.open = 0 return true end
  local f = UI.focus
  if not f then return false end
  if f.fresh or f.all then f.text, f.fresh, f.all = "", nil, nil end
  f.text = f.text .. text
  if f.live then f.live(f.text) end
  return true
end

function UI.key(key, ctrl)
  local m = UI.open
  if m then
    if key == "escape" then UI.open = nil
    elseif key == "backspace" then m.find = m.find:gsub("[%z\1-\127\194-\244][\128-\191]*$", "")
    elseif key == "return" or key == "kpenter" then
      local first = found(m)[1]
      UI.open = nil
      if first then m.set(first[1]) end
    end
    return true
  end
  local f = UI.focus
  if not f then return false end
  if key == "return" or key == "kpenter" or key == "tab" then
    UI.focus, UI.tab = nil, key == "tab" and { f.id } or nil
    -- a number nobody typed over stays as it is, also with more digits than are shown
    if not f.fresh then f.done(f.text) end
  elseif key == "escape" then
    UI.focus = nil
  elseif key == "v" and ctrl then
    UI.typed((love.system.getClipboardText():gsub("%c", "")))
  elseif key == "a" and ctrl then
    f.all = f.text ~= "" or nil
  elseif key == "end" or key == "right" then
    f.all, f.fresh = nil, nil
  elseif key == "backspace" or key == "delete" and (f.all or f.fresh) then
    f.text, f.fresh, f.all = (f.fresh or f.all) and "" or f.text:gsub("[%z\1-\127\194-\244][\128-\191]*$", ""), nil, nil
    if f.live then f.live(f.text) end
  end
  return true
end

return UI
