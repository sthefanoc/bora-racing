# Computer races, 2026-12-25

The exit check of M4 and the first report of the [race simulations](../testing.md#race-simulations): races between computer cars only, with nobody helping. They ran on Linux with Godot 4.8, on commit `027aa16`.

**Every car finished every one of the 540 races. None had to be put back on the road, or even to reverse.** So there is no stuck car to explain.

## What ran

With `GODOT` set as in the instructions:

```sh
game/tools/simulate.sh --races=90 --cars=2
game/tools/simulate.sh --races=45 --cars=4
game/tools/simulate.sh --races=45 --cars=6
game/tools/simulate.sh --races=30 --cars=2 --levels=easy
game/tools/simulate.sh --races=30 --cars=2 --levels=normal
game/tools/simulate.sh --races=30 --cars=2 --levels=hard
```

The number of races is per layout. In the 90 races with two cars, each pair of levels meets ten times in each order on the grid, and equal levels meet ten times too. Each race has three laps, and the seeds begin at 1. The game has two layouts so far: the test oval, and the switchback layout that only tests use. Both have two start places. With more cars, the others start in rows behind.

A second run of all commands gave the same results.

## Two cars, as in the real race

| Layout | Level | Cars that finished | Best lap | Average lap | Slowest lap | Wall hits |
| --- | --- | --- | --- | --- | --- | --- |
| Test oval | Easy | 60 of 60 | 9.78 s | 10.10 s | 10.42 s | 0 |
| Test oval | Normal | 60 of 60 | 8.00 s | 8.33 s | 8.47 s | 0 |
| Test oval | Hard | 60 of 60 | 7.65 s | 7.84 s | 8.04 s | 0 |
| Switchback | Easy | 60 of 60 | 17.47 s | 17.84 s | 18.30 s | 0 |
| Switchback | Normal | 60 of 60 | 14.90 s | 15.11 s | 15.29 s | 0 |
| Switchback | Hard | 60 of 60 | 13.61 s | 13.67 s | 13.74 s | 0 |

The lap times leave out the first lap of each race, which begins from a standstill.

## Contact

| Cars | Levels | Layout | Races | Wall hits | Hits between cars | Hits between cars per race |
| --- | --- | --- | --- | --- | --- | --- |
| 2 | all | Test oval | 90 | 0 | 21 | 0.2 |
| 2 | all | Switchback | 90 | 0 | 36 | 0.4 |
| 4 | all | Test oval | 45 | 0 | 36 | 0.8 |
| 4 | all | Switchback | 45 | 1 | 229 | 5.1 |
| 6 | all | Test oval | 45 | 0 | 91 | 2.0 |
| 6 | all | Switchback | 45 | 2 | 491 | 10.9 |
| 2 | both easy | Test oval | 30 | 0 | 0 | 0.0 |
| 2 | both easy | Switchback | 30 | 0 | 1 | 0.0 |
| 2 | both normal | Test oval | 30 | 0 | 16 | 0.5 |
| 2 | both normal | Switchback | 30 | 0 | 55 | 1.8 |
| 2 | both hard | Test oval | 30 | 0 | 32 | 1.1 |
| 2 | both hard | Switchback | 30 | 0 | 11 | 0.4 |

**Equally fast cars stay together for longer, so they can touch more often.** Two normal cars do so mostly on the switchback, about twice per race, and two hard ones on the oval, about once. Two easy cars hardly ever touch. With more cars there is more contact, most of all on the switchback. None of it kept a car from finishing.

**Left out: hits after the finish.** A car that has finished rolls to a stop without steering, while the others still race. In all runs together that led to 21 wall hits and 202 hits between cars.

## What it does not show

- How it feels to race against these cars. No person took part, and a person drives less predictably. The owner's [playtest](../playtests/2026-12-28-career.md) came later.
- Whether a car gets away when it is stuck, because none was. `test_computer_recovery.gd` checks that.
- Other tracks. A new track joins the simulations by itself, and needs a run of its own.
