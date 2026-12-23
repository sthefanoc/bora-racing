# Development checklist

Use the [roadmap](roadmap.md) for task IDs and dependencies. These sections group playable checks independently of milestone numbers. Tick a box after testing it. Record the build and any problems in [the test sheet](testing.md).

## 0 · Driving test

- [ ] Complete [setup](setup.md) and run the triangle scene twice.
- [ ] Make the triangle a child of a CharacterBody2D with a collision shape. Save that branch as Car.tscn.
- [ ] Map player 1 inputs and implement [movement](architecture.md). Add R to reset the car during development.
- [ ] Block out an oval with a solid center island and outer walls. Put the start on a straight.
- [ ] Drive three circuits without getting trapped. Change one value at a time until turns feel predictable.

## 1 · First complete race

- [ ] Add three directional checkpoints, a finish line and a visible lap counter.
- [ ] Add a countdown, timer, results and restart. Verify a time trial.
- [ ] Spawn a second car and test simultaneous controls before adding more art.
- [ ] Have a friend race without coaching. Verify both players can identify the winner and restart.

## 2 · First cup

- [ ] Add one computer opponent. Watch ten races for stuck cars.
- [ ] Implement local saving, career results and the grip kit. Verify progress survives relaunch.
- [ ] Add the charging strip and boost. Test whether the detour is worth taking.
- [ ] Add the pulse gun, immunity feedback and equal local loadouts.
- [ ] Build three Rio de Janeiro events and verify that winning the final unlocks São Paulo.

## 3 · Small release

- [ ] Add São Paulo and Salvador cups using the same event format. Test the starter car on every course.
- [ ] Add alternate car, original art and audio, volume controls and controller assignment.
- [ ] Export a Mac build, disconnect from the network and play through a fresh profile.
- [ ] Check credits and asset licenses before distribution. Plan signing and distribution separately.
