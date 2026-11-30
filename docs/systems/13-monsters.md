---
title: Monsters - first enemy and deterministic AI
system: monsters
priority: P0
milestone: M1 (first monster), M2 (mob types, bosses)
status: in progress
sources:
  - https://elwiki.net/w/Tree_of_El
  - https://elwiki.net/w/Stoic_Thresholds
---

# Monsters

## What it is in Elsword

The first dungeon (Ruben, Tree of El) is full of **Phoru**: small creatures that walk up to you and scratch, easy to juggle, and fall over and fade when they die [doc]. Monsters use the same hit rules as the player: hitstun, KD gauge, knockdown, launch and down hits ([02-kd-knockdown.md](02-kd-knockdown.md)).

## Our version (M1 step 4)

- `data/characters/phoru.tres` + `phoru_moves.tres`. The `arena` setup (the game's start scene) is the training room plus one Phoru on the left of the spawn; the dummy stays on the right.
- AI in the sim (`game/sim/sim_ai.gd`, `WALKER`): every tick the brain turns the world into the buttons the monster holds; combat and movement then play them like player input. No randomness, so replays and rollback stay exact.
  - faces the nearest living player; walks toward it inside `ai_aggro_range`; stops at `ai_stop_range`;
  - inside `ai_attack_range`, on about the same height and off cooldown, presses its attack (the long startup is the telegraph: the body glows red, faster near the hit);
  - monsters hit players only (never each other or the dummy).
- HP 0 always knocks down; once the down timer ends the monster is **dead** (not drawn, not hittable, no body collision). It respawns at home after `respawn_ticks`, briefly invulnerable. F4 (debug reset) also revives it. The F4 reset skips players, so the ranger has its own timer (`respawn_ticks` 180, 3 s) [ours].

| Value | Phoru | Tag |
|---|---|---|
| HP | 4000 (about 15-25 Rena kicks) | [ours] |
| Attack (scratch 100%) | 300 (3% of Rena's 10000 HP) | [ours] |
| Walk speed | 30 sub/tick (1.8 m/s, Rena walks at 65) | [ours] |
| Aggro / attack / stop range | 7000 / 900 / 700 sub | [ours] |
| Scratch startup / active / recovery | 30 / 6 / 30 ticks | [ours] |
| Scratch hitstun / KD / pushback | 24 ticks / 20 / 150 sub | [ours] |
| Cooldown between attacks | 90 ticks | [ours] |
| Respawn | 300 ticks (5 s) after death | [ours] |
| KD cap, down and get-up | same as every character (130, 48, 24 ticks) | [doc] / [est] |

## Acceptance (M1 step 4)

- [x] Walks up to the player and stops in reach (`test_monster.gd`).
- [x] Telegraphs (30-tick wind-up, red glow) then hits with a hitbox; the player flinches.
- [x] Takes hits and KD like the dummy; knocked down at the cap.
- [x] Dies after lying down, respawns by timer or F4.
- [x] Deterministic: two runs with the same input give the same snapshot.
- [x] M1 step 5: the player can die too. Rena (10000 HP) takes 300 per scratch, flinches (hitstun), dies after lying down at 0 HP, shows a KO banner with the countdown and respawns at the spawn after 180 ticks (3 s) [ours], briefly invulnerable. Monsters never target a dead player.
- [ ] More mob types, super armor and bosses (M2).

## Thief Phoru and Slinger Phoru (built)

Two more WALKER monsters, data only. All values are [ours]. Both appear in the first dungeon stage (`dungeon` setup), mixed with Phorus: Phoru, Thief, Slinger, Phoru, Thief, Slinger from left to right.

| | Phoru | Thief Phoru | Slinger Phoru |
|---|---|---|---|
| HP / attack | 4000 / 300 | 2500 / 220 | 3000 / 260 |
| Walk speed | 30 | 55 | 25 |
| Aggro / attack / stop range | 7000 / 900 / 700 | 9000 / 800 / 600 | 9000 / 5000 / 4000 |
| Cooldown | 90 | 60 | 150 |
| Attack | scratch, startup 30 | jab, startup 18 | stone, startup 36, 150 sub/tick for 45 ticks |
| Color | orange | purple | green |

- The Slinger stops about 4000 sub away and throws a stone. Monster projectiles fly through other monsters and the dummy and only hit players, like monster melee.
- FighterSpawner picks the body color per monster id.

Evidence: `docs/evidence/dungeon-thief-phoru.png`.

