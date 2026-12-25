-- love.graphics as the window's own code sees it. With larger letters everything is drawn larger, letters and lines as sharp as
-- ever, and every place and size in the code stays as it was. The rig draws with LOVE's own and needs none of this.
local lg = love.graphics
local S = setmetatable({ letters = 1, wanted = 1 }, { __index = lg })
-- Inside QM Engine, which shows the bar and both sides itself.
S.inside = rawget(_G, "qm") ~= nil
local LEAST = S.inside and { 480, 380 } or { 1080, 680 }     -- what the panels need

function S.getDimensions() local w, h = lg.getDimensions() return math.floor(w / S.letters), math.floor(h / S.letters) end
function S.getWidth() return (S.getDimensions()) end
function S.getHeight() return select(2, S.getDimensions()) end

-- A clip isn't scaled along with the rest by LOVE.
function S.setScissor(x, y, w, h)
  if not x then return lg.setScissor() end
  local k = S.letters
  local left, top = math.floor(x * k), math.floor(y * k)
  lg.setScissor(left, top, math.max(0, math.ceil((x + w) * k) - left), math.max(0, math.ceil((y + h) * k) - top))
end
function S.getScissor()
  local x, y, w, h = lg.getScissor()
  if x then return x / S.letters, y / S.letters, w / S.letters, h / S.letters end
end
function S.newCanvas(w, h, o) return lg.newCanvas(w, h, o or { dpiscale = S.letters }) end
function S.newFont(what, size)
  if size then return lg.newFont(what, size, "normal", S.letters) end
  return lg.newFont(what, "normal", S.letters)
end

-- Before and after a picture of the window is drawn. True when its scale is another one than the last time.
function S.begin()
  local w, h = lg.getDimensions()
  local k = math.max(0.75, math.min(S.wanted, math.max(1, math.min(w / LEAST[1], h / LEAST[2]))))
  -- never up, or the panels lack the room
  k = math.floor(k * 20 + 0.001) / 20
  local other = k ~= S.letters
  S.letters = k
  lg.push()
  lg.scale(k)
  return other
end
function S.finish() lg.pop() end

return S
