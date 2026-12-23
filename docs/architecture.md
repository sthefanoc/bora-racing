# Technical plan

Use Godot 4 and GDScript. The built-in 2D editor lets us place walls, start positions and checkpoints visually. A single fixed view avoids managing camera separation. Begin at 1280 × 720 with proportional scaling and keep important information inside the frame.

## Scene structure

Build only the pieces needed by the current milestone.

```text
Race (Node2D)                    owns race state, clock and results
  Track (Node2D)                 one interchangeable scene per layout
    Walls (StaticBody2D)         collision shapes along both edges
    Starts (Marker2D children)   one per driver
    Gates (Area2D children)      ordered checkpoints and finish line
    RacingLine (Path2D)          optional guide for computer drivers
  Cars (Node2D)                  instances of Car.tscn
    Car (CharacterBody2D)        movement and collision response
      Polygon2D                  replace with original sprite later
      CollisionShape2D           slightly smaller than the body
  HUD (CanvasLayer)              countdown, laps, charge and results
```

## Driving

Define separate Input Map actions such as p1_left and p2_left. Each human or computer driver supplies steering from −1 to 1, throttle, brake and pressed actions to the same car script. Bind each controller to one player. Use [Godot's 2D movement guide](https://docs.godotengine.org/en/stable/tutorials/2d/2d_movement.html) for the physics API.

In each physics tick, move signed speed toward 360 pixels/second under throttle, toward zero when coasting, or toward −100 under braking after stopping. Try acceleration 240, coast drag 120 and braking 480 pixels/second squared. Multiply rates by elapsed seconds. Scale steering up to 3.5 radians/second by speed 100, reversing steering when backing up. Set velocity to the rotated right vector times speed. Call move_and_slide() once without multiplying velocity by time again. Reduce speed after head-on impacts. Begin with cars passing through one another to isolate steering.

For the computer driver, aim at a point ahead along the racing line and slow down for large heading errors. Track progress locally along the curve to avoid jumping to a nearby parallel lane. If stuck for three seconds, reset to the last valid checkpoint facing forward.

## Race rules

Countdown → Running → Results. Freeze controls and timer outside Running. Start just behind the finish line expecting checkpoint 1. A gate signals its ID and car to Race. Accept only the expected ID and a positive dot product between velocity and the gate's forward arrow. Require checkpoints 1, 2 and 3 before finish, then increment completed laps and expect 1 again. Keep progress per car. First to three wins. Compare crossing times within the physics tick for close finishes and allow a draw for identical times. A draw pays second place and does not count as a win.

## Content and storage

Store shared car stats and shop definitions in Godot Resources with stable IDs. Keep current speed, effects and ammo on each car instance. Each city has a stable ID (for example, `sao_paulo`), a display name (São Paulo) and an ordered list of event IDs. Save IDs so changing a display name preserves progress. Event data references a track scene, rules, lap count and unlock ID.

Keep career state in a Profile autoload once the garage exists. Save version, credits, owned IDs, selected loadout, unlocked events and best times in [user://](https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html)profile.json. Validate types, nonnegative balances and known IDs on load. Write a temporary file, verify it, preserve the previous valid file as backup and replace the main file. On failure show a retry option. Preserve unreadable files for recovery.

Apply rewards once on entering Results in career. Save balance and unlocks together. Purchases check ownership and funds before changing both inventory and balance. Keep menu redraws free of transactions. Never store mutable player data in the project folder.
