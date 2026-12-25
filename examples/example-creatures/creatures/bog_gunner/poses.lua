-- Only the sets that differ from the plan. Both hands stay on the gun. x counts outwards from the middle, on either side.
local left, right = { to = { -3, 38 } }, { to = { 9, 22 } }
return {
  idle = { every = 1.1,
    { leg = { to = { 16, 8 } }, armL = left, armR = right },
    { leg = { to = { 16, 8 } }, armL = left, armR = right, chest = { wide = 1.04 } },
    { leg = { to = { 16, 8 } }, armL = left, armR = right, head = 14 },
  },
  walk = { step = 16,
    { legL = { to = { 15, 17 } }, legR = { to = { 14, -15 } }, armL = left, armR = right },
    { legL = { to = { 15, 1 } }, legR = { to = { 18, 6 } }, footR = { h = 7 }, armL = left, armR = right, chest = { y = 1 } },
    { legL = { to = { 14, -15 } }, legR = { to = { 15, 17 } }, armL = left, armR = right },
    { legL = { to = { 18, 6 } }, legR = { to = { 15, 1 } }, footL = { h = 7 }, armL = left, armR = right, chest = { y = 1 } },
  },
  run = { like = "walk" },
}
