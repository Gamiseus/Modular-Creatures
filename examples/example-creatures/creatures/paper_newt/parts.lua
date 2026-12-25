-- One painting for each frame, all with the joint in the middle of the body, or the newt would jump from one to the next.
-- "body" is the newt at rest. The poses name the others.
return { art = 2, pieces = {
  body = { 6, 6, 74, 134, 37, 78 },
  idle2 = { 86, 6, 74, 132, 37, 76 },
  walk1 = { 166, 6, 76, 141, 38, 74 },
  walk2 = { 248, 6, 75, 134, 37, 78 },
  walk3 = { 6, 153, 76, 141, 38, 74 },
  walk4 = { 88, 153, 75, 134, 38, 78 },
  bite1 = { 169, 153, 74, 120, 37, 72 },
  bite2 = { 249, 153, 68, 153, 34, 74 },
  bite3 = { 6, 312, 74, 137, 37, 76 },
  dead1 = { 86, 312, 84, 116, 40, 64 },
  dead2 = { 176, 312, 80, 107, 42, 56 },
} }
