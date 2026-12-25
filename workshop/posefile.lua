-- poses.lua as text: read as data, written in one fixed form that a person can read and change.
local File = {}

local function list(text)
  local rank, n = {}, 0
  for word in text:gmatch("%S+") do n = n + 1 rank[word] = n end
  return rank, n
end

-- The order in which things are written; names that aren't here follow by the alphabet.
local SETS = list([[idle alert walk run crawl swim fly hover strike slash slash2 stab slam gore sting lash sweep stamp lunge bite
  throw grab snatch pin carry engulf eat spit breath roar call point fire cast leap dive sink rise birth burst brace paw shield
  hurt cower stun down sleep held burn stand dead dead_fall dead_burst]])
local SET_KEYS = list("like mirror every step warn act hit after times with smooth whole")
local FRAME_KEYS = list("from mirror")
local PART_KEYS = list([[image on at pair shape box color links taper slices turn x y to bow long wide size bend bends wave straight order under h
  spine art facing flip hide glow alpha core shadow recoil]])
local SHEET_KEYS = list("art facing image mask roles")
local WIDTH = 150

local WORDS = list("and break do else elseif end false for function goto if in local nil not or repeat return then true until while")

-- "tail2" before "tail10"
local function natural(name) return (tostring(name):gsub("%d+", function(d) return ("%06d"):format(tonumber(d)) end)) end

