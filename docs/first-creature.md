# Your first creature

In this guide you make a fen hound, a lean animal with a long tail that leaps at its prey. You start with an empty folder and end with a battle, and you do all of it in a window. Painting has [its own guide](painting.md). Until you paint it, the hound wears the plain shapes you see in the pictures.

## What you need

- Mud and Blood 1.0 with [QuarterMaster](https://github.com/Gamiseus/QuarterMaster) 4.0.0 or later.
- Modular Creatures, installed in the launcher under **Mods > Browse** and ticked in your profile.
- The workshop, the editor in which you build the hound. Download `Modular-Creatures-Workshop.zip` from the [latest release](https://github.com/Gamiseus/Modular-Creatures/releases/latest) and unpack it anywhere. You don't have to install it.

## 1. Open the workshop

Open the unpacked folder and double-click `Workshop.exe`. A window opens and shows a body.

Windows may stop the first start with a blue window, because the program isn't signed. Click **More info**, then **Run anyway**.

Leave the other files and folders where they are. The program needs them.

Ctrl+Plus makes the letters larger and Ctrl+Minus smaller. F1 shows all keys. Ctrl+F goes to any creature, set, part, move or rule when you type a piece of its name.

## 2. Make a pack

A pack is a mod that holds creatures. Press **New** at the top, then **A pack**. Type `My beasts` as its name. **Id** fills itself in, and under **By** you can write who made it. **Goes into** is the folder in which the pack gets a folder of its own. The line below shows the whole path. If you want it elsewhere, click the field, press Ctrl+A and type another folder, outside the workshop's own. Then press **Make it**.

![The window for a new pack, with the fields Name, Id, Goes into and By](images/first-1-pack.png)

The game, other mods and saved battles know your pack by its id, so don't change it later.

The next time you start the workshop, it opens this pack by itself. The button at the top left lists the packs you had open before. To open one that isn't there, drop its folder onto the window.

## 3. Make the creature

Press **New** and then **A creature**. Type `Fen hound` and click the plan **beast**. A plan is a body with all its poses. The animals on the cards walk, so you can see how each one moves.

Under the name stands **Size, nose to tail**. Click the number, type `56` and press Enter. The soldier beside it is as large as in the game. Press **Make it**.

![The window for a new creature: a name, a size with a soldier beside the body, and nine plans to choose from](images/first-2-creature.png)

## 4. Change its body

**Only this creature** at the top is lit. Leave it so, and your changes stay with the hound and don't touch the plan.

Click **At rest** on the left. The list opens and shows every part of the body. Then:

1. Click `horn`, then **Take away** on the right.
2. Click `chest`. On the right, click the number beside **Wide**, type `0.8` and press Enter.
3. Do the same for `hips`, with `0.75`.
4. Click `tail`. It is a row of links, one hanging on the other. Set **Links** to `7` and **Taper** to `0.3`, for a longer tail with a thinner tip.
5. Click `jaw` and set **Long** to `1.3`.

![The hound at rest, lean and without horns. The parts are listed on the left, the numbers of the head on the right](images/first-3-body.png)

You can also use the mouse on the body itself. Dragging a part turns it, and dragging the ring at its joint moves it. With Alt held down you stretch it. **Undo** takes back whatever you don't like.

The strip at the bottom shows one frame of everything it can do: how it stands, walks, bites and falls. All of these poses have changed along with the body, so you don't have to make them again.

Press **Save**, or Ctrl+S.

## 5. Change a pose

Click `bite` in the list on the left, under **SETS**. If you don't see it, turn the mouse wheel over the list. A set is one movement in a few frames, and each frame is a pose of the whole body. Below the body you now have the three frames of the bite. The one marked HIT is shown at the moment it lands. Click that one.

The neck is the piece between the chest and the head. Hold Alt and drag it a little way down, towards the head. It gets longer and takes the head with it. The number beside **Long** on the right shows how much. About 2.5 is enough, and you can type it there as well. This only changes how the bite looks. How far it reaches is `reach` under **Rules**, in **Body**.

![The second frame of the bite: the neck is stretched towards the prey, with the frames before and after it as pale shades](images/first-4-pose.png)

Press Space to see it move, and Space again to stop. Save.

## 6. Say how it lives

Click **Rules** on the left. Under it stand the parts of a creature's life, and on the right the values of the one you picked. What you set yourself is bright. Everything else is as it usually is. Rest the mouse on a value, and the line at the bottom right explains it.

1. **General**: click the field beside `attacks`, type `bite` and press Enter. The beast would also gore and stamp, but the hound only bites. Its colours are here too, until you paint it.
2. **Body**: set `health` to `90` and `speed` to `120`. An ordinary soldier has 100 health. The speed is in pixels a second.
3. **Brain**: `hunter` is there already. It goes for the nearest enemy.
4. **Moves**: `strike` is its bite. How hard and how often it bites comes from its size. Press **Add a move** and click `leap`, so that it can jump at somebody further away.
5. **When it comes**: press **Let it come with the waves**. Change the first number of `waves` to `1` and choose `axis` as its `side`. From the first wave on, about every third one brings a hound on the German side.

Press **Save**.

![The hound's leap: circles on the ground show from where it jumps and how far, and the values of the move stand on the right](images/first-6-rules.png)

The circles around the hound show what the numbers of a move mean on the ground.

Four riflemen can deal with this hound even without your orders. With one in every wave (`chance` at `1`) they lose about half the time. [How hard and how often it strikes](rules.md#how-hard-and-how-often-it-strikes) shows what a blow does at each size.

If the button at the top right says **No messages**, everything is right. If it counts some, press it to read what is wrong.

### What you have now

```
my-beasts/
  mod.json
  qm.toml
  creatures/fen_hound/
    creature.lua      its name, its plan and its rules
    rest.lua          the changes you made to its body
    poses.lua         the poses you changed
```

These are text files. The rules you just set are in `creature.lua`:

```lua
-- creatures/fen_hound/creature.lua
return {
  name = "Fen hound", plan = "beast", size = 56,
  body = { health = 90, speed = 120 },
  brain = "hunter",
  moves = { "strike", "leap" },
  attacks = { "bite" },
  spawn = { chance = 0.33, side = "axis", waves = { 1, 999 } },
}
```

You can change them in a text editor as well. The workshop reads a file again as soon as you save it, and when it writes one itself, your notes in it stay.

## 7. Take it into battle

1. Drop the folder `my-beasts` onto the window of the QuarterMaster launcher.
2. Tick it in your profile, beside Modular Creatures.
3. Start the game and choose **Classic**.

The first wave comes after about a minute, and the first hound with one of the first waves. The test panel of the next section calls one in at once.

![Two fen hounds leap at riflemen. Red circles on the ground show where they will land](images/first-5-battle.png)

When you change something, drop the folder onto the launcher again and restart the game. The next section shows how to do without that.

If no hound comes, [Questions](questions.md) lists the usual reasons.

## 8. Try it without restarting

The game can read your files again while a battle runs. For that it has to run your pack from the folder you work in, not from the launcher's copy:

1. In the launcher, open **Settings > Paths** and set a workspace folder, for example `C:\my-mods`. Move your pack into it, so that you have `C:\my-mods\my-beasts`.
2. The game now only sees the mods in this folder, so Modular Creatures has to be there too. Download `Modular-Creatures.zip` from the [latest release](https://github.com/Gamiseus/Modular-Creatures/releases/latest) and unpack it into a folder of its own beside your pack.
3. Pick a profile under **Workspace** on the left. The launcher restarts. Tick both mods.
4. Open the options of Modular Creatures and switch on **Test Panel**.
5. Open your pack in the workshop from its new place: drop its folder onto the window.

Start a battle in any mode and press F8. The panel opens at the right, and the battle goes on behind it. F8 closes it again. You can pick another key in the game's controls, under Modular Creatures.

![The test panel beside a battle: a list of creatures, the fen hound with its portrait, and buttons to call it in. Two hounds from the panel leap at riflemen](images/first-7-panel.png)

- **CALL IN** puts the creature you picked in the list where you click on the ground, for the enemy or for you. **FIVE TARGETS** puts five soldiers of the other side there. They don't walk, but they shoot. **CLEAR THE FIELD** takes away whatever the panel has put there.
- **MOVES** is about the creature you called in last, or the one you have selected. You see its health and what it is doing. Each of its moves has a button that makes it do that move now, at its nearest enemy. **CIRCLES** draws its body, its reach and the range of the move under the mouse.
- **FILES** lists what is wrong in the pack.

Now change something, in the workshop or in your text editor, and save. The game notices it within about a second. The hounds on the field get their new body, poses and numbers and fight on. A new creature shows up in the list.

If a file has a mistake that keeps the game from reading it, the creature stays as it was, and **FILES** says what is wrong and in which line. Mend it and save again.

Only the files of creatures, plans and sheets are read again. After a change to sounds, to `qm.toml` or to code that it loads, restart the game.

## The workshop in QM Engine

QM Engine is the editor that comes with QuarterMaster. It can show the workshop beside everything else your mod has. For this you need Modular Creatures in the launcher or in your workspace folder, but not the program from the beginning of this guide.

1. Open your mod in QM Engine. It lists the mods in the workspace folder from section 8.
2. Choose **Mod > Plugins** and pick **Creature workshop**. Tick **For this mod** and confirm with **Turn on**.

**Creatures** and **Creature plans** are now in the Outline on the left. Click a creature to open it, or the plus sign beside **Creatures** to make one. With the first one, QM Engine also writes into `mod.json` that your mod needs Modular Creatures.

You work with the body and its frames as before. **Poses**, **At rest**, **Paintings** and **Rules** are the buttons above the body, and the lists and numbers stand beside it. Saving, undoing and testing in the game are done with QM Engine's own buttons. In **Paintings**, a button opens the sheet in the paint program you picked, and in **Rules**, **General** has one that opens `creature.lua` as text.

Only the open mod can be changed there. If a creature has its plan from another mod, whatever you change goes into the creature.

## Where to go from here

- Give it a coat of its own: [Painting](painting.md).
- Give it a howl, armour or a pack leader: [The rules](rules.md).
- Improve its walk or its bite: [Posing](posing.md).
- Look at the twelve creatures in [`examples/example-creatures`](../examples/example-creatures/README.md). The comments in their files explain each line.
