-- Changes values in a data file where they stand, `return { ... }`, and leaves its notes, its order and its line ends as they
-- are. For files that people write by hand, creature.lua above all.
local File = require("posefile")
local InPlace = {}

local LONG = 118      -- a line longer than this is broken up, one key a line

-- Reading ------------------------------------------------------------------------------------------------------------

local function wrong(why) error({ why = why }, 0) end

-- The next thing in the text from `at` that isn't space or a note: its kind and where it begins and ends.
local function token(text, at)
  while true do
    at = text:find("%S", at)
    if not at then return "end", #text + 1, #text end
    local eq = text:match("^%-%-%[(=*)%[", at)
    if eq then
      local _, stop = text:find("]" .. eq .. "]", at, true)
      if not stop then wrong("a note has no end") end
      at = stop + 1
    elseif text:find("^%-%-", at) then at = (text:find("\n", at, true) or #text) + 1
    else break end
  end
  local c = text:sub(at, at)
  local long = text:match("^%[(=*)%[", at)
  if long then
    local _, stop = text:find("]" .. long .. "]", at, true)
    if not stop then wrong("a text has no end") end
    return "value", at, stop
  end
  if c == '"' or c == "'" then
    local i = at + 1
    while text:sub(i, i) ~= c do
      if i > #text then wrong("a text has no end") end
      i = i + (text:sub(i, i) == "\\" and 2 or 1)
    end
    return "value", at, i
  end
  local _, stop = text:find("^[%a_][%w_]*", at)
  if stop then return "name", at, stop end
  _, stop = text:find("^0[xX]%x+", at)
  if not stop then _, stop = text:find("^%.?%d[%w%.]*", at) end
  if stop then
    -- 1e-5
    if text:sub(stop, stop):find("[eE]") and text:find("^[+-]%d", stop + 1) then _, stop = text:find("^[+-]%d+", stop + 1) end
    return "value", at, stop
  end
  return c, at, at
end

local read_table
-- A value up to the comma, the semicolon or the bracket after it.
local function read_value(text, at)
  local kind, from, stop = token(text, at)
  if kind == "{" then
    local node = read_table(text, from)
    kind = token(text, node.stop + 1)
    if kind ~= "," and kind ~= ";" and kind ~= "}" and kind ~= "end" then wrong("a value is worked out") end
    return node
  end
  local first, last = from, nil
  while kind ~= "," and kind ~= ";" and kind ~= "}" and kind ~= "end" do
    local word = kind == "name" and text:sub(from, stop)
    if kind == "(" or kind == "{" or word == "function" then wrong("a value is worked out") end
    last = stop
    kind, from, stop = token(text, stop + 1)
  end
  if not last then wrong("a value is missing") end
  return { from = first, stop = last }
end

-- { from, stop, list = { entries without a name }, by = { [name] = entry }, all = { entries } }; an entry is { from, value, sep }.
function read_table(text, at)
  local node = { from = at, list = {}, by = {}, all = {} }
  local pos = at + 1
  while true do
    local kind, from, stop = token(text, pos)
    if kind == "}" then node.stop = stop return node end
    if kind == "end" then wrong("a bracket is missing") end
    local e, name = { from = from }, nil
    if kind == "name" then
      local after, _, over = token(text, stop + 1)
      if after == "=" and text:sub(over + 1, over + 1) ~= "=" then name, pos = text:sub(from, stop), over + 1 end
    elseif kind == "[" then
      local _, a, b = token(text, stop + 1)
      local close, _, over = token(text, b + 1)
      local after, _, last = token(text, over + 1)
      if close ~= "]" or after ~= "=" then wrong("a name is worked out") end
      local ok, v = pcall(assert(loadstring("return " .. text:sub(a, b)) or wrong("a name is worked out")))
      if not ok then wrong("a name is worked out") end
      name, pos = v, last + 1
    end
    e.value = read_value(text, name ~= nil and pos or from)
    if name ~= nil then
      if node.by[name] then wrong(tostring(name) .. " is there twice") end
      node.by[name], e.name = e, name
    else node.list[#node.list + 1] = e end
    node.all[#node.all + 1] = e
    kind, from, stop = token(text, e.value.stop + 1)
    if kind == "," or kind == ";" then e.sep, pos = from, stop + 1 else pos = from end
  end
end

-- The table a file returns, or nil and why it can't be changed in place.
local function read(text)
  local ok, node = pcall(function()
    local at = text:find("^\239\187\191") and 4 or 1
    local kind, from, stop = token(text, at)
    if kind ~= "name" or text:sub(from, stop) ~= "return" then wrong("there is code before its table") end
    kind, from = token(text, stop + 1)
    if kind ~= "{" then wrong("it doesn't return a table") end
    local all = read_table(text, from)
    local after, _, over = token(text, all.stop + 1)
    if after == ";" then after = token(text, over + 1) end
    if after ~= "end" then wrong("there is code after its table") end
    return all
  end)
  if ok then return node end
  if type(node) == "table" then return nil, node.why end
  error(node, 0)
end

-- Changing -----------------------------------------------------------------------------------------------------------

local function line_from(text, at) return #(text:sub(1, at - 1):match("^.*\n") or "") + 1 end
-- Whether nothing stands before it in its line, and what does.
local function first_in_line(text, at)
  local before = text:sub(line_from(text, at), at - 1)
  return not before:find("%S"), before
end
local function key_of(name) return type(name) == "string" and File.key(name) or "[" .. File.value(name) .. "]" end

-- Where the line ends that goes on at `at`, when nothing but notes comes before that; else nil.
local function line_end(text, at)
  while true do
    at = select(2, text:find("^[ \t\r]*", at)) + 1
    if at > #text or text:sub(at, at) == "\n" then return text:sub(at - 1, at - 1) == "\r" and at - 2 or at - 1 end
    local eq = text:match("^%-%-%[(=*)%[", at)
    if eq then at = select(2, text:find("]" .. eq .. "]", at, true)) + 1
    elseif text:find("^%-%-", at) then at = at + #text:match("^[^\r\n]*", at)
    else return nil end
  end
end

-- Takes an entry out: with its line and the note beside it when it stands there alone, else with the comma that parts it from the next.
local function cut(text, e, edits)
  local stop = e.sep or e.value.stop
  local last = first_in_line(text, e.from) and line_end(text, stop + 1)
  if last then
    edits[#edits + 1] = { line_from(text, e.from), (text:find("\n", last + 1, true) or #text), "" }
    return
  end
  local _, space = text:find("^[ \t]*", stop + 1)
  edits[#edits + 1] = { e.from, e.sep and space or stop, "" }
end

-- Takes the entries in `out` away. Those at the end of a line that has no comma behind them go together, with the comma
-- before them, and `new` ones come in their place. Gives the new ones that still have no place.
local function cut_all(text, node, out, new, edits)
  local all = node.all
  local first = #all + 1
  if out[all[#all]] and not all[#all].sep then
    while first > 1 and out[all[first - 1]] and not text:sub(all[first - 1].from, all[#all].from):find("\n") do first = first - 1 end
    local before = all[first - 1]
    if before and not text:sub(before.sep, all[first].from):find("\n") then
      edits[#edits + 1] = { before.sep, all[#all].value.stop, #new > 0 and ", " .. table.concat(new, ", ") or "" }
      new = {}
    else first = #all + 1 end
  end
  for i = 1, first - 1 do if out[all[i]] then cut(text, all[i], edits) end end
  return new
end

-- Puts new entries at the end of a table, on lines of their own where the others have lines of their own.
local function add(text, node, new, edits)
  if #new == 0 then return end
  local last = node.all[#node.all]
  local inside = text:sub(node.from, node.stop)
  if not last then
    -- a note in there stays
    if inside:find("%S", 2) < #inside then edits[#edits + 1] = { node.from + 1, node.from, " " .. table.concat(new, ", ") .. "," }
    else edits[#edits + 1] = { node.from, node.stop, "{ " .. table.concat(new, ", ") .. " }" } end
    return
  end
  local own_line, indent = first_in_line(text, node.stop)
  if inside:find("\n") and own_line then
    for _, e in ipairs(node.all) do
      local first, before = first_in_line(text, e.from)
      if first then indent = before break end
      indent = indent .. (e == node.all[1] and "  " or "")
    end
    local stop = last.sep or last.value.stop
    -- behind the note that stands beside the last one
    local line = line_end(text, stop + 1) or stop
    if not last.sep then edits[#edits + 1] = { last.value.stop + 1, last.value.stop, "," } end
    edits[#edits + 1] = { line + 1, line, "\n" .. indent .. table.concat(new, ",\n" .. indent) .. "," }
    return
  end
  local stop = last.sep or last.value.stop
  edits[#edits + 1] = { stop + 1, stop, (last.sep and " " or ", ") .. table.concat(new, ", ") }
end

-- The name by which one of a list is known, a move above all.
local function called(v)
  if type(v) == "table" then v = v.id or v[1] or v.gun end
  return type(v) == "string" and v or nil
end

-- Whether two of a list can be the same one, changed. A move with another id is.
local function alike(a, b)
  if type(a) ~= "table" and type(b) ~= "table" then return true end
  return called(a) == called(b) or type(a) == "table" and type(b) == "table" and a[1] == b[1]
end

-- Which one of a list each of the new list was: { [new place] = old place }, and the old places that are used.
local function paired(before, now, same)
  local pair, used, numbers = {}, {}, true
  for _, v in ipairs(before) do numbers = numbers and type(v) == "number" end
  local function pass(fits)
    for i = 1, #now do
      for j = 1, pair[i] and 0 or #before do
        if not used[j] and fits(before[j], now[i], i, j) then pair[i], used[j] = j, true break end
      end
    end
  end
  if not numbers then
    pass(same)
    pass(function(a, b) return called(a) ~= nil and called(a) == called(b) end)
  end
  -- The rest by their places, without passing one that is known.
  pass(function(a, b, i, j)
    if not alike(a, b) then return false end
    for k = 1, #now do if pair[k] and (k < i) ~= (pair[k] < j) then return false end end
    return true
  end)
  return pair, used
end

local change
local function put(text, e, before, now, same, edits)
  if same(before, now) then return end
  if type(now) == "table" and type(before) == "table" and e.value.all and next(now) ~= nil then return change(text, e.value, before, now, same, edits) end
  edits[#edits + 1] = { e.value.from, e.value.stop, File.value(now) }
end

function change(text, node, before, now, same, edits)
  local gone, names, new = {}, {}, {}
  for k in pairs(before) do if type(k) ~= "number" or not node.list[k] then names[#names + 1] = k end end
  for _, k in ipairs(names) do
    local e = node.by[k]
    if not e then wrong(tostring(k) .. " isn't there by its name") end
    if now[k] == nil then gone[#gone + 1] = e else put(text, e, before[k], now[k], same, edits) end
  end
  -- What has no name: each one stays, goes, or comes behind the one before it.
  if #before ~= #node.list then wrong("a list has holes") end
  local pair, used = paired(before, now, same)
  for j = 1, #before do if not used[j] then gone[#gone + 1] = node.list[j] end end
  if #gone > 0 and #gone == #node.all then
    -- nothing is left that a new one could stand beside
    edits[#edits + 1] = { node.from, node.stop, File.value(now) }
    return
  end
  local kept
  for i = 1, #now do kept = pair[i] or kept end
  local after, fresh = nil, {}
  for i = 1, #now do
    local e = node.list[pair[i]]
    if e then
      put(text, e, before[pair[i]], now[i], same, edits)
      after = e
      kept = pair[i] ~= kept and kept or nil
    elseif kept or #node.list == 0 and #node.all > 0 then
      local at = after and after.sep + 1 or node.from + 1
      fresh[at] = fresh[at] or {}
      table.insert(fresh[at], File.value(now[i]))
    else new[#new + 1] = File.value(now[i]) end
  end
  for at, list in pairs(fresh) do
    -- on lines of their own where the others have them
    local line = line_end(text, at)
    local own, indent = first_in_line(text, node.all[1].from)
    if line and own then edits[#edits + 1] = { line + 1, line, "\n" .. indent .. table.concat(list, ",\n" .. indent) .. "," }
    else edits[#edits + 1] = { at, at - 1, " " .. table.concat(list, ", ") .. "," } end
  end
  for _, k in ipairs(File.sorted(now)) do
    -- one that stands there as nil
    if before[k] == nil and node.by[k] then edits[#edits + 1] = { node.by[k].value.from, node.by[k].value.stop, File.value(now[k]) }
    elseif before[k] == nil then new[#new + 1] = key_of(k) .. " = " .. File.value(now[k]) end
  end
  local kept = node
  if #gone > 0 then
    local out = {}
    for _, e in ipairs(gone) do out[e] = true end
    new = cut_all(text, node, out, new, edits)
    kept = { from = node.from, stop = node.stop, all = {} }
    for _, e in ipairs(node.all) do if not out[e] then kept.all[#kept.all + 1] = e end end
  end
  add(text, kept, new, edits)
end

local function apply(text, edits)
  -- from the end, so that the places before stay right; at one place what is put in comes after what is taken out
  for i, e in ipairs(edits) do e[4] = i end
  table.sort(edits, function(a, b) if a[1] ~= b[1] then return a[1] > b[1] end if a[2] ~= b[2] then return a[2] > b[2] end return a[4] > b[4] end)
  local crlf = text:find("\r\n", 1, true)
  for _, e in ipairs(edits) do
    text = text:sub(1, e[1] - 1) .. (crlf and e[3]:gsub("\n", "\r\n") or e[3]) .. text:sub(e[2] + 1)
  end
  return text
end

-- The text with those of a list that changed places in their new ones, each with the notes above and beside it, and what it says
-- then; nil when none did.
local function reordered(text, node, before, now, same)
  if not node.all or type(before) ~= "table" or type(now) ~= "table" then return nil end
  local pair = #before == #node.list and paired(before, now, same) or {}
  local comes, places = {}, {}
  for i = 1, #now do comes[#comes + 1] = pair[i] end
  for k, j in ipairs(comes) do places[k] = j end
  table.sort(places)
  local new = {}
  for k, v in pairs(before) do new[k] = v end
  if not same(comes, places) then
    -- Lines, when each has its own.
    local lines, at = {}, { [node.all[1]] = node.from + 1 }
    for i, e in ipairs(node.all) do if i > 1 then at[e] = node.all[i - 1].sep + 1 end end
    for _, j in ipairs(places) do
      local e = node.list[j]
      local from, stop = line_end(text, at[e]), line_end(text, (e.sep or e.value.stop) + 1)
      if not (lines and from and stop) then lines = nil break end
      lines[j] = { from + 1, stop, text:sub(from + 1, e.value.stop) .. (e.sep and "" or ",") .. text:sub(e.value.stop + 1, stop) }
    end
    local edits = {}
    for k, j in ipairs(places) do
      local to, e = node.list[j].value, node.list[comes[k]].value
      edits[k] = lines and { lines[j][1], lines[j][2], lines[comes[k]][3] } or { to.from, to.stop, text:sub(e.from, e.stop) }
      edits[k][3] = edits[k][3]:gsub("\r\n", "\n")
      new[j] = before[comes[k]]
    end
    return apply(text, edits), new
  end
  for i, j in pairs(pair) do
    local t, b = reordered(text, node.list[j].value, before[j], now[i], same)
    if t then new[j] = b return t, new end
  end
  for k, e in pairs(node.by) do
    local t, b = reordered(text, e.value, before[k], now[k], same)
    if t then new[k] = b return t, new end
  end
end

-- Breaks a line that is too long now: between the keys that stand on it side by side, else the outermost table on it, one key a line.
local function broken(text, before)
  for _ = 1, 20 do
    local node, found = read(text), nil
    local function look(t, deep)
      if text:sub(t.from, t.stop):find("\n") then
        local first, indent          -- the first entry of the line at hand
        for i, e in ipairs(t.all) do
          local starts, before_it = first_in_line(text, e.from)
          if starts then first, indent = i, before_it end
          local line = before_it .. text:match("^[^\r\n]*", e.from)
          if not found and first and i > first and #line:gsub("%s*%-%-.*$", "") > LONG and not before:find(line, 1, true) then
            found = { cut = { e.from - #before_it:match("[ \t]*$"), e.from - 1, "\n" .. indent } }
          end
        end
        for _, e in ipairs(t.all) do if e.value.all then look(e.value, deep + 1) end end
        return
      end
      local _, first = first_in_line(text, t.from)
      local line = first .. text:match("^[^\r\n]*", t.from)
      if not found and #line:gsub("%s*%-%-.*$", "") > LONG and #t.all > 1 and not before:find(line, 1, true) and not text:sub(t.from, t.stop):find("--", 1, true) then found = { t, first:match("^%s*") } end
    end
    if node then look(node, 0) end
    if not found then return text end
    if found.cut then text = apply(text, { found.cut }) goto again end
    local t, indent = found[1], found[2]
    local lines = {}
    for i, e in ipairs(t.all) do
      local item = text:sub(e.from, e.value.stop)
      -- its name and what has no name stay on one line, { "leap", far = 300,
      lines[i] = indent .. "  " .. item .. ","
    end
    text = apply(text, { { t.from, t.stop, "{\n" .. table.concat(lines, "\n") .. "\n" .. indent .. "}" } })
    ::again::
  end
  return text
end

-- The text with what `now` says in place of what `before` said; or nil and why it can't be done here.
-- same(a, b): whether two values are alike. load(text): the table it gives.
function InPlace.patch(text, before, now, same, load)
  if same(before, now) then return text end
  local node, why = read(text)
  if not node then return nil, why end
  local was, edits = text, {}
  local ok, err = pcall(function()
    for _ = 1, 50 do
      local t, b = reordered(text, node, before, now, same)
      if not t then break end
      text, before, node = t, b, read(t)
    end
    change(text, node, before, now, same, edits)
  end)
  if not ok then
    if type(err) == "table" then return nil, err.why end
    error(err, 0)
  end
  local new = broken(apply(text, edits), was)
  local back = load(new)
  if back == nil or not same(back, now) then return nil, "what was written couldn't be read again" end
  return new
end

-- Whether a file can be changed in place at all; second: why not.
function InPlace.can(text)
  local node, why = read(text)
  return node ~= nil, why
end

return InPlace
