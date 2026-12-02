---
title: Town - NPCs, dialogues, shops
system: town
priority: P1
milestone: M3
status: draft
issue: 31
sources:
  - https://elwiki.net/w/Elder_Village
  - https://elwiki.net/w/NPCs
  - https://elwiki.net/w/Hoffman
  - https://elwiki.net/w/Lenphad
  - https://elwiki.net/w/Luichel
  - https://elwiki.net/w/Echo_(NPC)
  - https://elwiki.net/w/UI_Guide
  - https://elwiki.net/w/Tree_of_El
---

# Town: NPCs, dialogues, shops

> Tracking issue: [#31](https://github.com/asty8926/side-scrolling-game/issues/31) · Milestone epic: [#20](https://github.com/asty8926/side-scrolling-game/issues/20)

## What it is in Elsword

- Towns (villages) are walkable side-scrolling hubs between dungeons. Example **Elder Village**: "the small town situated in the northern region of Lurensia", level 6 to enter, connected `Ruben Village ← Elder Village → Wally's Memorial Bridge` (a hunting field).
- **NPC roster per town** (Elder): **Hoffman** ("Elder Village's Merchant", leader of the merchant guild), **Lenphad** ("Elder Village's Blacksmith": "Welcome to Sword Smith Cats! I'm Lenphad. We sell the best weapons around." Also enhances equipment), **Luichel** ("Elder Village's Accessory Shop", ex-thief jeweler), **Echo** (alchemist). Plus "Special NPCs" present in every town: Ariel, Camilla (PvP/sparring), Luriel, Adams, Myu.
- Each NPC page has: role, age, race, location, voice actor, background, relations, and lines. NPCs are also story actors (e.g. Hoffman greets the party and explains Banthus's heists).
- Minimap in towns shows NPCs by function icons: Board, Mailbox, Blacksmith, Alchemist, Accessory Shop, etc. (UI Guide)
- Early versions (2007-2008 KR) had **menu-based towns** (no walking): "Villages were all simply select screens" (UI Guide trivia); images below. Elder was among the first towns with 3D elements (stairs).
- Dungeons also have **dialogue**: boss intro/outro lines and per-character victory quotes (Tree of El page).
- Channels: you can switch channel "only in towns" (UI Guide). See [12-fields-channels-party.md](12-fields-channels-party.md).

## Why Asty loves it

> "...as well as a city with NPCs and their dialogs and shops." He wants **visual editors**: "dialogues with visual nodes builder", "shops".

## What our version must do (acceptance criteria)

**Town**
- [x] One walkable town map (side-scrolling, platforms allowed), no combat, exits to the dungeon select / dungeon entrance. (First version: no monsters; attacks still work.)
- [ ] (placed and talking; shops not built) 3-4 NPCs: merchant (consumables, but **no MP potions**), blacksmith (weapon/equipment shop), accessory shop, quest/story NPC.
- [ ] (all but minimap icons) Interact key (physical-position binding) opens dialogue when near an NPC; NPC name + role label above head; minimap icons by role.

**Dialogue**
- [ ] (built as our own `.tres` graph; hot reload not yet) Dialogue = **node graph data** (nodes: line, choice, condition, action like `open_shop`, `give_item`, `set_flag`); stored as text so agents and diffs can read it; validated at load; hot-reloadable. Planned tool: [Dialogue Manager](https://github.com/nathanhoad/godot_dialogue_manager) (`.dialogue` text files + editor tab), see [ADR 0002](../decisions/0002-addons-and-tooling.md); re-check at M3 start.
- [ ] A **visual node editor** (M3 stretch or M3.5) that reads/writes the same files (e.g. a small Godot `GraphEdit` editor plugin on top of Dialogue Manager files). Until then, the file format + a validator + an in-game "reload dialogues" key.
- [ ] (name and choices with ↑/↓ built) Portrait, name, typewriter text, choices with keyboard navigation.
- [ ] Localization-ready: lines referenced by key (FR/EN later; Asty is French-speaking).

**Shops**
- [ ] (buy only; no stock rules or selling yet) Shop = data (inventory list, prices, stock rules); buy/sell UI with keyboard navigation; currency counter.
- [x] (no custom inspector yet) Shops are Godot Resources (`.tres`) edited in the inspector (custom inspector if the item list gets clumsy), hot-reloadable.

## First town (built)

- Setup `town`: `data/rooms/town.tres` with the ranger alone. Its spawn is at the west end and it has one platform stack. It is reachable from the pause menu ("Town").
- `data/town/town.tres` (`TownData`) holds the title "Hearth Village" [ours], four `NpcData` and the dungeon gate x. It is validated at load: 3-4 NPCs, each with a name and lines and standing inside the room; no monsters, door or barriers; the gate inside the room.
  - Old Corrin, elder (story). He points to the Phoru King.
  - Pell, merchant. "Mana potions? Not here, friend. Out there, your combos are your mana."
  - Brann, blacksmith.
  - Lisette, accessories.
  - Names and lines are ours.
- `TownView` (main.tscn) draws each NPC as a capsule with a name and role label, and the gate as a pale portal at the east end.
  - Near an NPC (within 1.2 m), a prompt "[F]  Talk to …" appears. **Interact** is physical F, a new action listed in the pause menu.
  - Interact or Z shows the next line. The sim waits while the box is open (`menu_paused`).
  - Walking into the gate opens the dungeon-select list (currently Forest Road). Interact or Z enters its first stage; X closes the list, and the player must step off the gate before it opens again.
- NPCs and dialogue are view and app data, never sim state: talking is single-player UI, and co-op towns are a later concern (doc 12).
- Not built yet: selling, using items, the blacksmith and accessory shops, portraits and typewriter text, minimap icons, and a real town backdrop (it reuses the training hall).

Evidence: `docs/evidence/town.png`, dungeon select: `docs/evidence/dungeon-select.png`.

## Dialogue graphs (built)

- `DialogueGraph` (`.tres`, text, diff-friendly) holds a `start` id and `DialogueNode`s [ours]. Node kinds:
  - LINE: shows `text`, then goes to `next`.
  - CHOICE: shows `text` and `choices`; choice i goes to `choice_next[i]`.
  - ACTION: runs `set_flag` / `clear_flag` (arg = flag), or records `give_item` (arg = item) / `open_shop` as a request for the shop UI to come; then goes to `next`.
  - CONDITION: goes to `next` when flag `arg` is set, else to `else_next`.
  - END: closes the box.
- Validated at load (an NPC with a broken graph fails `TownData.validate`): unique ids, start exists, every link exists, every node reachable, every node can reach an END, no ACTION/CONDITION loop without a line or choice in between (so the runner cannot hang), known actions, an arg where one is needed, one target per choice.
- `DialogueRunner` walks a graph and stops on lines and choices. Flags live in `TownView.flags` for the session (not saved yet).
- In the box, ↑/↓ (the movement keys) move the ▶ highlight, wrapping around; Interact or Z picks it.
- `NpcData.dialogue` replaces `lines` when set. Old Corrin (`data/dialogue/elder.tres`) greets once, sets `met_elder`, then offers "The Phoru King / The doors / Goodbye / A hunt"; Pell (`data/dialogue/pell.tres`) says something else once you have met Corrin.
- Why not Dialogue Manager yet (ADR 0002 said re-check at M3 start): the addon adds its own runtime and syntax; this graph is ~200 lines, has no dependency, and its node kinds map 1:1 to a later `GraphEdit` editor. Switching stays possible because the node kinds match Dialogue Manager's (line, response, condition, mutation).

![Town](../evidence/town.png)

## First town (built)

- Setup `town`: `data/rooms/town.tres` with the ranger alone. Its spawn is at the west end and it has one platform stack. It is reachable from the pause menu ("Town").
- `data/town/town.tres` (`TownData`) holds the title "Hearth Village" [ours], four `NpcData` and the dungeon gate x. It is validated at load: 3-4 NPCs, each with a name and lines and standing inside the room; no monsters, door or barriers; the gate inside the room.
  - Old Corrin, elder (story). He points to the Phoru King.
  - Pell, merchant. "Mana potions? Not here, friend. Out there, your combos are your mana."
  - Brann, blacksmith.
  - Lisette, accessories.
  - Names and lines are ours.
- `TownView` (main.tscn) draws each NPC as a capsule with a name and role label, and the gate as a pale portal at the east end.
  - Near an NPC (within 1.2 m), a prompt "[F]  Talk to …" appears. **Interact** is physical F, a new action listed in the pause menu.
  - Interact or Z shows the next line. The sim waits while the box is open (`menu_paused`).
  - Walking into the gate opens the dungeon-select list (currently Forest Road). Interact or Z enters its first stage; X closes the list, and the player must step off the gate before it opens again.
- NPCs and dialogue are view and app data, never sim state: talking is single-player UI, and co-op towns are a later concern (doc 12).
- Not built yet: shops and currency, portraits and typewriter text, minimap icons, and a real town backdrop (it reuses the training hall).

Evidence: `docs/evidence/town.png`.

## Dialogue graphs (built)

- `DialogueGraph` (`.tres`, text, diff-friendly) holds a `start` id and `DialogueNode`s [ours]. Node kinds:
  - LINE: shows `text`, then goes to `next`.
  - CHOICE: shows `text` and `choices`; choice i goes to `choice_next[i]`.
  - ACTION: runs `set_flag` / `clear_flag` (arg = flag), or records `give_item` (arg = item) / `open_shop` as a request for the shop UI to come; then goes to `next`.
  - CONDITION: goes to `next` when flag `arg` is set, else to `else_next`.
  - END: closes the box.
- Validated at load (an NPC with a broken graph fails `TownData.validate`): unique ids, start exists, every link exists, every node reachable, every node can reach an END, no ACTION/CONDITION loop without a line or choice in between (so the runner cannot hang), known actions, an arg where one is needed, one target per choice.
- `DialogueRunner` walks a graph and stops on lines and choices. Flags live in `TownView.flags` for the session (not saved yet).
- In the box, ↑/↓ (the movement keys) move the ▶ highlight, wrapping around; Interact or Z picks it.
- `NpcData.dialogue` replaces `lines` when set. Old Corrin (`data/dialogue/elder.tres`) greets once, sets `met_elder`, then offers "The Phoru King / The doors / Goodbye / A hunt"; Pell (`data/dialogue/pell.tres`) says something else once you have met Corrin.
- Why not Dialogue Manager yet (ADR 0002 said re-check at M3 start): the addon adds its own runtime and syntax; this graph is ~200 lines, has no dependency, and its node kinds map 1:1 to a later `GraphEdit` editor. Switching stays possible because the node kinds match Dialogue Manager's (line, response, condition, mutation).

![Town](../evidence/town.png)

## Kill quests (built)

- One active hunt at a time, stored on the character save (`quest_id`, `quest_count`, `quests_done`). Missing keys load as empty and are not a repair.
- Catalog [ours]: **Forest Road hunt** (`phoru_hunt`) — defeat 5 Phorus (Phoru, Thief Phoru, or Slinger Phoru). Reward: 200 ED and 40 EXP.
- Dialogue actions `accept_quest` and `turn_in_quest` take a quest id (the graph validator checks it). Old Corrin offers the hunt from the "A hunt" choice. Flags `quest_active_*`, `quest_ready_*`, and `quest_done_*` are synced from the save when a talk starts.
- Dungeon kills count toward the active hunt in `ProgressTracker` (same write as EXP and drops, including a pending retry if the write fails).
- Talking cannot change a quest while a replay is being recorded.

## Open questions

1. How much economy do we want? Proposal: one currency, equipment with few stats, consumables (HP only), cosmetic later.
2. Story/quest system scope for M3: more hunts (Tree Knights in Pine Hollow), a board NPC, and more than one active quest. First hunt is on Old Corrin.
3. Town art direction (our own IP).

## Sources

- https://elwiki.net/w/Elder_Village
- https://elwiki.net/w/NPCs
- https://elwiki.net/w/Hoffman , https://elwiki.net/w/Lenphad , https://elwiki.net/w/Luichel , https://elwiki.net/w/Echo_(NPC)
- https://elwiki.net/w/UI_Guide
- https://elwiki.net/w/Tree_of_El (dungeon dialogue)

## Images

| Local | What | Source |
|---|---|---|
| `../images/town/2-Vnew2.png` | Elder Village screenshot | https://elwiki.net/w/Elder_Village |
| `../images/town/Elder_Village_Map.png` | Elder Village map with NPCs | same |
| `../images/town/Npc_hofmann.jpg`, `Npc_lenpad.jpg`, `Npc_luichel.jpg`, `Npc_echo.jpg` | NPC portraits | same |
| `../images/town/ElderVillageMenu.jpg`, `ElderVillageMenu2.jpg` | 2007-2008 menu-based town UI | same |

![Elder Village](../images/town/2-Vnew2.png)
![Elder map](../images/town/Elder_Village_Map.png)

## First shop (built)

- Currency: **ED** (Elsword's currency name). The save keeps `wallet/ed` and an `items` section (id -> count), validated at load like the rest.
- Until monsters drop ED, each clear pays ED by overall rank: SS 1500, S 1200, A 1000, B 800, C 600, D 400 [ours] (`clear_ed` in data/rank/dungeon_rank.tres). The results screen shows "+N ED (wallet M)".
- `ItemData` (id, name, kind, price, description) and `ShopData` (title, items) are `.tres` in `data/shops/<id>.tres`. Validation: a title, at least one item, unique ids, prices >= 1, and no MP potions (`mana_potion` ids) unless the shop allows them.
- Dialogue opens a shop with the action `open_shop` and the shop id as arg; the graph validator checks that the shop exists and is valid. The shop opens when the talk ends.
- Pell's Provisions (`data/shops/pell.tres`) [ours]: Apple 50, Baked Bread 120, Roast Meat 300, Antidote 80. Items are only kept for now; using them comes with the inventory.
- `ShopView`: ↑/↓ choose (wraps over the items and a Leave row), Interact/Z buys, X or Leave closes; the sim waits while it is open. Each purchase is saved at once; not enough ED shows a message and spends nothing.
