---
title: KD (knockdown) gauge, launches, super armor, stoic thresholds
system: kd-knockdown
priority: P0
milestone: M1
status: draft
issue: 2
sources:
  - https://elwiki.net/w/Knockdown
  - https://elwiki.net/w/Status_Effects/Super_Armor
  - https://elwiki.net/w/Stoic_Thresholds
  - https://elwiki.net/w/Mana_Break
  - https://elwiki.net/w/Kick
---

# KD (knockdown) gauge

> Tracking issue: [#2](https://github.com/asty8926/side-scrolling-game/issues/2) · Milestone epic: [#36](https://github.com/asty8926/side-scrolling-game/issues/36) · Research: [#15](https://github.com/asty8926/side-scrolling-game/issues/15)

## What it is in Elsword

ElWiki "Knockdown" (page carries a warning: "has not been updated in a long time and may no longer contain relevant information"; many Season 4 values are blank):

- "Knockdown (abbreviated as KD) occurs when using a certain attack that knocks down or when a certain amount of attacks has been reached. The reason this exists is to prevent infinite combos."
- In PvE, knocking a monster down "leads to reduced damage while the enemy is on the ground"; in PvP it ends the combo.

### Conditions (verbatim numbers)

A target is knocked down automatically when:

1. a **knockdown attack** hits it (move type `KD`), or
2. **any hit after the KD counter limit** is reached: **PvP = 100 max KD, PvE = 130 max KD**.

- The KD counter **resets after a knockdown** caused by maxing the counter.
- If the limit is breached **mid-air**, the target "will fall more quickly."

### Reducing / extending KD

- Some skills/attacks reduce the counter. Example: Sword Knight's active **Kick**: "Kick enemies and reduce their Knockdown rate", **-20 KD** (and "can still knock down your opponent if the KD counter is full"). Elsword's Persistent Roll: **-20**.
- "Most attacks that knockdown... will reduce KD."
- **Launch extension (Season 4):** most vertical launches **extend the cap by 34%** instead of reducing KD, with a decay ("descale"). PvP: cap 134, "15% descale over 2.5 second for the next 15 seconds". PvE: cap **174.2**, "descale of 12.8% over 3.1 seconds for the next 30 seconds". (Wording on the wiki is ambiguous; treat the decay curve as **to verify**.)
- **Season 1 remnant (reset):** at or past the limit, an attack with **two or more hits in the same animation frame** resets the counter to **0**. Wiki example: Ara's standing X is 9.2 KD; 11 X = 101.2; Energy Absorption then resets to 0.

### Move types (wiki legend)

| Code | Meaning |
|---|---|
| `LA` | Launch vertically ("High chance of continuing combo") |
| `LA1` | Launch horizontally left/right |
| `LA2` | Launch horizontally into the air |
| `LA3` | Launch diagonally into the air or ground ("High chance of continuing combo") |
| `P` | Pass: "move you through your opponent" |
| `KD` | Knocks down |
| `R` | "Resets the KD counter when used after the limit has been reached" |

All actives and special actives have **0 KD by default** unless specified. The wiki speculates about **"staling"** in S4: repeated 0-KD moves can still cause KD if spammed.

### Example values (to give scale)

Elsword (base) from the wiki table:

| Input | KD value | Type |
|---|---|---|
| `Z`, `ZZ` | 6.6 each | - |
| `ZZZ` (3rd) | 7.3 | - |
| `ZZZZ` (4th) | R | KD |
| `ZZZX` | +34% counter extension | LA1 |
| `X`, `XX` | 7.4 each | - |
| `>>Z` | 9.2 | - |
| `>>ZZZ` (3rd) | 9.2 | P |
| `↑X` | -34 ~ -42 | KD |

So at PvE cap 130, about **18 basic hits of ~7 KD** fit before forced knockdown; the 4th hit of the basic string knocks down by itself regardless.

**Rena's numeric values are blank on the wiki** (only types): `ZZZZ` = KD (classic), `ZZZ↑Z` = LA3, `ZZZX` = P + KD, `XXXX` = KD, `>>ZZ` = LA, `>>X` = P + KD. Trapping Ranger: `ZZZ` (3rd hit) **15** KD (8.25 with the passive Hunter's Ability Lv.4), `ZZZZ` (4th) **10** (5.5), `ZZZZZ` = KD, **`>>ZX` = P**, `>>↑ZZ` = P, `↑↑XX`/`↑↑ZX` = P. Night Watcher `>>XZ HoldZ (cancel)` = P.

