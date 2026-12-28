# 0006 · Car health

Proposed on 2026-12-28 with [#145](https://github.com/sthefanoc/bora-racing/issues/145). The owner approved the rules and the health of the cars and levels on that day as starting values. What a hit costs was chosen with simulations. All of it still needs a drive by the owner.

## Context

The owner wants cars to suffer a little from hitting walls and other cars, to explode when their health is gone, and to come back close by after a second. Health should be bigger on easy, smaller on hard and different for each car. Exploding must never help, and ramming must not become the best tactic. A [pulse gun](https://github.com/sthefanoc/bora-racing/issues/154) will cost health too.

## Decision

- Only the part of a hit above 60 px/s costs health: 0.15 for each px/s toward the wall or the other car. A car hit in the side pays half of what the other one pays.
- One contact costs once. If it gets clearly harder later, the car pays the difference to what it has paid.
- At zero the car is gone for one second. It comes back 30 px behind that place, standing still, with full health and 1.5 seconds without damage.
- `CarHealth` has one method that takes health and one that protects, for hits, the pulse gun and anything later.

The [architecture](../architecture.md#car-health) has the details.

## Why these rules

**Explosions per race** Six races of three laps against one computer car, for each combination of simulated driver, layout, level and car. The first number is the starter, the second the lightweight car:

| Driver | Layout | Easy | Normal | Hard |
| --- | --- | --- | --- | --- |
| Careful, practiced or hasty | both | 0 / 0 | 0 / 0 | 0 / 0 |
| Sloppy: hits a wall about 7 times on the oval, 21 on the Switchback | oval | 0 / 0.3 | 0 / 0.2 | 0.5 / 0.7 |
| | Switchback | 1.5 / 1.7 | 1.7 / 2.3 | 2.7 / 3.7 |
| Never brakes | oval | 0 / 0 | 0 / 0.3 | 0.7 / 1.0 |
| | Switchback | 1.0 / 1.5 | 1.8 / 2.5 | 2.8 / 3.2 |
| Wild: hits a wall about 15 times on the oval, 32 on the Switchback | oval | 1.0 / 1.7 | 2.0 / 2.7 | 2.8 / 3.7 |
| | Switchback | 2.8 / 4.7 | 4.8 / 6.2 | 6.8 / 8.3 |

The computer never exploded in these races, nor in 270 races of two, four and six computer cars. Every race finished.

**Free up to 60 px/s** That covers scraping along a wall up to 9° at full speed, and leaning on another car.

**The difference, but only for a sudden change** Turning into a car hard after a gentle touch is a hit. Steering into a wall while scraping along it is not, although it also gets harder slowly. The limit between them is 300 px/s more per second. At a wall even full steering stays below it. That is no way to crash for free, because the wall takes most of the speed, and the hardest push measured was 133 px/s.

**Not tied to the lost speed** Health uses the speed at which a car drives into something, not what it loses. So `DRIVE_IN_LOSS` from [decision 0005](0005-cost-of-car-hits.md) can change without changing health.

**A protected car costs nobody health** Otherwise it could ram others for free, or be a trap for them.

**Explosions hardly ever pay** Out of 246 crashes, the car that drove on damaged was ahead of the one that exploded after five seconds in all of them, by at least 60 px and usually by 120 to 550 px. The review found the exception: of 48 cars that faced backward, with a player who only steers forward, 14 were ahead after ten seconds because they had exploded, by up to 118 px. A car that reverses never was. It is no tactic, because the car first has to lose the rest of its health in a hard hit.

## Consequences

- One car alone and the time trial are the same as before, tick by tick.
- The levels keep their difficulty for drivers who rarely crash. In the [career simulations](../testing.md#career-simulations) every number of wins and every time is the same as without health, because those players do not hit hard enough.
- Never braking no longer beats the computer on the Switchback. On normal it won 6 of 6 races without health and 0 of 6 with it.
- A driver who often crashes gets slower: sloppy ones by 2 to 6 seconds per race on the Switchback, wild ones by 4 to 12. On the oval it is up to 4.5 seconds.
- The lightweight car is as fast as before for drivers who do not explode. Sloppy and wild ones explode more often in it. It keeps the approved 70.
- Ramming does not explode a computer car: in 576 races with eight kinds of rammers it never did, and the rammers won about as often as without health.
