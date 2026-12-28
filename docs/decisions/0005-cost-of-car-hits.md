# 0005 · What a hit between cars costs

Proposed on 2026-12-28 with [#92](https://github.com/sthefanoc/bora-racing/issues/92). The owner approved the direction on that day. The numbers are starting points and still need a drive with two people.

## Context

Since [decision 0004](0004-collisions-between-cars.md) cars shared their speed while they touched. The car ahead even got faster from a hit. The owner wants a hit to cost speed: almost nothing for a car hit from behind, clearly more for the one that hits it, and more for a car hit in the side.

That sharing had a side effect too. A driver who braked too late and ran into the car ahead used it as a brake, and was faster than with the same mistake on an empty road.

## Decision

- The first tick of a contact takes speed away, once. After that, cars in contact only share speed, as before.
- **Whoever drives into another car** loses three times the speed at which it does, but not more than a wall at the same angle would take.
- **A car hit in the side** also loses half of what the other one lost, and less the more the hit comes from the front or the rear.
- `CarContact` says who hit whom, where and how hard, and both cars emit it as `car_hit`. Together with `wall_hit` that is what [car health](https://github.com/sthefanoc/bora-racing/issues/145) can build on.

The [architecture](../architecture.md#collisions-between-cars) has the resulting speeds.

## Why these numbers

**Three times** A smaller cost makes the side effect worse, because losing a little speed before a bend is just what the late driver needs. An autopilot followed another car for three laps on the oval and braked for the hairpin 0 to 70 px later than is best for it, or a little early, in 62 combinations of distance and braking point. This is what the car ahead gained it, compared with the same mistake without contact:

| Cost for the car that hits | On average | At most | Gained more than 0.03 s |
| --- | --- | --- | --- |
| Before, speed shared only | 0.05 s gained | 0.21 s | 31 of 61 |
| 1 time the speed | 0.06 s gained | 0.38 s | 29 of 62 |
| 2 times | 0.03 s lost | 0.41 s | 18 of 62 |
| **3 times** | **0.16 s lost** | **0.13 s** | **2 of 62** |
| 4 times | 0.16 s lost | 0.15 s | 3 of 62 |

The car ahead gained up to 0.12 seconds before, and less than 0.01 now.

**Not more than a wall** This keeps rubbing side by side cheap, and head-on hits survivable: the car keeps enough speed to steer away. It also means that harsher walls ([#50](https://github.com/sthefanoc/bora-racing/issues/50)) would make hard hits between cars harsher as well, and that a car with a higher `wall_speed_loss`, such as the lightweight one, pays more.

**Half in the side** Because it is a share of what the attacker lost, ramming always costs at least twice as much as being rammed, unless both drive into each other.

## Consequences

- One car alone still drives exactly as before, tick by tick.
- Races between computer cars stay the same, in 270 races with two, four and six cars: average lap times within 0.02 seconds, about as many hits, and nobody put back.
- The Practice Final becomes a little easier for good drivers. In 60 [simulated races](../testing.md#career-simulations) per player and car, with the seeds 1001 to 1060, "Good" won 34 with the starter instead of 23, and the three better players with all cars together 292 of 720 instead of 249. With the seeds 1 to 60 it was 32 instead of 23, and 288 instead of 240. The levels were not changed to make up for it. First Laps and the Switchback hardly change.
- Even 60 px/s of difference bring the hitting car down by 180. That may feel hard, and is the first thing to judge in a drive. `DRIVE_IN_LOSS` in `car/car_bumper.gd` changes it.
- Drivers who brake extremely late, 80 to 120 px too late, still gain 0.05 seconds on average from a car ahead and up to 0.32, because hitting the wall costs them even more. They stay behind that car and far behind a clean drive.
- On the Switchback a driver who never brakes gains more: 0.57 seconds on average over three laps behind a car on hard, and up to 1.83. Before it was 0.19 and up to 0.50. That driver still finished at least 0.4 seconds behind the car ahead. [Car health](0006-car-health.md) takes the point out of driving like that, because each hit into the wall costs health and an explosion costs 1.5 to 2 seconds.
- A car that brakes with another one pushing from behind now slows down almost as well as alone: from 262 to 30 px/s in half a second instead of 174, and to 22 alone.
- Cars that meet corner to corner at a right angle still stay together until one steers away.
- A contact that begins gently and becomes hard later costs only the gentle hit's speed, and `car_hit` is not emitted again. Health does count the harder part.