local function sorted(t, rank)
  local keys = {}
  for k in pairs(t) do if type(k) == "string" then keys[#keys + 1] = k end end
  table.sort(keys, function(a, b)
    local ra, rb = rank[a] or 999, rank[b] or 999
    if ra ~= rb then return ra < rb end
    local na, nb = natural(a), natural(b)
    if na ~= nb then return na < nb end
    return a < b
  end)
  return keys
end

local function number(v)
  if v == 0 then return "0" end
  if v ~= v then return "0/0" elseif v == math.huge then return "math.huge" elseif v == -math.huge then return "-math.huge" end
  for digits = 1, 17 do
    local s = ("%." .. digits .. "g"):format(v)
    if tonumber(s) == v then return s:find("e") and v == math.floor(v) and math.abs(v) < 1e15 and ("%d"):format(v) or s end
  end
  return tostring(v)
end

local function key(k) return k:match("^[%a_][%w_]*$") and not WORDS[k] and k or ("[%q]"):format(k) end

-- Only a file with code in it can hold anything else, and nobody asks for that.
local WRITES = { number = true, string = true, boolean = true, table = true }

local value
local function fields(t, rank)
  local out = {}
  for _, k in ipairs(sorted(t, rank)) do if WRITES[type(t[k])] then out[#out + 1] = key(k) .. " = " .. value(t[k]) end end
  return out
end
-- How long a list is, with what is missing in the middle.
local function length(t)
  local n = #t
  for k in pairs(t) do if type(k) == "number" and k > n and k % 1 == 0 and k < #t + 40 then n = k end end
  return n
end
function value(v)
  if type(v) == "number" then return number(v) end
  if type(v) == "string" then return (("%q"):format(v):gsub("\\\n", "\\n")) end
  if type(v) == "boolean" then return tostring(v) end
  if type(v) ~= "table" then return "nil" end
  local out = {}
  for i = 1, length(v) do out[i] = value(v[i]) end
  for _, f in ipairs(fields(v, PART_KEYS)) do out[#out + 1] = f end
  return #out == 0 and "{}" or "{ " .. table.concat(out, ", ") .. " }"
end

-- A frame on one line, or on several when it is too long for one.
local function frame(t)
  if type(t) ~= "table" then return value(t) end
  local out = fields(t, FRAME_KEYS)
  if #out == 0 then return "{}" end
  local lines, line = {}, ""
  for i, f in ipairs(out) do
    f = f .. (i < #out and "," or "")
    if line ~= "" and #line + #f + 8 > WIDTH then lines[#lines + 1] = line line = "" end
    line = line == "" and f or line .. " " .. f
  end
  lines[#lines + 1] = line
  return "{ " .. table.concat(lines, "\n      ") .. " }"
end

local function set(t)
  if type(t) ~= "table" then return value(t) end
  local head, frames = table.concat(fields(t, SET_KEYS), ", "), {}
  for i = 1, length(t) do frames[i] = frame(t[i]) end
  if #frames == 0 then return head == "" and "{}" or "{ " .. head .. " }" end
  local short = "{ " .. (head ~= "" and head .. ", " or "") .. table.concat(frames, ", ") .. " }"
  if #short < 110 and not short:find("\n") then return short end
  return "{" .. (head ~= "" and " " .. head .. "," or "") .. "\n    " .. table.concat(frames, ",\n    ") .. ",\n  }"
end

-- The notes at the top of a file, up to the first line of code, with the mark some editors put before everything.
function File.header(text)
  local at = text:find("^\239\187\191") and 4 or 1
  while true do
    local _, blank = text:find("^%s+", at)
    if blank then at = blank + 1 end
    local eq = text:match("^%-%-%[(=*)%[", at)
    local _, stop = text:find(eq and "^%-%-%[" .. eq .. "%[.-%]" .. eq .. "%]" or "^%-%-[^\n]*\n?", at)
    if not stop then return text:sub(1, at - 1) end
    at = stop + 1
  end
end

-- What a save can't keep: notes between the sets, or code that works the numbers out.
function File.loses(text)
  local body = text:sub(#File.header(text) + 1):gsub("\\.", ""):gsub('"[^"\n]*"', '""'):gsub("'[^'\n]*'", "''")
  if body:find("%-%-") then return "notes" end
  if not body:find("^return%s*{") or body:find("[%a_][%w_%.]*%s*%(") then return "code" end
end

local function whole(out, header)
  header = header or ""
  -- a note of one line with no line end would take the first line of code with it
  if header:find("[^\n]$") and header ~= "\239\187\191" then header = header .. "\n" end
  local text = header:gsub("\r\n", "\n") .. "return {\n" .. table.concat(out) .. "}\n"
  return header:find("\r\n") and text:gsub("\n", "\r\n") or text
end

function File.dump(sets, header)
  local out = {}
  for _, name in ipairs(sorted(sets, SETS)) do out[#out + 1] = "  " .. key(name) .. " = " .. set(sets[name]) .. ",\n" end
  return (whole(out, header))
end

-- rest.lua: one part a line.
function File.dump_rest(parts, header)
  local out = {}
  for _, name in ipairs(sorted(parts, {})) do out[#out + 1] = "  " .. key(name) .. " = " .. value(parts[name]) .. ",\n" end
  return (whole(out, header))
end

-- parts.lua as a whole.
function File.dump_sheet(sheet, header)
  local out = {}
  for _, name in ipairs(sorted(sheet, SHEET_KEYS)) do
    if name ~= "pieces" then out[#out + 1] = "  " .. key(name) .. " = " .. value(sheet[name]) .. ",\n" end
  end
  out[#out + 1] = "  pieces = {\n"
  for _, name in ipairs(sorted(sheet.pieces, {})) do out[#out + 1] = "    " .. key(name) .. " = " .. value(sheet.pieces[name]) .. ",\n" end
  out[#out + 1] = "  },\n"
  return (whole(out, header))
end

-- Where each table inside `pieces` stands in the text: { [name] = { first, last } }. Second: where `pieces` closes, and the
-- place of the last thing in it that isn't a note.
local function places(text)
  local found, stack, at, from, last, ends = {}, {}, 1, 1, 0, nil
  while at <= #text do
    local c = text:sub(at, at)
    local long = text:match("^%-%-%[(=*)%[", at) or text:match("^%[(=*)%[", at)
    if long then
      at = (select(2, text:find("]" .. long .. "]", at, true)) or #text) + 1
      from = at
    elseif text:find("^%-%-", at) then
      at = (text:find("\n", at, true) or #text) + 1
      from = at
    elseif c == '"' or c == "'" then
      repeat at = at + (text:sub(at + 1, at + 1) == "\\" and 2 or 1) until at > #text or text:sub(at, at) == c
      last = at
      at = at + 1
    elseif c == "{" then
      local before = text:sub(from, at - 1)
      stack[#stack + 1] = { at, before:match("([%a_][%w_]*)%s*=%s*$") or select(2, before:match("%[%s*([\"'])(.-)%1%s*%]%s*=%s*$")) }
      last = at
      at = at + 1
      from = at
    elseif c == "}" then
      local top = table.remove(stack)
      if top and top[2] == "pieces" and #stack == 1 then ends = { at, last } end
      last = at
      if top and top[2] and stack[#stack] and stack[#stack][2] == "pieces" then found[top[2]] = { top[1], at } end
      at = at + 1
      from = at
    else
      if not c:find("%s") then last = at end
      at = at + 1
    end
  end
  return found, ends
end

-- The text of parts.lua with the changed pieces put in where they stand and new ones at the end, everything else as it was. Written anew as a
-- whole, and true as well, when that can't be done.
function File.patch(text, before, now, same)
  local found, ends = places(text)
  local changed, new = {}, {}
  for name, piece in pairs(now.pieces) do
    if before.pieces[name] == nil then new[name] = piece
    elseif not same(piece, before.pieces[name]) then changed[#changed + 1] = { found[name], piece } end
  end
  table.sort(changed, function(a, b) return (a[1] and a[1][1] or 0) > (b[1] and b[1][1] or 0) end)
  local out = text
  if next(new) and ends then
    -- on lines of their own before the bracket that closes the pieces, which keeps its place in its line
    local lines, stop, after = {}, ends[1], ends[2]
    for _, name in ipairs(sorted(new, {})) do lines[#lines + 1] = "    " .. key(name) .. " = " .. value(new[name]) .. ",\n" end
    local head, space = text:sub(1, stop - 1):match("^(.-)([ \t]*)$")
    if text:sub(after, after):find("[^,;{]") then head = head:sub(1, after) .. "," .. head:sub(after + 1) end
    out = head .. (head:sub(-1) == "\n" and "" or "\n") .. table.concat(lines) .. space .. text:sub(stop)
  end
  for _, c in ipairs(changed) do
    if c[1] then out = out:sub(1, c[1][1] - 1) .. value(c[2]) .. out:sub(c[1][2] + 1) end
  end
  if same(File.load(out, "parts.lua"), now) then return out end
  return File.dump_sheet(now, File.header(text)), true
end

-- File.load(text, path): the table a data file gives, or nil and what is wrong. The rig's own Rig.read_data, so that a file is
-- read here as the game reads it; it is put here when the rig is read.

File.value, File.key = value, key
function File.names(sets) return sorted(sets, SETS) end
-- The names in a table of rules, what a reader looks for first.
function File.sorted(t) return sorted(t, PART_KEYS) end

return File
