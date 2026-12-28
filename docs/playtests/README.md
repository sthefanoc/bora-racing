# Playtest the game

A playtest is about 20 minutes of playing, with notes on what happened. You do not need to know Godot. The steps are for a Mac.

**What was checked:** the Git commands, and the button positions in the Godot 4.8 editor, on Linux. On a Mac, the owner passed the project check at `fc3244b` and [played the time trial](2026-12-24-time-trial.md) from a short version of these steps. On 2026-12-28 they passed the check again and [played versus, against the computer and the career](2026-12-28-career.md). No report shows yet that someone followed this page itself from start to finish on a Mac, or confirmed the folder in step 6.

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

You should see a small menu with **Career**, **Race**, **Time trial**, **Versus**, **Controls** and **Quit**. For the first steps choose **Time trial**: press the Down arrow twice, then Return. A small yellow car appears on a track with a countdown: 3, 2, 1, Go! If the keys do nothing, click on the game first. To stop, choose **Quit** in the menu or press the square beside the Play button.

| Key | What it does |
| --- | --- |
| W | Accelerate |
| S | Brake, then reverse |
| A / D | Steer left / right |
| R | Back to the start. The lap begins again, but the clock runs on |
| Esc | Pause or resume |
| Arrow keys and Return | Choose and press a button in the menu, or when the race is paused or over. The mouse works too |
| Controller | Triggers, left stick or D-pad, A, B and the Menu button. See the [controller test](#5-controller-test) |
| F3 | Show or hide driving values. On some Macs you have to hold Fn and press F3 |

W, A, S and D belong to player 1. **Controls** in the menu shows and changes the driving keys of both players.

## 3. What to try

A race is three laps. The car starts facing right. Follow the road from there: right, up, and back along the top. The **hairpin** is the tight U-turn at the left end, just before you are back at the start.

If you only have a few minutes, do steps 1, 2, 6, 8, 10 and 11.

1. **Countdown** Hold W before "Go!" appears. The car should wait, then drive off at once.
2. **A whole race** Drive three laps. Watch the lap counter, the clock and the time of your last lap in the middle of the screen. After the third lap the car rolls to a stop and the results open. Write down your total time and the line about your best time, then press Return to race again.
3. **Try to cheat** None of these should give you a lap:
   - Drive back and forth over the checkered finish line.
   - Turn around and drive a whole lap the wrong way.
   - Finish a lap, back up over the finish line and cross it again.
   - Press R at the end of the hairpin, just before the finish line.

   Now drive a normal lap. It should count. Then try to fool it in a way of your own.
4. **Pause and restart** Press Esc in the middle of a lap. The car and the clock should stand still. Press Esc again and drive on. Then pause once more and choose **Restart**: you get a new countdown, no laps and a clock at zero.
5. **Corners and walls** Do a few laps with W held through the hairpin and a few slowing down before it. Which feels better, and which is faster? Hit a wall lightly, at an angle and straight on. Can you get away without R?
6. **Your best time** Finish a race. Write down the best time, which is your total if you just beat it. Choose **Menu** in the results, then **Quit**. Look for [error messages](#4-write-it-down), then quit Godot too. Open everything again and finish a slower race. The results should show the best time from before.

   Then check where it is kept: in Finder, choose **Go > Go to Folder** and paste `~/Library/Application Support/Godot/app_userdata/Bora Racing/`. The folder should exist and contain `best_times.json`. Do not change it.
7. **Driving values** Turn them on with F3, drive a lap and turn them off.
8. **Against the computer** Go back to the menu: press Esc and choose **Menu**. Then choose **Race**. You are the orange car with the 1, the computer is the purple one with the C. Write down the level and who won. If you win, the race ends at once, and the computer is listed as "Still racing" if it was behind you. If the computer wins, you can finish your laps, however long that takes. Is that clear on the screen? The button beside **Race** changes the level, and the results name it. Is the level still the one you chose after you quit and open the game again? Does the computer get in your way when it is parked after its finish? Can you tell the two cars apart at a glance?
9. **Two players** Go back to the menu: press Esc and choose **Menu**. Then choose **Versus**. Player 1 is orange and drives with W/A/S/D, player 2 is blue and uses the arrow keys. Hit each other on purpose: from behind, in the side, head-on, and rubbing side by side. Whoever drives into the other should clearly lose speed. A car hit from behind should lose nothing, and one hit in the side something. Does any of it feel too hard or too soft? Can you both drive on afterwards? The screen shows the laps and the position of each of you, and R moves both cars. Can you both find your car at any moment? Is the position right when you overtake each other? Finish a race and let one player stop on the way: after the other one wins, the race ends within 30 seconds. Is that too long or too short? The results should name the winner, and show the other player as not finished with the laps they did. Can you tell at a glance who won? Press Return once for a rematch, while the other player still holds a driving key, and race again. Then go back to the menu and finish a time trial: the results should still know your best time from before.
10. **Health** Start a **Race**. Each car has a bar with a number: the more hard hits, the less is left. Drive into walls lightly, at an angle and straight on, and into the computer. Then go on until your car explodes. It should be gone for a second and come back a bit behind that place, with a ring around it. While the ring is there, nothing can hurt it.
    - *Could you see how much health you had left while driving?*
    - *Do hard hits cost too much, too little or the right amount? Did a hit cost something that felt like nothing?*
    - *In a normal race, without trying, how often did you explode? Is that too often?*
    - *Is the explosion easy to understand? Is a second too long, or the place where you come back wrong?*
    - *Does it feel fair on hard, where every car has less health? And with the lightweight car, which has less than the starter? You can only drive that one in **Career**, once you have bought it.*
    - *Did you ever explode on purpose, because it helped you?*

    In **Versus**, drive into the side of the other car and compare how much health each of you has lost. It should cost you about twice as much as them. Does that feel fair? **Time trial** has no health.
11. **Charge and boost** Start a **Race**. On the outside of the big bend, at the top of the road, there is a painted strip with a lightning bolt. Drive over it: "+1" appears, and your charges beside the lap go up. You get one per lap and can keep two. Press **Q** to spend one on a boost, in **Versus** also the comma key for player 2. Then do the same on Switchback in **Career**, where the strip is in the last bend before the finish. **First Laps** and the **Time trial** have no strips.
    - *Without reading this: would you have understood what the strip is for?*
    - *Is the wider line worth it, or would you never take it? Or do you always take it?*
    - *Do you feel the boost? Is it too short, too weak or just right? Where do you use it?*
    - *While driving, can you see how many charges you have? Did you notice the word "empty" when you had none?*
    - *Can you reach Q and the comma key well while you drive? With two players on one keyboard, does every press of them work?*
    - *The computer does not use strips or boosts yet. Do its levels feel easier now than before?*
12. **Your own keys** Go back to the menu and open **Controls**. Press the button of a key, then the new key. Try one that the other player has: the two are swapped. Try R: the game says that it needs it. Are the names those printed on your keyboard? Race with the new keys, quit, open the game again and check that they are still there. Then choose **Reset to defaults**.
13. **Career** Do the [career session](#6-career-session). It takes about 15 minutes on its own.

If you are watching someone else, do not help. Note where they first lose control and what they say.

**Project check** The computer can test the game too. Normally this happens on Linux, so once per playtest is worth it on a Mac. Quit Godot, open Terminal, go to the project folder as in [part 1](#1-get-the-staging-build) and run:

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot game/tools/check.sh
```

It takes one to three minutes, opens no window and does not touch your best times. The last line should be `Check passed`. If it is not, copy everything it printed into the report, but leave out your user name if it appears.

## 4. Write it down

Write while you play or right after. Describe what happened before what should change: "I hit the outside wall in the hairpin three times" helps more than "steering is bad".

Before you quit Godot or press Play again, open the **Debugger** panel at the bottom and look at its **Errors** tab. Copy any red message.

Copy this report into a new file here named after the date and subject, such as `2027-01-15-driving.md`, or send it to whoever asked for the playtest. The repository is public, so leave out names and other personal details.

```markdown
# Playtest: subject, YYYY-MM-DD

- Commit:
- Godot version:
- Computer and keyboard or controller (model, Bluetooth or USB):
- Driver: played before / first time

## What happened

- Countdown (car waited, then drove off at once):
- Laps, clock and results (anything wrong or hard to read?):
- Total times:
- Cheats tried, and whether any gave a lap:
- Pause and restart:
- Menu (going back and forth, anything confusing):
- Hairpin, W held or slowing down (which felt better, which was faster):
- Getting away from walls:
- Best time before quitting, and after opening the game again:
- `best_times.json` is in the folder from step 6: yes / no
- F3 (needed Fn?):
- Against the computer (level, who won, anything unclear at the end):
- Two players (keys that did not work together, losing sight of your car, positions, waiting after the first finish, results and rematch):
- Health (level and car, how often you exploded, the answers to the questions of step 10):
- Charge and boost (the answers to the questions of step 11):
- Your own keys (names wrong, keys that did not work or were not kept):
- [Controller test](#5-controller-test), steps that failed:
- [Career session](#6-career-session), the answers to its questions:
- Project check, last line:
- First loss of control (where, and why):
- Errors in the Debugger:

## How it felt

- Speed: too slow / right / too fast
- Steering: too heavy / right / too twitchy
- Wall hits: too soft / fair / too harsh
- Wanted another race: yes / no
- Best moment:
- Most annoying moment:
- Anything in these instructions that was unclear:

## Next

- One thing to change or check first:
```

If something broke, also open a [bug report](https://github.com/sthefanoc/bora-racing/issues/new?template=bug.md).

## 5. Controller test

**Nobody has done this with a real controller yet.** The game was tested only with synthetic input on Linux. It is made for an Xbox controller first. The test takes about ten minutes.

### Connect it

**Bluetooth** These steps are from [Apple's instructions](https://support.apple.com/en-us/111101), which also list the Xbox controllers that work with a Mac:

1. Press the Xbox button to turn the controller on. Hold the small Connect button for a few seconds.
2. On the Mac, open **System Settings > Bluetooth**, point at the controller in the list and click **Connect**.

**USB** Use a cable that also carries data, not only power. Apple says only that *some* controllers connect this way, so it may not work with yours. If it does not, write that down and use Bluetooth.

### Try it

Turn the controller on, start the game and leave the keyboard alone until step 6, except for F3.

1. **Menu** The start screen should say "W A S D or controller" for player 1. If it does not, or if it says so with nothing connected, write that down with the names of what is plugged in. Push the left stick down and hold it: the yellow frame moves by one button. Try the D-pad too. Right moves to the button beside it. Press A on **Time trial**, the third button in the left column.
2. **Driving** Right trigger accelerates, left trigger brakes and reverses, and the left stick or the D-pad steers. In a **Race**, X boosts once you have a charge, see [step 11](#3-what-to-try).
3. **Full strength** Press F3 on the keyboard. With the trigger fully pressed, `throttle` should read 1.00. With the stick fully to one side, `steer` should read +1.00 or -1.00. Let go of everything: `steer`, `throttle` and `brake` should all be 0. Write down anything else.
4. **Pause** Press the Menu button, the right one of the two small buttons in the middle (three lines). It pauses, and pressing it again resumes. Pause again and press B: that resumes too.
5. **Finish** Hold the stick to one side and down while you cross the finish line for the last time. **Race again** should stay selected until you let go and push again.
6. **Against the keyboard** Choose **Menu**, then **Versus**. You are player 1, and someone else drives with the arrow keys. Player 1's keys should work too.
7. **Disconnect** While driving, turn the controller off by holding the Xbox button for several seconds, or pull the cable. The game should pause and say "Player 1's controller disconnected". Turn it on again: the message disappears, and A resumes. Can you drive?
8. **Other connection** Do steps 1 to 3 again with USB if you used Bluetooth, or the other way around. If the controller stops driving after you switch, go back to the menu, which assigns it again.
9. **Player 2** Go back to the menu, open **Controls** and give the single controller to player 2: it is the button below the keys. In **Versus** it should drive the blue car, and in the other two modes still your car. Quit and open the game again: the choice should still be there. Then give it back to player 1, because step 10 depends on it.
10. **Two controllers**, if you have a second one: the first to connect is player 1, the other player 2.

Write down the controller model, the macOS version, Bluetooth or USB, and which steps failed.

## 6. Career session

About 15 minutes, alone, with the keyboard or a controller. The owner has [answered most questions](2026-12-28-career.md) about the garage, the second track and the final. The ones below are still open. Get the newest version as in [part 1](#1-get-the-staging-build) and start the game. If something is unclear, note it before you look for the answer: that is the most useful thing you can find.

1. **First race** Choose **Career**, then **First Laps**.
2. **Garage** Go to the **Garage** from the results and buy the grip kit, if you do not have it yet.
3. **Quit in between** Write down your credits. Go back to the main menu, choose **Quit** and press Play again.
   - *Are your credits, your purchases and the open events still there?*
4. **The other events** Race Switchback, then Practice Final until you win, or five times.
   - *Does Switchback feel harder than First Laps?*
   - *How many tries did the final take?*
   - *After each race one button is already selected. Is it the one you wanted?*
5. **Lightweight car** Buy it as soon as you have 240 credits, if you do not have it yet. If you are short, race any event again. Drive it on both tracks.
   - *Do you prefer it or the starter?*
   - *Did you get everything too soon, too late or at the right time?*

At the end: *would you play a second cup?*