### Related protection mechanics

- **Super Armor** (status effect): "resistance to hitstun/flinching and knockdown, often indicated by a red outline"; may include damage reduction. Granted by many skills and some commands (TR/NW Erendil slashes).
- **Stoic Threshold** (bosses/some monsters): "the number of hits that they could take before they automatically enter Super Armored status." All hits count, even without hitstun; hits during super armor don't count. On reaching it the monster gets brief Super Armor (red outline) and **pushes back and knocks down** nearby targets. Examples (Wally's Underground Laboratory): Royal Guardian 10 hits / 0 s; Infected Rat 20 hits / 2 s; Brutal Fire Cross 30 hits / 5 s.
- **Mana Break** (player escape): with ≥100 MP, hold `Z` or `X` to charge a green bar inside the MP bar; when hit with the bar past the first 100 MP line, you spend that MP and are **forced into knockdown** (escape), with invulnerability that ends on touching ground. "Being knocked down via mana break does not reset your KD counter limit if mana breaking when launched."
- **Knockdown recovery**: Rena has a Recovery `Z`/`X` attack when getting up (132%). Aisha's movement list lists "`←`/`→` Knockdown Recovery".
- **Getting-up invincibility duration: not documented** on pages read. To verify / to design.

## Why Asty loves it

> "KD has a value for each entity at all times and there are combos and skills that increase or decrease it, and when it reaches a certain value, the entity is knocked down on the floor, so they fall and you can't combo them until they come back standing up." "...core to Elsword and very important!"

KD is what turns mashing into a puzzle: the player must spend the gauge wisely and use launches/resets to extend.

## What our version must do (acceptance criteria)

- [ ] Every combat entity has `kd: f32/fixed` (current) and `kd_cap` (base PvE 130 equivalent, in data). Visible in a debug overlay above each entity at all times (number + bar).
- [x] Each hit definition has `kd` (can be negative) and `hit_type` ∈ {NORMAL, KNOCKDOWN, LAUNCH} (`MoveData`). Pass stays a move property (#61); reset (R) is not used by any base-Rena move yet.
- [x] Rule 1: a `knockdown` hit always knocks down. Rule 2: any hit that lands when `kd >= kd_cap` knocks down. After any knockdown, `kd = 0` [ours: the wiki only says so for cap knockdowns].
- [x] Launch hits apply a **temporary cap extension** (`launch_cap_bonus_pct` 34, fading linearly over `launch_bonus_ticks` 1800 = 30 s) rather than reducing KD.
- [x] Knocked-down state: target falls (faster if airborne, `down_fall_gravity`), lies down for `down_ticks`, gets up for `getup_ticks` (invulnerable), then keeps `getup_invuln_ticks` of invulnerability. Recovery attack on getup: later.
- [x] Damage taken while down is `down_damage_pct` (50) of normal, with no hitstun or KD. PvE "reduced damage while on the ground" per wiki; exact value unknown.
- [x] KD decays toward 0 by `kd_recovery_per_tick` once out of hitstun (**our assumption**; 0 turns it off).
- [x] **Super Armor** on moves (`MoveData.super_armor`, the whole move rather than per frame [ours]): super-armored targets take damage but no hitstun, no KD, no pushback, and keep playing the move. The view draws a red outline.
- [x] **Stoic threshold** per monster type in data (`CharacterData.stoic_hits` + `stoic_move`): when a grounded monster's combo count reaches it, hitstun and KD clear and the break-out move starts (super armor and a KNOCKDOWN push around it); the count starts over. Hits under super armor do not count. Ours counts hits in one combo instead of a time window [ours].
- [x] Unit tests (`test/replay/test_kd_knockdown.gd`): (a) 18 hits of 7 fit, the 19th crosses the cap and the 20th (landing at 133) knocks down; (b) launch extends cap and fades; (d) knockdown hit always KDs; plus down/get-up timings, half damage while down, airborne knockdown, invulnerable get-up. (c) reset: no base-Rena move uses it yet.
- [ ] Mana Break: **later milestone** (M2+), needed mainly when monsters can juggle the player.

## Our values (M1, `CharacterData` and `MoveData`)

| Value | Ours | Tag |
|---|---|---|
| `kd_cap` | 130 | [doc] PvE |
| `launch_cap_bonus_pct` / `launch_bonus_ticks` | 34% / 1800 ticks (30 s), linear fade | [doc] amount; [ours] curve |
| `down_ticks` (lying) | 48 (0.8 s) | [est] |
| `getup_ticks` (invulnerable, cannot act) | 24 (0.4 s) | [est] |
| `getup_invuln_ticks` (can act) | 30 (0.5 s) | [ours] |
| `down_damage_pct` | 50% | [ours] |
| `down_fall_gravity` | 30 sub/tick² (normal 18) | [ours] |
| `kd_recovery_per_tick` (out of hitstun) | 1 | [ours] |
| Rena `Z`, `ZZ`, `ZZZ` | 7 each | [est] from Elsword's 6.6-7.3 (Rena's numbers are blank) |
| Rena `ZZZZ`, `XXXX` | KNOCKDOWN | [doc] type KD |
| Rena `X`, `XX` | 7 each; `XXX` 4 per arrow (two arrows) | [est] Elsword 7.4 |
| Rena `>>Z` / `>>ZX` | 9 / 9 | [est] Elsword `>>Z` 9.2 |
| Rena `>>ZZ` | LAUNCH, 0 KD | [doc] type LA; the physical launch arc comes with hit reactions |

