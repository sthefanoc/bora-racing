# Technical plan

Use Godot 4 and GDScript. The built-in 2D editor lets us place walls, start positions and checkpoints visually. A single fixed view avoids managing camera separation. Keep important information inside the frame.

File locations, naming and code style are in the [conventions](conventions.md).

The driving contracts below were built in M1, and the [race states and clock](#states-and-clock) in M2, along with the [gates and laps](#gates-and-laps) and the [results](#finish-and-results). The [HUD](#hud) shows the race and the [results screen](#results-screen) its times. The [best times](#best-times) are the first thing that is saved. In a [race against the computer](#race-against-the-computer), a [computer driver](#computer-drivers) follows the track. The [career](#career) is saved too, but nothing uses it yet. Content is a plan for later milestones. If an issue changes a contract, update this file in the same PR.

## Project settings

- Godot 4.8 stable, standard build, Compatibility renderer
- 1280 × 720, stretch mode `canvas_items`, aspect `keep`, resizable window
- 60 physics ticks per second with physics interpolation on
- Main scene `res://ui/start_screen.tscn`, the [start screen](#start-screen). It opens a mode: `res://race/computer_race.tscn` is the [race against the computer](#race-against-the-computer), `res://race/race.tscn` the [time trial](#time-trial) and `res://race/versus.tscn` [versus](#versus). The [career](#career-mode) has a screen of its own, `res://ui/career_screen.tscn`, and opens `res://career/career_race.tscn`

| 2D physics layer | Used by |
| --- | --- |
| 1 walls | Track edges |
| 2 cars | Cars |
| 3 gates | Reserved. Gates compare positions instead of using physics areas |
| 4 surfaces | Grip and other surface areas |
| 5 projectiles | Pulse shots |

Cars are on layer 2, and in the physics engine they collide only with layer 1. The game itself handles [collisions between cars](#collisions-between-cars).

## Scene structure

Build only the pieces needed by the current milestone.

```text
Race (Node2D)                    race/race.tscn, owns race state, clock and results
  Track (Node2D)                 one interchangeable scene per layout
    Walls (StaticBody2D)         collision shapes along both edges
    Starts (Marker2D children)   Start1, Start2 …, in the order of the cars under Cars
    Gates (Gate children)        Checkpoint1, Checkpoint2 … and Finish, in race order
    RacingLine (Path2D)          drawn in race direction, for autopilot and AI
    HudPlaces (Node2D)           RaceTime, OnlyPlayer, Player1, Player2, Health1, Health2, Charge1, Charge2 and Finish, where the HUD goes, see HUD
    Strips (Node2D)              ChargingStrip children, hidden unless the race has charges
  Cars (Node2D)                  instances of car/car.tscn. versus.tscn and computer_race.tscn add Car2
    Car (CharacterBody2D)        movement and collision response
      Outline (Line2D)           thin dark edge, hidden without a player
      Body (Polygon2D)           replace with original sprite later
      Collision (CollisionShape2D)  28 × 14 rectangle, nose toward +X
      PlayerMarker (Node2D)      tag with the player's mark, hidden without a player, see Players
      Bumper (Node)              car/car_bumper.gd, collisions with other cars
      Health (Node)              car/car_health.gd, what hits cost and the explosion, off in the time trial
      Charge (Node)              car/car_charge.gd, the charges of the car, off in the time trial
      BoostFlame (Node2D)        car/boost_flame.gd, placeholder behind a boosting car
      ProtectionRing (Node2D)    car/protection_ring.gd, shows for how long the car is safe
      HumanDriver (Node)         keyboard and controller, added in the race scenes and not in car.tscn. ComputerDriver in the computer's car
  ComputerSkill (Node)           race/computer_skill.gd, only in computer_race.tscn: applies the chosen level
  Standings (Node)               race/standings.gd, who is ahead
  HUD (CanvasLayer)              ui/hud.tscn, countdown, race time, laps, positions, health, charges
  ResultsScreen (CanvasLayer)    ui/results_screen.tscn, hidden until the race ends
  PausePanel (CanvasLayer)       ui/pause_panel.tscn, hidden until Escape, Start or a lost controller
    Center/Panel                 ui/menu_panel.gd here, in ResultsScreen and in StartScreen, see Menus
  DebugOverlay (CanvasLayer)     ui/debug_overlay.tscn, live values of its exported car, hidden until F3
  Charging (Node)                race/charging.gd, gives a charge for a strip, once per car and lap
  Respawner (Node)               race/respawner.gd, turns health on and puts exploded cars back
```

**Track contract** Every track has the child names above. A start marker's +X axis is the race direction. Start markers sit just behind the finish line, with a few pixels between the cars. Put them side by side, equally far from the line, so that no place is faster. Wall collision matches the visible edge. `tracks/track.gd` generates the road and the walls from `RacingLine`, which is currently also the center of the road. The first track is `tracks/test_oval.tscn`, with a road about 140 px wide and one hairpin, close to 180°, of about 90–110 px centerline radius. A 90° corner that size would not do, because a car can cut across it flat-out. The whole course fits the 1280 × 720 view.

Every layout has its own `id` on `Track`, such as `&"test_oval"`. Best times are saved under it, so do not change it. The track test checks that it exists and is unique.

**Gates** A gate (`tracks/gate.gd`) is a line from wall to wall on the racing line, with +X in race direction. The finish line comes last under `Gates` and is just ahead of the start markers. Only the finish line is visible in the game. Gates do not follow `RacingLine`, so move them after changing it or `road_width`; the track test fails if they no longer fit.

Neighboring gates, including the finish and checkpoint 1, are at most half a lap apart along `RacingLine`. With a longer gap, turning around would be the shorter way to the next gate, and a lap could count without a full trip. The track test checks this too. On the test oval the longest gap is a third of a lap.

After the cars have moved, each gate compares where the center of every car given to `watch(car)` was and is. If that move crosses the line in race direction, it emits `crossed(car, seconds_ago)`. The second value is the time from the crossing to the end of the tick. Resets are not crossings: a car cannot move farther in a tick than its velocity takes it. After a push by another car, `velocity` is how the car really moved in that tick, so pushed cars cross gates like any other.

## Driving

### Driver interface

A driver is a node that decides what a car should do. People, AI and test autopilots all use the same class in `drivers/driver.gd`.

```gdscript
class_name Driver extends Node

func drive(car: Car) -> void:
	pass
```

`drive()` writes `car.steer` (−1 to 1, right positive), `car.throttle` and `car.brake` (both 0 to 1). A driver that uses [charges](#charge-and-boost) also writes `car.boost`: true asks for a boost in this tick. Assign a driver to the car's exported `driver` property. The car calls it first in `_physics_process`. Without a driver those fields are left alone, so tests can set them directly. `car.reset_to(t: Transform2D)` moves the car, clears its speed and calls `reset_physics_interpolation()`.

The human driver reads Input Map actions through an exported `action_prefix`. These are the default keys, which players can [change](#keys):

| Player | Prefix | `_accelerate` | `_brake` | `_left` | `_right` | `_boost` |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `p1` | W | S | A | D | Q |
| 2 | `p2` | Up | Down | Left | Right | Comma |

**Who drives what** Each step has one place. A key belongs to an action in the Input Map, the actions belong to a player through their prefix, and `car.driver` says which driver a car obeys. Swap two cars' `driver`, or the prefixes, and the players have swapped cars, even during a race. `Car` knows nothing about players, and `HumanDriver` nothing about keys and controllers. In [versus](#versus) each car has its own `HumanDriver`, one with `p1` and one with `p2`. The mark and color [on the car](#players) are set separately and only for show.

Bind physical keycodes so keys keep their position on other layouts. [Controllers](#controllers) and [changed keys](#keys) change the events of these actions, not `HumanDriver`. When the window loses the focus, Godot releases all keys, so no car drives on by itself. Controllers keep working in the background, so a trigger that is still held keeps driving.

Development actions are `dev_reset` (R) and `dev_overlay` (F3).

### Keys

`ControlSettings` in `drivers/control_settings.gd` holds what players can choose on the [controls screen](#controls-screen): the ten driving keys, and who gets a single controller. It has only static functions. `Controllers` calls `load_saved()` when the game starts.

- The keys live in the Input Map. `change_key()` changes the key event of the action and leaves its controller events alone. `project.godot` has the defaults.
- **No key is used twice.** If another action has the new key, of either player, that action gets the old key in return. Refusing it would make swapping two keys a detour over a third.
- **Refused:** the keys the game needs (Escape, Enter on both sides, Space, R, F3), and Ctrl, Cmd and Caps Lock, which the system uses. Changing driving keys never changes the arrow keys, Enter and Escape in menus, so nobody can get stuck.
- Keys are positions. Always show one with `get_key_name()`, which asks Godot for the label on the player's own keyboard layout. That is implemented for macOS, Windows and Linux, and checked only on Linux with a US layout.
- Left and right Shift, or Alt, count as the same key.

They are saved after each change in `controls.json`, with the numbers of Godot's `Key`:

```json
{
	"keys": {
		"p1_accelerate": 87,
		"p1_brake": 83,
		"p1_left": 65,
		"p1_right": 68,
		"p1_boost": 81,
		"p2_accelerate": 4194320,
		"p2_brake": 4194322,
		"p2_left": 4194319,
		"p2_right": 4194321,
		"p2_boost": 44
	},
	"single_controller_player": 1,
	"version": 1
}
```

If anything in the file is missing, impossible, refused or used twice, the whole file counts as damaged. Then its [backup](#saving-files) is used, or the defaults. A file from a newer version is kept, so changes then last only until the game closes, and the screen says so.

**A new action** goes to the end of both rows in `ControlSettings.ACTIONS` and into `LATER_ACTIONS`, as boost did. A file from before then still counts, and all of its keys stay. The new action gets its default key. If a player has given that key to something else, it gets the key which that action had by default, and so on until one is free. The file itself changes only with the next change on the screen. An older version of the game ignores the new entries.

### Controllers

The first controller to connect belongs to player 1 and the second to player 2. The keys of both players always work too. If there is only one, the players choose on the [controls screen](#controls-screen) who gets it in versus. That is remembered and starts as player 1. Whoever plays alone, in the race against the computer or the time trial, is player 1 and always gets it. If they chose player 2, the first of two controllers is also player 2's, and the second player 1's. Only synthetic input has been tested so far, no real controller.

| Control (Xbox names) | Action |
| --- | --- |
| Right / left trigger | `_accelerate` / `_brake` |
| Left stick or D-pad, left and right | `_left` / `_right` |
| X | `_boost`. A and B belong to the menus: whoever still presses A at the finish would start the next race. The right bumper is free for fire |
| Menu button (Start) | `pause`, from any controller |
| A / B | `ui_accept` / `ui_cancel`, from any controller. Godot binds neither by default, so `project.godot` replaces both actions |

**Who gets which** `Controllers` in `drivers/controllers.gd` is an autoload, because players keep their controllers when the scene changes. It writes the device number into the controller events of the `p1_` and `p2_` actions. The numbers in `project.godot` are only placeholders.

- A controller that connects goes to the first player without one, whatever its number. So one that comes back returns to its player. If both are gone, the first to come back counts as a single one.
- `deal(driving_players)` shares them out again. The start screen calls it when it opens and when a mode is chosen. It closes gaps and places a single controller. During a race nobody's controller changes hands. A third controller only works in menus.
- Devices that Godot does not know as gamepads (`Input.is_joy_known()`) get no player. Some keyboards and other devices report themselves as joysticks.
- A new controller event in these actions also needs its device number, which `Controllers` sets.
- Use `Controllers.current`, not the autoload's name `ControllerHub`. Scripts started with `-s`, such as the smoke run, cannot compile code that uses that name.

**Dead zone** The driving actions ignore the first 20% of a stick or trigger and spread the rest over 0 to 1. This also keeps a trigger that rests slightly pressed from braking, because any brake above 0 beats the throttle. Fully pushed equals the key, and a key and a stick together do not add up. A half-pushed stick can hold a gentler turn than a key can, but never a tighter one.

**Unplugging** Losing the controller lets go of everything it held. If its player was driving with it and has not finished, the pause panel opens and says whose controller is gone. It also points to Menu, because after switching between Bluetooth and USB a controller can come back as the other player's. It stays open when the controller is back. Someone who last drove with the keys is not interrupted when an idle controller switches itself off.

### Movement

All handling numbers live in a `CarStats` resource, `car/starter_stats.tres`, which is never changed at runtime.

| Field | Starting value |
| --- | --- |
| `id` | `&"starter"` |
| `max_speed` / `reverse_speed` | 360 / 100 px/s |
| `acceleration` / `reverse_acceleration` | 240 / 240 px/s² |
| `coast_drag` | 200 px/s² |
| `brake_deceleration` | 480 px/s² |
| `steer_rate` | 3.5 rad/s |
| `steer_full_speed` | 100 px/s |
| `lateral_grip` | 700 px/s² |
| `wall_speed_loss` | 0.8 |

In each physics tick, move the signed speed toward `max_speed` under throttle or toward zero when coasting. Braking slows a car moving forward to zero, then accelerates it backward to `reverse_speed`. Brake wins when both pedals are held. Multiply rates by elapsed seconds.

A partly pressed pedal asks for that share of the top speed, so half throttle settles at 180 px/s; while the car moves forward, a partial brake instead slows it at a rate between `coast_drag` and `brake_deceleration`. Throttle while reversing uses `acceleration` all the way through zero.

Grip limits how fast the car can turn. Steering also grows with speed up to `steer_full_speed` and reverses when backing up:

```text
turn_rate = min(steer_rate, lateral_grip / abs(speed))
rotation += steer * turn_rate * clamp(speed / steer_full_speed, -1, 1) * delta
```

`CarStats.get_turn_rate()` is this rule. It is the only place that has it: cars turn by it and computer drivers plan with it. `get_bend_speed()` and `get_tightest_turn_speed()` beside it answer the opposite question, how fast a car can take a bend, so change them along with it. A test compares them.

Use the speed after this tick's change, and turn before setting velocity, so the car travels along its nose. Limit `steer` to −1 to 1 here, where it is used. Handle zero speed separately; a stationary car does not turn. With the starting values, grip takes over above 200 px/s, so braking for a corner lets the car turn tighter. The turn radius is about 43 px at 150 px/s and 185 px at 360 px/s.

Set velocity to the car's right vector (its nose, +X) times speed. Call `move_and_slide()` once without multiplying velocity by time again. Use floating motion mode. See [Godot's 2D movement guide](https://docs.godotengine.org/en/stable/tutorials/2d/2d_movement.html).

### Wall response

While the car touches a wall, cap its speed by how directly it is heading into it:

```text
into  = max(0, -travel_dir.dot(wall_normal))
speed = min(speed, max_speed * (1 - wall_speed_loss * into))
```

`travel_dir` is the way the car is driving: its nose, or its tail in reverse. The sign of `speed` is kept, so the cap also works in reverse. With throttle held, the starting values settle near 310, 217 and 110 px/s at 10°, 30° and 60° to the wall, and at 72 px/s head-on. Keep that last value above zero: a stationary car does not turn, so a full stop would leave the player unable to steer away. When the car touches several walls, the most direct contact counts.

On rare single ticks Godot reports a wall normal more than 40° off, which would cut the speed suddenly. The car therefore uses the smaller `into` of the last two ticks of contact, so the cap starts one tick after the first touch.

The car emits `wall_hit(strength: float)` once per contact, on the first tick. `strength` is the speed into the wall in px/s, `abs(speed) * into`, before the cap. A contact ends after the car has driven for 0.1 seconds without pushing against a wall. Shorter gaps occur while scraping along a bend. A parked car stays in contact.

### Collisions between cars

Cars block each other, push each other a little and lose speed when they hit. Cars are the nodes in the group `cars`, which `car.tscn` sets. A car taken out of the group drives through the others, and so does one that Race has parked.

The physics tick runs in this order, set by `process_physics_priority`:

| Priority | Node | Does |
| --- | --- | --- |
| 0 | Race, then the cars | Every car drives as if it were alone and responds to walls |
| 0 | `Respawner`, last in the scene | Puts exploded cars back |
| 1 | `Bumper` in each car | Handles each pair of cars once, both cars together |
| 2 | Gates | Compare positions, pushes included |
| 2 | `PlayerMarker` in each car | Moves the tag to where the car ended up |
| 3 | `Standings` | Updates the positions, crossings of this tick included |
| 4 | `Health` in each car | Lets a car without health explode. If it crossed a gate in this tick, that has counted |

So it does not matter which car moved first. The reasons for this, and what else was tried, are in [decision 0004](decisions/0004-collisions-between-cars.md).

**Who hit whom** `CarContact.find(a, b)` in `car/car_contact.gd` is the one place that works this out. It returns null, or a contact with:

| Member | Meaning |
| --- | --- |
| `normal`, `overlap` | Direction from `car_a` to `car_b` and how far to move them apart, in px |
| `get_approach(car)` | How fast that car drove toward the other, in px/s, or negative when it drove away. The higher one drove into the other |
| `get_closing_speed()` | How hard the hit is: the two approaches added up |
| `get_drive_in_speed(car)` | The part of that speed that comes from this car. At 360 px/s into a car that flees at 250 it is 110 for the car behind and 0 for the one ahead |
| `get_side_share(car)` | How much that car was hit in the side, from 0 (straight in the front or rear) to 1 (straight in the side) |
| `get_hit_part(car)` | `FRONT`, `REAR`, `LEFT` or `RIGHT`: the side of that car that faces the other |

The speeds are those from before the hit, also after the cars have lost some.

**Hearing about it** Both cars emit `car_hit(contact: CarContact)` once per contact, after they have lost their speed. With `wall_hit(strength: float)` from the [wall response](#wall-response), these two signals of `Car` tell everything a car runs into: against what, where and how hard. In every later tick in which the car still drives into the same thing, it emits `wall_pushed(strength)` or `car_pushed(contact)`, so that a contact that gets harder can be noticed. [Car health](#car-health) listens to all four.

`CarContact` looks along the whole way of the tick, because at full speed two cars approach by 12 px per tick. Judged only by where they end up, a head-on hit looks like a hit on the side.

**What a hit costs** The first tick of a contact takes speed away, once:

1. **Whoever drives into the other** loses three times its `get_drive_in_speed()`, but never more than a [wall](#wall-response) at the same angle would take. In a head-on hit both do.
2. **A car that is hit in the side** also loses half of what the other one lost, times its `get_side_share()`. One that is hit from behind loses nothing.

So ramming costs more than being rammed. Only if both drive into each other can the faster one lose a little less, because the wall cap depends on the angle of each car. Rubbing side by side costs little, because the cars drive into each other slowly and a wall at such an angle takes little too. A hit in which nobody is faster than the wall cap costs nothing. The reasons are in [decision 0005](decisions/0005-cost-of-car-hits.md), and the numbers are constants at the top of `car/car_bumper.gd`.

A contact ends when the cars have not driven into each other for 0.2 seconds, or at once when one of them is reset. Hitting again then costs again.

**Speed while in contact** In the later ticks of a contact, cars that still drive into each other take over each other's speed along the normal:

```text
change = closing_speed / 2 * (1 - exp(-8 * delta))
```

`car.take_bump()` applies it along the nose, forward for the car that was hit and backward for the one that hit. It never takes a car below the [wall cap](#wall-response) for the same angle, so cars that stand nose to nose can still turn. It also never pushes a car past `max_speed` or `reverse_speed`. This is why leaning on each other or pushing does not stop anyone.

**Position** Each car moves half of the overlap, sliding along walls. If a wall stops one, the other makes up for it. Two cars on the same spot after a reset are moved apart in one tick, without gaining speed. R cannot cause this in a race, because it puts every car on its own marker.

These are the speeds in px/s with the starting values, where A drives into B and both hold the throttle that keeps their speed:

| Hit | Before, A / B | Lost at once, A / B | After 0.1 s, A / B |
| --- | --- | --- | --- |
| From behind, a little faster | 300 / 250 | 150 / 0 | 174 / 250 |
| From behind | 360 / 250 | 288 / 0 | 96 / 250 |
| From behind, B parked | 360 / 0 | 288 / 0 | 72 / 11 |
| Into the side | 360 / 360 | 288 / 144 | 72 / 240, and B is shoved aside |
| Into the side, B parked | 360 / 0 | 288 / 0 | 72 / 0 |
| Head-on | 360 / 360 | 288 / 288 | 72 / 72 |
| Rubbing at 10° | 360 / 360 | 50 / 25 | 330 / 359 |

A car is not a wall: only walls trigger `wall_hit`, the wall cap and the overlay's wall value. A car that is shoved into a wall does not report a hit for the shove, only for its own driving.

With three or more cars in one pile the pairs are handled one after the other, so an overlap can last a few ticks and the order of the cars can matter a little. No mode has more than two cars yet.

### Car health

`CarHealth` in `car/car_health.gd` is the node `Health` in every car. `CarHealth.of(car)` returns it. It does nothing until `begin()`, so a car outside a race and the time trial have no health. The reasons for the rules are in [decision 0006](decisions/0006-car-health.md).

**How much** `CarStats.max_health` times the level's `health_factor`: every car in the race gets the same factor. Versus has 1.

| | Easy, 1.5 | Normal and versus, 1 | Hard, 0.7 |
| --- | --- | --- | --- |
| Starter, 100 | 150 | 100 | 70 |
| Lightweight, 70 | 105 | 70 | 49 |

**What a hit costs** Only the part above 60 px/s counts, 0.15 health for each px/s:

```text
damage(speed) = max(speed - 60, 0) * 0.15
```

- **Walls:** the speed is the one toward the wall, as in `wall_hit`. Straight in at full speed costs 45, at 45° 29, at 20° 9 and up to 9° nothing. The first tick of a hit costs nothing yet, because Godot can report a wrong wall direction for a single tick.
- **Cars:** each car pays for its own `get_drive_in_speed()`. A car that is hit in the side also pays half of what the other one pays, times its `get_side_share()`. One that is hit from behind pays nothing. So ramming costs at least twice as much as being rammed, unless both drive into each other.
- **Once per contact:** staying in contact costs nothing more. If the contact gets clearly harder later, the car pays the difference to what it has paid. A contact may get harder by 300 px/s per second for free, as when leaning on something with a little steering. Turning hard into a car, or driving into the next wall, is soon 60 px/s ahead of that, and then it is a hit. Turning hard into a wall while scraping along it stays free: the wall slows the car down before it can push harder than about 130 px/s.

**Other damage** `take_damage(amount)` is the one way to take health, and the hits above use it too. The [pulse gun](https://github.com/sthefanoc/bora-racing/issues/154) can call it with a fixed number. It does nothing to a car that is protected or exploded, that has no health, or whose `controls_enabled` is off: before the start, and after its last lap or the race.

**Protection** `protect(seconds)` is the one way to keep a car safe, and a shorter time never replaces a longer one. While a car is protected, a contact with it costs neither car health, or it could ram others for free. It still costs speed. A ring around the car gets shorter until the time is over.

**The explosion** comes at the end of the tick in which the health reached 0. `CarHealth` hides the car, takes it out of the group `cars` and disables it, so it does not move, nobody touches it and no computer avoids it. It then emits `exploded`. `Explosion` in `race/explosion.gd` is a placeholder drawing that frees itself.

**Coming back** `Respawner` in `race/respawner.gd` waits one second and calls `come_back(place)`: standing still, with full health, solid, and protected for 1.5 seconds. The place is on the racing line, facing forward:

- 30 px behind where the car exploded. So it never gains progress, the gate that it has to pass next is still ahead, and a gate or lap never counts twice.
- If another car is there or arrives within a second, 40 or 80 px farther back. If that does not work either, it waits up to one second for them to pass, and then also takes places up to 360 px farther back. It never appears on top of another car. `RoadPlace` in `drivers/road_place.gd` finds the place, also for [stuck computer cars](#getting-unstuck).

Low health does not slow a car down, so an explosion almost always costs time, about 1.5 to 2 seconds for a car that was at full speed. The exception is a car that faces backward: a player who only steers forward and never reverses can get away sooner with an explosion. It is no tactic, because the car first has to lose all of its health in hard hits.

R neither heals a car nor stops an explosion. A car that has exploded comes back at the start then. A pause stops the time. A restart loads the scene again, with whole cars. Health is not saved.

To tune it, change the constants at the top of `car/car_health.gd` and `race/respawner.gd`, `max_health` in the car's stats, and `health_factor` in the level.

### Charge and boost

A car collects charges on a painted strip and spends them on a boost, later also on a shot ([#152](https://github.com/sthefanoc/bora-racing/issues/152)). Versus, the race against the computer and the career have this, except for a career event with `has_charging` off. The time trial has none of it and drives the same as before, tick by tick. The reasons for the numbers are in [decision 0007](decisions/0007-charge-and-boost.md).

**Charges** `CarCharge` in `car/car_charge.gd` is the node `Charge` in every car, and `CarCharge.of(car)` returns it. It does nothing until `begin()`, which starts it with none. `gain()` adds one, up to two. `spend()` takes one and returns whether there was one. It is the only way to use a charge, so two uses in the same tick can never share one. The signals `gained` and `missing` are for sounds and the HUD.

**Strips** A `ChargingStrip` (`tracks/charging_strip.gd`) is a [gate](#gates-and-laps) across the outer part of the road, with the paint in the middle of its line. The line is 7 px longer on both sides, half the width of a car, so touching the paint with the side of the car is enough. Its bolt stays upright on the screen. Put one under `Strips` of the track, facing race direction, with its outer end in the wall and its inner end at least 9.5 px beside the racing line. The track test checks this.

**Once per lap** `Charging` in `race/charging.gd` gives the charge. It remembers for each car how many laps the car had completed when it got the last one, and gives no other until that number changes. So driving back and forth, R or coming back after an explosion never gives a second. A car that is already full does not use up its charge for that lap. There is none before the start and after the last lap.

**The boost** `car.boost` asks for one. It costs a charge and multiplies the speed that the pedals give by 1.25 for 0.5 seconds. Then it fades within 0.25 seconds, so that the car does not jerk.

- Asking for one during these 0.5 seconds, while standing still, while reversing or while the controls are off does nothing and costs nothing. After them, the next one can follow at once.
- `HumanDriver` asks only in the tick of the press. Holding the key gives one boost.
- A faster car turns wider, as at any speed. Hits cost speed and [health](#car-health) by their speed, so a boosted one costs more. `take_bump()` and scraping along a wall go by the top speed of the moment, `get_top_speed()`.
- `reset_to()` ends a boost, so R and an explosion do too. Both keep the charges. A restart loads the scene again, so everyone has none.

**The computer** neither gets charges nor boosts yet ([#157](https://github.com/sthefanoc/bora-racing/issues/157)). It drives over the paint as if it was not there.

**What players see** The [HUD](#hud) shows the charges. `race/charge_notice.gd` lets "+1" rise at the car that got one. A flame shows the boost. All of it is placeholder art, and nothing flashes.

To tune it, change the constants at the top of `car/car.gd`, and the place and `width` of the strip. The closer the strip gets to the racing line, the cheaper the detour.

### What has been tested

The automated tests measure these in the game, with Godot 4.8. The movement, steering and wall tests use a fixed copy of the handling values, `tests/fixed_stats.tres`, so tuning the starter car does not break them. One separate test holds the approved starter values.

- **Speed:** the car reaches 360 px/s in 1.5 seconds and brakes from there to a stop in 0.75 seconds, both within 2%. Coasting and reversing also match the table.
- **Track:** the test oval's 140 px road fits the view and its walls have no gaps. Car-sized bodies at 360 px/s neither pass through the walls nor snag on them.
- **Steering:** the turn radius is 43 px at 150 px/s and 185 px at 360 px/s, within 5%.
- **Walls:** with throttle held, the car settles at 310, 217, 110 and 72 px/s at 10°, 30°, 60° and 90° to the wall, within 5%, and `wall_hit` comes once per contact. A contact continues after five ticks off the wall and has ended after seven.
- **Cars:** 14 kinds of hits at full and low speed, at 30, 60 and 120 ticks per second. The bodies never overlap by more than 0.1 px, and swapping the cars in the scene tree changes positions and speeds by less than 0.01 px and px/s. A car held against a wall gets out with the other one still pushing. Two reckless drivers share the oval for 90 seconds without getting stuck or missing a gate. Ramming costs at least as much as being rammed, at ten angles and four pairs of speeds. A contact costs once, also with a car that keeps pushing. Braking late and ramming the car ahead before the hairpin is never faster than a clean drive, gains nothing over the same mistake without contact, and changes nothing for the car ahead.
- **Car health:** what walls and cars take at several angles and speeds, one payment per contact, protection, and the way back on both layouts, also with cars parked or driving in the way and right at the line. Simulated races in which computer cars with little health explode all the time finish with three laps, and in the right order. The [decision](decisions/0006-car-health.md) lists how often simulated players explode.
- **Charge and boost:** strips crossed from edge to edge on both tracks, backward, back and forth, in every lap, after R and after an explosion. A boost gets equally far at 30, 60, 73 and 144 ticks per second, within 0.5 px. Presses during a boost, without a charge, at a standstill and with the controls off. Boosting into a wall, being bumped, finishing and resetting meanwhile. Files with older keys, also where Q or comma was in use.
- **Gates:** on the test oval, cars at full speed, at half throttle and along either wall pass every gate exactly once per lap. Backward crossings and resets are never reported, and a skipped checkpoint gives no lap.
- **Starting grid:** both places on the test oval take the same time for the first lap, within 0.03 seconds.
- **Laps:** an autopilot drives the starter car for three laps in the race. Braking for the hairpin takes about 7.9 seconds per lap without touching a wall, and flat-out about 8.1. The [lap test](testing.md#lap-test) has the details.
- **Whole loop:** two time trials from launch with only key presses: countdown, three laps, results, saved best time, Race again. The same for two versus races, with both players on their own keys, Rematch and the way back to the menu, and for winning and losing against the computer. In another race a car tries every cheat, and still gets three laps and the right total.
- **Computer driver:** three laps without help and without touching a wall with five kinds of cars, on the test oval and on `tracks/switchback_track.tscn`, a layout with bends both ways and 10 px between two roads. The starter car takes 7.83 seconds per lap on the oval, 0.19 less than if it never slowed down. Lap times at 30 and 120 ticks per second are within 2%. Laps also count from random places and directions, and after spins, resets and pushes. On a straight the steering turns back at most twice, and in these laps there are at least 0.4 seconds between letting go of the brake and pressing it again. Within one braking the pressure can go up and down a little.
- **Recovery of computer cars:** cars trapped by walls, driving in circles, facing each other, with parked cars in the way and with somebody pushing against their nose for a whole race. Also a car whose tightest turn is wider than any hairpin here, from random places and directions. All get away and finish. Being put back never moves a car forward or onto another one, and never costs or gives a gate, a lap or a position.
- **Avoidance:** at every level and on both layouts a computer car passes six parked cars in one lap, on straights, in bends and in or near the hairpin, and a slow car, all without touching. It stops behind cars that block the whole road. Alone it drives exactly as before avoidance was added. Outside the project check, 840 races of three laps with seven kinds of other drivers (parked, slow, erratic, clean, flat-out, weaving, equal computers), at all three levels and on both layouts: the computer drove nose first into the other car 0.04 times per race, and 1.17 times without avoidance. The average race took it 0.9 seconds less. Only behind a weaving driver on the switchback does the hard level lose a little, 0.2 seconds per race.
- **Standings:** six races of four cars that drive at random, in reverse and the wrong way included, on the test oval and on a road with 10 px between its two straights. The positions match a second calculation from the cars' places alone.
- **Results:** an autopilot's total and lap times match its crossings, worked out from its positions and the number of ticks, within 0.0005 seconds. Two cars that finish 2 px apart in the same tick get the right winner in either node order.

In earlier autopilot runs with the game's own car and track, braking for the hairpin beat driving flat-out by about 0.15 to 0.33 seconds on laps of about 8 seconds, depending on the line. The lap tables are in [PR #47](https://github.com/sthefanoc/bora-racing/pull/47) and its review comment.

The owner approved the starting values in a handling drive on 2026-12-23, on macOS and with wall response in place. Speed was "just right", steering "looks right", and braking for the hairpin felt better than scraping through it. Wall hits "could be a little worse, but it's fine for now"; [#50](https://github.com/sthefanoc/bora-racing/issues/50) follows that up. See [decision 0003](decisions/0003-grip-and-wall-response.md) for all handling answers and for why the earlier model was dropped.

### Computer drivers

`ComputerDriver` in `drivers/computer_driver.gd` drives a car around any track. It is a `Driver` like `HumanDriver` and gives the same three commands to the same car, so it has no speed or grip of its own. The [race against the computer](#race-against-the-computer) uses it.

To use it, set its `racing_line` to the track's `RacingLine` and its `gates` to the track's `Gates`, add it to the scene and assign it to `car.driver`. It takes the rest from `car.stats` and the car's position, direction and speed. In each tick it does this:

1. **Find its place on the line.** `place` is the way from the beginning of the line, in px. It looks only 60 px each way from the last place. After a move that the car cannot have driven, such as a reset, it searches the whole line.
2. **Look ahead.** It aims at the point on the line that the car reaches in 0.38 seconds, but at least twice the radius of its tightest turn away.
3. **Steer.** It works out the arc that starts along the nose and ends at that point, and steers by the share of the car's tightest turn at this speed that the arc needs. On a steady bend that is the bend itself, so the car holds it without correcting back and forth. Before a bend the point ahead is already around the corner, so the car cuts it a little.
4. **Choose a speed** for the bends ahead. For each bit of the line it asks `CarStats` how fast the car can take that bend, and works back from there how fast it may be now and still slow down in time with 90% of its brakes. The lowest answer counts. Because the car cuts corners, it takes a bend as gentle as the line is on average over the distance it looks ahead. It plans for where it will be 0.1 seconds later, so that the brake comes on smoothly and in time.
5. **Slow down to turn around.** If the point ahead is more than 30° off the nose, the speed goes down further, until at 90° it is the highest at which the car still makes its tightest turn.

- **Another line** on the same road works too: draw a second closed `Path2D` and set `racing_line` to it. No track needs one yet. With such a line the whole-line search after a reset can pick a neighboring road if its line is closer, so put cars down near their own line.
- **Skill** `cornering` and `braking`, in the inspector group of that name, make a driver slower or more reckless without touching the car. `cornering` is the share of the possible speed in bends: 0.8 costs the starter car 0.5 seconds per lap on the oval, and above 1 there is little effect on roads as wide as here, while on narrower ones the car hits walls. `braking` is the share of the brakes it plans to use: with less it slows down earlier. The [difficulty levels](#difficulty) set both.
- **Bends that are too tight** for a car, tighter than its tightest turn, still end at the wall. It then gets around with the help described below, but not always: a car that hardly turns, with a tightest turn of 140 px radius or more, can fail to get through a very tight S-bend and is put back there again and again. The starter car can turn with a radius of 29 px, and the tightest hairpin of the test layouts has 65.
- **Chance** plays a part only in getting unstuck. With the same `random_seed`, in the same race against the same drivers, it makes the same moves. 0, the default, makes every race different. Give each driver in a race another number. In the race against the computer, `ComputerSkill` can do that, see [Difficulty](#difficulty).

#### Getting around other cars

The driver looks at all cars in the group `cars` that are up to 600 px away. It knows only what a player can see: where they are, which way they point and how they move, but not what their drivers are pressing. Two small classes help it:

- `Sighting` (`drivers/sighting.gd`) is one car as seen from the road: how far ahead along the racing line (`gap`), how far to the left of the line (`side`), how fast, how much of the road it blocks, and where the walls are there.
- `Traffic` (`drivers/traffic.gd`) decides from the sightings which `side` to drive at and the `speed_limit` that does not run into a car ahead. It knows no track and no physics, so its decisions can be tested with made-up cars.

`ComputerDriver` then aims at a point that far beside the line. The steps are:

1. **Who matters?** A car that it would reach within 1.6 seconds, or that is beside it. For this it compares the other car's speed with the speed it could have there itself. Both brake for the same bend, so comparing the speeds of now would make it swing out in front of every corner. A car that is less than 20 px/s slower is followed.

   Once a car was slower, the driver remembers it for 4 seconds. Within 70 px it stays out beside that car's path during this time, also on a straight where both are equally fast. So a player who loses time only in bends does not hold it up: it brakes later beside the player for the next bend, and if that is not enough, it tries again.
2. **Which side?** It considers the line itself and both sides of every car that matters, with 8 px of room. A car ahead that drives also blocks the way between it and the line: cars swing out for a bend and come back, so a gap there closes again. Places that are blocked, too close to a wall or behind a car right beside it drop out. The nearest to where it drives now wins, and leaving the side it has already chosen costs extra. This keeps it from going back and forth.
3. **How fast?** As long as it is not yet beside the car ahead, it may only be so fast that 70% of its brakes are enough to slow down behind it. If there is a way past, it keeps rolling with at least 60 px/s, because a standing car cannot steer. If there is none, it waits behind. A bend is tighter inside of the line, which counts in full, and wider outside of it, which counts only half. With the full speed for the outside it ran into the wall when it came out there late.

It does not block on purpose: it takes no notice of cars behind it, and goes back to the line once it is past. While it drives 35 px beside the line after [getting unstuck](#getting-unstuck), it does not look at others, because then a push may be the only way out. Alone on the road it drives exactly as if this section did not exist. Even so, passing takes time where the road is narrow: on the switchback, the easy level may stay behind a player who is a second per lap slower for a whole race. Contact still happens, most of all with cars that change direction suddenly or run wide in front of it.

With more than two cars, contact with walls is possible too: where there is no gap beside a group of cars, it may end up squeezed between them and the wall.

Two limits to know before changing tracks or adding cars:

- **Narrow roads:** to pass a car that stands on the line, the road has to be at least 78 px wide: both cars, 8 px between them and 10 px to the wall. `road_width` allows 60. On a narrower road the computer stops behind such a car, and only [getting unstuck](#getting-unstuck) takes it past, which costs some seconds.
- **Many cars:** each driver looks at every other car, so the time per tick grows with the square of their number. In the review it was 0.23 ms for two computer cars and 1.3 ms for six. Measure again before larger fields, most of all in a browser.

The constants at the top of `traffic.gd` can be tuned without knowing the rest.

#### Getting unstuck

A computer car is stuck when it gets nowhere: neither 20 px farther along the line than before, nor 15° closer to race direction. Speed does not count, because a car can also push against a wall or drive in circles. A car that is only slow, or that turns around, does get somewhere. The driver is not asked during the countdown, a pause or after the finish, so that time does not count either. A car with very little acceleration, 30 px/s² or less, takes too long for the first 20 px and keeps reversing. The starter car has 240.

1. **After one second** it reverses for 0.4 to 0.9 seconds. Then it drives on 35 px beside the line for a while, on the left or on the right, to get past whatever was in the way. Time and side are random, so that two cars that block each other do not repeat the same moves forever.
2. **After three seconds** it is put back at the gate it passed last, on the line and facing forward, if it still has not come past the place where it got stuck. If it is still on its way there after reversing, it gets the time to try.

Three rules make sure that being put back never helps:

- **Never forward.** A car that was pushed back over a gate goes to the gate before that one.
- **20 px before the gate.** A car that stood right on the line may not have been counted yet. If it was, passing again changes nothing.
- **Not behind a gate it has not passed** since it was last put down. A car that is blocked on the grid stays there and does not lose a third of a lap.

So the driver follows only its own way along the line and does not have to ask the race. If another car is at that place, or gets there within a second, it goes up to nine times 40 px farther back. If all of that is taken, it goes on trying to drive away.

The autopilots in the tests stay separate. They check the car's handling, so they must not change when the computer driver gets better.

## Race rules

### States and clock

`Race` in `race/race.gd` owns the state and the clock. A race goes through its states once, in this order. To start over, load the scene again.

| `Race.State` | Cars | `race_time` | Ends when |
| --- | --- | --- | --- |
| `COUNTDOWN` | Hold still | 0 | `countdown_seconds` (3) have passed |
| `RUNNING` | Obey their drivers | Runs | Every player has [finished](#finish-and-results), or 30 seconds after the first one did |
| `RESULTS` | Coast to a stop | Stands still | |

- `state`, `countdown_left` and `race_time` are for reading only. `state_changed(state: Race.State)` reports each change. A new race is already in `COUNTDOWN`, which sends no signal.
- Race calls `end_race()` itself. Other code can call it to stop a race early. It does nothing outside `RUNNING`. Do not call it from a `lap_completed` handler, which would drop a car that finishes later in the same tick.
- Race switches `controls_enabled` on its cars when the state changes, and off for each car that finishes. While it is off, the car ignores its driver and all its commands are zero, so it coasts to a stop or stays parked.
- The cars under `Cars` when the race enters the tree take part. The first starts on `Start1`, the second on `Start2` and so on. A car without a marker, or one added later, stays parked where it is, even inside a wall, and Race reports an error that names it. The time trial has one car, the other modes two; the test oval has two markers.
- Both timers count physics time. They pause with the scene tree and do not depend on the frame rate. At 60 ticks per second the default countdown takes 180 ticks, and a held accelerator moves the car on the next tick, the first of `RUNNING`.
- Race runs before its cars, so in a car's tick `race_time` is already the time at the end of that tick. Gates run after the cars and report a crossing in the tick in which it happens, at `race_time - seconds_ago`.
- Set `countdown_seconds` to 0 before adding the race to the tree to start driving on its first tick. Tests do this to skip the wait.
- Escape (`pause`) pauses the scene tree in any state. `RaceRestart.restart(tree)` unpauses it and reloads the scene; use it wherever a button starts the race over. Cars that code added to the race are not in the scene file, so that code has to add them again.
- R (`dev_reset`) moves every car to its own marker, where it begins its current lap again. Completed laps, state, countdown and clock stay as they are. With two cars it moves both, whoever presses it: it is a development key, and this way it favors nobody.

### HUD

`ui/hud.tscn` shows the countdown (3, 2, 1, Go!), the race time, and the current lap and last lap time of the first two cars in `race.get_cars()`. It only reads `race` and `standings`, so removing it changes nothing about the race. After the last of `race.lap_count` laps it stays on the last one, such as "Lap 3/3".

With more than one car, each car's lines are in the color of its [player](#players), below the name and [position](#standings). From the first finish until the race ends, the winner, the winning time and the seconds left take the place of the countdown. If only the computer has finished, there is no time limit, and "Finish your laps" stands there instead. When the results open, the HUD disappears, because parts of it would stick out from under that screen.

`TimeFormat.format_time()` in `ui/time_format.gd` writes every time as m:ss.mmm. Use it wherever a time is shown.

**Health** `ui/health_bar.gd` draws the player's mark and a bar with a number in it, for each car that has [health](#car-health). The number is what is left, so a car with more health shows a higher one. The length is the share that is left. On the oval it is below the player's lines. On the switchback there is no room there, so both are beside the clock.

**Charges** `ui/charge_display.gd` shows them as a number and as two cells. A full cell has the color of the player and a bolt in it, an empty one is dark, so it can be read without color. "empty" stands there for a moment when a player wants to use a charge without having one. On the oval it is beside the lap, on the switchback beside the health.

**Places** Each track says where the texts go, with one rectangle for each under `HudPlaces`. Drag them in the track scene. They have red outlines in the editor and cannot be seen in the game.

| Place | Text |
| --- | --- |
| `RaceTime` | The race time |
| `OnlyPlayer` | Lap and last lap, if there is just one car |
| `Player1`, `Player2` | The lines of each car, if there are two |
| `Health1`, `Health2` | The health of each car, if there are two |
| `Charge1`, `Charge2` | The charges of each car that can have them |
| `Finish` | Winner, winning time and seconds left |

A player's lines are below each other. In a place more than twice as wide as high they are beside each other, as on the switchback, where the two cars have one row each below the road.

No text may cover the road while cars drive, or lie under the debug overlay. `test_hud.gd` checks this with the longest texts, for every scene in `tracks/` in all modes. Two texts are not part of it: the countdown, with "Go!" for the first second, is always in the same place, and so are the results. Both lie on the road of the switchback. Laps of ten minutes or more with two cars, and more than two players, need another layout.

### Gates and laps

A lap is checkpoints 1, 2 and 3 in race direction, then the finish. [Gates](#scene-structure) report crossings in race direction and Race passes them on to one `LapProgress` (`race/lap_progress.gd`) per car, only in `RUNNING`.

- `LapProgress` accepts only the gate that comes next, starting with checkpoint 1. Any other gate is ignored, including the finish just ahead of the start. A driver who skipped a gate can go back to it or pass it the next time around.
- `lap_completed(car: Car, laps: int, time: float)` reports each lap with the `race_time` at which the car crossed the finish line, exact to a fraction of a tick. `get_laps(car)` returns the count for a car that takes part.

Cars that cross in the same tick are reported one after the other, not in the order they crossed. Compare their `time`.

### Standings

`Standings` in `race/standings.gd` is the only place that knows the positions during a race. `get_position(car)` returns 1 for the first. It works for any number of cars.

The car with the shortest way left to the end of its last lap is first. The way goes from the car to the gate it has to pass next, from there to the finish, and then once around for every further lap. That puts laps before gates and gates before the place on the road, except for a car that has driven back past a gate: it is behind a car it now has to catch up with. A skipped gate costs almost a whole lap, because the car has to come around to it again.

- **Distances** are measured along the track's `RacingLine`, at the point closest to the car. `track.gd` builds the road around this line, equally wide on both sides, and refuses a road that overlaps itself. So the closest point is always on the car's own piece of road, even 10 px from another one, and nothing has to be remembered from tick to tick. If a track ever gets a racing line that is not the center of its road, keep the center as a line of its own and measure along that.
- **Side by side** a car takes over a position only once it is `Standings.LEAD`, 10 px, ahead. Closer than that, the order stays as it was, so it does not flicker.
- **Ties** Cars that are level at the start are all first until one is 10 px ahead. Later, only cars that finish in a [draw](#finish-and-results) share a position.
- **Finished cars** come first, in the order of `race.get_finished()`, which also makes the results. Both therefore always agree. After the race the positions no longer change.

### Finish and results

A car finishes when it completes `race.lap_count` laps. That is `Race.LAP_COUNT` (3) unless something sets another number before the race enters the scene tree, as the [career](#career-mode) does. It then ignores its driver, rolls to a stop and collects no more laps, while the other cars race on.

- **The players decide when the race ends**, not the computer. Race waits for every car whose driver is not a `ComputerDriver`. If only computers drive, it waits for all of them.
- After the first player's finish the others have `Race.FINISH_SECONDS`, 30, to finish too. That is enough for someone who drives at half speed, and nobody waits forever for a player who has stopped. Who does not want to wait at all can restart or leave from the pause panel. `finish_deadline` is the `race_time` at which it ends.
- The race ends in the tick in which the last player finishes, once all gates have reported and before the next frame is drawn. With one player that is their own finish. `race_time` is then set back from the end of the tick to the exact time of that last finish, so the clock shows it. If time runs out, it is set to `finish_deadline`. A car that finishes in that same tick still counts.
- `results_ready(results: Array[CarResult])` hands over the results once, right after `state_changed`. The winner comes first. A car that has not finished, because time ran out, the computer was still racing when the player finished, or something called `end_race()` early, is not in the list.
- To show such a car, compare the list with `race.get_cars()`, as the [results screen](#results-screen) does. `get_laps(car)`, `get_lap_times(car)` and `Standings.get_position(car)` still say how far it came.

| `CarResult` | Meaning |
| --- | --- |
| `car` | The car. It is gone after a restart, so do not keep it |
| `position` | 1 for the winner |
| `is_draw` | True if another car has the same position |
| `total_time` | Exact time of the finish, in seconds |
| `lap_times` | Seconds per lap. They add up to `total_time`, but not always once each is rounded for display |

The lowest total time wins. Times within `CarResult.DRAW_TOLERANCE`, 10 millionths of a second, are a draw. Cars that draw share the better position and the next car skips the shared ones, so a draw for first gives 1, 1, 3. The order of the nodes decides nothing, except which of two equal cars is listed first. In career a draw pays second place and does not count as a win.

### Time trial

`race.tscn` is the time trial. `TimeTrial` in `race/time_trial.gd` holds its rules in one place: one car, `Race.LAP_COUNT` laps, whatever `race.lap_count` is, and `starter_stats.tres`. `follows_rules(results)` tells whether a finished race kept to them. A race with other cars or stats runs as usual but saves no time.

When the car finishes, Race passes the total to `BestTimes.record()` and puts the answer in `best_time_attempt`, before `results_ready`. It stays null under other rules and when something calls `end_race()` early.

### Versus

`race/versus.tscn` is a race for two players with the starter car. It is an inherited scene of `race.tscn`: the file holds only what differs, which is `Car2` with its `HumanDriver` and the [player](#players) of each car. Everything else, such as the track, the laps and the pause, comes from `race.tscn`, and a change there reaches both.

- To start a mode, load its scene, as the [start screen](#start-screen) does. `Race` needs no mode setting.
- Both cars use `starter_stats.tres` and race `Race.LAP_COUNT` laps, like in the time trial. A test checks it.
- A restart loads the current scene again, so versus stays versus and gets two fresh cars.
- Versus never saves a best time, because two cars do not follow the rules of the time trial. A car that is parked because the track has too few start markers counts too.
- The two cars [bump into each other](#collisions-between-cars).

### Race against the computer

`race/computer_race.tscn` is "Race" on the start screen: player 1 against one computer car, with the same car, stats and laps. Like versus it is an inherited scene of `race.tscn`. `Car2` has a [`ComputerDriver`](#computer-drivers), with the track's `RacingLine`, instead of a `HumanDriver`.

- **The race ends for the player.** A player who finishes first has won, and the results open at once. A computer that is still on its way is listed as "Still racing", with its laps.
- **There is no time limit.** If the computer finishes first, it has won and rolls to a stop, and the player can finish in their own time. The 30 seconds of versus keep a person from waiting for another one. A computer does not mind waiting, and a newcomer should see their own time. Who does not want to finish can restart or leave from the pause panel.
- The parked computer car stays on the road a little beyond the finish line. There is room on both sides.
- Like versus it never saves a best time, and the first button in the results is Rematch.
- If the track is replaced in code, set `racing_line` and `gates` of the computer driver again.

#### Difficulty

The player chooses easy, normal or hard on the start screen. Each level is a `Difficulty` resource in `race/difficulty/`: `easy.tres`, `normal.tres` and `hard.tres`. It sets the "Skill" of the [computer driver](#computer-drivers). The level also sets how much [health](#car-health) every car in the race has. Otherwise the car, its stats and the rules are the same at every level, and the computer never waits for a player or catches up by itself.

| Level | Cornering | Braking | Variation | Lap on the test oval | On the switchback |
| --- | --- | --- | --- | --- | --- |
| Easy | 0.62 | 0.5 | 0.02 | 9.84–10.34 s | 17.45–18.21 s |
| Normal | 0.80 | 0.7 | 0.02 | 8.20–8.47 s | 14.89–15.29 s |
| Hard | 1.00 | 0.9 | 0.03 | 7.82–7.85 s | 13.61–13.75 s |

For comparison, the flat-out autopilot of the lap test takes 8.11 seconds and scrapes through the hairpin. Over three laps on the oval it beats easy by 5.2 to 6.7 seconds and normal by 0.3 to 1.1, and loses to hard by 0.8. Easy is also meant for a cautious beginner: the same autopilot, braking for the hairpin and never above 80% throttle, beats it by 1.2 to 2.7 seconds. These times are without collisions.

- **To change a level**, open its file in the Godot editor and change the values in the inspector. In the [playtest of 2026-12-28](playtests/2026-12-28-career.md) the owner found that the current values feel right. `cornering` does most of the work. Then run the [project check](testing.md#automated-check). `test_difficulty.gd` prints the new times and fails if they left the limits at the top of that file. If the new times are what you want, change the ones that failed:
  - `LAP_RANGES`: the lap times of each level on each layout
  - `BEHIND_FLAT_OUT`: how far each level finishes behind the flat-out autopilot
  - `EASY_BEHIND_CAUTIOUS`: the same for easy and the cautious one. Below 0 a beginner loses
  - `LEAST_GAP`: how far apart the levels are at least. Lower it only if they should be closer together

  Also update the table and the times above.
- **Races differ a little.** In every race the cornering is up to `variation` higher or lower. `ComputerSkill` in `computer_race.tscn` draws it once, when the race opens. Its `random_seed` makes the computer drivers repeatable, with one number for the whole race: it also gives each of them a `random_seed` of its own, unless that is already set. 0, the default, does not.
- **The choice is kept** by `DifficultySettings` in `difficulty.json`, as the `id` of the level. A missing or damaged file means normal. If saving fails, the choice still counts until the game closes, but the screen does not say so. Do not change an `id`: whoever chose that level would be back at normal.
- **The results show the level**, below the table.
- For another level, add a file and put it into `DifficultySettings.LEVELS`.

### Players

A `Player` (`race/player.gd`) is a number and a color, one file per player: `race/player_1.tres` is orange, `race/player_2.tres` blue. The computer has one too, `race/computer.tres`, with the number `Player.COMPUTER` and purple. These files are the only place for these colors. `Player.of(car)` returns the player of a car, or null in the time trial, where a single car needs no marker.

`Player.get_name_of(car)` and `Player.get_color_of(car)` say what to call a car on the screen and in which color. They also work for a car without a player. The sign on the car, `get_mark()`, is the number, or "C" for the computer. Show the name or the mark wherever the color appears.

Whether a car counts as a computer in the [race rules](#finish-and-results) depends on its driver, not on its `Player`.

`car/player_marker.gd` paints `Body` in the player's color, gives it a thin dark outline that keeps overlapping cars apart, and draws the tag above the car. Without a player the car stays yellow. The tag is `top_level`, so it does not turn with the car. It moves in the physics step, after the car, and Godot interpolates both the same way. Its distance depends on the direction of the car, so that it covers as little road as possible. On the test oval it stays inside the view.

The colors of the players and the computer differ from each other, the road, the grass and the track edges for people with normal vision and with each kind of color blindness. `test_player_marker.gd` calculates that, so run it after changing a color.

### Results screen

`ui/results_screen.tscn` opens on `results_ready`. What it shows depends on the number of cars in `race.get_cars()`, not on the mode:

- **One car** gets the title "Results", its lap times with the best lap marked, the total, and the buttons Race again and Menu. If it did not finish, only the buttons.
- **Several cars** get the winner as the title, in its color, or "Draw!". If nobody finished, because something called `end_race()` early, it says "No winner". The first button is called Rematch. The table has one row per car in its color: position, name, laps, total time and best lap. Cars without a player go by the name of their node.
- A car that did not finish comes after those that did. Instead of a total it has "Still racing" if the race ended before the time limit, because the players had finished, and otherwise "Not finished". It has a dash instead of a position, although `Standings` still has one. Several such cars are listed in the order of the standings.
- Four cars still fit above the straight of the test oval.

For both:

- Against the computer, the line `Level` below the table says how good it was. It takes the place of `BestTime`, which such a race does not have.
- For half a second after opening, `GUARD_SECONDS`, it ignores new presses of Enter, Space, Tab, the arrow keys, the mouse, and the A button, D-pad and stick of a controller. The guard counts race ticks, so it waits during a pause.
- The first button has the focus. One press starts a fresh race of the same mode, also while the players still hold their driving keys. The focus comes back to it when the pause panel closes.
- Each time is rounded on its own, so it reads the same as on the HUD, and the total is the finish time. The laps shown can add up to a millisecond or two more or less.
- The last button leads to `menu_path`, the start screen unless a scene says otherwise. The pause panel has the same setting.
- It lies on the infield of the test oval and leaves the straight below free, where the car rolls to a stop. On the switchback it lies on the road.
- The line `BestTime`, between `Times` and `RaceAgain`, says whether this was the first time, a new best or not beaten, with the time to compare with. If saving failed it says so, and the results stay. There is no room for another line above the road.

### Start screen

`ui/start_screen.tscn` offers Career, Race with its level, Time trial, Versus, Controls and Quit and shows the keys of both players. Career comes first and has the focus, because it is the main game for one person. Then come the single races, the other mode for one and the one for two. Career has a row of its own, and below it the buttons are a grid of three rows with two columns. Left and Right move within a row, Up and Down within a column, and Tab goes through all seven row by row. It is a placeholder until the menu of M8.

- Choosing a mode opens its race scene. For another mode, add a button and the path of its scene. A fifth row of buttons does not fit, because it would lie where the Menu buttons are. For the same reason the panel is a little above the middle of the screen.
- Menu in the pause panel and in the results calls `StartScreen.open(tree)`, which unpauses the tree and replaces the race. Use it wherever something leads back, and with a path as the second argument to open any other scene. Nothing of the race is kept, and the mode is not remembered.
- Quit is only on the start screen. Pause and results keep three and two buttons that way, the results have no room for another line, and nobody closes the game by accident during a race.
- The button beside Race shows the [level](#difficulty) of the computer. Each press goes on to the next one: normal, hard, easy. It has a fixed width, so the menu does not jump.
- Escape does nothing on the start screen.
- The Menu buttons and those of the start screen do not overlap, because the second click of a double click on Menu lands on the start screen. A test checks it, so mind it when moving a panel.
- The key list shows the current [keys](#keys). "or controller" appears after them while the player has one.

### Career screen

`ui/career_screen.tscn` shows the balance and every cup with its events: laps, level, and whether each is finished, open or locked. An open event is a button that starts its race. The focus is on the first open event that is not finished, or not won if it is the last of a cup. So after a visit to the garage, one more press starts the next race.

- Locked events are greyed out and cannot get the focus.
- Back, Escape and B lead to the start screen. The Career button in the pause panel and in the results of a career race leads here.
- For half a second after opening, and after its buttons have changed, it ignores clicks, Enter, Space and A, like the controls screen.
- If the career is [unusable](#career), it says so instead of showing events. Try again loads the file again. Start over asks once more, with the focus on Cancel. All other modes still work.
- If the career came from the backup, it says that the last change may be missing, until something is saved again.
- Garage, beside Back, opens the [garage](#garage-screen). It is hidden while the career is unusable.
- There is room for one cup and a little more. With the cups of M7 it needs pages or scrolling.

### Controls screen

`ui/controls_screen.tscn` changes the [keys](#keys) and who gets a single controller. Every change counts and is saved at once, so there is nothing to confirm.

- Pressing a button makes it wait for the new key. Until then no key uses the menu. Escape, any controller button or a click cancels. A refused key is explained, and the button keeps waiting.
- For half a second after opening, `GUARD_SECONDS`, it ignores clicks, Enter, Space and A. Otherwise the second click of a double click on Controls would start changing a key.
- Back, Escape and B lead to the start screen.
- Each action has a row. Fire ([#152](https://github.com/sthefanoc/bora-racing/issues/152)) needs one too, and an [entry](#keys) in `ControlSettings`. The panel takes 622 of the 720 px of height, and one more row 57.

### Menus

Every connected controller works in menus. The D-pad and the left stick move the focus, and A presses the button. Start opens and closes the pause panel and B closes it. B does nothing on the start screen and in the results, so that nobody leaves by accident.

A push of the stick, up, down, left or right, moves the focus by one button. The next push counts only after the stick has come back most of the way. A stick that was already pushed when the menu opened has to come back first too. The panel turns each push into a `ui_` action, such as `ui_down`, which the guard of the results screen stops like a key.

The start screen, the garage, the results screen and the pause panel share their look through `ui/panel_theme.tres`, and the script `ui/menu_panel.gd` on their `Center/Panel`. Use both for a new menu.

The arrow keys, with which player 2 drives by default, also move the focus. A key held since the race only sends repeats, and an open menu panel drops all repeats, so such a key neither moves the focus nor presses a button. Every new press works at once. Holding an arrow key in a menu therefore moves one button and not on through all of them. A new press right after Escape counts as meant for the menu, even if player 2 was still driving.

A key can also stay down while the scene changes. Escape, F3, R and Enter act only when they go down, so they do nothing in the next scene. Driving keys are different on purpose: one that is still down when the countdown ends drives the car, whether it went down on the start screen, before a restart or during the countdown.

## Best times

`BestTimes` in `race/best_times.gd` keeps the best total time per track ID in `best_times.json`:

```json
{
	"best_times_msec": {
		"test_oval": 24455
	},
	"version": 1
}
```

Times are whole milliseconds, as shown on screen, so a run that reads the same as the best one is a tie and not a new best. A file with a time that is not a whole number from 1 to 24 hours counts as damaged.

`BestTimes` has only static functions and reads the file each time. Nothing has to be kept between races, so it needs no autoload.

## Saving files

**Where** `SaveLocation.get_dir()` in `save/save_location.gd` is the only place that names the player's folder, `user://`. Tests and tools [get another one](testing.md#saves-in-tests).

**How** `SaveFile` in `save/save_file.gd` handles one JSON file with a version. Give it a name, a version and a function that checks the data. The [career](#career) uses it too.

`save_data()` returns false if it did not work. It goes through these steps, and a crash between any two leaves the last good save as the file or its backup:

1. Write `name.new.json`, read it back and check it.
2. Rename a damaged file or backup to `name.damaged-1.json`, or the next free number.
3. Rename the current file to `name.backup.json`, replacing the older backup.
4. Rename the new file to `name.json`.

Nothing is renamed onto the current file. On macOS and Linux that would be safe, but on Windows Godot deletes the target first, and a crash right then would lose it.

`load_data()` never changes a file. If the file is missing, damaged or from a newer version, it returns the backup, and an empty dictionary without one. A file from a newer version, or one that cannot be opened, may be fine. It is left alone and nothing is saved until it is gone.

`load_with_source()` does the same, and also says where the data comes from: nowhere because nothing was saved yet, the file, the backup, or nowhere because no file is usable. `set_aside()` renames the file and its backup to `name.kept-1.json` and so on, for a player who chooses to start over.

Before raising a version, teach `SaveFile` to convert older files. Until then they count as damaged.

## Career

`Career` in `save/career.gd` is what the game remembers about a career. `Profile` in `save/profile.gd` loads it from `profile.json` when the game starts, and saves each change. It is an autoload, reached through `Profile.current`. The [career mode](#career-mode) and the [garage](#buying-and-choosing) change it.

| Field | Meaning | Valid |
| --- | --- | --- |
| `version` | Format of the file | 1 |
| `credits` | The balance | A whole number from 0 to 999,999. A reward beyond that stops there |
| `owned_cars` | IDs of the cars | Always includes the starter car, the `id` in `starter_stats.tres` |
| `owned_upgrades` | IDs of the upgrades. Each is bought once and fits every car | |
| `selected_car` | The car for the next race | One of `owned_cars` |
| `equipped_upgrades` | The upgrades in use, whichever car is selected | Only from `owned_upgrades` |
| `finished_events` | Events that were finished at least once | |
| `completed_cups` | Cups whose last event was won | May be missing, see below |

An ID consists of English letters, digits and `_`, does not begin with a digit, and is in a list only once. If anything else in the file is missing or impossible, the whole file counts as damaged. A new career has zero credits, the starter car and nothing else.

**Adding a field** Give it a default value in `_ADDED_LATER` in `career.gd`. A career that was saved without the field gets that value and keeps everything else. `completed_cups` is the first one: without it, no cup counts as won. Raise the version instead if

- no default value is right for the careers that players already have, or the meaning of an old field changes, or
- it would hurt to lose the field. An older copy of the game does not know it and drops it when it saves. It leaves files with a higher version alone.

**Unknown IDs are kept.** An ID that the game does not know, for example from a newer version, is not a mistake and is saved again. So whoever starts a race must not use the selection as it is. [`Loadout`](#buying-and-choosing) compares it with the catalog, and falls back to the starter car and to no upgrade.

**Changing it** `Profile.current.change(edit)` is the only way. `edit` gets a `Career`, changes as much of it as it likes, and returns whether to go on. All of it is saved in one step, so a purchase or a reward cannot happen by half:

```gdscript
var result := Profile.current.change(func(career: Career) -> bool:
	if &"grip_kit" in career.owned_upgrades or not career.spend_credits(60):
		return false
	career.owned_upgrades.append(&"grip_kit")
	return true)
```

| Result | Meaning |
| --- | --- |
| `SAVED` | Done |
| `REFUSED` | `edit` returned false, or left an impossible career. Also after a mistake in the code, which gives an error: `edit` returned no bool, does not take just a career, or changed the profile instead of the career it got |
| `NOT_SAVED` | The file could not be written. Offer to try again |
| `UNUSABLE` | The career could not be loaded, see below. This can also turn out during the change |

After anything but `SAVED` the change did not happen, in memory as well, so the screen never shows credits that are gone after a relaunch. `get_career()` returns a copy to look at. The signal `changed` says when to look again.

**Loading** `load_result` says what came of it:

| Result | Meaning |
| --- | --- |
| `NEW` | Nothing was saved yet, and there is no trace of a career |
| `LOADED` | The usual case, also once a change has been saved |
| `FROM_BACKUP` | The file was missing or damaged. The last change is lost, and the player should be told |
| `UNUSABLE` | There is or was a career, but it cannot be used. If `is_protected` is true, it is from a newer version or it or the save folder cannot be opened right now, so it may be fine |

An unusable career is never replaced by itself: `change()` refuses until the player retries with `load_saved()` or chooses `start_over()`, which renames the old files and keeps them. A file from a newer version makes the career unusable even beside a good backup, because nothing could be saved. If there is neither a file nor a backup, but a file that was set aside as damaged or kept, the career is unusable too: the game may have crashed before it saved a new one. After `start_over()` there is a file again, so the old ones do not matter any more.

If the files get damaged while the game runs, the next change saves the career in memory again. A copy of the game that began as `NEW` has none, so for it the career becomes unusable.

**Two copies of the game** can run at once. `change()` reads the file again first. If the other copy has changed the career, `edit` gets that newer one, so both changes count and the same credits cannot be spent twice. That is why `edit` has to check everything itself instead of relying on what the screen shows. There is no lock: if both save within the same few milliseconds, one change can still be lost.

## Career mode

`career/career_race.tscn` is the [race against the computer](#race-against-the-computer) for one event. `CareerRace.open(tree, event)` opens it. Before anything in the race enters the tree, `CareerRace` puts in the track of the event, its laps and its level, and gives the player's car the [selected car and upgrades](#buying-and-choosing). The computer always has the starter car. The level that the player chose for single races is neither used nor changed. A restart is the same event again.

**Events are data.** An event is a `CareerEvent` file and a cup a `CareerCup` file with its events in order. `CareerEvents.CUPS` lists the cups.

| Field of an event | Meaning |
| --- | --- |
| `id` | Its name in the save. Never change it |
| `title` | The name that players see |
| `track` | The track scene, with at least two start markers |
| `lap_count`, `level` | How long it is and how well the computer drives |
| `has_charging` | Whether the [charging strips](#charge-and-boost) are in use, true unless changed. The first event of a cup is a clean race without them |
| `prizes` | Credits by position, 100 and 60 unless changed. Later positions get nothing |
| `unlocks` | The `id` of the event that opens after this one, also in another cup. The save does not say which events are open: `CareerEvents.is_open(event, career)` works it out from the finished events and won cups. So an event that is added later is open at once to those who did what opens it. The other way around, changing `unlocks` or removing the event before can close an event that a player had opened but not finished |
| `is_open_from_start` | Whether it is open to everyone, as the first event is |

To add an event, make its file and put it into a cup. To add a cup, make its file and add a line to `CareerEvents.CUPS`. No other code changes. Apart from `has_charging`, all events have the same rules so far. The pulse gun needs a field too.

The **Practice Cup** stands in until the Rio cup of M7: First Laps on the test oval at easy and without charging strips, Switchback at normal, and Practice Final with five laps on the oval at hard. The names and laps are first values.

**Finishing pays and unlocks**, won or lost. Winning the last event of a cup wins the cup, and only that opens what comes after the cup. Every event can be driven again, for free, and pays again. A draw for first place counts as a win.

**Once per race.** The results of a career race, `ui/career_results.gd`, make one `CareerReward` when they open. Its `pay()` changes balance, finished events and won cups in a single [change of the career](#career), and does nothing once that has worked. So restarting, racing again, leaving or pressing twice cannot pay again, and a race that is left before the finish pays nothing. If saving fails, nothing has changed. The results say so and offer Try again, and leaving gives the prize up.

The results show the prize, the new balance and what was unlocked. The focus is on Next event after a win, on Race again after a loss, on Career after the last event, and on Try again if saving failed. Race again, Garage and Career share a row, because there is no room for another one. Garage is hidden until the prize is saved, because there is nothing new to spend and leaving gives the prize up.

## Content and storage

Store shared car stats and shop definitions in Godot Resources with stable IDs. Keep current speed, effects and ammo on each car instance. Each city has a stable ID (for example, `sao_paulo`), a display name (São Paulo) and an ordered list of event IDs. Save IDs so changing a display name preserves progress. Event data references a track scene, rules, lap count and unlock ID.

### Cars and upgrades

`Catalog` in `garage/catalog.gd` lists everything that can be owned. Every item is a `ShopItem` with an ID, a title, a short description and a price in credits. `find_car(id)` and `find_upgrade(id)` return null for an unknown ID, because a save can name an item that no longer exists.

| Item | ID | Price | Effect |
| --- | --- | --- | --- |
| Starter car | `starter` | 0 | `car/starter_stats.tres`, the car of all other modes |
| Lightweight car | `lightweight` | 240 | `car/lightweight_stats.tres`: 350 px/s instead of 360, acceleration 320 instead of 240, `steer_rate` 4 instead of 3.5, `wall_speed_loss` 0.9 instead of 0.8, `max_health` 70 instead of 100. The grip is the same |
| Grip kit | `grip_kit` | 60 | 15% more `lateral_grip` for any car |

- **Another car** needs a `CarStats` file, a `CarModel` file with its shape, and a line in `Catalog.CARS`. **Another stat upgrade** needs an `Upgrade` file and a line in `Catalog.UPGRADES`. Its `factors` name the numbers of `CarStats` and what to multiply them by. Neither needs other code, only a line in the price test in `test_catalog.gd`. Let Godot create the files, so that each gets its own UID.
- **Stats with upgrades** come only from `CarModel.get_stats(upgrades)`. It always returns a copy, so the shared files never change. An upgrade counts once, even if it is in the list twice. The garage shows these numbers and the race drives with them.
- **`CarModel.apply_to(car, upgrades)`** gives a car those stats and the shape of the model. Color, tag and driver stay. Every shape fills the same 28 × 14 px collision rectangle, so no car is easier to hit or fits through a smaller gap.
- **Time trial, versus and Race do not use the catalog.** They keep the stats of `car.tscn`. `TimeTrial.follows_rules()` accepts only the shared starter file itself, so a car from `apply_to()` never saves a best time, not even the starter without upgrades.
- **The kit works above 200 px/s only** with the starter, and above 175 px/s with the lightweight car. Below that `steer_rate` limits the turning, so slow turns feel the same. The gain then grows gradually to 15% at top speed.

The lightweight car picks up speed quicker and turns tighter in slow bends, but its top speed is lower. More grip is what the kit is for. Alone on the road, for a whole race with the start, a fast driver is 0.3 to 0.4 seconds faster with the starter on both layouts, and the easy computer, which is slow in every bend, is 0.3 to 0.4 seconds faster with the lightweight car. The normal computer is even, and so is a simulated careful player who uses the arrow keys and is slow only in tight bends. On twistier tracks the lightweight car gains more, and on long straights the starter. Along walls the lightweight car keeps less speed, but picks it up again quicker, so a short scrape costs both about the same.

`test_garage_cars.gd` drives all cars on both layouts, with and without the kit, and prints the lap times. It fails if a car is not clearly the best choice for at least one layout and level, so no car can be the best everywhere. After changing a value on purpose, compare the printed times.

### Buying and choosing

`Garage` in `garage/garage.gd` is the only place that buys items or changes what the player races with. Each function takes an ID, makes one [change of the career](#career), and returns a `Garage.Result`.

| Function | What it does |
| --- | --- |
| `buy(id)` | Takes the price, adds the item and **puts it to use at once**: a car is selected, an upgrade is equipped |
| `select_car(id)` | Chooses an owned car |
| `equip(id)`, `remove(id)` | Begins or stops using an owned upgrade. There is one list for the whole career, whichever car is selected |

| Result | Meaning |
| --- | --- |
| `DONE` | It happened and is saved, or it already was as wanted. Then nothing is written |
| `UNKNOWN_ITEM` | The catalog has no such item, or it is the wrong kind, such as a car to equip |
| `ALREADY_OWNED`, `NOT_ENOUGH_CREDITS` | Only from `buy()` |
| `NOT_OWNED` | Only owned items can be used |
| `NOT_SAVED` | The file could not be written. Trying again may help |
| `CAREER_UNUSABLE` | The career could not be loaded. Offer to retry or to start over |

After anything but `DONE` the career is as before. The checks run on the saved career and not on what the screen shows, so a fast second press or another copy of the game cannot pay twice.

**Why at once** Whoever buys something expects to race with it next. A purchase that waits to be equipped would look broken. One press goes back to the old car or takes the upgrade off.

**For the garage screen** `Garage.get_offers(career)` returns every item, cars first, with its state: `TOO_EXPENSIVE` with the `missing_credits`, `AVAILABLE`, `OWNED` or `IN_USE`. It only looks, so drawing the screen never buys anything. Call it again when `Profile` emits `changed`. If the career is unusable, `get_career()` is a new one, so check `load_result` first.

**For the race** `Loadout.from_career(career)` in `garage/loadout.gd` holds the selected car and the equipped upgrades. `apply_to(car)` turns a car into it, and `get_stats()` returns its numbers. Unknown IDs are left out, and the starter car replaces an unknown car. The career keeps them, except that choosing or buying another car replaces an unknown selected one. A loadout does not follow later changes, so a race keeps the one it began with.

### Garage screen

`ui/garage_screen.tscn` shows everything in the catalog, with the balance, the state of each item in words, and what the item in focus would change. `GarageScreen.open(tree)` opens it. The career screen and the results of a career race have a button for it. Back, Escape and B lead to the career screen.

- **Buying takes two presses**, because credits cannot come back. The first one asks, and shows the balance that would be left. After any press on an item, that item ignores more of them for half a second, so a double press neither buys nor takes something off again. Moving away, Escape or B cancels, and so does a career that changed meanwhile.
- **Selecting, equipping and removing take one press**, and one more undoes them.
- **Opening** works like the controls screen: for half a second presses do nothing. The focus begins on the car in use, where a press costs nothing.
- **If saving fails**, nothing changes and the next press tries again, without asking a second time. Only if another copy of the game changed the career meanwhile does it ask again. If saving fails twice in a row, the screen advises a restart, because a file from a newer version cannot be replaced while the game runs.
- **With an unusable career** the screen only says so, points to the career screen, which can try again or start over, and offers Back.
- **Pointing at an item with the mouse** gives it the focus, so its details show without a click.
- **More items** need no change here. The list scrolls, and a test opens it with eight.
- **The panel is full.** It takes 688 of the 720 px of height. Make room before adding anything that makes it higher, such as another rating or something for the [pulse gun](https://github.com/sthefanoc/bora-racing/issues/151).

**Before and after** `Loadout.switch_to(item)` is what the player would race with after choosing the item, together with the upgrades in use. `CarRatings` turns the numbers of `get_stats()`, the same that the race drives with, into ratings from 0 to 100. Higher is always better. A test compares the shown ratings with those of a car that is ready to race. Another one fails if a new item goes beyond 100; then raise what counts as 100 in `car_ratings.gd`.

| Rating | From | 100 is |
| --- | --- | --- |
| Top speed | `max_speed` | 500 px/s |
| Acceleration | `acceleration` | 400 px/s² |
| Grip in bends | `lateral_grip` | 1000 px/s² |
| Speed kept in scrapes | 1 − `wall_speed_loss` × 0.71, along a wall at 45° | All of it |
| Health | `max_health`, so the rating is the health in a race on normal | 100 |

### What is saved

The [career](#career) is in `profile.json`. If loading or saving it fails, show a retry option. Best times stay in their own file, so a problem with one does not affect the other.

Limits of what is saved today:

- **Best times know only the track.** After a change to the car stats or to a layout that keeps its `id`, the old times stay, and may be impossible to beat. Decide then whether to give the layout a new `id` or to drop the old times.
- **No lock.** Two copies of the game that run at once share the files, and one can undo what the other saved. For best times that is acceptable. The career [reads its file again](#career) before each change.
- **A crash is a killed program, not a power cut.** Nothing forces the data onto the disk, so a power cut can lose or damage more than the last save.

Never store mutable player data in the project folder.
