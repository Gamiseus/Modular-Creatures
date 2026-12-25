-- `art` names a painting in the creature's parts.lua. Without it the frame shows "body".
return {
  idle = { every = 0.9, {}, { body = { art = "idle2" } } },
  walk = { step = 10, { body = { art = "walk1" } }, { body = { art = "walk2" } }, { body = { art = "walk3" } }, { body = { art = "walk4" } } },
  bite = { hit = 2, times = { 0.20, 0.10, 0.16 }, { body = { art = "bite1" } }, { body = { art = "bite2" } }, { body = { art = "bite3" } } },
  -- A whole painting can be turned and moved as well.
  hurt = { times = 0.1, { body = { turn = 14, y = -4 } } },
  dead = { times = { 0.14, 0.18 }, { body = { art = "dead1" } }, { body = { art = "dead2" } } },
}
