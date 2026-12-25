-- Parts, poses and drawing of creatures. host: how files are reached; load: another file of rig/.
return function(host, load)
  local Rig = { host = host, dev = {} }
  for _, name in ipairs({ "shapes", "sheet", "kind", "pose", "play", "draw", "check" }) do load(name)(Rig) end
  return Rig
end
