# Computer races, 2026-12-25

The exit check of M4 and the first report of the [race simulations](../testing.md#race-simulations): races between computer cars only, with nobody helping. They ran on Linux with Godot 4.8, on commit `0fa7da2`.

**Every car finished every race. None had to be put back on the road, or even to reverse.** So there is no stuck car to explain.

## What ran

With `GODOT` set as in the instructions:

```sh
game/tools/simulate.sh --races=30 --cars=2
game/tools/simulate.sh --races=30 --cars=4
game/tools/simulate.sh --races=30 --cars=6
```

Thirty races per layout, so with two cars each pair of levels meets ten times. Each race has three laps, and the seeds are 1 to 30. The game has two layouts so far: the test oval, and the switchback layout that only tests use. Both have two start places. With more cars, the others start in rows behind.

A second run of all three commands gave the same results.

## Two cars, as in the real race

| Layout | Level | Cars that finished | Best lap | Average lap | Slowest lap | Wall hits | Reversed | Put back |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Test oval | Easy | 20 of 20 | 9.86 s | 10.10 s | 10.32 s | 0 | 0 | 0 |
| Test oval | Normal | 20 of 20 | 7.99 s | 8.31 s | 8.47 s | 0 | 0 | 0 |
| Test oval | Hard | 20 of 20 | 7.82 s | 7.84 s | 7.99 s | 0 | 0 | 0 |
| Switchback | Easy | 20 of 20 | 17.47 s | 17.83 s | 18.18 s | 0 | 0 | 0 |
| Switchback | Normal | 20 of 20 | 14.89 s | 15.08 s | 15.29 s | 0 | 0 | 0 |
| Switchback | Hard | 20 of 20 | 13.62 s | 13.66 s | 13.74 s | 0 | 0 | 0 |

The lap times leave out the first lap of each race, which begins from a standstill.

## Two, four and six cars

| Cars | Layout | Races finished by all cars | Races that needed help | Wall hits | Hits between cars | Hits between cars per race |
| --- | --- | --- | --- | --- | --- | --- |
| 2 | Test oval | 30 of 30 | 0 | 0 | 2 | 0.1 |
| 2 | Switchback | 30 of 30 | 0 | 0 | 0 | 0.0 |
| 4 | Test oval | 30 of 30 | 0 | 0 | 22 | 0.7 |
| 4 | Switchback | 30 of 30 | 0 | 0 | 148 | 4.9 |
| 6 | Test oval | 30 of 30 | 0 | 1 | 65 | 2.2 |
| 6 | Switchback | 30 of 30 | 0 | 6 | 266 | 8.9 |

**Left out: hits after the finish.** A car that has finished rolls to a stop without steering, while the others still race. In all runs together that led to 23 wall hits and 117 hits between cars.

## What it does not show

- How it feels to race against these cars. No person took part, and a person drives less predictably. That needs the owner's playtest.
- Whether a car gets away when it is stuck, because none was. `test_computer_recovery.gd` checks that.
- Other tracks. A new track joins the simulations by itself, and needs a run of its own.
