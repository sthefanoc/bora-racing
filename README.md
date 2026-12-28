# Bora Racing

[Development roadmap](docs/roadmap.md) · [Contributor rules](AGENTS.md) · [Orchestrator guide](.agents/orchestrator.md)

Bora Racing is an offline, top-down arcade game where miniature cars race through Brazilian cities. Each city is a world with its own championship, scenery and driving challenges. Race a friend locally or earn credits in career mode to upgrade your car and buy weapons.

The proposed first tour starts on the Rio de Janeiro waterfront, winds through São Paulo and finishes in Salvador.

**Play it** — You can race around a test oval for three laps, against the computer, against the clock or against a friend on the same keyboard. There is nothing to download yet: you run the project from Godot 4.8. The [playtest instructions](docs/playtests/README.md) take you through it on a Mac, without knowing Godot.

The game opens with a choice: press Enter for the career, where finishing a race earns credits and opens the next event. The arrow keys lead to a single race against the computer, the button beside it that changes how good the computer is, the time trial and versus. W accelerates, S brakes and reverses, A and D steer. In versus, player 2 does the same with the arrow keys. Controllers should work too, but no real one has been tested yet: the first is player 1, the second player 2. Choose **Controls** in the menu to change the driving keys, or to give a single controller to player 2. R returns to the start and Escape pauses. After the race, press Enter to race again, or choose Menu to go back. The game remembers your best time in the time trial. See [current progress](docs/progress.md) for what comes next.

**Your best times** — On a Mac they are in `~/Library/Application Support/Godot/app_userdata/Bora Racing/`. In Finder, choose **Go > Go to Folder** and paste that path. To start over, close the game and delete every file whose name starts with `best_times`. The one with `backup` in its name counts too: the game uses it when `best_times.json` is missing.

**First question to answer** — After missing a corner, can a new player see what happened, recover quickly and want another lap?

To contribute, take the next task from [current progress](docs/progress.md); the [roadmap](docs/roadmap.md) gives the order. The [playable checklist](docs/backlog.md) shows what each stage should let someone do. [Setup](docs/setup.md) covers installing Godot, running the game and running the project check. If something misbehaves, see the [debugging guide](docs/debugging.md). Use the [game design](docs/design.md) for rules, the [technical plan](docs/architecture.md) for implementation, the [conventions](docs/conventions.md) for file locations and code style, and the [test sheet](docs/testing.md) after each change.

## What to build

| Stage | What someone can play |
| --- | --- |
| Driving test | Steer a colored car around an oval and restart instantly |
| First complete race | Race a friend on one keyboard or try to beat your own time |
| First cup in Rio de Janeiro | Race a computer driver, earn credits, choose an upgrade or a weapon and return for another event |
| Small release | Three Brazilian cities, each with three events, plus a fair local versus mode |

These are proposed milestones for one developer learning game development. Budget several evenings for the driving test and expect the full game to take months of part-time iteration. Revisit estimates after timing the first race milestone. Track art, computer drivers and playtesting will determine much of the schedule.

[Mini Car Racing on MobyGames](https://www.mobygames.com/game/144087/mini-car-racing/) describes an overhead racer with vehicle purchases, combat and up to four local players. The inspiration here is the choice of what to buy after racing. Design new courses, vehicles, artwork, sounds and rules. Keep a record of the source and license of any third-party assets.
