# Career economy, 2026-12-27

What the first prizes and prices lead to, from [simulated careers](../testing.md#career-simulations): six kinds of computer-driven players, from a beginner to one as good as the hard computer. They ran on commit `fccf633`, where the computer can pass players who are slow only in bends ([#142](https://github.com/sthefanoc/bora-racing/pull/142)).

This page first says what the numbers show, then what [other levels](#options) would change, and last what could be done. Nothing in the game was changed.

## What the numbers show

- **Every event can be won with the starter and no upgrades.** The final takes a good driver: only the best two players won it, 7 and 16 of 20 times.
- **Nobody runs out of credits or gets locked out.** Finishing opens the next event and pays at least 60.
- **Half of the players never won the cup.** The three weaker ones did not in 25 races, and buying everything did not change that.
- **Everything is bought soon**: after 3 to 5 races, or 2 to 5 minutes of driving. Winning all three events pays exactly the 300 credits that everything costs.
- **The kit is the better first purchase.** It helps in every event. "Practiced" won the cup in 8 of 10 careers with the kit first, and in 4 of 10 with the car first.
- **The lightweight car helps on the Switchback and hurts in the final.** On the Switchback, "Practiced" won 20 races with it instead of 2. In the final, "Very good" won none with it instead of 16. Buying it also selects it.

Prizes are 100 for a win and 60 for second place. The grip kit costs 60 and the lightweight car 240.

## Wins per event

Wins in 20 races, and the average time of a race.

| Event | Player | Starter | With kit | Lightweight | Lightweight with kit |
| --- | --- | --- | --- | --- | --- |
| First Laps, 3 laps, Easy | Beginner | 0, 37.8 s | 0, 35.8 s | 0, 37.5 s | 0, 35.6 s |
|  | Slow | 10, 31.4 s | 20, 29.8 s | 9, 31.2 s | 19, 29.7 s |
|  | Average | 20, 28.0 s | 20, 26.7 s | 20, 27.8 s | 20, 26.7 s |
|  | Practiced | 20, 25.7 s | 20, 25.0 s | 20, 25.8 s | 20, 25.2 s |
|  | Good | 20, 24.6 s | 20, 24.3 s | 20, 24.9 s | 20, 24.6 s |
|  | Very good | 20, 24.4 s | 20, 24.1 s | 20, 24.7 s | 20, 24.4 s |
| Switchback, 3 laps, Normal | Beginner | 0, 65.4 s | 0, 62.4 s | 0, 64.6 s | 0, 61.6 s |
|  | Slow | 0, 54.9 s | 0, 52.7 s | 0, 54.4 s | 0, 52.2 s |
|  | Average | 0, 49.8 s | 0, 48.0 s | 2, 49.3 s | 7, 47.6 s |
|  | Practiced | 2, 46.6 s | 12, 45.1 s | 20, 45.9 s | 20, 44.3 s |
|  | Good | 18, 43.5 s | 20, 42.0 s | 20, 43.4 s | 20, 42.3 s |
|  | Very good | 20, 42.0 s | 20, 41.0 s | 20, 42.4 s | 20, 41.4 s |
| Practice Final, 5 laps, Hard | Beginner | 0, 62.6 s | 0, 59.2 s | 0, 62.1 s | 0, 58.8 s |
|  | Slow | 0, 52.0 s | 0, 49.2 s | 0, 51.6 s | 0, 48.9 s |
|  | Average | 0, 46.0 s | 0, 44.0 s | 0, 46.0 s | 0, 44.1 s |
|  | Practiced | 0, 42.3 s | 1, 41.1 s | 0, 42.6 s | 1, 41.6 s |
|  | Good | 7, 40.6 s | 15, 40.0 s | 1, 41.2 s | 3, 40.7 s |
|  | Very good | 16, 40.1 s | 20, 39.5 s | 0, 40.9 s | 12, 40.3 s |

"Practiced" depends most on how the players are made. In a review before #142, similar players who take every lap the same won 5 of 10 finals with the starter. These here won 2 of 20 at that time.

## Until each purchase

Averages of 10 careers per row: how many races it took, and how many minutes of driving. A career ends when the cup is won and everything is bought, or after 25 races. "8 of 10" means that two careers never got there. Whoever buys the car first saves for it and buys the kit afterwards.

| Player | Buys first | Grip kit | Lightweight car | Cup won |
| --- | --- | --- | --- | --- |
| Beginner | Grip kit | 1.0, 0.7 min | 5.0, 5.1 min | never |
| Beginner | Car | 5.0, 3.9 min | 4.0, 2.7 min | never |
| Slow | Grip kit | 1.0, 0.6 min | 5.0, 4.3 min | never |
| Slow | Car | 5.0, 4.2 min | 4.0, 3.3 min | never |
| Average | Grip kit | 1.0, 0.5 min | 5.0, 3.9 min | never |
| Average | Car | 5.0, 4.0 min | 4.0, 3.2 min | never |
| Practiced | Grip kit | 1.0, 0.5 min | 3.9, 2.7 min | 5.9, 4.2 min (8 of 10) |
| Practiced | Car | 4.6, 3.4 min | 3.8, 2.8 min | 15.2, 11.3 min (4 of 10) |
| Good | Grip kit | 1.0, 0.5 min | 3.0, 1.9 min | 3.0, 1.9 min |
| Good | Car | 3.5, 2.3 min | 3.0, 2.0 min | 6.5, 4.5 min |
| Very good | Grip kit | 1.0, 0.5 min | 3.0, 1.9 min | 3.0, 1.9 min |
| Very good | Car | 3.1, 2.0 min | 3.0, 1.9 min | 3.3, 2.1 min |

Minutes are without menus, so real careers take longer.

## Options

Measured, but not in the game:

1. **Normal at 0.75**: the normal level takes bends at a `cornering` of 0.75 instead of 0.80. This also changes the race mode.
2. **Shorter final at normal**: three laps against normal, instead of five against hard.
3. **Both**.

Wins are out of 20 races, cups out of 10 careers that buy the kit first.

**Wins on the Switchback, starter**

| Option | Beginner | Slow | Average | Practiced | Good | Very good |
| --- | --- | --- | --- | --- | --- | --- |
| As it is | 0 | 0 | 0 | 2 | 18 | 20 |
| 1. Normal at 0.75 | 0 | 0 | 0 | 13 | 20 | 20 |
| 2. Shorter final at normal | 0 | 0 | 0 | 2 | 18 | 20 |
| 3. Both | 0 | 0 | 0 | 13 | 20 | 20 |

**Wins in the final, starter**

| Option | Beginner | Slow | Average | Practiced | Good | Very good |
| --- | --- | --- | --- | --- | --- | --- |
| As it is | 0 | 0 | 0 | 0 | 7 | 16 |
| 1. Normal at 0.75 | 0 | 0 | 0 | 0 | 7 | 16 |
| 2. Shorter final at normal | 0 | 0 | 0 | 18 | 20 | 20 |
| 3. Both | 0 | 0 | 2 | 20 | 20 | 20 |

**Wins in the final, starter with kit**

| Option | Beginner | Slow | Average | Practiced | Good | Very good |
| --- | --- | --- | --- | --- | --- | --- |
| As it is | 0 | 0 | 0 | 1 | 15 | 20 |
| 1. Normal at 0.75 | 0 | 0 | 0 | 1 | 15 | 20 |
| 2. Shorter final at normal | 0 | 0 | 6 | 20 | 20 | 20 |
| 3. Both | 0 | 0 | 15 | 20 | 20 | 20 |

**Cups won, and after how many races on average**

| Option | Beginner | Slow | Average | Practiced | Good | Very good |
| --- | --- | --- | --- | --- | --- | --- |
| As it is | 0 | 0 | 0 | 8, 5.9 races | 10, 3.0 races | 10, 3.0 races |
| 1. Normal at 0.75 | 0 | 0 | 0 | 8, 5.9 races | 10, 3.0 races | 10, 3.0 races |
| 2. Shorter final at normal | 0 | 0 | 9, 9.2 races | 10, 3.8 races | 10, 3.0 races | 10, 3.0 races |
| 3. Both | 0 | 1, 21.0 races | 10, 5.3 races | 10, 3.0 races | 10, 3.0 races | 10, 3.0 races |

**A faster lightweight car** was measured too, in the [review of #142](https://github.com/sthefanoc/bora-racing/pull/142#issuecomment-8118163101): with a top speed of 355 px/s instead of 350, it would be simply better than the starter for nearly everyone, and `test_garage_cars.gd` fails. The review advises against it.

## Suggestions

These are opinions. After [playing the career](../playtests/2026-12-28-career.md) on 2026-12-28, the owner found that the levels feel right and that the final is hard but manageable, so no change to the levels is planned. They did not comment on the prices, which keep their approved starting values.

1. **Levels**: option 3, if more players should win the cup. "Average" then wins it after about 5 races, and the kit makes the difference: 15 finals instead of 2. The price is that the final is no longer hard for the best three. "Beginner" and "Slow" need more practice, or an easier level, in every option.
2. **Prices**: keep them for now. More events and the pulse gun for 100 will give players more to save for. If the car should be a goal for longer before that, raise its price, not that of the kit, which is a good reward after the first race.
3. **Lightweight car**: leave its values. It already has its place on twisty tracks. Tell players that they can choose their car before each event.

## What ran

On Linux with Godot 4.8. The options ran only the events that they change.

```sh
game/tools/simulate.sh career --races=20 --careers=10
game/tools/simulate.sh career --races=20 --careers=10 --event=practice_2 --cornering=normal:0.75
game/tools/simulate.sh career --races=20 --careers=10 --event=practice_3 --change=practice_3:normal:3
game/tools/simulate.sh career --races=20 --careers=10 --event=practice_3 --cornering=normal:0.75 --change=practice_3:normal:3
```

## What it does not show

- How real players do. Simulated players drive the same all the time, do not learn and never take a break. Like the real player they start on the racing line, with the computer beside it, so they are often in front from the start.
- Whether the purchases feel worth it. In the [playtest](../playtests/2026-12-28-career.md) the owner felt the kit "a bit", and did not remember whether the car was worth its price.
