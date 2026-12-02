---
title: Basic combos and command inputs
system: combat-inputs
priority: P0
milestone: M0 (inputs, movement), M1 (full command list)
status: draft
issue: 24
sources:
  - https://elwiki.net/w/Commands
  - https://elwiki.net/w/Rena
  - https://elwiki.net/w/Trapping_Ranger
  - https://elwiki.net/w/Night_Watcher
  - https://elwiki.net/w/UI_Guide
  - https://elwiki.net/w/Skills
---

# Basic combos and command inputs

> Tracking issue: [#24](https://github.com/asty8926/side-scrolling-game/issues/24) · Milestone epic: [#35](https://github.com/asty8926/side-scrolling-game/issues/35)

## Notation used in all docs

ElWiki writes commands with key icons. We use this text notation everywhere (issues, data files, code comments):

| Notation | ElWiki icon | Meaning (character facing right) |
|---|---|---|
| `Z` | ![Z](../images/input-icons/Z.png) | Primary attack key (Rena: kicks). AZERTY physical key: **W** |
| `X` | ![X](../images/input-icons/X.png) | Secondary attack key (Rena: arrows / Erendil). Same physical key on AZERTY: **X** |
| `→` / `R` | ![R](../images/input-icons/R.png) | Right arrow (forward). Hold = walk |
| `←` / `L` | | Left arrow (backward) |
| `↑` / `U` | ![U](../images/input-icons/U.png) | Up arrow = jump (one platform of height) |
| `↓` / `D` | | Down arrow = drop through platform / down-variants |
| `>>` / `→→` / `DR` | ![DR](../images/input-icons/DR.png) | Double-tap forward = **dash/run** |
| `<<` / `DL` | | Double-tap backward = dash backwards (turns the character around) |
| `>>↑` / `DRU` | ![DRU](../images/input-icons/DRU.png) | Jump while dashing ("dash jump") |
| `↑↑` / `UU` | ![UU](../images/input-icons/UU.png) | Double jump (Rena has one) |
| `↑Z`, `↑X` | ![UZ](../images/input-icons/UZ.png) | Press Up together with the attack key at the end of a string (launcher / up-variant) |
| `HoldZ` | | Hold the key |
| `(pause)` | | Wait briefly before the next input |
| `Z Z Z` | | Successive presses, each continuing the string |

Asty writes the same moves in AZERTY letters: **`W` = `Z`**, so his `WWW<<>` is ElWiki's `ZZZ<<>` and his `>>WX` is ElWiki's `>>ZX` (→→ZX).

## What it is in Elsword

From ElWiki "Commands" (short quotes):

- "Commands are the basic moves that can be executed by characters... All commands use a combination of the [→], [←], [↓], [↑], [Z] and [X] keys."
- Commands that cost no MP "tend to be used to quickly restore it instead" (see [08-mp-economy.md](08-mp-economy.md)).
- Movement: hold → / ← to walk; "tapping the respective key twice... will cause you to start running faster." Jump `↑` moves you "up by a single platform in height", and "most dungeon layouts are essentially layered in height by multiple platforms exactly one jump apart." `↓` on a platform drops down. A "high jump" exists by tapping `>>↑` then `←` quickly.
- Dash commands ("Dash" / "Dash Jump" commands) can only be performed while dashing or after jumping during a dash.
- Some commands **pass through** enemies (e.g. Elsword's `>>ZZZ`), which is a movement tool, and ElWiki's KD table marks those as type **P** (pass).
- ElWiki's Hitstun/Launch/Knockback subsections on the Commands page are **empty stubs** ("Explanation of hitstun and its various intensities."), so there is no official data on hitstun durations.

### Rena (base) command list, verbatim damage from ElWiki

All percentages are of physical/magical attack. "(nMP)" next to arrows is most likely the arrow's **MP cost** (the Rena page says "As Rena's arrows require MP, Rena can also regenerate MP"; the table itself does not label the column, so treat as to-verify). Kicks cost nothing and, like all hits, give MP. See [08-mp-economy.md](08-mp-economy.md).

| Command | Description (ElWiki, shortened) | Damage per input |
|---|---|---|
| `ZZZZ` | "Basic 4 kick combo that launches enemies away on the final hit." | 163% / 201% / 249% / 339% |
| `ZZZ↑Z` | 3 kicks, "followed by an upper kick that launches the target." | 163 / 201 / 249 / 320% |
| `ZZZX` | 3 kicks, "followed by a quick dodge behind targets and an arrow shot that knocks down." | ... / X 380% Mag (6MP) |
| `XXXX` | 2 arrows, backflip + 2 arrows, final shot that knocks down. Arrows pierce one target. | 261 (2MP) / 295 (3MP) / 165x2 (6MP) / 468 (3MP) |
| `XXX↑X` | ... ends with an upward 3-arrow shot. | last: 123% x3 (15MP) |
| `XXX↓X` | ... ends with a downward 3-arrow shot. | last: 123% x3 (12MP) |
| `↑Z` | Single jump kick. | 176% |
| `↑X` | Jump arrow "without knocking down". | 272% Mag (2MP) |
| `>>ZZ` | "Slide to kick and launch the target." | 173% / 228% |
| `>>X` | "Dodge behind targets and shoot an arrow." (pass-through hit added 2019) | 100% Phy + 278% Mag (2MP) |
| `>>↑Z` | Mid-air forward kick; keeps running after landing if → held. | 188% |
| `>>↑XXX` | 2 mid-air arrows + a 3-arrow shot. | 284 / 295 / 141x3 |
| `↑↑Z` | Double-jump diving kick, no knockdown, shockwave on landing. | 100% + 182% |
| `↑↑X` | Double-jump 3 spread arrows downward, no knockdown, shockwave on landing. | 93% x3 (2MP) + 182% |
| Recovery `Z`/`X` | "spinning handstand kick" when getting up; no longer knocks down (2017). | 132% |

Important history: before the **06/20/2019 (KR) / 07/17/2019 (NA)** patch, Rena's `ZZZZ` final hit **knocked down**; that patch made it "launch forward instead of knocking down" and "adjusted command responsiveness to allow for less restrictive movement." Asty's memory (4th hit = KD) matches the **classic** behavior. We follow the classic behavior (see [03-combo-loops-and-cancels.md](03-combo-loops-and-cancels.md)).

### Trapping Ranger and Night Watcher additions (the flavor we want)

Trapping Ranger (1st job, "a ranger that uses a sword and magic for combat") reworks some kicks into **Erendil** (a short sacred sword) slashes, several with **Super Armor**:

| Command | ElWiki description (shortened) | Damage |
|---|---|---|
| `ZZZZZ` | Draws Erendil, slashes in Super Armor, second slash, final stab in Super Armor. "Holding [←] or [→] during the 4th [Z] will reset the combo with little to no delay." The final Z "can be interrupted by movement". | 163/201/238/276/121%+171 |
| **`>>ZX`** | "After doing the standard [>>Z] combo, slash through enemies with Erendil, pushing them along with you." KD type **P** (pass). | 173% / 267% |
| `>>↑ZZ` | Erendil thrust, then "slashing again to leap behind enemies." | 197% / 210% |
| `↑↑XX` / `↑↑ZX` | After the double-jump attack, "pierce through the enemy with Erendil upon landing." | ... / 326% |

Night Watcher (2nd job) adds: `ZXXX` (3 heavy sword swings), `>>(pause)→↑ZZ` (catch breath, sprint, leap kick, Super Armor overhead launch), Eldrasil-branch arrows, `>>↑XXZ` dive stomp, and `>>XZ HoldZ` (rush from behind, repeated stabs, "If repeated stabbing is stopped mid-way, the final slash will move you through the enemy"). NW patch 05/29/2014: "Can cancel all [X] inputs earlier by dashing."

The signature `>>ZX` move is detailed in [04-night-watcher-slide-x.md](04-night-watcher-slide-x.md).

### Default keys

- ElWiki confirms **left Ctrl** = Awakening ([06-awakening.md](06-awakening.md)), **V** = Elsword's special action key (Way of the Sword switch), **M** = map, **F8** = start dungeon.
- ElWiki "Skills": "The default keys for these skill slots are A, S, D, C, Q, W, E, and R (And F and T after Transcendence)"; one slot for **Hyper Actives** on **LShift**, one for **Master Skills** on **LAlt**. On AZERTY, binding by physical position means QWERTY `A` is the key labeled **Q**, QWERTY `Q` is labeled **A**, QWERTY `W` is labeled **Z** (exactly what Asty asked: "Z becomes W, Q becomes A").

## Why Asty loves it

> "Keyboard, Elsword-style Z/X plus skill keys." "Important: I use an AZERTY Keyboard, so by default it should work out of the box for qwerty and my keyboard layout so Z becomes W, Q becomes A."

The command list *is* the character. Short strings with branch points (`ZZZ` → `Z` / `↑Z` / `X`) let the player decide every half-second.

## What our version must do (acceptance criteria)

**Input layer**
- [ ] Bindings are stored by **physical key code** (Godot `InputEventKey.physical_keycode`, e.g. `KEY_Z`, `KEY_X`, `KEY_RIGHT`, `KEY_CTRL` with left location), not by character. On AZERTY the physical `KeyZ` is labeled **W**, and pressing it performs `Z` with zero configuration.
- [ ] The UI shows the **localized label** of the bound key (shows "W" on AZERTY, "Z" on QWERTY) using the OS layout (`DisplayServer.keyboard_get_label_from_physical()`). Test: switch macOS input source QWERTY ↔ AZERTY (French) and confirm both labels and behavior.
- [ ] Default bindings live in the Godot input map (`project.godot`, physical keys). Player overrides (later) live in one `user://` config file, validated at load; invalid file = error message + keep previous bindings (no crash).
- [ ] Input is sampled every simulation tick (fixed timestep) into a per-player **input frame** (bitset of held buttons + press/release edges). The combat logic only reads input frames (required for replays and netcode, see [roadmap.md](../roadmap.md)).
- [ ] Double-tap detection for `>>`/`<<` with a configurable window (proposal: 12 ticks at 60 Hz, **our number, not Elsword data**).

**Movement**
- [ ] Walk, dash (double-tap), jump of exactly one platform height, double jump, drop-through (`↓`), dash jump. Platform height and jump height are tied by data (one jump = one platform tier).
- [x] Runs start only on the ground (a double-tap in the air does nothing). In the air, ← / → steer with limited acceleration (`air_accel`, `air_max_speed`); a dash jump keeps `dash_jump_speed` (t25u).
- [ ] Dashing backward (`<<`) turns the character to face backward; pressing the opposite direction while dashing stops the dash and turns the character (the "reverse" used by `ZZZ<<>`).

**Commands**
- [ ] Commands are defined in **data** (a command tree per character: node = move, edges = input + timing window), not hard-coded. Each move has startup / active / recovery frames, hitboxes per frame, damage %, KD value, hit type (normal / launch / KD / pass), MP gain/cost, super-armor frames, cancel windows.
- [ ] M0 subset: `ZZZZ`, `ZZZ↑Z`, `ZZZX`, `XXXX`, `>>ZZ`, `>>ZX`, `↑Z`, `↑X`.
- [ ] M1: full base list above + the Trapping-Ranger/NW-flavored moves we pick (see open questions).
- [x] M1 step 3, base Rena air commands: `↑Z`, `↑X`, `>>↑Z`, `>>↑XXX`, `↑↑Z` (dive + landing shockwave) and the ground launcher `ZZZ↑Z`. Base Rena has no air dash. `↑↑X` waits for angled arrows. See "Air commands" below.

### Air commands (M1 step 3)

Rules [ours]: one air attack per jump; the double jump gives one more and may cancel an air attack's recovery (`↑Z ↑ ↑Z`). Air attacks keep the jump's momentum (no steering) and end on landing. `↑` must be held *with* the press for `ZZZ↑Z` (a buffered `Z` without `↑` stays `ZZZZ`). Damage % and the command list are [doc] (ElWiki base Rena); frame data is [ours].

| Command | Move id | Damage | KD | Frames (startup / active / recovery) | Notes |
|---|---|---|---|---|---|
| `ZZZ↑Z` | `ranger_z_up` | 320% [doc] | 0, LAUNCH | 7 / 4 / 22 | `launch_vy` 260, raises the KD cap like `>>ZZ` |
| `↑Z` | `ranger_air_z` | 176% [doc] | 7 | 4 / 5 / 14 | |
| `↑X` | `ranger_air_x` | 272% [doc] | 7 | 5 / 2 / 14 | hangs 10 ticks |
| `>>↑Z` | `ranger_dash_air_z` | 188% [doc] | 9 | 4 / 6 / 14 | |
| `>>↑XXX` | `ranger_dash_air_x1..3` | 284 / 295 / 141×3% [doc] | 7 / 7 / 4 | 5/2/12, 5/2/12, 6/5/14 | hangs 8 / 8 / 10 ticks |
| `↑↑Z` | `ranger_double_z` → `ranger_double_z_land` | 100% + 182% [doc] | 0 + 7 | 3 / 24 / 4, then 1 / 4 / 14 | dives at (110, −160) sub/tick, shockwave 1800 sub wide on landing |
- [ ] A **command list screen** in game generated from the same data (so it can't get out of sync).

## Gamepad (built)

Keyboard bindings stay physical-key only (AZERTY and QWERTY). A gamepad uses the same Godot actions, so `InputSampler` and the sim do not have a second path. The map is [ours] (no official Elsword controller layout was found); Xbox names, with PlayStation face buttons in the same positions:

| Action | Button |
|---|---|
| Walk, run (double-tap), jump, drop | Left stick or D-pad |
| Kick (Z) | A (Cross) |
| Arrows (X) | X (Square) |
| Talk / interact | B (Circle) |
| Skills 1–4 | LB, RB, LT, RT |
| Awaken | Y (Triangle) |
| Pause | Start |

The left-stick deadzone is the existing action deadzone, 0.2. Face-button and D-pad presses go through the same buffer and combo path as the keys.

## Practice room (built)

The pause menu's **Practice** button loads the training room (`training`: Rena and a dummy, no monsters). A `PracticeHud` is always on there (release builds too): the current move, frame and phase, the combo count, and a 32-tick input strip of recent presses (one column per simulation tick, oldest first). The symbols are the same as the F1 debug overlay (`DebugOverlay.input_row`), using the physical-key labels. Direction-only presses during hit-stop are stored folded, so those columns are drawn in [brackets] to mark them as an aggregated press set, not exact per-tick presses. F4 still resets the dummy in debug builds.

## Open questions

1. Which moves from TR/NW do we keep for our single "best-of" kit? Proposal: base Rena kicks/arrows + TR `ZZZZZ` reset trick + `>>ZX` + `>>↑ZZ` (leap behind) + NW `>>XZ HoldZ`.
2. Default skill keys: copy Elsword's A/S/D/C + Q/W/E/R (physical positions) or reduce to 4 slots for scope? Proposal: 4 slots (A/S/D/C positions) until M4.
3. Should `X` (arrows) cost MP like current Elsword Rena? Small costs (2-15 MP) paid back by kicks create a nice kick→arrow rhythm; decide in M1. See [08-mp-economy.md](08-mp-economy.md).
4. Gamepad layout: the [ours] Xbox-style map below is a starting point. Tune after playtest (stick vs D-pad dash, trigger vs bumper skills).

## Sources

- ElWiki, Commands: https://elwiki.net/w/Commands
- ElWiki, Rena (Commands section, Updates): https://elwiki.net/w/Rena
- ElWiki, Trapping Ranger (Additional Commands): https://elwiki.net/w/Trapping_Ranger
- ElWiki, Night Watcher (Additional Commands): https://elwiki.net/w/Night_Watcher
- ElWiki, UI Guide (channel/location, party, keys): https://elwiki.net/w/UI_Guide
- ElWiki, Skills (default skill keys, skill categories): https://elwiki.net/w/Skills
- Note: elwiki.net blocks scripted requests (Cloudflare). Pages were read via a fetch tool and via Wayback Machine snapshots (2025-12) to recover input icons that plain text extraction drops.

## Images

| Local | What | Source |
|---|---|---|
| `../images/combat-inputs/Portrait_-_Rena.png` | Rena portrait | https://elwiki.net/w/Rena |
| `../images/combat-inputs/Combat_Pose_-_Rena.png` | Combat stance | https://elwiki.net/w/Rena |
| `../images/combat-inputs/Promotional_Model_-_Rena.png` | Idle pose / promo model (useful 3D reference) | https://elwiki.net/w/Rena |
| `../images/night-watcher-slide-x/Combo_-_Trapping_Ranger_1.png` | In-game "New Combo" card for TR `ZZZZZ` | https://elwiki.net/w/Trapping_Ranger |
| `../images/night-watcher-slide-x/Combo_-_Trapping_Ranger_3.png` | TR `>>↑ZZ` card | https://elwiki.net/w/Trapping_Ranger |
| `../images/input-icons/*.png` | ElWiki key icons (Z, X, DR, DRU, UU, ...) | https://elwiki.net/w/Rena |

![Rena combat pose](../images/combat-inputs/Combat_Pose_-_Rena.png)
![TR ZZZZZ](../images/night-watcher-slide-x/Combo_-_Trapping_Ranger_1.png)
