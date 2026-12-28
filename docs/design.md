# How a race works

All numbers below are starting values for playtests.

Miniature cars race on fictional circuits inspired by Brazilian cities. Keep the geography recognizable from above and simplify the streets so players can read the next turn at speed.

Each course has a painted charging strip on the longer route around one bend. Crossing it grants one charge, capped at two. Spend a charge on a brief boost or fire an equipped pulse gun. This gives the trailing driver a reason to take a different line. Add the strip only after basic racing works.

## Hits and health

A collision between cars costs speed, depending on who drove into whom and where ([#92](https://github.com/sthefanoc/bora-racing/issues/92)). The car that hits from behind pays clearly, the one in front nothing. A car hit in the side loses more than one hit from behind. The numbers still need a drive with two people. The [architecture](architecture.md#collisions-between-cars) has them.

Each car has health ([#145](https://github.com/sthefanoc/bora-racing/issues/145)). The owner approved these starting values and rules on 2026-12-28, but has not played them yet:

- The starter has 100, the lightweight car 70. Easy multiplies that by 1.5, normal by 1 and hard by 0.7, for every car in the race. Versus uses normal.
- Hard hits with walls and cars cost health, once per contact. The harder the hit, the more it costs: driving straight into a wall at full speed takes 45. Light scrapes and leaning on each other cost nothing. A driver without hard hits never explodes. A sloppy one does so about once per race on normal: rarely on the oval, once or twice on the Switchback.
- Low health does not slow a car down. At zero it explodes, and about a second later it stands on the road close by, with full health and 1.5 seconds without damage. It gains no lap progress.
- The time trial has no health, so best times stay comparable.

Ramming must never be the best tactic: whoever drives into someone pays at least a fair share.

## Modes

- Race is one player against one computer car with the same car, over three laps. It ends when the player finishes, however long that takes. The computer drives at one of three levels, easy, normal or hard, which change only how well it drives. No best time.
- Time trial uses one car, three laps and a local best time. Disable weapons and use stock stats so runs are comparable.
- Local versus uses two players, one fixed overhead view and identical equipment chosen before the race. No career rewards. Players share one keyboard or use up to two controllers.
- Career uses one human and initially one computer car. Finish a race to earn credits, visit the garage and replay or advance. Everything runs locally.

Players can change the driving keys. These are the defaults:

| Action | Player 1 | Player 2 |
| --- | --- | --- |
| Accelerate / brake then reverse | W / S | Up / Down |
| Turn | A / D | Left / Right |
| Boost / fire | Q / E | Comma / Period |

On a controller: right trigger, left trigger, and the left stick or D-pad to turn. The first controller is player 1's. With only one, whoever plays alone gets it. For versus the players choose, and if that is player 2, the first of two is player 2's as well. X boosts. Fire has no button yet; the right bumper is suggested.

Escape, or Start on a controller, pauses everyone. So does losing the controller someone is driving with. Offer resume, restart and the way back to the menu, where the game can be closed. Paint each car in its player's color and show a marker with the player's number above it. The computer's car is purple, with a C. Keep the whole course visible even when players are on opposite sides.

## Progression

Each world represents one Brazilian city and hosts a three-event cup. A phase is one event within it. Each cup starts with a clean race, then a combat race on a revised route, then a final combining both skills. Finish to unlock the next event. Win the final to open the next world. Allow retries without an entry fee.

### Proposed first tour

| City world | Circuit inspiration | Driving challenge |
| --- | --- | --- |
| Rio de Janeiro | Copacabana beachfront, wave-pattern paving and palm trees | Take a wide seaside bend to charge or hug the inside for a shorter lap |
| São Paulo | Downtown avenues, viaducts and painted concrete pillars | Brake after a long straight for a tight sequence of turns |
| Salvador | Colorful façades and cobbled streets inspired by Pelourinho | Choose between a tight cobbled shortcut with less grip and a smooth sweeping route |

In Rio’s opening race, follow the promenade and learn to spend a charge on the return straight. The second event opens a side street and enables pulse guns. The final joins both routes so drivers must decide whether to spend their last charge on a shot or save it for the sprint home.

Future cups could explore Manaus, Brasília, Florianópolis, Gramado and Foz do Iguaçu. Give each city a distinct driving decision before adding it to the tour.

Start with zero credits. Award 100 for first and 60 for second. A permanent grip kit costs 60, a pulse gun 100 and an alternate lightweight car 240. After one loss the player can improve handling immediately or save for a gun. Show the before and after stats before purchase. One purchase per item per profile. Make the starter car capable of winning every event.

A boost adds 25% speed for 0.5 seconds. A pulse travels straight, disappears at a wall or after one second and slows the first rival hit by 30% for 0.6 seconds. It also costs that rival [health](#hits-and-health), as the owner decided on 2026-12-28. The suggested starting value is 15, which the owner has not approved yet ([#154](https://github.com/sthefanoc/bora-racing/issues/154)). Give the target one second of immunity after recovery. Slowdowns do not stack. A pulse can make a car explode, but the car comes back, so nobody is eliminated. Start each race with zero charge. One strip award per lap. An explosion keeps the charge. The time trial has no strips, charge or boost ([decision 0007](decisions/0007-charge-and-boost.md)).

Defer online services, split-screen, four drivers, a track editor and complex damage, such as damaged parts, visible dents and paid repairs. Reconsider split-screen if cars become too small to read on the intended display.
