# Bora Racing roadmap

Each BR identifier represents one GitHub issue, created as its milestone approaches, and, apart from the [shared pull requests](#shared-pull-requests), one focused PR. Keep IDs stable when reordering work. GitHub tracks live status and [progress](progress.md) summarizes it. The [playable build checklist](backlog.md) groups tasks by what a player can try. Its section numbers are independent of milestone IDs.

Use [game design](design.md) for rules, [architecture](architecture.md) for interfaces and [testing](testing.md) for evidence. For test-only tasks, commit reproducible scenarios, fixtures or a playtest report. Record failures honestly and open follow-ups.

## Dependency guide

### Shared pull requests

These tasks edit the same files or cannot be checked apart, so each group ships as one PR.

- BR-001 + BR-003
- BR-002 + BR-005
- BR-010 + BR-015
- BR-012 + BR-014
- BR-020 + BR-021 + BR-022
- BR-025 + BR-027 + BR-028
- BR-030 + BR-031 + BR-032
- BR-033 + BR-034
- BR-040 + BR-041
- BR-042 + BR-043
- BR-046 + BR-047
- BR-052 + BR-053 + BR-054 + BR-055
- BR-061 + BR-062

### M0 and M1 order

Tasks in braces can run in parallel.

```text
M0   001+003 → {002+005, 004, 006}
     006 → 007
     009 last; 008 at any time

M1   010+015 → {011, 012+014}
     012+014 → 013 → 016 → informal owner drive → 017 → 023 → 024
     020+021+022 alongside the car work, finished before 016
     018 and 019 after 011, 013 and 020, merged one at a time
```

The informal drive also needs BR-011 for keyboard control. BR-024, the recorded playtest, needs BR-018 and BR-019 too. In M0 and M1 only BR-001/003 and BR-011 edit `project.godot`.

### Later milestones

- BR-010 now includes the minimal driver interface from BR-052, so human and AI drivers share it from the start. BR-052 keeps the AI-facing part.
- BR-026 places any number of cars on the grid. BR-042 is only the multiplayer use of it.
- BR-038 introduces a small, versioned, atomic JSON save helper. BR-064 and BR-065 reuse it. Before any save exists, give the tests their own save location: they currently share the real `user://` folder, so they could overwrite a player's saves.
- M3, M4 and M5 were promoted to `production` together in one pull request, as the owner decided on 2026-12-28. M6 work is not part of it.
- M6 starts with #92, then #145. Both need to know who hit whom, where and how hard. A pulse costs health too, so build one way to take health that BR-085 can use.
- Do BR-081 together with BR-083. Avoid a general weapon framework before a second weapon needs one.
- A boost of 25% for 0.5 seconds gains at most about 45 px at 360 px/s. Tune the charging detour and boost together in BR-078 and BR-079 so the detour can pay off.
- BR-128 is release verification of the recovery built in BR-065.
- Do a trial export with BR-131 and BR-132 after M2, to find export problems early.

Use a minimal test menu until M8. Build the first Rio course and the relevant parts of BR-090–095 alongside career and combat so the first cup can be tested early. Establish BR-117 and BR-124 before producing final assets.

## M0 · Project foundation

### M0.1 · Development environment

- BR-001 · Initialize the Godot 4 project under game/
- BR-002 · Establish directory and naming conventions
- BR-003 · Configure rendering, resolution and window scaling
- BR-004 · Configure development tools and debugging

### M0.2 · Engineering standards

- BR-005 · Validate agent guidance and document GDScript conventions
- BR-006 · Set up automated tests with a sample passing test
- BR-007 · Configure GitHub Actions for project validation
- BR-008 · Add contribution guidelines and PR templates
- BR-009 · Verify and document local setup and build steps

**Exit check** A fresh checkout launches and automated validation passes.

## M1 · Driving prototype

### M1.1 · Vehicle foundation

- BR-010 · Create a reusable car scene
- BR-011 · Map player input actions
- BR-012 · Implement acceleration and coasting
- BR-013 · Implement steering and rotation
- BR-014 · Implement braking and reverse
- BR-015 · Expose configurable vehicle statistics

### M1.2 · Vehicle physics

- BR-016 · Handle wall collisions
- BR-017 · Tune grip and lateral movement
- BR-018 · Reset and recover a stranded vehicle
- BR-019 · Add a driving debug overlay

### M1.3 · Test environment

- BR-020 · Build an oval test track
- BR-021 · Add track boundaries
- BR-022 · Frame the circuit with a fixed overhead camera
- BR-023 · Add driving regression tests and playtest instructions
- BR-024 · Record the first driving playtest

**Exit check** A player completes three circuits, brakes, reverses and recovers from impacts without relaunching. Record the owner's handling feedback.

## M2 · Race system

### M2.1 · Race lifecycle

- BR-025 · Implement race states
- BR-026 · Place cars on the starting grid
- BR-027 · Add the starting countdown
- BR-028 · Track race time
- BR-029 · Support pause, resume and restart

### M2.2 · Race progression

- BR-030 · Validate directional checkpoints
- BR-031 · Count laps per driver
- BR-032 · Reject invalid finish crossings
- BR-033 · Determine winners and draws
- BR-034 · Collect race results

### M2.3 · Race interface

- BR-035 · Display race information on the HUD
- BR-036 · Show results and restart options
- BR-037 · Add time trial mode
- BR-038 · Persist local best times
- BR-039 · Test race progression and invalid laps

**Exit check** A valid three-lap time trial saves a best time. Skipped gates and reverse crossings never award laps.

## M3 · Local multiplayer

### M3.1 · Multiple players

- BR-040 · Separate input routing from driver identity
- BR-041 · Support simultaneous keyboard controls
- BR-042 · Spawn multiple cars
- BR-043 · Distinguish players with colors and numbers
- BR-044 · Handle collisions between cars

### M3.2 · Multiplayer racing

- BR-045 · Add local versus mode
- BR-046 · Track each player's progress independently
- BR-047 · Display live standings
- BR-048 · Add versus results and rematches
- BR-049 · Detect and assign controllers. Gamepad triggers need a deadzone, because any brake above 0 beats the throttle
- BR-050 · Allow rebinding controls
- BR-051 · Record multiplayer regression and playability tests

**Exit check** Two people can race and rematch on one screen with independent inputs. Defer four players and split-screen.

## M4 · Computer opponents

### M4.1 · AI driving

- BR-052 · Define shared driving commands for human and AI drivers
- BR-053 · Store racing lines per circuit
- BR-054 · Navigate waypoints
- BR-055 · Control steering and throttle
- BR-056 · Anticipate corners and brake
- BR-057 · Recover stuck AI cars

### M4.2 · Competitive racing

- BR-058 · Include AI drivers in race progression
- BR-059 · Configure AI difficulty
- BR-060 · Avoid obstacles and opponents
- BR-061 · Automate AI race simulations
- BR-062 · Report completion rates per track

**Exit check** Run ten races per available layout. Record finishes and investigate any AI that needs human intervention.

## M5 · Career and garage

### M5.1 · Player progression

- BR-063 · Define the player profile schema
- BR-064 · Save and load local profiles
- BR-065 · Validate saves and recover backups
- BR-066 · Award race rewards exactly once
- BR-067 · Manage credit balances
- BR-068 · Unlock events and persist progression

### M5.2 · Vehicle upgrades

- BR-069 · Define the vehicle catalog
- BR-070 · Define the upgrade catalog
- BR-071 · Validate purchase transactions
- BR-072 · Track vehicle ownership and selection
- BR-073 · Apply equipped performance upgrades
- BR-074 · Build the garage interface
- BR-075 · Compare vehicle stats before purchase
- BR-076 · Test economy and persistence regressions

**Exit check** Earn credits, buy and equip an upgrade, relaunch and verify the balance and loadout.

## M6 · Arcade combat

### Collisions and health

Requested by the owner. These come first and have issue numbers instead of BR IDs.

- [#92](https://github.com/sthefanoc/bora-racing/issues/92) · Make collisions between cars cost speed by position and direction
- [#145](https://github.com/sthefanoc/bora-racing/issues/145) · Add car health, with an explosion and a respawn

### M6.1 · Energy and boost

- BR-077 · Track vehicle charge
- BR-078 · Add charging strips with per-lap limits
- BR-079 · Implement temporary speed boosts
- BR-080 · Display charge on the HUD

### M6.2 · Weapons

- BR-081 · Define reusable weapon behavior
- BR-082 · Purchase and equip weapons
- BR-083 · Implement the pulse gun
- BR-084 · Handle projectile collisions
- BR-085 · Apply temporary slowdown
- BR-086 · Enforce hit immunity
- BR-087 · Add shot and impact feedback
- BR-088 · Teach AI drivers to use weapons
- BR-089 · Test combat rules and balance

**Exit check** Verify that hits cost speed and health fairly, and that a car without health explodes and comes back without gaining progress. Verify boost and fire spend charge correctly, immunity prevents repeated hits and versus equipment is equal.

## M7 · Brazilian city worlds

### M7.1 · World architecture

- BR-090 · Define city, championship and event resources
- BR-091 · Configure reusable track layouts
- BR-092 · Build city selection
- BR-093 · Track championship progression
- BR-094 · Unlock cities after final victories
- BR-095 · Support environmental and surface effects

### M7.2 · Rio de Janeiro

- BR-096 · Establish the waterfront visual theme
- BR-097 · Build the Copacabana introductory circuit
- BR-098 · Build the Rio combat circuit
- BR-099 · Build the Rio final
- BR-100 · Validate Rio routes, AI and progression

### M7.3 · São Paulo

- BR-101 · Establish the urban avenue visual theme
- BR-102 · Build the São Paulo introductory circuit
- BR-103 · Build the São Paulo combat circuit
- BR-104 · Build the São Paulo final
- BR-105 · Validate São Paulo routes, AI and progression

### M7.4 · Salvador

- BR-106 · Establish the hillside and cobblestone visual theme
- BR-107 · Build the Salvador introductory circuit
- BR-108 · Build the Salvador combat circuit
- BR-109 · Build the Salvador final
- BR-110 · Validate Salvador routes, AI and progression

**Exit check** Play all nine events with the starter car and verify city unlocks survive a restart.

## M8 · Presentation and polish

### M8.1 · User experience

- BR-111 · Build the main menu
- BR-112 · Add mode selection
- BR-113 · Build the settings menu
- BR-114 · Persist audio and display preferences
- BR-115 · Teach controls during onboarding
- BR-116 · Improve accessibility and readability

### M8.2 · Art and audio

- BR-117 · Define the visual style guide
- BR-118 · Create original car artwork
- BR-119 · Add engine and driving audio
- BR-120 · Add collision and combat sounds
- BR-121 · Add background music
- BR-122 · Implement gameplay effects
- BR-123 · Add menu transitions and feedback
- BR-124 · Maintain asset attribution and license records

**Exit check** A new player can start a race without coaching, distinguish drivers and adjust audio. Check all asset credits.

## M9 · Release preparation

### M9.1 · Stability and performance

- BR-125 · Profile representative races
- BR-126 · Resolve measured performance bottlenecks
- BR-127 · Run gameplay regression tests
- BR-128 · Test corrupt saves and recovery
- BR-129 · Validate offline play
- BR-130 · Record a full career playthrough

### M9.2 · Distribution

- BR-131 · Configure macOS export
- BR-132 · Configure Windows export
- BR-133 · Automate release builds
- BR-134 · Validate standalone apps on both platforms
- BR-135 · Prepare release notes and installation instructions
- BR-136 · Prepare the first release candidate

**Exit check** Verify standalone offline play on macOS and Windows. Obtain explicit approval before publishing.
