---
title: MP economy without mana potions
system: mp-economy
priority: P1
milestone: M1 (basic gain/spend), M4 (passives, class bonuses)
status: draft
issue: 29
sources:
  - https://elwiki.net/w/Statistics
  - https://elwiki.net/w/Rena
  - https://elwiki.net/w/Skills
  - https://elwiki.net/w/Mana_Break
- https://elwiki.net/w/Perfect_Storm
- https://elwiki.net/w/Crescent_Kick
  - https://elwiki.net/w/Way_of_the_Sword
  - https://elwiki.net/w/Nature%27s_Force_System
  - https://www.reddit.com/r/elsword/comments/1gx1dlh/someone_can_explain_me_how_mana_work/
---

# MP economy (no mana potions)

> Tracking issue: [#29](https://github.com/asty8926/side-scrolling-game/issues/29) · Milestone epic: [#36](https://github.com/asty8926/side-scrolling-game/issues/36) · Research: [#34](https://github.com/asty8926/side-scrolling-game/issues/34)

## What it is in Elsword

**Documented on ElWiki:**

- **Max MP:** "All characters start out with a default amount of **300 MP**, but gain an additional **100 MP** through Class Passives." Some classes temporarily raise max MP. (Statistics)
- **MP on hit / when hit:** stats "MP Recovery Upon Attack Increase" ("Increases the amount of MP gained upon attacking enemies", max 50%) and "MP Recovery Upon Attacked Increase" (max 50%). These replaced Accuracy/Evasion in 2016. So **dealing and receiving hits both generate MP** by design.
- **Commands as MP engine:** "Commands that do not cost any MP tend to be used to quickly restore it instead." (Commands)
- **Rena's MP regeneration stance:** "After a second standing still, she enters her MP regeneration mode, which recovers **5 MP per second** (half of Aisha's rate)." (Rena). PvP nerf 2024: halved after 2 s of charging.
- **Arrows cost MP:** "As Rena's arrows require MP, Rena can also regenerate MP." Arrow commands list 2-15 MP per input.
- **Skill MP costs (Special Actives):** **Tenacity 70-120 MP, Strength 130-240 MP, Bravery 250-300 MP**; Actives ("Flexibility") are low cost. (Skills)
- **Mana Break** spends ≥100 MP to escape a combo (see [02-kd-knockdown.md](02-kd-knockdown.md)).
- **Class MP mechanics:** Elsword's Aura of Vitality: "MP Gain when Attacked increase: 100%", "Vitality-based Command/Skill MP recovery per hit increase: 100%" (PvE). Rena's NF: arrow MP recovery up to +50%, arrow MP usage down to -50%; excess NF on awakening → 15 MP each. Ara's Energy is "a substitute for MP"; excess energy on awakening heals 5% MP per bead.

**Community (not on ElWiki, unverified):** a `Z` command hit gives **about 5 MP per hit**, there is a passive regen of **~1 MP/s**, and being hit also gives MP (Reddit, 2024).

**Early-Elsword specifics** Asty remembers ("combos, passives and spells were enough to get mana back"): exact historical values (e.g. MP per hit in 2008-2012, the old 3-segment MP bar with 100/200/300 tier costs) are **not documented** on pages read. To verify via old patch notes/videos if parity matters.

## Why Asty loves it

> "I also love MP (mana point) regen spells for non-support classes... I want to avoid using mana potions altogether and want to rely on the good ol' Elsword in its first years where combos, passives and spells were enough to get mana back instead of spamming spells and potions without comboing ever."

The economy must make **comboing the way you earn skills**.

## What our version must do (acceptance criteria)

