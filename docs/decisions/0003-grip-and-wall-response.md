# 0003 · Grip-limited steering and wall response

Provisional, from the technical assessment on 2026-12-23. The owner's drive before BR-017 settles it.

## Context

A throwaway prototype of the original driving plan ran headless on Linux with Godot 4.8. It showed two problems.

- An autopilot lapped an oval at full throttle with no wall hits, so braking had no purpose.
- Cars hitting a wall at 30° or 60° slid along it at about 359 px/s. Head-on, the car stopped but kept 360 px/s internally, which delayed reversing. Taking the speed left after `move_and_slide()` did not help. Multiplying speed down on every tick of contact brought cars almost to a stop at 30° and 60°.

## Decision

- Limit the turn rate by `lateral_grip / abs(speed)`, so fast cars turn wider.
- While touching a wall, cap speed by impact angle instead of reducing it repeatedly.
- Raise coast drag from 120 to 200 px/s², because 120 took 3 seconds to stop.

Formulas and values are in the [architecture](../architecture.md#driving).

## Consequences

- Grip alone does not make every corner need braking. The prototype oval had corners of 250 px centerline radius, wider than the 185 px turn at full speed, so it can still be driven flat-out.
- The shape of the corner matters too. On a 140 px road, a car can cut across a 90° corner of 100 px centerline radius on an arc of well over 185 px. In a 180° hairpin that size, the widest arc a 14 px wide car can take between straights is about 163 px, so the car must slow down. The test track therefore needs a near-180° hairpin of about 90–110 px radius ([#21](https://github.com/sthefanoc/bora-racing/issues/21)). These are calculations, not driven results.
- The turn radii and wall speeds were measured, but no lap was run with the grip limit and no person has driven it.
- If the owner prefers flat-out driving, raise `lateral_grip` and record the choice here.
- There is no sideways sliding. BR-017 adds it only if the owner misses it.
