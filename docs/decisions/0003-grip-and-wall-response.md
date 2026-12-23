# 0003 · Grip-limited steering and wall response

Accepted. Proposed by the technical assessment and approved by the owner's handling drive, both on 2026-12-23. Built in [#42](https://github.com/sthefanoc/bora-racing/pull/42) and [#47](https://github.com/sthefanoc/bora-racing/pull/47).

## Context

A throwaway prototype of the original driving plan ran headless on Linux with Godot 4.8. It showed two problems.

- An autopilot lapped an oval at full throttle with no wall hits, so braking had no purpose.
- Cars hitting a wall at 30° or 60° slid along it at about 359 px/s. Head-on, the car stopped but kept 360 px/s internally, which delayed reversing. Taking the speed left after `move_and_slide()` did not help. Multiplying speed down on every tick of contact brought cars almost to a stop at 30° and 60°.

## Decision

- Limit the turn rate by `lateral_grip / abs(speed)`, so fast cars turn wider.
- While touching a wall, cap speed by impact angle instead of reducing it repeatedly.
- Base the cap on the gentler of the last two ticks of contact. Roughly once in 20,000 to 30,000 contact ticks, Godot reports a wall normal more than 40° off. Used directly, it turns a gentle scrape into a sudden cut in speed. In long runs these errors never came twice in a row, while a real change of angle lasts longer than one tick. The cost is that the cap starts one tick after the first touch.
- Raise coast drag from 120 to 200 px/s², because 120 took 3 seconds to stop.

Formulas and values are in the [architecture](../architecture.md#driving).

## Consequences

- Grip alone does not make every corner need braking. The prototype oval had corners of 250 px centerline radius, wider than the 185 px turn at full speed, so it can still be driven flat-out.
- The shape of the corner matters too. On a 140 px road, a car can cut across a 90° corner of 100 px centerline radius on an arc of well over 185 px. In a 180° hairpin that size, the widest arc a 14 px wide car can take between straights is about 163 px, so the car must slow down. The test track therefore needs a near-180° hairpin of about 90–110 px radius ([#21](https://github.com/sthefanoc/bora-racing/issues/21)). These are calculations; the lap times below are measured.
- The game's tests now confirm the turn radii and wall speeds. In autopilot laps of the test track, braking for the hairpin beat driving flat-out by about 0.15 to 0.33 seconds per lap, depending on the line ([#47](https://github.com/sthefanoc/bora-racing/pull/47), description and review comment). Before the wall cap they tied, because scraping the wall cost nothing.
- There is no sideways sliding. The owner did not ask for it, so BR-017 did not add it.

## Owner's drives

Both were on 2026-12-23, on macOS. They are recorded in [#18](https://github.com/sthefanoc/bora-racing/issues/18).

The first was before the wall cap. First impressions were good, and controls and collisions worked as expected.

The second was with the wall cap:

| Question | Answer |
| --- | --- |
| Did braking for the hairpin feel better than scraping through it? | Yes |
| Is the car too fast, too slow or about right? | "Just right" |
| Is the steering too twitchy, too heavy or about right? | "Looks right" |
| Did hitting a wall feel fair, and was it easy to recover? | "Could be a little worse, but it's fine for now" |
| Did you want another lap? | Yes |

Every value in `starter_stats.tres` therefore stays as it was. Whether wall hits should cost more is a separate question, tracked in [#50](https://github.com/sthefanoc/bora-racing/issues/50).
