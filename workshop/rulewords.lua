-- The words round the rules: how the keys are sorted, and a line for each move and temperament. What a key does stands in
-- lua/keys.lua.
local W = {}

-- The keys of a section under headings; those that aren't named here come last, under "More".
-- The set of poses a move shows, where it isn't called like the move: as `verb` in lua/moves.lua and lua/links.lua has it.
W.SHOWS = { charge = "paw", burrow = "sink", surface = "rise", spray = "breath", launch = "birth", cloud = "breath", spawn = "birth", feed = "eat", guard = "shield",
  hide = "cower", change = "cower", revive = "stand", drag = "carry", swallow = "eat", tongue = "snatch", mount = "leap", seize = "grab", pounce = "leap" }

-- Colours to pick from.
W.COLOURS = {
  { "5a6a4a", "moss" }, { "6d7f4a", "leaf" }, { "7c7a3e", "olive" }, { "9ac23c", "poison" }, { "3f7078", "sea" }, { "4f7f88", "teal" }, { "a9c4cc", "frost" }, { "5c6670", "slate" },
  { "8a929a", "steel" }, { "6b4a78", "violet" }, { "9a4668", "berry" }, { "c97a86", "pink" }, { "8c2f24", "blood" }, { "b5562e", "rust" }, { "e0561f", "ember" }, { "d9952f", "amber" },
  { "c9b98a", "sand" }, { "e6dcc0", "bone" }, { "c98a74", "flesh" }, { "8a6a48", "fur" }, { "6b5a3c", "mud" }, { "4a3626", "bark" }, { "1e1c1a", "black" }, { "eeeae0", "white" },
}

W.ORDER = {
  body = {
    { "Life", "health armour shield parts heals hurt burns stun downed frail" },
    { "Moving", "speed run turn quickens rooted flies height climbs" },
    { "The ground", "water digs houses trees wire tread solid" },
    { "How large it is", "r length tall weight bulk reach hit cover click ring chain" },
    { "Fighting", "skill guard morale fright_on_death crosses" },
    { "Seen by others", "seen ignored at_target mourned worth" },
    { "What it leaves", "blood prints loot meat" },
  },
  brain = {
    { "Whom it goes for", "aggression prey focus finishes range flank patience" },
    { "Fear", "nerve slowed flee_at alarm fears" },
    { "With others", "pack space leaderless obey" },
    { "Where it is", "roam stroll leash" },
    { "Senses", "sight hearing smell sees_hidden rate" },
  },
  spawn = {
    { "When", "waves chance modes" },
    { "Who", "side count pack" },
    { "Where", "where arrive near goes" },
  },
  any = {
    { "When it does it", "use" },
    { "What it does to somebody", "damage vehicle push down bleed burn drain gives leaves friends" },
    { "How it looks", "warn act recover verb with mark caption break_at" },
    { "For the player", "button" },
  },
  weapon = {
    { "The gun", "gun socket arc turns burst every range closest rounds reload braced" },
    { "With a limb", "blow with" },
    { "What it does to somebody", "push down bleed burn drain gives leaves friends" },
  },
}

-- In tables of keys these come first, the rest by the alphabet.
W.FIRST = "id front flank rear man creature vehicle downed fire damage range every chance foes hurt pressed health share name text"

W.TEMPER = {
  { "hunter", "Goes for the nearest foe and stays with it for a while" },
  { "swarm", "Keeps close to its leader and spreads round the foe" },
  { "brute", "Goes straight ahead, alone" },
  { "stalker", "Lies in wait, comes from the side, flees when it is badly hurt" },
  { "shooter", "Keeps its distance" },
  { "grazer", "Wanders with its herd and runs from every enemy" },
  { "guardian", "Stays near its post or its leader" },
  { "nest", "Never leaves its place" },
  { "drone", "Does nothing without an order" },
}