With these, `WWW<<>` at human speed loops 6 times (18 kicks, 126 KD) with the dummy in hitstun the whole time; the 19th kick crosses the cap and the 20th knocks down (`test_www_turn_loop_five_times_without_knockdown_then_the_cap_forces_it`).

## Hit reactions (M1 step 2)

| Reaction | Rule | Values | Tag |
|---|---|---|---|
| Flinch / pushback | Grounded hits push the target `pushback` sub away and stun it for `hitstun_ticks` (#45). | per move | [ours] |
| Launch (`launch_vy`, `launch_vx`) | Lifts a grounded target. Rena `>>ZZ` is type LA (cap +34%). | `>>ZZ` 270 up, 20 away (apex about one jump, ~2000 sub) | [doc] type, [ours] numbers |
| Air juggle (`air_pop_vy`) | A hit on an airborne target pops it up again by `air_pop_vy`, minus `juggle_decay_pct` (12%) per earlier air hit in the same juggle. Gravity grows by `juggle_gravity_step` (1 sub/tick²) per air hit, so air combos end on their own. | kicks 90, `X`/`XX` arrows 70, `XXX` arrows 50 | [ours] |
| Airborne hitstun | Hitstun does not run out in the air: a launched or juggled target stays helpless until it lands, then lands without a knockdown (so it can be "put back down" and looped, as Asty described). | | [ours] |
| Knock-away | A knockdown hit with `launch_vy` sends the target away in a short hop (falling with `down_fall_gravity`), then it lies down. | `ZZZZ` 150 up / 90 away, `XXXX` 90 / 80 | [ours] |
| Down hits (OTG) | Allowed (ElWiki: PvE "reduced damage while the enemy is on the ground"): `down_damage_pct` damage, no hitstun, KD or pushback. | 50% | [ours] |
| Wall bounce | None: Elsword has no wall bounce; walls only stop the target. | | [doc] (absence) |

Tests: `test/replay/test_hit_reactions.gd`, plus the keyboard `>>ZZ` launch in `test/unit/test_input_layer_combat.gd`.

## Open questions

1. Classic (Season 1) vs Season 4 KD rules? Proposal: S4 rules with data knobs; tune by feel.
2. Should monsters' KD cap differ by monster size (boss vs mob)? Elsword uses stoic thresholds and super armor for bosses instead.
3. Show the KD bar to the player in normal play, or only in debug? Elsword hides it. Proposal: hidden by default, toggle in options ("training mode").
4. Getup invincibility and down time values: need video frame-counting of real Elsword gameplay if we want parity.

## Sources

- https://elwiki.net/w/Knockdown (conditions, legend, tables; Wayback snapshot 2025-12 used for full tables)
- https://elwiki.net/w/Status_Effects/Super_Armor
- https://elwiki.net/w/Stoic_Thresholds
- https://elwiki.net/w/Mana_Break
- https://elwiki.net/w/Kick (-20 KD active)
- https://elwiki.net/w/Commands (movement list: knockdown recovery)

## Images

| Local | What | Source |
|---|---|---|
| `../images/kd-knockdown/Dark_Phoru.png` | Ancient Phoru's red-outline look after reaching its Stoic Threshold | https://elwiki.net/w/Stoic_Thresholds |
| `../images/mp-economy/Manabreak1.jpg` | Mana Break charge bar inside the MP bar | https://elwiki.net/w/Mana_Break |

![Stoic threshold super armor](../images/kd-knockdown/Dark_Phoru.png)
