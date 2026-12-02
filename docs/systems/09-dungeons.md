---
title: Dungeons - rooms, platforms, mini-boss, boss, end rank
system: dungeons
priority: P0
milestone: M2
status: draft
issue: 30
sources:
  - https://elwiki.net/w/Dungeons
  - https://elwiki.net/w/Tree_of_El
  - https://elwiki.net/w/Shadow_Forest
  - https://elwiki.net/w/Commands
  - https://elwiki.net/w/UI_Guide
  - https://elwiki.net/w/Fever
  - https://elwiki.net/w/Resurrection
  - https://elwiki.net/w/Stoic_Thresholds
  - https://steamcommunity.com/sharedfiles/filedetails/?id=163782761
  - https://wikiwiki.jp/elswordstart/%E3%82%B2%E3%83%BC%E3%83%A0%E4%BB%95%E6%A7%98%E9%96%A2%E9%80%A3
  - https://wikiwiki.jp/ersword/%E3%82%A2%E3%83%A9/%E3%82%B9%E3%82%AD%E3%83%AB
  - https://www.elwiki.net/w/Palace_of_Gold_Medovine
  - https://www.reddit.com/r/elsword/comments/50sp6v/how_do_i_get_a_s_rank_in_dungeon/
  - https://www.reddit.com/r/elsword/comments/pr5x7o/what_the_hell_is_technique_score/
  - https://www.reddit.com/r/elsword/comments/f62dob/getting_s_ss/
---

# Dungeons

