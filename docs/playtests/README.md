# Playtest the game

A playtest is a short drive, about 15 minutes, with notes on what happened. You do not need to know Godot. The steps are for a Mac.

**What was checked:** the Git commands, and the button positions in the Godot 4.8 editor, on Linux. Nobody has followed this page from start to finish on a Mac yet.

## 1. Get the staging build

There is nothing to install as a game yet. You run the project from Godot, the free program it is made with. `staging` is the branch with the newest work.

**First time** Follow [Setup](../setup.md), steps 1 to 3. They install Godot 4.8, download the project and open it. If your Mac offers to install command line developer tools when you first type `git`, accept and run the command again.

**Next times** Close Godot. Open Terminal, go to the project folder and get the newest version. If the folder is not in your home folder, type `cd`, a space, drag the folder into the Terminal window and press Return.

```sh
cd ~/bora-racing
git switch staging
git pull --ff-only
```

If Git says that your local changes would be overwritten, stop and ask for help. Nothing is lost.

**Every time** Print the commit, which says exactly which version you are testing, and write it down:

```sh
git rev-parse --short HEAD
```

## 2. Start the game

1. Open Godot and double-click **Bora Racing** in the project list. The editor may show an empty 3D grid. That is normal.
2. Write down the Godot version, shown in the bar at the bottom of the window. It should start with `4.8`.
3. Press the Play button, the triangle at the top right.

You should see a small yellow car on a track. If the keys do nothing, click on the game first. To stop, press the square beside the Play button.

| Key | What it does |
| --- | --- |
| W | Accelerate |
| S | Brake, then reverse |
| A / D | Steer left / right |
| R | Back to the start |
| Esc | Pause or resume. In the pause panel, choose with the up and down arrows and press Return |
| Return | After the race: race again. The arrows also reach Quit |
| F3 | Show or hide driving values. If nothing appears, hold Fn and press F3 |

## 3. What to try

A race is three laps after a countdown. Then the results appear; race again as often as you need.

The car starts facing right. Follow the road from there: right, up, and back along the top. The **hairpin** is the tight U-turn at the left end, just before you are back at the start.

1. **Warm up** Drive for two minutes without a goal.
2. **Three laps, your way** Count how often you touch a wall.
3. **The hairpin** Do three laps with W held all the way through it, then three laps slowing down before it. Which feels better, and which seems faster?
4. **Walls** Hit a wall lightly, at an angle and straight on. Get away each time without pressing R.
5. **Reverse and reset** Back up, turn while reversing, and press R while moving.
6. **Driving values** Turn them on with F3, drive a lap and turn them off.

The results show your lap times. Copy them into the report if you want to compare. R does not stop the clock.

If you are watching someone else, do not help. Note where they first lose control and what they say.

## 4. Write it down

Write while you play or right after. Describe what happened before what should change: "I hit the outside wall in the hairpin three times" helps more than "steering is bad".

Before closing Godot, open the **Debugger** panel at the bottom and look at its **Errors** tab. Copy any red message.

Copy this report into a new file here named after the date and subject, such as `2027-01-15-driving.md`, or send it to whoever asked for the playtest. The repository is public, so leave out names and other personal details.

```markdown
# Playtest: subject, YYYY-MM-DD

- Commit:
- Godot version:
- Computer and keyboard or controller:
- Driver: played before / first time

## What happened

- Wall touches in three laps:
- Hairpin, W held or slowing down (which felt better, which seemed faster):
- Getting away from walls:
- Reverse and R:
- F3 (needed Fn?):
- First loss of control (where, and why):
- Errors in the Debugger:

## How it felt

- Speed: too slow / right / too fast
- Steering: too heavy / right / too twitchy
- Wall hits: too soft / fair / too harsh
- Wanted another lap: yes / no
- Best moment:
- Most annoying moment:

## Next

- One thing to change or check first:
```

If something broke, also open a [bug report](https://github.com/sthefanoc/bora-racing/issues/new?template=bug.md).
