-- A creature as a whole: copied, renamed and deleted. And Ctrl+F, which goes to anything by its name.
local UI, Files, File, Edit, InPlace, New = require("ui"), require("files"), require("posefile"), require("edit"), require("inplace"), require("new")

return function(A)
  local function data(text) return (File.load(text, "creature.lua")) end

  -- Every file of a folder of the pack, with its path from there.
  local function files_in(folder)
    local out = {}
    local function look(at, below)
      for _, name in ipairs(Files.list(A.pack, at)) do
        if name:sub(-1) == "/" then look(at .. "/" .. name:sub(1, -2), below .. name) else out[#out + 1] = below .. name end
      end
    end
    look(folder, "")
    return out
  end

  -- creature.lua with another name, and with what `more` changes; nil and why when code in it stands in the way.
  local function named(text, name, more)
    local before, now = data(text), data(text)
    if not before then return nil, "it can't be read" end
    now.name = name
    if more then more(now) end
    return InPlace.patch(text, before, now, Edit.same, data)
  end

  -- The folder of creature `from` once more, under a new name. Gives the new folder's name, or nil and what is wrong.
  local function copy(from, name, more)
    local slug = New.slug(name)
    if slug == "" then return nil, "The name needs a letter from a to z or a digit, for its folder." end
    local old, new = "creatures/" .. from .. "/", "creatures/" .. slug .. "/"
    if slug == from or #Files.list(A.pack, new:sub(1, -2)) > 0 then return nil, ("There is a creature in %s already."):format(new) end
    local list, done = files_in(old:sub(1, -2)), {}
    -- half a creature isn't left behind
    local function stop(why)
      Files.remove(A.pack, new:sub(1, -2), done)
      return nil, why
    end
    for _, path in ipairs(list) do
      if not path:find("%.bak$") then
        local bytes = Files.read(A.pack, old .. path, true)
        if path == "creature.lua" then
          local text, why = named(Files.read(A.pack, old .. path), name, more)
          if not text then return stop(("%screature.lua can't get another name here: %s."):format(old, why)) end
          bytes = text
        end
        local ok, err = Files.write(A.pack, new .. path, bytes)
        if not ok then return stop(("%s%s can't be written: %s."):format(new, path, err)) end
        done[#done + 1] = path
      end
    end
    return slug, list
  end

  -- Deleted files are kept in the workshop's own folder, so that a slip costs nothing. True, or nil and what is wrong.
  local function delete(name)
    local folder = "creatures/" .. name
    local kept = ("deleted/%s/%s %s"):format(A.pack.id, name, os.date("%Y-%m-%d %H.%M.%S"))
    local list, bytes = files_in(folder), {}
    for _, path in ipairs(list) do
      bytes[path] = Files.read(A.pack, folder .. "/" .. path, true)
      love.filesystem.createDirectory((kept .. "/" .. path):match("^(.*)/"))
      local ok, err = love.filesystem.write(kept .. "/" .. path, bytes[path])
      if not ok then return nil, "Nothing was deleted: " .. tostring(err) end
    end
    Files.remove(A.pack, folder, list)
    local left = files_in(folder)
    if #left > 0 then
      -- all of it or nothing
      for _, path in ipairs(list) do if not Files.read(A.pack, folder .. "/" .. path, true) then Files.write(A.pack, folder .. "/" .. path, bytes[path]) end end
      return nil, ("%s stays: %s can't be deleted. Is it open in another program?"):format(folder, left[1])
    end
    return love.filesystem.getSaveDirectory() .. "/" .. kept
  end

  function A.copy_creature(name)
    local from = A.doc.name
    local new, why = copy(from, name)
    if not new then return nil, why end
    A.list = A.contents(A.pack)
    A.open(A.pack, "creature", new)
    A.say(("%s is a copy of %s, in creatures/%s."):format(name, from, new), "good")
    return true
  end

  function A.rename_creature(name)
    local from, id = A.doc.name, A.pack.id .. ":" .. A.doc.name
    if New.slug(name) == from then
      if A.rule({ "name" }, name) then A.say(("Its folder stays creatures/%s. Save to keep the new name."):format(from)) end
      return true
    end
    -- saved battles know it by its old name
    local new, why = copy(from, name, function(t)
      local was = type(t.was) == "table" and t.was or t.was and { t.was } or {}
      was[#was + 1] = id
      t.was = #was == 1 and was[1] or was
    end)
    if not new then return nil, why end
    local kept, wrong = delete(from)
    A.list = A.contents(A.pack)
    A.open(A.pack, "creature", new)
    local asks = {}
    for _, c in ipairs(A.list) do
      local text = c.what == "creature" and c.name ~= new and Files.read(A.pack, "creatures/" .. c.name .. "/creature.lua")
      if text and (text:find('"' .. from .. '"', 1, true) or text:find('"' .. id .. '"', 1, true)) then asks[#asks + 1] = c.name end
    end
    if not kept then A.say(wrong, "bad")
    elseif #asks > 0 then A.say(("Renamed. %s still names %s: change it there."):format(table.concat(asks, ", "), from), "bad")
    else A.say(("Renamed to creatures/%s. Saved battles still find it by its old name."):format(new), "good") end
    return true
  end

  function A.delete_creature()
    local name = A.doc.name
    A.modal = { text = "Delete " .. A.K.name .. "?", more = ("The folder creatures/%s goes, with its paintings and poses. A copy is kept in the workshop's own folder."):format(name) .. (A.doc.changed and " What isn't saved is lost." or ""), buttons = {
      { "Keep it", function() end },
      { "Delete it", function()
        local kept, why = delete(name)
        if not kept then return A.say(why, "bad") end
        A.doc.changed = false
        A.open_pack(A.pack.folder)
        A.say("Deleted. The copy is in " .. kept, "good")
      end },
    } }
  end

  -- What can be done to the one that is open; from the list on the left with a right click.
  function A.creature_menu(x, y)
    UI.open = { x = x, y = y, w = 190, find = "", options = { { "copy", "Copy", "The same once more under another name, to change it" }, { "rename", "Rename", "Another name and another folder" }, { "delete", "Delete", "Its whole folder" } },
      set = function(what) if what == "delete" then A.delete_creature() else A.leave(function() A.new_form(what) end) end end }
  end

  -- Ctrl+F ---------------------------------------------------------------------------------------------------------------

  function A.find()
    if not A.doc then return end
    local list, go = {}, {}
    local function add(name, sort, tip, fn) local key = sort .. " " .. name list[#list + 1] = { key, name, tip, sort } go[key] = fn end
    for _, c in ipairs(A.list) do add(c.name, c.what, nil, function() if not (A.doc.what == c.what and A.doc.name == c.name) then A.leave(function() A.open(A.pack, c.what, c.name) end) end end) end
    for _, name in ipairs(File.names(A.falls)) do add(name, "set", A.doc:source(name) and "In " .. A.doc:file_of((A.doc:source(name)), name) or "Not made yet", function() A.choose(name) A.reveal = true end) end
    A.each_part(function(name, i) add(name, "part", nil, function() A.go("rest") A.pick(nil) A.pick(i) end) end)
    if A.doc.ruled then
      for i, name in ipairs(A.move_names()) do add(name, "move", nil, function() A.open_rules("moves") A.move = i A.show_move() end) end
      for _, r in ipairs(A.rule_list()) do if r.deep == 1 then add(r.text, "rules", r.tip, r.click) end end
      for _, section in ipairs({ "body", "brain", "spawn" }) do
        for _, key in ipairs(File.sorted(A.rule_keys[section])) do
          add(section .. "." .. key, "rule", A.rule_keys[section][key][4], function() A.open_rules(section) UI.show_row = section .. "." .. key end)
        end
      end
    end
    add("paintings", "view", nil, function() A.go("paint") end)
    local w = require("screen").getWidth()
    UI.open = { x = math.floor(w / 2 - 180), y = 60, w = 360, find = "", prompt = "Creature, set, part, move or rule", options = list, set = function(key) go[key]() end }
  end
end
