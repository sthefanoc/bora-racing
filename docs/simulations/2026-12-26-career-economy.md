# Career economy, 2026-12-26

What the first prizes and prices lead to, from [simulated careers](../testing.md#career-simulations): six kinds of computer-driven players, from a beginner to one as good as the hard computer.

**These numbers are provisional.** They are from before the computer learned to pass slower cars ([#141](https://github.com/sthefanoc/bora-racing/issues/141)), on commit `d5ae7fd`, and will be replaced.

This page first says what the numbers show, and then what could be [changed](#options-for-the-levels). Nothing was changed.

## What the numbers show

- **Every event can be won with the starter and no upgrades**, but the final only by a good driver.
- **Nobody runs out of credits or gets locked out.** Finishing opens the next event and pays at least 60.
- **Half of the players never won the cup.** The three weaker ones did not in 25 races, and buying everything did not change that.
- **Everything is bought soon**: after 3 to 5 races, or 2 to 5 minutes of driving. Winning all three events pays exactly the 300 credits that everything costs.
- **The lightweight car costs the good players the final.** The best two won 32 of 40 finals with the starter and none with the lightweight car, both without the kit.
- **"Good" won more finals than "Very good", because of #141.** "Very good" is the faster one: alone on the road it needs 40.1 seconds, "Good" 40.5. But the computer could not pass players who are slow only in bends, so it stayed behind "Good". With the fix, "Very good" won 34 of 40 finals and "Good" 15.

Prizes are 100 for a win and 60 for second place. The grip kit costs 60 and the lightweight car 240.

## Wins per event

Wins in 20 races, and the average time of a race.

| Event | Player | Starter | With kit | Lightweight | Lightweight with kit |
| --- | --- | --- | --- | --- | --- |
| First Laps, 3 laps, Easy | Beginner | 0, 37.8 s | 0, 35.8 s | 0, 37.5 s | 0, 35.5 s |
|  | Slow | 11, 31.3 s | 19, 29.8 s | 11, 31.2 s | 19, 29.6 s |
|  | Average | 20, 27.9 s | 20, 26.7 s | 20, 27.8 s | 20, 26.7 s |
|  | Practiced | 20, 25.7 s | 20, 25.0 s | 20, 25.8 s | 20, 25.2 s |
|  | Good | 20, 24.6 s | 20, 24.3 s | 20, 24.9 s | 20, 24.6 s |
|  | Very good | 20, 24.3 s | 20, 24.0 s | 20, 24.7 s | 20, 24.4 s |
| Switchback, 3 laps, Normal | Beginner | 0, 65.3 s | 0, 62.4 s | 0, 64.6 s | 0, 61.6 s |
|  | Slow | 0, 54.8 s | 0, 52.5 s | 0, 54.3 s | 0, 52.1 s |
|  | Average | 0, 49.5 s | 1, 47.7 s | 0, 49.1 s | 0, 47.5 s |
|  | Practiced | 14, 45.9 s | 18, 44.4 s | 16, 45.8 s | 20, 44.3 s |
|  | Good | 20, 43.2 s | 20, 42.0 s | 20, 43.4 s | 20, 42.3 s |
|  | Very good | 20, 42.0 s | 20, 41.0 s | 20, 42.4 s | 20, 41.4 s |
| Practice Final, 5 laps, Hard | Beginner | 0, 62.6 s | 0, 59.2 s | 0, 62.0 s | 0, 58.7 s |
|  | Slow | 0, 51.8 s | 0, 49.2 s | 0, 51.5 s | 0, 48.9 s |
|  | Average | 0, 46.0 s | 0, 43.9 s | 0, 46.0 s | 0, 44.1 s |
|  | Practiced | 2, 42.2 s | 8, 40.9 s | 0, 42.4 s | 0, 41.4 s |
|  | Good | 19, 40.3 s | 20, 39.8 s | 0, 41.0 s | 0, 40.6 s |
|  | Very good | 13, 39.9 s | 20, 39.5 s | 0, 40.7 s | 9, 40.1 s |

## Until each purchase

Averages of 10 careers per row: how many races it took, and how many minutes of driving. A career ends when the cup is won and everything is bought, or after 25 races. "9 of 10" means that one career never got there. Whoever buys the car first saves for it and buys the kit afterwards.

| Player | Buys first | Grip kit | Lightweight car | Cup won |
| --- | --- | --- | --- | --- |
| Beginner | Grip kit | 1.0, 0.7 min | 5.0, 5.1 min | never |
| Beginner | Car | 5.0, 3.9 min | 4.0, 2.7 min | never |
| Slow | Grip kit | 1.0, 0.6 min | 5.0, 4.3 min | never |
| Slow | Car | 5.0, 4.0 min | 4.0, 3.1 min | never |
| Average | Grip kit | 1.0, 0.5 min | 4.8, 3.7 min | never |
| Average | Car | 5.0, 4.0 min | 4.0, 3.2 min | never |
| Practiced | Grip kit | 1.0, 0.5 min | 3.4, 2.3 min | 3.3, 2.3 min (9 of 10) |
| Practiced | Car | 3.9, 2.8 min | 3.1, 2.2 min | 7.0, 5.0 min (3 of 10) |
| Good | Grip kit | 1.0, 0.5 min | 3.0, 1.9 min | 3.0, 1.9 min |
| Good | Car | 3.0, 2.0 min | 3.0, 2.0 min | 3.0, 2.0 min |
| Very good | Grip kit | 1.0, 0.5 min | 3.0, 1.9 min | 3.0, 1.9 min |
| Very good | Car | 3.0, 1.9 min | 3.0, 1.9 min | 3.0, 1.9 min |

Minutes are without menus, so real careers take longer.

## Options for the levels

Measured, but not in the game. Wins in 5 races with the starter and no upgrades, and the cups won in 2 careers that buy the kit first:

**Wins on the Switchback**

| Option | Beginner | Slow | Average | Practiced | Good | Very good |
| --- | --- | --- | --- | --- | --- | --- |
| As it is | 0 | 0 | 0 | 3 | 5 | 5 |
| 1. Normal at `cornering` 0.75 | 0 | 0 | 0 | 5 | 5 | 5 |
| 2. Final: 3 laps, normal | 0 | 0 | 0 | 3 | 5 | 5 |
| 3. Both | 0 | 0 | 0 | 5 | 5 | 5 |

**Wins in the final**

| Option | Beginner | Slow | Average | Practiced | Good | Very good |
| --- | --- | --- | --- | --- | --- | --- |
| As it is | 0 | 0 | 0 | 1 | 5 | 2 |
| 1. Normal at `cornering` 0.75 | 0 | 0 | 0 | 1 | 5 | 2 |
| 2. Final: 3 laps, normal | 0 | 0 | 0 | 3 | 5 | 5 |
| 3. Both | 0 | 0 | 1 | 5 | 5 | 5 |

**Cups won**

| Option | Beginner | Slow | Average | Practiced | Good | Very good |
| --- | --- | --- | --- | --- | --- | --- |
| As it is | 0 | 0 | 0 | 2, after 3.5 races | 2, after 3.0 races | 2, after 3.0 races |
| 1. Normal at `cornering` 0.75 | 0 | 0 | 0 | 2, after 3.5 races | 2, after 3.0 races | 2, after 3.0 races |
| 2. Final: 3 laps, normal | 0 | 0 | 2, after 9.5 races | 2, after 3.0 races | 2, after 3.0 races | 2, after 3.0 races |
| 3. Both | 0 | 0 | 2, after 5.0 races | 2, after 3.0 races | 2, after 3.0 races | 2, after 3.0 races |

In options 2 and 3 the final is a race of three laps against the normal level instead of five against hard. Option 1 changes normal in the race mode too.

## Suggestions

These are opinions. The owner decides, best after the [career session](../playtests/README.md#6-career-session).

1. **Levels**: option 3, if more players should win the cup. The average player then sometimes wins the final and needs the kit for it, which gives buying a purpose. The best players win everything as before. No option helps the two weakest: they lose the final in any case, and for the beginner even easy is too fast. Try normal in the playtest first.
2. **Prices**: keep them for now. More events and the pulse gun for 100 will give players more to save for. If the car should be a goal for longer before that, raise its price, not that of the kit, which is a good reward after the first race.
3. **Lightweight car**: give it more use, with a twistier final or a little more top speed. It is only faster for players who are slow in bends, and by less than the kit. Buying it also selects it, so players should notice that they can go back to the starter.

## What ran

`game/tools/simulate.sh career --races=20 --careers=10`, on Linux with Godot 4.8. The options ran as `--cornering=normal:0.75` and `--change=practice_3:normal:3`.

## What it does not show

- How real players do. Simulated players drive the same all the time, do not learn, never take a break and hardly ever hit a wall. Like the real player they start on the racing line, with the computer beside it, so they are often in front from the start.
- Whether the purchases feel worth it. That needs the playtest.
