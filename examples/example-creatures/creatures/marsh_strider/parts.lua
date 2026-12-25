-- Where each part lies on parts.png: { x, y, width, height, joint x, joint y, far joint x, far joint y }, the joints counted
-- from the corner of its box. The next part hangs on the far joint. `spine` is the middle line of a part that is painted curved.
-- art: painted pixels for one of the plan's. roles: names for the colours as they are painted, for the skins to change.
return { art = 2, roles = { back = "56775a", legs = "b48a50", bone = "e4dcc4", crest = "b8432c" }, pieces = {
  chest = { 6, 6, 36, 47, 18, 23, 18, 43 },
  hips = { 48, 6, 28, 37, 14, 18, 14, 34 },
  neck = { 82, 6, 16, 30, 8, 8, 8, 22 },
  head = { 104, 6, 24, 40, 12, 9, 12, 35 },
  crest = { 134, 6, 22, 33, 11, 5, 11, 31 },
  jaw = { 162, 6, 14, 25, 7, 6, 7, 20 },
  tail = { 182, 6, 18, 27, 9, 7, 9, 19 },
  tail9 = { 206, 6, 38, 54, 19, 8, 19, 34 },
  arm = { 6, 66, 15, 30, 7, 7, 7, 22 },
  forearm = { 27, 66, 13, 32, 6, 6, 6, 26 },
  blade = { 46, 66, 22, 59, 7, 8, 4, 55, spine = { { 7, 8 }, { 13, 20 }, { 15, 32 }, { 12, 44 }, { 4, 55 } } },
  thigh = { 74, 66, 21, 42, 10, 11, 10, 34 },
  shin = { 101, 66, 14, 37, 7, 7, 7, 31 },
  foot = { 121, 66, 28, 33, 14, 6, 14, 27 },
} }