W.MOVES = {
  { "Blows", {
    { "strike", "The plain blow, with the sets under attacks" },
    { "bite", "A blow with the mouth" },
    { "flurry", "Several blows one after another" },
    { "sweep", "One wide blow that hits several and pushes them back" },
    { "slam", "Hits the ground in front of it and knocks down whoever stands there" },
  } },
  { "Going at the foe", {
    { "charge", "Runs in a straight line and through whoever is in the way" },
    { "leap", "Jumps at its foe and wounds those where it lands" },
    { "rush", "Runs faster for a few seconds" },
    { "pounce", "Jumps on somebody and holds him down" },
  } },
  { "From afar", {
    { "spit", "Spits at a spot: a wound, a puddle, a fire or a cloud" },
    { "spray", "A stream in front of it, of flame too" },
    { "tongue", "Reaches for somebody far away and pulls him in" },
    { "launch", "Throws small creatures at the foe" },
    { "brace", "Stands fast, for a gun or ordnance" },
  } },
  { "Round itself", {
    { "roar", "Takes the enemies' courage, or helps its own side" },
    { "cloud", "A cloud nobody sees through, which can hurt or heal" },
    { "burst", "Blows itself up" },
    { "guard", "Covers its front, and friends behind it" },
    { "hide", "Lies unseen until somebody comes near" },
    { "feed", "Eats the dead and gains health" },
  } },
  { "Holding", {
    { "seize", "Takes somebody in its grip" },
    { "drag", "Carries off whom it holds" },
    { "throw", "Throws whom it holds, a creature or a thing" },
    { "swallow", "Swallows somebody whole" },
  } },
  { "Under the ground", {
    { "burrow", "Digs itself in and comes up somewhere else" },
    { "tunnel", "How it goes under there. burrow brings it by itself" },
    { "surface", "How it comes up. burrow brings it by itself" },
  } },
  { "In the air", {
    { "take_off", "How it goes up. A flyer has it by itself" },
    { "land", "How it comes down. A flyer has it by itself" },
    { "hover", "Stays in one place in the air" },
    { "dive", "Comes down on somebody" },
  } },
  { "Young, and other bodies", {
    { "spawn", "Gives birth to other creatures" },
    { "hatch", "An egg: something comes out of it" },
    { "grow", "Becomes something larger with time or food" },
    { "change", "Becomes another form for a while" },
    { "revive", "Stands up again once after it died" },
  } },
  { "Riding", {
    { "mount", "Takes somebody up on its back" },
    { "dismount", "Lets its rider down" },
  } },
}

-- The guns of the game, for the list beside the field.
W.GUNS = {}
for name in ([[bar bren chauchat fg42 g33 g43 g98 johnson k98 m1 m1Carbine m1CarbinePara m1917 m1919 m1941 m2Carbine m3 mas36 mg15 mg34 mg42 mp40 mp41
  ppsh41 pz39 boysRifle scopedEnfield scopedG43 scopedGarand scopedK98 scopedSpringfield shotgun springfield sten stg44 svt40 tommy vg15 vicker zb26]]):gmatch("%S+") do W.GUNS[#W.GUNS + 1] = name end

-- Its sounds that suit a creature, as docs/rules.md has them.
W.SOUNDS = {
  { "dogBark", "dogs in the distance" },
  { "horseSound", "a horse" },
  { "horseScared", "a frightened horse" },
  { "horseDeath", "a dying horse" },
  { "chickenSound", "a chicken" },
  { "chickenScared", "a frightened chicken" },
  { "zombieAttack", "a zombie that attacks" },
  { "zombieHit", "a wounded zombie" },
  { "cough", "a man in gas" },
  { "cqcHit", "a blow in close combat" },
  { "cqcMiss", "a blow that misses" },
  { "thump", "a bullet that hits a man" },
  { "tear", "clothes caught in barbed wire" },
  { "testGibSound", "a man blown to pieces" },
  { "bodyFalls", "a body that falls" },
  { "bushMove", "somebody walking into bushes" },
  { "vegeHit", "a shot through leaves" },
  { "waterStep", "a step in water" },
  { "waterExplo", "an explosion in water" },
  { "steamSound", "a fire that is put out" },
  { "flamerSound", "a flamethrower" },
  { "treeDestroyed", "a tree that breaks" },
  { "treeLand", "a tree that hits the ground" },
  { "rockDestroyed", "a rock that bursts" },
  { "wallExplosion", "a wall that is blown up" },
}

return W