- [ ] **No MP potions exist** in the game's item data (lint check in CI: no consumable with an MP-restore effect).
- [x] M1 step 5 (first pass): MP meter on Rena (`max_mp` 300 [doc]); +5 MP per landed hit (`mp_on_hit`, per-move `mp_gain` override) [est, community], +7 MP per hit taken (`mp_when_hit`) [est], 1 MP/s passive (`mp_regen`) [est, community], 5 MP/s after 1 s standing still with no key held (`mp_still_regen`, `mp_still_after_ticks` 60) [doc]. Stored in 1/60 MP steps so the rates are exact integers per tick. HUD bar in 3 segments of 100. Nothing spends MP yet.
- [ ] MP sources (all values in one data file): MP per hit dealt by commands (start ~5, per-move override), MP per hit received (start ~5-10), idle regen (start 1 MP/s), Rena-like **charge stance** (stand still ≥1 s → 5 MP/s, interrupted by any input), class passives/skills that grant MP.
- [ ] MP sinks: arrow commands (2-15), skills by tier (Active ~30-60, Tenacity ~70-120, Strength ~130-240, Bravery ~250-300), Mana Break (later).
- [ ] Max MP 300 at start (+100 via passive later). Optional: MP bar drawn in 3 segments of 100 so tiers read instantly (classic look, to confirm with Asty).
- [ ] Balancing test (simulation): a scripted "average combo" run (`ZZZ<<>` loops + one skill) on a mob pack should earn a Tenacity skill roughly every N seconds (N to be tuned with Asty; record target here).
- [ ] At least one **MP-regen skill or passive** for the Rena-like kit (Asty explicitly likes these on non-support classes), e.g. a buff that raises MP per hit for X seconds.
- [ ] Skills fail gracefully when MP is insufficient (feedback sound + UI flash, no input eaten for the next buffered command).

## First skill: Rail Stinger (built)

Rena's first skill sits on skill key 1 (physical **A**, Q on AZERTY). It fires one big, fast arrow that hits hard, pushes the target away and pierces one enemy. Each fighter is hit at most once in a row; the arrow remembers the last fighter it hit (`SimProjectile.last_hit`, snapshot v19).

| Value | Ours | Tag |
|---|---|---|
| MP cost | 100 | [doc] ElWiki |
| Cooldown | 7 s (420 ticks) | [doc] ElWiki |
| Damage | 2305% of attack (PvE value) | [doc] ElWiki |
| MP back per hit | 5 | [doc] ElWiki |
| Startup / active / recovery | 12 / 3 / 24 ticks | [ours] |
| Arrow speed, life, size | 700 sub/tick, 30 ticks, 800 x 320 sub | [ours] |
| KD, hitstun, pushback | 30, 40 ticks, 900 sub | [ours] |
| Pushes Super Armor | yes: the pushback moves an armored boss (no flinch) | [doc] ElWiki |
| Piercing | flies through 1 enemy and stops on the second (`ProjectileData.pierce = 1`); "indefinite" while Awakened comes with Awakening (M4) | [doc] ElWiki |

How it works:

- A skill press with too little MP, or while the cooldown runs, does nothing and raises a `skill_denied` event. The HUD skill slot flashes red.
- A cast spends the MP and starts the cooldown on the same tick.
- Skills cancel a Z or X command once its attack is out (past startup), so `Z` → `A` and `ZZZ` → `A` work. Skills work in the air too.
- The HUD slot under the MP bar shows the key, name and MP cost, plus the seconds left while it cools down. It is grey while the skill can't be used and gold when it is ready.

This answers open question 2 for now: skills do give MP on their own hits (5 per hit, the ElWiki value), not 0.

## Second skill: Assault Kick (built)

Skill key 2 (physical **S**). It plays three moves in a row, chained with the new `MoveData.next_move`: a stomp, then a rising kick that launches, then a short-range shockwave that also launches. The two follow-up parts are CHAIN_ONLY, so no plain press can start them.

| Value | Ours | Tag |
|---|---|---|
| MP cost | 70 | [doc] ElWiki |
| Cooldown | 7 s (420 ticks) | [doc] ElWiki |
| Stomp / rising kick / shockwave | 813% / 1029% / 257% (PvE) | [doc] ElWiki |
| Frames (startup/active/recovery) | 10/4/0, 6/4/0, 4/3/22 | [ours] |
| Launch | rising kick vy 300, shockwave vy 220 | [ours] |
| Shockwave reach | 1.8 m wide, 2.6 m tall, so it still catches the target the rising kick launched | [ours] |