> Tracking issue: [#30](https://github.com/asty8926/side-scrolling-game/issues/30) · Milestone epic: [#19](https://github.com/asty8926/side-scrolling-game/issues/19) · Research: [#33](https://github.com/asty8926/side-scrolling-game/issues/33)

## What it is in Elsword

### Structure

- "Dungeon play is the core of Elsword Online." Solo or party of **up to 4** (6 in raids). (Dungeons)
- A dungeon is a short chain of **rooms/stages** shown on a **Dungeon Layout** map: e.g. Shadow Forest = `START → ? → Boss` (image below). Rooms are connected by **doors**/portals (minimap icon "Door"; Tree of El trivia mentions "the portal effect for the room's door").
- The **minimap** in dungeons shows "the number of remaining mobs in an area"; icons exist for **Mini Boss**, **Boss** and **Door**. `M` shows the dungeon map. (UI Guide)
- Rooms are cleared by killing their mobs; **Fever** "fills up by one each time your party completes a room in a dungeon" (Fever page), which confirms rooms as the unit of progress. (The exact door-unlock rule, e.g. "all mobs dead → door opens / GO arrow", is the well-known behavior but not stated verbatim on pages read; treat as design.)
- Each dungeon page lists: description, recommended level, **Dungeon Layout** map, **Mobs** (each with named moves), **Mini Boss** (some dungeons), **Boss** (with named moves), boss intro/outro **dialogue** per character, boss drops, BGM (stage + boss track).
- Example (Shadow Forest, lvl 10-13): mobs with 1-3 moves each (e.g. "Wrathful Dryad's Spirit... Uppercut... His upper will have super armor"), **Mini Boss Kira-Kira** (3 moves), **Boss Awakened Banthus**.
- Example (Tree of El, lvl 2-3): 2 mob types (Mars: "Stick Attack"; Ruchi: "Rapid Kick"), **Boss Banthus** with 3 moves: Swing, Jumping Slash, Power Smash.

### Platforms

From ElWiki Commands: jump = "up by a single platform in height... most dungeon layouts are essentially layered in height by multiple platforms exactly one jump apart." `↓` drops through a platform. Double jumps ≈ 2 platforms (varies by character).

### Bosses

- Bosses/some monsters have **Stoic Thresholds** (hits before auto Super Armor + push-back knockdown), see [02-kd-knockdown.md](02-kd-knockdown.md).
- Reviving in a dungeon room **forcibly knocks down all enemies in the room** (Resurrection page). Elsword uses Resurrection Stones (10/day); we will not copy the economy.

### End-of-dungeon rank

**Not documented on ElWiki pages read.** Community knowledge (Reddit, forum posts; unverified):

- The results screen grades several categories, each with its own letter, and the **overall rank is derived from the category ranks, not from total score**. Categories mentioned: **Combo** (consecutive hits without interruption), **Technique** ("All combos and skills have a tech score... skills and combo hits that require you to hit more buttons / cost more mp will reward you with more tech score"; variety helps), **Damage taken / "Shot" score** (how much and how often you are hit), and **Time** (clear time) / damage dealt ("Hit score") depending on the era. A 2015 Japanese source says the current four score ranks replaced the former **time, combo, damage, technique** ranks.
- Letters seen: **SS (also shown as S+), S, A, B, C, D, F?** "There is no SSS/S++ in dungeons, only SS/S+" (forum). Full letter list **to verify**.
- Higher rank historically affected rewards (EXP/drop bonus; to verify).

## Why Asty loves it

> "I also really really love the dynamic and fast aspect of dungeons, their little platforms, their 'room' system, their mini-boss and boss system, their evaluation at the end (like S+, S, A, B, D...) to know how well we performed in the dungeon."

## What our version must do (acceptance criteria)

**Dungeon data**
- [ ] A dungeon is a data file: ordered graph of rooms (allow branches later), each room = platform layout + spawn waves + door(s) + optional mini-boss/boss flag. Editable by the dungeon editor (M2+) and by hand; hot-reloadable.
- [ ] Platform tiers are exactly **one jump** apart (shared constant with the character's jump height). Drop-through platforms vs solid ground are distinct types.
- [x] Room flow: sub-rooms behind barriers that open when cleared → door locked until all mobs are dead → break the door → fade and teleport to the next stage (built, see below). A minimap (top right) shows the stage; the banner shows remaining mobs.
- [ ] Short rooms: target 30-90 s per room for a competent player (our pacing target).

**Monsters (M2 minimum)**
- [ ] 2 mob types (melee rusher, ranged caster) with 1-3 named moves each, telegraphed attacks, hit/hurtboxes, KD values, hitstun, and simple AI (idle, approach, attack, retreat). Monsters **attack the player** and can juggle/knock down the player.
- [ ] 1 mini-boss (3 moves) and 1 boss (3-4 moves, one with super armor; stoic threshold).
- [ ] Collision: player-monster pushboxes (no overlap except during pass moves), hitbox/hurtbox per frame, platform collision for monsters too.

**Rank**
- [x] Results screen with per-category letters and an overall letter (built, see "Results and rank" below; the categories differ slightly). Our categories (explicit formulas, unlike Elsword): **Combo** (max combo + % of hits inside combos), **Technique** (sum of per-move technique points, with diminishing returns for repeating the same move → rewards variety and the `ZZZ<<>`/`>>ZX` toolkit), **Damage taken** (hits received + HP lost), **Time** (vs par time per dungeon).
- [x] Letters: SS, S, A, B, C, D (shown as SS for now; "S+" naming is open question 1). Thresholds in data (`data/rank/dungeon_rank.tres`; one file for now).
- [x] Overall rank = average of the category letters (rounded toward the worse letter), at most 2 letters better than the worst category. Documented and unit-tested.
- [ ] Co-op ready: per-player stats tracked by the simulation; party overall rank and per-player MVP.

## Sub-rooms, barriers and breakable doors (built)

### What Elsword does (research)

| Finding | Source |
|---|---|
| The stage door is invincible until every monster in the stage is dead; then you break it down to move on. | Steam guide "Elsword: Getting Started" (Wivyrn), https://steamcommunity.com/sharedfiles/filedetails/?id=163782761 |
| Doors count as enemies. Catching one in an awakening or skill blackout freezes it too, which delays the stage move, so time-attack players keep blackouts away from the door. | wikiwiki.jp/elswordstart, ゲーム仕様関連: https://wikiwiki.jp/elswordstart/%E3%82%B2%E3%83%BC%E3%83%A0%E4%BB%95%E6%A7%98%E9%96%A2%E9%80%A3 |
| Doors come in sizes: Ara's skill notes mention "character-sized doors" (キャラサイズの扉), so some doors are bigger than a character. | wikiwiki.jp/ersword, アラ/スキル: https://wikiwiki.jp/ersword/%E3%82%A2%E3%83%A9/%E3%82%B9%E3%82%AD%E3%83%AB |
| A room door has a portal effect. | https://elwiki.net/w/Tree_of_El (trivia) |
| Dungeons use barriers that repel players until a condition is met. | https://www.elwiki.net/w/Palace_of_Gold_Medovine |
| The boss fight follows right after the last door, and the boss room has none (it ends the dungeon). | NamuWiki Elsword dungeon pages, https://en.namu.wiki/w/%EC%97%98%EC%86%8C%EB%93%9C/%EB%8D%98%EC%A0%84 ; Asty (t29u) |
| Stages are split into sub-rooms by white blocking walls that open once that part is cleared. | Asty (t29u) |

**Not found:** door HP numbers, door sizes in units, the break-to-teleport delay, and how barriers look up close. Those values below are [ours] or [est].

### Our version

The `dungeon` setup (`data/rooms/dungeon_1.tres`) is a 36 m room (−6000 to 30000 sub, spawn −4000) split into three sub-rooms.

| Value | Ours |
|---|---|
| Barriers | at 9000 and 19000 sub (`RoomLayout.barriers`) [ours] |
| Monsters | 2 per sub-room: Phoru 3000, Thief 6500 / Slinger 14000, Phoru 16000 / Thief 23000, Slinger 26000 [ours] |
| Door | `door_small` at 28500 sub [ours] |
| Monsters respawn | no |

Doors are data (`DoorData`, a `CharacterData` with no AI and no moves) in `data/doors/`:

| Door | Size | HP | Hurtbox (sub) | Break delay |
|---|---|---|---|---|
| `door_small` | SMALL | 1500 [ours] | 900 × 1800 [ours] | 90 ticks (1.5 s) [est] |
| `door_large` | LARGE | 4000 [ours] | 1600 × 3000 [ours] | 90 ticks [est] |

How it works (all derived from fighter state, so the snapshot is unchanged):

- A barrier is closed while any living monster has its home left of it (`SimWorld.barrier_closed`). Closed barriers keep every living fighter on its own side (`clamp_to_barriers`, after body separation and after knockback). Monsters behind a closed barrier do not aggro on players on the other side. The death that opens a barrier raises `barrier_open`.
- The door is a fighter. While any monster stands it is locked: hits and arrows pass through it with no effect. The last death raises `door_unlock`.
- An unlocked door takes damage only: no hitstun, knockback, KD or knockdown. A standing door is also a wall, so nobody walks or combos past it.
- At 0 HP it breaks (`door_break`), and `break_delay_ticks` later the sim raises `stage_exit` once. Hit-stop pauses that count, like Elsword's blackout delay. F4 reset does not rebuild a broken door.
- The view draws the barriers as pulsing translucent white walls that fade out when they open. The door is a stone frame with wooden leaves. It shows chains while locked, a gold glow once unlocked, shakes and cracks as it loses HP, and bursts into planks with a white portal when it breaks.
- The banner reads "Monsters left: n" (this sub-room), "Barrier open - head right >>", "Break the door! >>" and "Door broken!". On `stage_exit` the screen fades to white (0.5 s [est]), the next stage loads with HP and MP carried over, and it fades back in. After the last door it goes back to the training room. A stage without a door (a boss room) shows DUNGEON CLEAR once its monsters are dead.
- To get there: pause (Esc) and pick **Dungeon: stage 1**, or start with `godot --path . -- --setup=dungeon`.

Evidence: `docs/evidence/dungeon-door-barrier.png` (a closed barrier), `dungeon-door-cracked.png` (unlocked door at 27% HP), `dungeon-door-broken.png` (planks and the white portal).

## Stage 2 and the Phoru Chief (built)

`dungeon_2` setup, `data/rooms/dungeon_2.tres`: a 30 m room with a two-tier platform block in the middle. Barriers at 7000 and 16000 split it into three sub-rooms: two Thief Phorus, then a Phoru and a Slinger, then a Slinger and the **Phoru Chief**, in front of a `door_large` (door_x 22500). All values are [ours].

| Phoru Chief | Value |
|---|---|
| HP / attack | 12000 / 450 |
| Walk speed | 22 |
| Aggro / attack / stop | 9000 / 1300 / 900 |
| Slam | startup 40 (long telegraph), active 7, recovery 36; 100%, kd 40, pushback 400, camera shake |
| Hurtbox | 900 × 1300 (the view is drawn 1.45× bigger, dark red) |
| Leap (`ai_far_move`, 1300–4500 away) | startup 22, then a 18-tick forward rush of 110 sub/tick; 90%, knocks down |
| Uppercut (`ai_anti_air_move`) | against a player in the air above it, within 1300: startup 16, active 6; 80%, launches (vy 260) |

The acceptance criteria call for a mini-boss with 3 moves, so the Chief has three: slam, leap and uppercut. `CharacterData.ai_anti_air_move` is new. The AI uses it when the nearest player is airborne more than a third of a body above the monster and inside the attack range, which punishes jump-ins and juggles. Z and X are taken by the slam and the leap, so the uppercut is a 0-MP SKILL on skill key 1. All values are [ours].

## The boss room (built)

`dungeon_3` setup, `data/rooms/dungeon_3.tres`: the last stage. Like Elsword's boss room it has no door and no barriers (NamuWiki: the boss fight follows the last door; Asty, t29u: "the final (boss) room doesn't have a door"). Breaking the stage 2 door teleports here. Beating every monster shows DUNGEON CLEAR and goes back to the training room.

| Value | Ours |
|---|---|
| Room | −6000 to 18000 sub, two tier-1 platforms |
| Monsters | the **Phoru King** at 10000, Phorus at 4000 and 15000 |
| Phoru King | HP 30000, attack 520, hurtbox 1200 × 1700, walk 26, aggro 20000, cooldown 80. Drawn 1.9× and gold. Kit below. [ours] |
| Banner | "BOSS  -  monsters left: n"; HUD title "Dungeon  -  Boss" |

Pause menu: **Dungeon: boss room** jumps straight there.

### The Phoru King's kit (built)

Elsword bosses read through a few named moves (Banthus: Swing, Jumping Slash, Power Smash; ElWiki Tree of El), Super Armor (a red outline) and a Stoic Threshold (ElWiki). The King uses those same ideas. Slam, charge and roar numbers are unchanged; the jump smash and the low-HP shockwave are new [ours]:

| Move | When | Frames (startup / active / recovery) | Hit |
|---|---|---|---|
| Slam | player within 1500 sub | 36 / 7 / 34 | 100%, kd 40, pushback 450, camera shake |
| Jump smash | player 1500 to 4200 sub away, or jumping in above it | jumps (`start_vy` 280, like a player jump; `start_vx` is aimed so the landing smash meets the player), then a 2 / 8 / 24 landing smash | 110%, kd 40, pushback 500, camera shake |
| Charge | player 4200 to 9000 sub away | 30 / 30 / 40, rushes 4200 sub | 80%, knockdown, pushback 600 |
| Shockwave | phase 2: HP at most 50%, within 4000 sub at about the same height (anti-air jump still first; farther than that, mid-range jump, charge, or walk) | 24 / 16 / 28, eight 500-sub slices that travel 4000 sub along the floor | 90%, knockdown, pushback 800, camera shake |
| Roar | the 12th hit of one combo (stoic threshold) | 8 / 6 / 30, 3600 sub wide around it | 30%, knockdown, pushback 1200, camera shake |

All five have Super Armor: hits deal damage but do not flinch it or stop the move, and the view draws a red outline. Between attacks it flinches normally, so the player combos it after a whiff, until the Roar breaks the combo.

Evidence: `docs/evidence/dungeon-boss-room.png`, `docs/evidence/boss-super-armor.png` (the red outline during the slam).

## Recovery drops (built)

ElWiki (Power-ups, "Recovery Items"): food heals a share of HP and fruit restores MP. They only appear in dungeons and fields, and the player picks them up. Values from that page [doc]: Egg 10% HP, Seasoned Chicken 25% HP, Blueberry 50 MP, Pear 100 MP.

| Monster | Drops | Chance [ours] |
|---|---|---|
| Phoru, Thief Phoru, Slinger Phoru | Egg or Blueberry | 35% |
| Phoru Chief | Seasoned Chicken or Pear | 100% |

How it works:

- A monster's death rolls `drop_chance_pct` on the sim's seeded rng, then picks one of `CharacterData.drops`. The roll is deterministic and lives in the snapshot (v17 adds the pickup list).
- A pickup lies where the monster died. The first living player within 500 sub (and one tier in height) takes it by walking over it, raising a `pickup` event. HP and MP never go past max.
- It vanishes after 30 s [ours] and blinks in its last 3 s. At most 16 lie on the floor at once; more drops are skipped.
- PickupView draws food as small egg shapes and fruit as spheres in the item's color, bobbing and spinning. The pickup has its own chime.

Not found: Elsword's drop rates and how long dropped items stay. Those are [ours].

Evidence: `docs/evidence/dungeon-drops.png`.

## Results and rank (built)

After the boss room's DUNGEON CLEAR banner, a results screen shows four categories with a letter each, and the overall rank. Physical Z, Enter or Space goes back to the training room. Stats are counted from sim events by `DungeonRun` (view side, no snapshot change). A run starts on a fresh entry to any stage and lasts across the teleports. Leaving the dungeon ends it.

| Category | What counts | SS / S / A / B / C bars [ours] |
|---|---|---|
| Clear time | ticks from entry to the boss's death | ≤ 150 / 210 / 270 / 360 / 480 s |
| Max combo | most hits in one combo on a monster (doors do not count) | ≥ 30 / 20 / 12 / 7 / 3 |
| Technique | each move start scores 10, 6, 3, then 1 for repeats of the same move (variety pays) | ≥ 300 / 220 / 150 / 90 / 40 |
| Hits taken | hits the player received | ≤ 0 / 3 / 6 / 10 / 15 |

Overall: the average letter, rounded toward the worse one, and never more than 2 letters better than the worst category. Elsword's exact formulas are not published (see "End-of-dungeon rank" above), so ours are explicit and tunable in `data/rank/dungeon_rank.tres`.

Evidence: `docs/evidence/dungeon-results.png`.

**Saved progress (built).** Each results screen writes the active character slot (see [14-characters.md](14-characters.md)) through `SaveGame`: the number of clears, the best overall rank and the fastest clear time, plus ED. It then shows them under the rank as "Best  A  4:05   (clears: 3)", or "NEW BEST!" in gold when this run beat the rank or the time. It is view-side only, never read by the sim, and validated like `settings.cfg`: a missing, invalid or unknown-version file starts fresh with a warning. Tests point `SaveGame.default_path` at a scratch file.

## Dungeon room format (built)

Each stage is one `RoomLayout` file in `data/rooms/` (`dungeon_1.tres`, `dungeon_2.tres`, `dungeon_3.tres`). It holds:
- bounds, floor and spawn;
- one-way platforms (`RoomPlatform`: x, tier, width);
- sub-room `barriers` (x list);
- the end `door` (a `DoorData`) and its `door_x`;
- `monsters`, a list of `MonsterSpawn` (monster data + floor x).

Monsters are added in list order, so fighter ids (and replays) stay stable.

`RoomLayout.validate` rejects:
- a monster with no data;
- a monster outside the room;
- a monster at or right of the door.

Each dungeon is a `DungeonData` file under `data/dungeons/` (Forest Road, recommended level 1, then Pine Hollow, recommended level 3 [ours]). The town gate opens a select list of those files. Pine Hollow adds two Ruben-forest monsters (Elwiki, Tree of El and White Mist Swamp): the **Tree Knight** (a melee fairy-knight with a stick slash and a lunge) and the **Apple Mong** (keeps its distance and throws apples that fly through other monsters, like the Slinger Phoru's stones). Unlike the Slinger, it walks back when the player steps inside its 4200-sub pocket, and stands still between 4200 and 4500 so the walk does not jitter (`ai_retreat_range` / `ai_stop_range`, [ours]). Stats and timings are [ours]. Stage 1 has Tree Knights and Apple Mongs with Thief Phorus; stage 2 keeps a Slinger and ends with the Phoru Chief behind a door; stage 3 is a Phoru Chief fight with one of each new monster and no door. Stage order lives on the dungeon; `SimSetup.next_stage` follows it. To make a room, copy a `.tres` file and edit it in the Godot inspector.

## Room editor, first version (built)

`tools/room_editor/room_editor.tscn` is a `@tool` scene. To use it:
1. Open it in the Godot editor.
2. Set `layout` to a room file (`data/rooms/*.tres`) and press **Load**.
3. Drag the pieces in the 2D view: platforms (brown bars), monsters (red dots), barriers (white walls), the door and the spawn (blue dot).
4. Press **Save**.

Scale is 1 px = 10 sub. x snaps to 50 sub, and platforms snap to the nearest tier.

To add a piece, duplicate a handle node; to remove one, delete it. A platform's width and a monster's data are set in the handle's inspector. Save first runs `RoomLayout.validate` and refuses to write an invalid room, printing the problems.

Evidence: `docs/evidence/room-editor.png` (dungeon_1 loaded).

![Room editor](../evidence/room-editor.png)

## Minimap (built)

`game/ui/minimap.gd` sits in the top right of every dungeon stage, like Elsword's dungeon map. It shows the whole stage:
- the floor and platforms;
- closed sub-room barriers (white lines, gone once open);
- the end door (brown);
- monsters (red dots), with Stoic bosses as a bigger gold dot;
- drops (green);
- the player (blue).

It is view-only (it reads the sim every tick) and hidden in the training rooms. The size is ours (360 × 90 px).

Evidence: `docs/evidence/dungeon-minimap.png`.

## Boss HP gauge (built)

`game/ui/boss_bar.gd` shows a wide HP gauge under the stage banner while a boss is alive (a monster with a Stoic threshold, so the Phoru King for now). As in Elsword, a boss's HP is split into stacked layers ("Bosses can have lots of health bars in Elsword", TV Tropes, Multiple Life Bars). Each layer has its own color, the next layer shows behind the top one, and an "x N" counter gives the layers left.

| Value | Ours | Tag |
|---|---|---|
| HP per layer | 3000 (the King's 30000 HP = 10 layers) | [ours] |
| Colors | red, orange, yellow, green, blue, purple, cycling | [ours] |

View-only. It hides once the boss is down. Evidence: `docs/evidence/boss-hp-bar.png`.

## Open questions

1. Rank letters: confirm Asty's memory (S+, S, A, B, D...) vs SS/S+ naming; do we show F?
2. Does rank give rewards in our game (we have little loot)? Proposal: cosmetic + best-rank record per dungeon.
3. Depth: purely 2D plane, or Elsword-like occasional multi-line "lanes"? Elsword is a single 2D plane with platforms. Proposal: single plane.
4. First dungeon theme and boss design (our IP).

## Sources

- https://elwiki.net/w/Dungeons
- https://elwiki.net/w/Tree_of_El
- https://elwiki.net/w/Shadow_Forest
- https://elwiki.net/w/Commands (platform heights)
- https://elwiki.net/w/UI_Guide (minimap, dungeon map, doors)
- https://elwiki.net/w/Fever (room completion)
- https://elwiki.net/w/Resurrection
- https://elwiki.net/w/Stoic_Thresholds
- Rank (community, unverified): https://www.reddit.com/r/elsword/comments/50sp6v/how_do_i_get_a_s_rank_in_dungeon/ , https://www.reddit.com/r/elsword/comments/pr5x7o/what_the_hell_is_technique_score/ , https://www.reddit.com/r/elsword/comments/f62dob/getting_s_ss/ , https://elsword.publog.jp/archives/32643581.html , https://www.elitepvpers.com/forum/elsword/3151826-need-help-ss-ranks.html

- https://tvtropes.org/pmwiki/pmwiki.php/Main/MultipleLifeBars (Elsword bosses have many stacked HP bars)

## Images

| Local | What | Source |
|---|---|---|
| `../images/dungeons/2-1map.png` | Shadow Forest layout: START → ? → Boss | https://elwiki.net/w/Shadow_Forest |
| `../images/dungeons/NEWTree_of_El_Map.png` | Tree of El layout | https://elwiki.net/w/Tree_of_El |
| `../images/dungeons/New2-5Map.png` | Wally's Castle layout | https://elwiki.net/w/Wally%27s_Castle |
| `../images/dungeons/1-1new2.png` | Tree of El screenshot (platform look) | https://elwiki.net/w/Tree_of_El |
| `../images/dungeons/NewKiraKira.png` | Mini-boss Kira-Kira | https://elwiki.net/w/Shadow_Forest |
| `../images/dungeons/22AwakenedBanthus.png` | Boss Awakened Banthus | https://elwiki.net/w/Shadow_Forest |
| `../images/dungeons/Minimap_Icon_-_*.png` | Minimap icons: door, mini boss, boss | https://elwiki.net/w/UI_Guide |
| `../images/dungeons/DungeonSelect.png`, `Dungeonbasics-a.png` | Dungeon select UI | UI Guide / Dungeons |
| `../images/dungeons/OldDungeonUI.jpg` | Old (2007-2009) dungeon UI | https://elwiki.net/w/UI_Guide |

![Shadow Forest layout](../images/dungeons/2-1map.png)
![Tree of El](../images/dungeons/1-1new2.png)
