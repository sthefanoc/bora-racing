# 0004 · Collisions between cars

Changed by [decision 0005](0005-cost-of-car-hits.md): a hit now costs speed at once. The rest still holds.

Proposed on 2026-12-24 with BR-044 ([#83](https://github.com/sthefanoc/bora-racing/issues/83)). The owner raced another person on 2026-12-28 and found [the experience fine](../playtests/2026-12-28-career.md), without mentioning the bumps.

## Context

The owner wants "a little bump" for now, with both cars racing on. Speed loss by position and direction comes later, in [#92](https://github.com/sthefanoc/bora-racing/issues/92).

Two `CharacterBody2D` cars block each other but do not push, and Godot moves them one after the other. A car's only motion state is its speed along the nose, so it cannot keep sliding sideways after a hit.

## What was tried

A throwaway experiment ran 17 hits with each approach, with the cars in both orders in the scene tree, at 30, 60 and 120 ticks per second. The numbers are for 60, unless noted.

| Approach | Result |
| --- | --- |
| Cars collide in `move_and_slide()`, then each one pushes what it hit | Depends on the order: up to 41 px apart while rubbing and 18 px head-on. Bodies stayed up to 4 px inside each other. Cars also triggered the wall response |
| One step after all cars have moved, which separates them by the shortest way out | Same result in both orders. But cars that met head-on 8 px off center slipped past each other at 339 px/s, and at 30 ticks even exactly head-on |
| The same step, but it finds which sides met first along the way of the tick | Same result in both orders, no overlap, and the right direction at every tick rate |

Speed is exchanged as between two objects of equal weight that do not bounce, along the contact normal, but gradually. An instant exchange would cost a brush as much as a crash and would need to know whether a contact is new.

## Decision

- Use the third approach. `CarContact` finds out who hit whom and where, and a `Bumper` node in every car applies the result after all cars have moved.
- Exchange speed at a rate of 8 per second, so a bit over half of the difference is gone after 0.1 seconds.
- Hitting a car never costs more than hitting a wall at the same angle.
- Move both cars by the same distance, unless a wall is in the way.
- Set `velocity` of a pushed car to how it really moved. Gates then need no special case, and only run one step later.

## Consequences

- One car alone drives exactly as before, tick by tick.
- The game does the geometry itself, about 60 lines, and only for rectangles. Another car shape needs another `CarContact.find()`.
- Whoever drives into someone loses speed. The car that was hit from behind gains some, and the one hit from the side keeps its speed but is shoved aside.
- In autopilot races a car that braked too late and used the one ahead as its brakes gained up to 0.16 seconds in three laps over making the same mistake alone. It was still no faster than a clean drive and never got past, and the car ahead gained up to 0.1 seconds. #92 can make the hit cost more.
- A braking car with another one pushing from behind brakes less well.