The HUD now lists every skill key in use (`[A] Rail Stinger 100 MP`, `[S] Assault Kick 70 MP`). Each slot has its own cooldown readout and its own red flash when denied.

Deviation: Rena does not travel during the flips; she kicks in place. Every part sets `start_vx = 0`, so an air cast also stops her sideways drift. `MoveSet.validate` now rejects a `next_move` chain that loops back on itself.

## Open questions

1. Should hits received give MP (comeback mechanic) at the same rate as Elsword (community: yes)? Proposal: yes.
2. MP per hit for multi-hit arrows/skills: per hit or per move? Elsword appears per hit; risk of skill loops feeding themselves. Proposal: skills give 0 MP on their own hits unless tagged.
3. Do we keep the stand-still charge stance? It's iconic for Rena/Aisha, but slows dungeon pace. Proposal: keep, with low rate.

## Third skill: Perfect Storm

Skill key 3 (physical **D**). Rena backflips and summons a tornado that drifts slowly forward, hitting everything inside it up to 7 times. She is invincible until the cast ends (ElWiki: "Invincible until the skill finishes casting", 01/17/2019 KR patch).

| Value | Ours | Tag |
|---|---|---|
| MP cost | 200 | [doc] ElWiki |
| Cooldown | 13 s (780 ticks) | [doc] ElWiki |
| Damage per hit | 640% (PvE), up to 7 hits | [doc] ElWiki |
| Invincible | through the cast (`MoveData.invincible_to` = 17) | [doc] ElWiki |
| Frames (startup/active/recovery) | 16/2/26, backflip 70 sub/tick for 10 ticks | [ours] |
| Tornado | 1.4 m wide, 2.6 m tall, 10 sub/tick forward, 2.5 s life | [ours] |
| Re-hit gap | 18 ticks between pulses, one shared timer: each pulse hits every overlapping fighter | [ours] |

New sim pieces:
- `ProjectileData.max_hits` and `rehit_ticks`. A multi-hit projectile passes through its targets and hits every overlapping fighter each time its re-hit timer runs out. The timer belongs to the projectile, not to each target, so a fighter that walks in mid-gap waits for the next pulse. It is spent after `max_hits`.
- `SimProjectile` stores `hits` and `rehit_left`, so **snapshot v18** stores them too. The recorded replay fixture was migrated (version bytes only) and both fixtures were re-baked.
- `MoveData.invincible_to`: the move's start sets invulnerability through that tick.
- ProjectileView draws a spinning, translucent green funnel with two rings.

**Aura of Nature** (ElWiki: "leaves a buff that recovers HP and MP"). The tornado leaves a stationary healing area where it appears, `SimWorld.auras` (snapshot v20). For 3 s, about every second (55 ticks), each living player inside recovers 5% of max HP and 5% of max MP (`aura_heal` event, pickup chime). The cast's backflip carries Rena toward the edge of the area, so to get the full effect she has to step back in, as in ElWiki's tip. `AuraView` draws it as a translucent green column that fades out in its last second.

| Aura value | Ours | Tag |
|---|---|---|
| Duration | 180 ticks (3 s) | [doc] ElWiki |
| Recovery | 5% HP and 5% MP per pulse | [doc] ElWiki |
| Pulse | every 55 ticks ("a little faster than every second") | [doc] ElWiki tip, exact value ours |
| Size | 2.4 m wide, 2 m tall | [ours] |

Deviation: the damage is not tagged magical (the sim has no magic/physical split yet).

Evidence: `docs/evidence/aura-of-nature.png`.

Evidence: `docs/evidence/perfect-storm.png`. Source: https://elwiki.net/w/Perfect_Storm

![Perfect Storm](../evidence/perfect-storm.png)

## Mana Break (built)

ElWiki: with at least 100 MP, holding **Z** or **X** while being hit charges a green bar inside the MP bar. The bar cannot exceed the current MP. When the player is hit with more than 100 MP charged, they lose MP equal to the charge and are forced into a knockdown, which ends the combo, with invulnerability until they land.

