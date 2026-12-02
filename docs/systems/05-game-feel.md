---
title: Game feel - hit-stop, impact, responsive input (buffering), canceling combos into skills
system: game-feel
priority: P0
milestone: M1 (core), polish continues every milestone
status: draft
issue: 26
sources:
  - https://elwiki.net/w/Commands
  - https://elwiki.net/w/Skills
  - https://elwiki.net/w/Awakening_Mode
  - https://elwiki.net/w/Eun%27s_Power
  - https://elwiki.net/w/Status_Effects/Super_Armor
---

# Game feel: hit-stop, impact, input buffering, cancels into skills

> Tracking issue: [#26](https://github.com/asty8926/side-scrolling-game/issues/26) · Milestone epic: [#36](https://github.com/asty8926/side-scrolling-game/issues/36) · Research: [#14](https://github.com/asty8926/side-scrolling-game/issues/14)

## What it is in Elsword

**ElWiki has almost no hard data here.** The Commands page's "Hitstun", "Launch" and "Knockback" sections are empty stubs. What is documented:

- **Skill "delay" / time-stop:** Special Actives "cause delay, a small period of time-stop, followed by the image cut in of the character as the character executes the skill. If the dynamic camera is active, the camera angle will change to an epic view." (Skills page). Buffs like the old Accelerators "cause delay"; Seals do not.
- **Awakening freeze:** "Most characters... have a delay when awakening that freezes the screen (around 0.7 secs.)", later patched: "Freeze frames after the character's animation is complete adjusted to be about **0.3 seconds** for all characters" (KR 07/08/2021).
- **Hitstun intensities** exist (Commands page mentions "hitstun and its various intensities") but values are undocumented. NF explosions "do not inflict hitstun"; Rena's NF bonus hit is "non-flinching."
- **Super Armor** removes hitstun/flinch on the armored entity (see [02-kd-knockdown.md](02-kd-knockdown.md)).
- **Movement cancels:** "Can cancel all [X] inputs earlier by dashing" (NW, 2014); TR's final `Z` "can be interrupted by movement"; Rena's 2019 patch "adjusted command responsiveness to allow for less restrictive movement."
- **Skill linking (Ara):** "Ara is able to cancel certain skills by using another skill... right before the previous skill used ends. This will cancel the skill's final hit and chain directly into the next skill", with stance-specific chains unlocking "Secret Arts" (Eun's Power page). This is Elsword's documented skill-to-skill cancel.
- **Commands into skills:** In Elsword, skills (A/S/D/C...) can be used during command strings to continue a combo; this is common knowledge of play but **no rule text was found** on pages read for which frames allow it. To verify via gameplay video.
- **Hit-stop on normal hits** (the brief freeze of attacker+target on impact): **not documented** on ElWiki. Asty lists it as a top feel item, so it is a design target, not a copy.

## Why Asty loves it

He picked these three from the options: "Hit-stop and impact, Fast, responsive input, Cancels into skills."

## What our version must do (acceptance criteria)

All numbers below are **our starting proposals** (60 Hz simulation), to be tuned by playtest, not Elsword data.

**Hit-stop**
- [x] On hit, attacker and target pause for `hitstop_ticks` (per move, data; default **2 ticks** [ours]). This is a very short tick-based impact pause, not a long freeze. A long freeze in some Night Watcher footage is the Ice Eldrit weapon proc, which we do not copy. The pause is part of the deterministic simulation (counts as ticks, not `Engine.time_scale`).
- [x] Inputs stay buffered through any freeze: frames recorded on frozen ticks do not age a buffered press (`InputHistory.mark_frozen`). Press-free frozen frames fold into one history slot, so back-to-back freezes (e.g. two players awakening) never push a press out of the 64-frame history. One freeze or hit-stop is at most `InputHistory.MAX_FREEZE_TICKS` (32 ticks) and `buffer_ticks` at most 31 [ours].
- [x] During hit-stop, inputs are still read and buffered.
- [ ] Target shakes (visual offset only) during hit-stop. Camera shake on heavy hits is already in (`CameraParams.shake_amplitude`, view only; set to 0 to disable).
- [x] Special skills: global time-stop (skill blackout / 暗転) + later a cut-in flash. Data-driven `MoveData.skill_freeze_ticks` per Special Active. Can be disabled in options later.

### Skill blackout (built)

Asty (t32u): a well-timed Special Active freezes the world so you can dodge an incoming hit, and he thought every skill above 100 MP did this, with a duration that differs per skill.

**What the sources actually say** (it is not a 100-MP rule):

| Finding | Source |
|---|---|
| Special Actives cause a "delay, a small period of time-stop, followed by the image cut-in", then the skill plays. Regular Actives are low-MP "Flexibility" skills and do not get this description. | ElWiki Skills: https://elwiki.net/w/Skills |
| Special Actives come in Tenacity (70–120 MP), Strength (130–240 MP) and Bravery (250–300 MP). A 70-MP Tenacity skill (Assault Kick) is still a Special Active, so it still freezes. | ElWiki Skills; Assault Kick: https://elwiki.net/w/Assault_Kick (70 MP); Rail Stinger: https://elwiki.net/w/Rail_Stinger (100 MP); Perfect Storm: https://elwiki.net/w/Perfect_Storm (200 MP) |
| "Most Special Actives" give **invincibility for a short time upon use**. Some monster attacks ignore it. | ElWiki Status Effects: https://elwiki.net/w/Status_Effects |
| One player guide says the screen darkens and everything stops "for about a second", and that the caster is invincible for the **entire** skill animation. That full-animation claim is stronger than ElWiki's "short time upon use". | Steam guide "An Introduction To Elsword": https://steamcommunity.com/sharedfiles/filedetails/?id=3214914243 |
| 暗転停止 (blackout freeze) applies to Special Actives and Awakening. Duration **differs per skill**: some about 3 s, some 0 s. It ends early if the caster flinches (no Super Armor) or if the caster's attack **hits anyone**. Only one freeze at a time; a later skill overwrites it, even if shorter. Range is roughly everyone on a 4:3 x1 screen (half duration at the edge). **Doors count as enemies** and a blackout delays the stage move. | wikiwiki.jp/elswordstart ゲーム仕様関連: https://wikiwiki.jp/elswordstart/%E3%82%B2%E3%83%BC%E3%83%A0%E4%BB%95%E6%A7%98%E9%96%A2%E9%80%A3 |
| Per-skill freeze times (2015-era table, may be stale) run from about 0.38 s to 2.46 s, many around 0.6 s. | wikiwiki.jp/ersword 暗転リレー: https://wikiwiki.jp/ersword/%E6%9A%97%E8%BB%A2%E3%83%AA%E3%83%AC%E3%83%BC |
| After the 2015-04-28 patch, mid-bosses and bosses are **immune** to blackout restraint. Regular monsters still freeze. | Same 暗転リレー page (header) |

**Not found:** current official per-skill freeze lengths, and whether invincibility is the freeze only or the whole animation (ElWiki vs the Steam guide disagree).

**Our rules** (data-driven, existing skill feel numbers unchanged):

- `skill_freeze_ticks` lives on the Special Active's first move (0 on follow-ups and on ordinary Actives).
- On cast, every other fighter gets that many ticks of hitstop, **except** the caster and anyone with `stoic_hits > 0` (our mini-boss / boss flag, per the 2015 patch). Doors still freeze.
- The caster keeps playing the move during the freeze (the awakening freeze still pauses everyone, including the awakener). Inputs stay buffered (`mark_frozen`).
- The caster is invulnerable for as long as the blackout lasts, from the moment of the cast, so a skill pressed on the tick an enemy hit would land dodges it. If the first hit ends the freeze early, that invulnerability ends with it; invulnerability from another source (a move's `invincible_to`, Mana Break, a get-up) is kept. We follow ElWiki's "short time upon use", not the Steam guide's full-animation claim: that is what makes the timing skilled [ours].
- The freeze ends early when the caster's first hit lands (wikiwiki).
- A later blackout overwrites an earlier one (wikiwiki).
- Values [est], a little longer than each skill's startup, in the post-2021 Awakening-freeze ballpark (~0.3 s) and varied by skill: Rail Stinger 18, Assault Kick 16 (70 MP, still freezes), Crescent Kick 20, Perfect Storm 24. Options to disable come later.

Awakening uses the same freeze-dodge (wikiwiki: 暗転停止 also applies to Awakening). The freeze and the invulnerability are `CharacterData.awk_freeze_ticks` (18, ~0.3 s [doc] ElWiki KR 07/2021), **the same whether 1, 2 or 3 beads are spent**. Only the awakened duration (30 s per bead) and the stack count change with beads.



**Impact**
- [ ] Per-hit VFX spawn at the hitbox/hurtbox overlap point, hit sounds per hit type, knockback vector + hitstun ticks per hit (data).
- [ ] Damage numbers and combo counter.

**Responsive input**
- [ ] **Input buffer:** a press arriving up to `buffer_ticks` (proposal 8-10) before a move's cancel window opens is executed at the first frame of that window.
- [ ] Input latency target: input sampled at the start of the tick it arrived; render shows the result in the next frame (target ≤ 2 frames end-to-end at 60 fps on an M-series Mac).
- [ ] Simulation runs at a **fixed timestep** decoupled from render frame rate (determinism + net-readiness).

**Cancels**
- [ ] Each move declares cancel windows by type: `dash`, `jump`, `command` (next node in the string), `skill`, `awakening`. Windows are frame ranges, in data.
- [ ] Commands can be canceled into skills during their `skill` window (proposal: from end of active frames to end of recovery).
- [ ] Skill-to-skill linking (Ara-style) is a **later** feature (M4+), off by default.
- [ ] Debug overlay: shows the current move, frame number, and which cancel windows are open (colored bar), so tuning is visual.
- [ ] Every value above is hot-reloadable from data files without restarting the game.

## Open questions

1. Do we want Elsword's skill time-stop + cut-in on every special skill? It is iconic but interrupts co-op flow; Elsword kept it.
2. Exact buffer and hit-stop numbers: tune with Asty in M1 playtests; record final values here.
3. Is there a "skill cancel" MP or cooldown cost? Proposal: no extra cost.

## Sources

- https://elwiki.net/w/Commands (stub sections; movement)
- https://elwiki.net/w/Skills (Special Active delay, cut-in, skill categories)
- https://elwiki.net/w/Awakening_Mode (awakening freeze 0.7 s → 0.3 s)
- https://elwiki.net/w/Eun%27s_Power (Ara's Skill Linking)
- https://elwiki.net/w/Nature%27s_Force_System (non-flinching hits)
- https://elwiki.net/w/Night_Watcher (dash cancel of X inputs)

## Images

None specific on ElWiki. Recommended: capture GIFs from our own builds for before/after comparisons of hit-stop tuning, stored in `docs/images/game-feel/`.

## Speed-buff trail (kept for later)

`CombatFx.show_dash_trail` (off by default) draws short whitish ghosts behind a running or sliding fighter (`dash_trail_color`, alpha 0.35). Asty asked to hide it for now (t25u) and keep it for a future speed pickup: in Elsword, a random speed item from small boxes and chests raises movement speed and shows this trail while it lasts. A pickup only needs to raise the run speed and set `show_dash_trail` to true for the buff's duration. The pickup itself is not built.



## M1 step 6 polish (view only)

- Hit sparks per hit type (`CombatFx.spark_style`): normal hits small (kicks gold, arrows blue); KD-type hits a bigger orange burst plus a flash; launches pale gold sparks shooting up; hits on a downed target (OTG) small and grey. [ours]
- Knockdown: an orange ring of bits on the floor; landing down: a bigger dust puff; death: a violet ring; respawn: a pale column. [ours]
- Enemy HP bar at the top of the screen for the enemy the player last hit or was hit by (name + HP), gone 4 s after the last exchange, like Elsword's monster bar. [ours]
- Debug builds: **F5** toggles a KD gauge above every fighter: fill toward the current limit (cap 130 plus a fading launch bonus shown in light blue), red when the next hit knocks down, DOWN / GETTING UP while down.

![Phoru knocked down, F5 gauges](../evidence/m1-phoru-kd-gauge-down.png)
![Enemy HP bar](../evidence/m1-phoru-enemy-bar.png)



## Finishing blows and boss-kill presentation (built)

View-only punch on a finishing blow (a hit that leaves the target at 0 HP) and on a boss or mini-boss death (`stoic_hits > 0`). The sim keeps ticking at 60 Hz; `Engine.time_scale` is never changed, and `CameraParams.shake_amplitude` (0.08) and `shake_decay` (18.0) stay as they are.

- The damage number is larger, paler gold, and pops before it floats up. Regular hits keep the usual 64-point gold number and get only a small scale pop. [ours]
- A short cream flash covers the screen, CombatFx pieces run at 0.4 speed for 0.22 s (0.32 s on a boss kill), and the camera zooms in slightly with a stronger shake (`SideCamera.FINISH_SHAKE` 0.14 / `BOSS_SHAKE` 0.20, `FINISH_ZOOM` 0.92 / `BOSS_ZOOM` 0.86). [ours]
- When the player's hit-stop starts, the camera does a smaller punch (`HITSTOP_SHAKE` 0.035, `HITSTOP_ZOOM` 0.975). The sim's `hitstop_ticks` are unchanged.

![A finishing blow on a training dummy](../evidence/feel-finish.png)

## Placeholder sound effects (built)

`game/audio/sfx_bank.gd` builds every sound in code from sine sweeps, square beeps and seeded noise. There are no audio files yet, so there is nothing to license. The bank is the same on every run. `SoundFx` (in main.tscn) plays a sound for these sim events:

| Event | Sound |
|---|---|
| hit | short noise burst + low thump; bigger hits play lower |
| knockdown | low falling thud |
| player projectile / monster projectile | whoosh / short sling |
| skill / skill denied | rising sweep / two low beeps |
| death | long falling sweep |
| stage gate opens / stage clear | 3-note chime / 4-note jingle (at most once per 5 s) |

Volume: the pause menu **Sound** button cycles Off, 25%, 50%, 80% and 100%. The choice is saved in `user://settings.cfg` under `audio/volume`, default 80. These are stand-ins. Each one can be swapped for a recorded sound later without touching the sim.

## Placeholder art polish (built)

- Monsters get two ears and two eyes on top of the capsule (`MonsterView._build_placeholder`), so they read as creatures rather than players.
- Projectiles look like what fired them (`ProjectileView.style_of`):
  - a plain pink arrow for commands;
  - a thick glowing cyan shaft with a fading trail for skills (Rail Stinger);
  - a spinning grey stone for monster shots (Slinger Phoru).
