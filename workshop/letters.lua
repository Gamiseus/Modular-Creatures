-- Text that LOVE can draw: it stops at bytes that are no UTF-8, and those come from files saved in an editor's older ways.
local utf8 = require("utf8")

-- Second: whether it was as it should be. What isn't is read as Windows' western letters.
return function(text)
  if not text:find("[\128-\255]") then return text, true end
  if utf8.len(text) and not text:find("\237[\160-\191]") then return text, true end
  return (text:gsub("[\128-\255]", function(c) return utf8.char(c:byte()) end)), false
end