| Value | Ours | Tag |
|---|---|---|
| Charge needed | 100 MP (`CharacterData.mana_break_min`) | [doc] ElWiki |
| Charge cap | current MP | [doc] ElWiki |
| Cost | the whole charge | [doc] ElWiki |
| Charge rate | 4 MP per tick while in hitstun holding Z or X (100 MP in 25 ticks) | [est] |
| Invulnerability | 40 ticks after the break (ElWiki: until touching the ground) | [est] |

How it works in the sim:
- `SimFighter.mana_break` holds the charge in MP steps (**snapshot v21**). It grows only while the fighter is in hitstun, not down, and holding Z or X; anything else empties it.
- `SimCombat._take_hit`: a player with a full charge spends it, gets a `mana_break` event, is knocked down and gets `mana_break_invuln_ticks` of invulnerability. The hit still deals its damage.
- Monsters have `mana_break_rate = 0` and never Mana Break.
- The training HUD draws the charge as a green bar over the MP bar.

Deviations: ElWiki says the break does not reset the KD counter when launched; our knockdown resets it, as every knockdown does. The invulnerability is a fixed time rather than "until landing".

Evidence: `docs/evidence/mana-break.png`. Source: https://elwiki.net/w/Mana_Break

![Mana Break charge](../evidence/mana-break.png)

## Fourth skill: Crescent Kick (built)

Skill key 4 (physical **C**). Rena does three kicks, and each sends out a cutting wind crescent that passes through and hits up to 4 times (ElWiki: "Perform three kicks, each generating a cutting shockwave of wind. The damage increases when used in an awakened state.").

| Value | Ours | Tag |
|---|---|---|
| MP cost | 180 | [doc] ElWiki |
| Cooldown | 15 s (900 ticks) | [doc] ElWiki |
| Damage per hit | 306% for the first two crescents, 522% for the last (PvE) | [doc] ElWiki |
| Awakened damage | 413% / 706%, with the +20% awakening bonus on top | [doc] ElWiki |
| Hits | up to 4 per crescent ("Average assumes 4 hits per crescent") | [doc] ElWiki |
| Kicks (startup/active/recovery) | 8/2/4, 8/2/4, 10/2/24, chained by `next_move` | [ours] |
| Crescent | 1.2 m wide, 1.8 m tall, 40 sub/tick, 32 ticks, re-hit every 6 ticks | [ours] |

New sim piece: `MoveData.awakened_damage_percent` replaces `damage_percent` while the user is awakened. ProjectileView draws fast multi-hit waves (speed ≥ 20) as a thin upright translucent arc (`crescent`); slow ones stay tornadoes.

"Uses 2 NF on hit": built with the Nature's Force skill tiers (doc 07, `nf_skill_cost = 2` on the first kick).

Evidence: `docs/evidence/crescent-kick.png`. Source: https://elwiki.net/w/Crescent_Kick

![Crescent Kick](../evidence/crescent-kick.png)

## Sources

- https://elwiki.net/w/Statistics
- https://elwiki.net/w/Commands
- https://elwiki.net/w/Rena (MP Regeneration section)
- https://elwiki.net/w/Skills (Special Active tiers by MP cost)
- https://elwiki.net/w/Mana_Break
- https://elwiki.net/w/Perfect_Storm
- https://elwiki.net/w/Way_of_the_Sword
- https://elwiki.net/w/Nature%27s_Force_System
- Reddit (community): https://www.reddit.com/r/elsword/comments/1gx1dlh/someone_can_explain_me_how_mana_work/

## Images

| Local | What | Source |
|---|---|---|
| `../images/combat-inputs/MPRegainR.gif` | Rena's MP regeneration stance (animated) | https://elwiki.net/w/Rena |
| `../images/combat-inputs/Combat_Pose_-_Rena_(Mana_Charging).png` | Mana charging stance | https://elwiki.net/w/Rena |
| `../images/mp-economy/Manabreak1.jpg` | Mana Break charge bar in the MP bar | https://elwiki.net/w/Mana_Break |

![Rena MP regen](../images/combat-inputs/MPRegainR.gif)
