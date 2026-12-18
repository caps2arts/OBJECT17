# OBJECT17 — Observation Protocol

## Game concept

OBJECT17 is a first-person 3D psychological survival horror game built in Godot using GDScript. The player explores a dark research facility, restores power, operates surveillance equipment and avoids a creature called the Warden in order to reach the evacuation elevator.

## Current progress

- [x] First-person movement, mouse look, sprinting, crouching and stamina.
- [x] Flashlight with limited battery charge and replaceable batteries.
- [x] Item collection, inventory, keycards, keys and readable documents.
- [x] Interactive doors, a fuse-based power restoration puzzle and a generator.
- [x] Surveillance terminal with two switchable camera feeds.
- [x] Warden enemy that stops when observed and pursues the player when they look away.
- [x] Two control panels that power the evacuation elevator, a capture state and an escape ending.
- [x] Manual saving and loading, sound effects and graphics presets.
- [ ] Full facility exploration: the current route is playable, but two doors in Sector B remain sealed.
- [ ] More detailed character animations: body-part movement is implemented, but individual finger animation is not.
- [ ] Testing on additional computers: the development build has been tested locally, but independent testing on other PCs is still pending.

## Prototype screenshots

![The Warden in the corridor](play_warden.png)

*Screenshot 1: The Warden freezes in the corridor while the player is looking directly at it. The HUD shows its observed state.*

![Laboratory B-01](play_lab.png)

*Screenshot 2: The player explores laboratory B-01, one of the rooms containing equipment needed to restore elevator power. The HUD indicates that the Warden is moving.*

## How one feature works

**Feature: The Warden's observation-based movement.**

- **File:** `scripts/game/warden.gd` (inside the Godot source archive)
- **Function:** `hunt(dt, player, cameras, relays)`

When the player enters the area beyond Gate 17, `scripts/game/wing.gd` activates the Warden and calls `hunt()` during gameplay. The function checks whether the player can see any of three points on the Warden's body. The `sees()` function in `scripts/game/surveillance.gd` checks the camera's viewing frustum and uses a physics ray to detect obstacles. If the Warden is visible, `frozen` becomes `true`, and the function returns before applying movement. Otherwise, unless temporarily stunned, the Warden follows a route towards the player using an AStar3D navigation graph when needed. It can capture the player at close range. The player sees the Warden stop when observed and advance when they turn away; the HUD indicates its current state.

**Predicted change:** If the initial pursuit speed in `hunt()` is increased from `2.1` to `3.0`, the Warden will move faster when no control panels are active. This will give the player less time to escape after looking away, without changing the observation rule.

## Semester 2 roadmap

| Feature | Description | Priority |
| --- | --- | --- |
| Facility expansion | Open the sealed doors and create additional rooms with new exploration objectives. | High |
| Psychological horror events | Introduce changing lights, environmental disturbances and scripted scares. | High |
| Warden improvements | Refine pursuit behavior, movement animations and encounter balancing. | High |
| Story and atmosphere | Add more readable documents, environmental storytelling and ambient audio. | Medium |
| Performance and playtesting | Test on different PCs and improve performance, accessibility and usability based on feedback. | Medium |
