-- What the workshop asks of Windows, Linux or macOS when it runs as a program of its own. Inside QM Engine nothing of this is
-- needed, and the mod that players install comes without this file.
local Alone = {}

-- LOVE's own library, which can open any folder; nil when its calls can't be reached.
function Alone.library()
  local ok, found = pcall(function()
    local ffi = require("ffi")
    ffi.cdef("int PHYSFS_mount(const char *, const char *, int); int PHYSFS_unmount(const char *); int PHYSFS_setWriteDir(const char *);")
    local l = ffi.os == "Windows" and ffi.load("love") or ffi.C
    return l.PHYSFS_mount and l.PHYSFS_unmount and l.PHYSFS_setWriteDir and l
  end)
  return ok and found or nil
end

-- Without it: the names in a folder, folders with "/" at the end.
function Alone.list(folder)
  local windows = love.system.getOS() == "Windows"
  local command = windows and 'dir /b /ad "%s" 2>nul && echo // && dir /b /a-d "%s" 2>nul' or "ls -1p '%s' 2>/dev/null"
  local quoted = windows and folder:gsub("/", "\\") or folder:gsub("'", "'\\''")
  local pipe = io.popen(command:format(quoted, quoted))
  local names, files = {}, false
  for line in (pipe and pipe:read("*a") or ""):gmatch("[^\r\n]+") do
    if windows and line:match("^//") then files = true else names[#names + 1] = line .. ((windows and not files) and "/" or "") end
  end
  if pipe then pipe:close() end
  return names
end

function Alone.read(path)
  local f = io.open(path, "rb")
  local bytes = f and f:read("*a")
  if f then f:close() end
  return bytes
end

function Alone.write(path, bytes)
  local f, err = io.open(path, "wb")
  if not f then
    local folder = path:match("^(.*)/")
    local make = love.system.getOS() == "Windows" and 'mkdir "' .. folder:gsub("/", "\\") .. '" 2>nul' or "mkdir -p '" .. folder:gsub("'", "'\\''") .. "'"
    local pipe = io.popen(make)
    if pipe then pipe:read("*a") pipe:close() end
    f, err = io.open(path, "wb")
  end
  return f and f:write(bytes) and f:close(), err
end

Alone.remove = os.remove

function Alone.is_file(path)
  local f = io.open(path, "rb")
  if f then f:close() end
  return f ~= nil
end

-- Paint programs, by where they lie under the folders for programs.
local PAINTERS = {
  { "Aseprite", "Aseprite/Aseprite.exe" }, { "Krita", "Krita (x64)/bin/krita.exe", "Krita/bin/krita.exe", "Krita/krita/bin/krita.exe" }, { "GIMP", "GIMP 3/bin/gimp-3.exe", "GIMP 2/bin/gimp-2.10.exe" },
  { "Photoshop", "Adobe/Adobe Photoshop %d/Photoshop.exe" }, { "Affinity", "Affinity/Affinity/Affinity.exe", "Affinity/Photo 2/Photo.exe", "Affinity/Photo/Photo.exe" },
  { "Clip Studio Paint", "CELSYS/CLIP STUDIO 1.5/CLIP STUDIO PAINT/CLIPStudioPaint.exe" }, { "paint.net", "paint.net/paintdotnet.exe" }, { "LibreSprite", "LibreSprite/libresprite.exe" }, { "Pixelorama", "Pixelorama/Pixelorama.exe" },
}
--- Those that are installed here: { { path, name }, ... }.
function Alone.painters()
  local roots, out = {}, {}
  for _, name in ipairs({ "ProgramW6432", "ProgramFiles", "ProgramFiles(x86)" }) do
    local at = os.getenv(name)
    if at then roots[#roots + 1] = at roots[#roots + 1] = at .. "/Steam/steamapps/common" end
  end
  local own = os.getenv("LOCALAPPDATA")
  if own then roots[#roots + 1] = own .. "/Programs" end
  local function find(place)
    for _, root in ipairs(roots) do
      -- those with a year in their name: the newest
      for year = 2035, place:find("%d", 1, true) and 2018 or 2035, -1 do
        local path = (root .. "/" .. place:gsub("%%d", tostring(year))):gsub("/", "\\")
        if Alone.is_file(path) then return path end
      end
    end
  end
  for _, p in ipairs(PAINTERS) do
    for i = 2, #p do
      local path = find(p[i])
      if path then out[#out + 1] = { path, p[1] } break end
    end
  end
  return out
end

--- Opens a file in a program; without one, in whatever the computer has for it.
function Alone.open(path, program)
  local windows = love.system.getOS() == "Windows"
  if (program or "") == "" then return love.system.openURL("file://" .. (windows and "/" or "") .. path) end
  if not windows then return os.execute(("'%s' '%s' >/dev/null 2>&1 &"):format(program:gsub("'", "'\\''"), (path:gsub("'", "'\\''")))) end
  local ok, done = pcall(function()
    local ffi = require("ffi")
    ffi.cdef("int MultiByteToWideChar(unsigned int, unsigned long, const char *, int, wchar_t *, int); void *ShellExecuteW(void *, const wchar_t *, const wchar_t *, const wchar_t *, const wchar_t *, int);")
    local function wide(text)
      local n = ffi.C.MultiByteToWideChar(65001, 0, text, -1, nil, 0)
      local out = ffi.new("wchar_t[?]", n)
      ffi.C.MultiByteToWideChar(65001, 0, text, -1, out, n)
      return out
    end
    -- values of 32 and below are errors
    return tonumber(ffi.cast("intptr_t", ffi.load("shell32").ShellExecuteW(nil, nil, wide(program), wide('"' .. path:gsub("/", "\\") .. '"'), nil, 1))) > 32
  end)
  return ok and done
end

return Alone
