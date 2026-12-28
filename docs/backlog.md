# Development checklist

These are playable outcomes, not a work queue. Use the [roadmap](roadmap.md) for task IDs and dependencies. These sections group playable checks independently of milestone numbers. Tick a box after testing it. Record the build and any problems in [the test sheet](testing.md).

## 0 · Driving test

- [x] Open the project from a fresh checkout and run it.
- [ ] Drive the car with W, A, S and D around an oval with a solid center island. Press R to reset it.
- [ ] Hit walls at several angles and drive away each time.
- [x] Brake for the tight corner and compare the lap with taking it flat-out.
- [x] Drive three circuits without getting trapped. Change one value at a time until turns feel predictable.

The ticks rest on the [first playtest](playtests/2026-12-23-driving.md), the [setup notes](setup.md) and the [lap test](testing.md#lap-test). No value had to change. The open boxes wait for a person to confirm R and wall hits at several angles; so far only automated tests cover those.

## 1 · First complete race

- [x] Add three directional checkpoints, a finish line and a visible lap counter.
- [x] Add a countdown, timer, results and restart. Verify a time trial.
- [x] Spawn a second car and test simultaneous controls before adding more art.
- [ ] Have a friend race without coaching. Verify both players can identify the winner and restart.

The ticks rest on the [second playtest](playtests/2026-12-24-time-trial.md) and on automated tests, which play [from launch to a second race](testing.md#automated-check) and try to skip each checkpoint. For the second car they rest on the [third playtest](playtests/2026-12-28-career.md), where two people raced. They also finished a rematch. The last box stays open, because nobody recorded whether they had help and could tell who won.

## 2 · First cup

- [x] Add one computer opponent. Watch ten races for stuck cars.
- [x] Implement local saving, career results and the grip kit. Verify progress survives relaunch.
- [ ] Add the charging strip and boost. Test whether the detour is worth taking.
- [ ] Add the pulse gun, immunity feedback and equal local loadouts.
- [ ] Build three Rio de Janeiro events and verify that winning the final unlocks São Paulo.

The ticks rest on the [simulated races](simulations/2026-12-25-computer-races.md), where no car needed help, and on `test_career_relaunch.gd`, which closes and opens the game after earning and buying.

## 3 · Small release

- [ ] Add São Paulo and Salvador cups using the same event format. Test the starter car on every course.
- [ ] Add alternate car, original art and audio, volume controls and controller assignment.
- [ ] Export a Mac build, disconnect from the network and play through a fresh profile.
- [ ] Check credits and asset licenses before distribution. Plan signing and distribution separately.
