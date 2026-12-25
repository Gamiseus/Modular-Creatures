-- For QM Engine, which shows the lists and numbers round the body with its own controls: in place of being drawn, what a panel
-- draws is written down as rows, and beside them what each does. The panels themselves know nothing of it.
local UI, S = require("ui"), require("screen")
local C = UI.C
local D = {}

local rows, acts, row_y
local function add(r, act)
  rows[#rows + 1], row_y = r, nil
  if act then acts[r.id] = act end
end
local function tone_of(color) return color == C.dim and "dim" or color == C.set and "set" or color == C.bad and "bad" or color == C.good and "good" or nil end
local function tip_of(o)
  -- the mouse does other things on QM Engine's numbers
  local tip = ((o.file and "In the file: " .. o.file .. ". " or "") .. (o.tip or "")):gsub("%s*Wheel, drag.*$", ""):gsub("a right click", "the arrow beside it")
  return tip ~= "" and tip or nil
end
local function yes(v) return v and true or false end
-- Two moves of a creature can have one name. What is clicked is found by its id, so each row has its own.
local function own(id) while acts[id] do id = id .. "+" end return id end
-- QM Engine knows no right click on a line or a colour.
local function way_out(id, clear) id = own("clear " .. id) add({ kind = "buttons", items = { { id = id, label = "Take it out" } } }, nil) acts[id] = { click = clear } end

-- Lists of names cost some reading, so they are kept until something changes.
local kept, typed = {}, {}
function D.forget() kept = {} end
local OTHER = "?other"
local function names_of(id, o)
  local k = kept[id]
  if k and k.value == o.value then return k.options end
  local options, there = { { value = "", label = o.value == "" and "unset" or "as usual" } }, o.value == ""
  for _, c in ipairs(o.names()) do
    options[#options + 1] = { value = c[1], label = UI.readable(c[2] or c[1]) .. (c[4] and ", " .. c[4] or "") }
    there = there or c[1] == o.value
  end
  if not there then table.insert(options, 2, { value = o.value, label = o.value }) end
  options[#options + 1] = { value = OTHER, label = "Another one..." }
  kept[id] = { value = o.value, options = options }
  return options
end

local R = {}
function R.check(label, o)
  local id = own(o.name or label)
  add({ kind = "check", id = id, label = label, on = yes(o.on), tip = tip_of(o) }, { set = function(value) o.set(value == "on") end })
end
function R.text(text, _, _, _, color, align, font)
  text = UI.readable(text)
  if text == "" then return end
  local last = rows[#rows]
  if align == "right" and last and last.kind == "title" then last.note = text return end
  add(font == UI.big and { kind = "title", text = text } or { kind = "text", text = text, tone = tone_of(color) })
end
function R.button(label, _, y, _, o)
  -- those at one height are one row
  if row_y ~= y then add({ kind = "buttons", items = {} }) row_y = y end
  local id, items = own(o.name or label), rows[#rows].items
  items[#items + 1] = { id = id, label = UI.readable(label), on = yes(o.on), off = yes(o.off), tip = tip_of(o) }
  acts[id] = { click = not o.off and o.click or nil }
end
function R.list(_, _, _, _, _, list)
  for _, r in ipairs(list) do
    local name = own(r.name or r.text)
    if r.head then add({ kind = "head", text = UI.readable(r.text) })
    else add({ kind = "item", id = name, text = UI.readable(r.text), right = r.right and UI.readable(r.right), on = yes(r.on), dim = yes(r.dim), deep = r.deep, tip = r.tip }, { click = r.click }) end
  end
end
function R.number(label, _, y, _, o)
  local id = own(o.id or label)
  add({ kind = "number", id = id, label = UI.readable(label), value = UI.shown(o.value), unit = o.unit, tip = tip_of(o), note = o.beside, counts = yes(o.counts), changed = yes(o.changed), clear = o.clear ~= nil },
    { value = o.value, step = o.step, set = o.set, clear = o.clear, number = true })
  return y + UI.ROW + 2
end
function R.field(label, _, y, _, o)
  local id = own("field " .. (o.name or label))
  if o.swatch then
    add({ kind = "color", id = id, label = UI.readable(label), value = "#" .. o.value, tip = tip_of(o) }, { set = function(text) o.set((text:gsub("^#", ""))) end, clear = o.clear })
    if o.clear then way_out(id, o.clear) end
  elseif o.names and not o.pick and not typed[id] then
    -- One name is picked from a list, or typed where the list hasn't got it.
    add({ kind = "choice", id = id, label = UI.readable(label), value = o.value, options = names_of(id, o), tip = tip_of(o) }, { clear = o.clear, set = function(value)
      if value == OTHER then typed[id] = true else o.set(value) end
    end })
  else
    add({ kind = "field", id = id, label = UI.readable(label), value = o.value, tip = tip_of(o) }, { clear = o.clear and function() typed[id] = nil o.clear() end, set = function(value) typed[id] = nil o.set(value) end })
    if o.names and o.pick then
      -- Of several, one more or one less.
      local more = own("names " .. id)
      if not kept[more] then
        local options = { { value = "", label = "Add or take out..." } }
        for _, c in ipairs(o.names()) do options[#options + 1] = { value = c[1], label = UI.readable(c[2] or c[1]) .. (c[4] and ", " .. c[4] or "") } end
        kept[more] = options
      end
      add({ kind = "choice", id = more, label = "", value = "", options = kept[more], tip = "One more of them, or one less" }, { set = function(value) if value ~= "" then o.pick(value) end end })
    end
  end
  return y + UI.ROW + 6
end
function R.choice(label, _, y, _, o)
  local id, options = own(o.name or label), {}
  for i, c in ipairs(o.options) do options[i] = { value = tostring(c[1]), label = UI.readable(c[2] or c[1]) } end
  add({ kind = "choice", id = id, label = UI.readable(label), value = tostring(o.value), options = options, tip = tip_of(o) }, { set = o.set, clear = o.clear })
  return y + UI.ROW + 2
end
-- Numbers after one another are shown two to a line. The pairs among them go first, so that "from" and "to" stay together.
local function pairs_first(list)
  local out, single = {}, {}
  local function rest() for _, r in ipairs(single) do out[#out + 1] = r end single = {} end
  for _, r in ipairs(list) do
    if r.kind == "number" then single[#single + 1] = r
    else
      if r.kind ~= "range" then rest() end
      out[#out + 1] = r
    end
  end
  rest()
  return out
end
function R.rows(_, x, y, w, _, list)
  for i, r in ipairs(pairs_first(list)) do
    if r.kind == "head" then add({ kind = "head", text = r.text })
    elseif r.kind == "text" then add({ kind = "text", text = r.text, tone = tone_of(r.color or C.dim) })
    elseif r.kind == "item" then
      local id = own(r.name or r.label)
      add({ kind = "item", id = id, text = r.label, right = r.right, dim = not (r.changed or r.bright), deep = r.deep, tip = r.tip }, { click = r.click })
      -- of one that is open
      if r.clear and r.label:sub(1, 2) == "- " then way_out(id, r.clear) end
    elseif r.kind == "buttons" then UI.row(x, y + i, w, r)
    elseif r.kind == "range" then
      for k, word in ipairs({ " from", " to" }) do
        R.number(r.label .. word, x, y, w, { id = r.name .. k, value = r.value and r.value[k], step = r.step, tip = r.tip, changed = r.changed, clear = r.clear, set = function(v) r.set(k, v) end })
      end
    else R[r.kind](r.label, x, y, w, r) end
    if r.bad then add({ kind = "text", text = r.bad, tone = "bad" }) end
  end
end
local function nothing() return false end
for _, name in ipairs({ "panel", "color", "place", "clip", "edited" }) do R[name] = nothing end

-- What the panels draw with besides: a line of one pixel parts two groups, the rest is only for the eye.
local DRAWS = { circle = nothing, setScissor = nothing, setLineWidth = nothing, line = nothing, setColor = nothing, draw = nothing, getHeight = function() return 1e5 end,
  rectangle = function(_, _, _, _, h) if h == 1 and rows[#rows] and rows[#rows].kind ~= "line" then add({ kind = "line" }) end end }

--- What make() would draw: its rows, and by their ids { click, set, clear, value and step of a number }.
function D.describe(make)
  local own, drawn = {}, {}
  for name, f in pairs(R) do own[name], UI[name] = UI[name], f end
  for name, f in pairs(DRAWS) do drawn[name], S[name] = rawget(S, name) or false, f end
  rows, acts, row_y = {}, {}, nil
  local ok, err = pcall(make)
  for name in pairs(R) do UI[name] = own[name] end
  for name in pairs(DRAWS) do S[name] = drawn[name] or nil end
  local out, does = rows, acts
  if not ok then error(err, 0) end
  return out, does
end

return D
