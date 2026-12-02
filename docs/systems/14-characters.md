---
title: Character select and save slots
system: characters
priority: P1
milestone: M3
status: built
sources: []
---

# Character select and save slots

Boot opens an Elsword-style character list, not a Continue / New Game title. You create a character, give it a name, and play; several characters live in separate slots. Each slot keeps its own level, EXP, class, skills and slots, ED, items, dungeon records and last room.

## What is built

- Six slots in `user://saves/slot_N.cfg`, format `SaveGame` version 2.
- Version 1 `user://save.cfg` files still load. The first time the list is opened, a readable legacy file is copied into the first empty slot and named Rena. The original file is kept. A recoverable `.tmp` leftover from an interrupted write counts as a present file, both for the legacy save and for an already-occupied slot. An unreadable or unknown-version legacy file is skipped and the migration flag is left unset, so a later valid load can still be copied. A readable file with one invalid field still migrates: that field is reset to its default and the rest of the progress is kept.
- Create: pick an empty slot, type a name (2–12 letters, digits, spaces, hyphens or apostrophes, at least one letter) [ours], confirm with Enter. New characters start as Rena (Ranger). Play starts in town.
- Select a named slot with Z to enter that character's last room (town until mid-run saves exist).
- X on a named slot asks to delete it; Z confirms, X cancels. This cannot be undone.
- After a character is in play, the pause menu's Characters button opens the list again. X on an empty slot closes it.
- `--setup=` and GUT skip the overlay so tests and debug jumps still start in the requested room.
- Shop purchases and dungeon results write to the active slot (`SaveGame.default_path`), even if the town was not rebuilt after a character switch.
- Levels and EXP are stored on the slot. Killing a dungeon monster awards EXP (Phoru 10, Thief 14, Slinger 16, Chief 40, King 80) [ours]; a dungeon clear adds 100 EXP minus 15 per rank letter below the best [ours]. The curve to the next level is 80 + 40 × current level [ours]. Combat stats do not scale with level yet.
- The skill window (pause menu Skills, or K) assigns unlocked Special Actives to the four skill keys (A/S/D/C). Unlock levels [ours]: Rail Stinger and Assault Kick at 1, Perfect Storm at 5, Crescent Kick at 10. A new level-1 character starts with Rail Stinger and Assault Kick assigned and the last two slots empty. Locked skills cannot be assigned. A skill already on another key is rejected, not moved. A key still cooling down cannot be cleared or reassigned, so a cooldown stays with that skill. Recorded replays store the loadout they were started with and restore the previous global after playback. The sim never reads the save; `SimSetup.skill_loadout` is applied when the character is selected.
- The inventory (pause menu Inventory, or I) shows the bag and three equipment slots: weapon, armor, accessory. Equipment drops in dungeons [ours] (regular Phorus 20%, Chief 40%, King 60%). Equipped gear adds attack and max HP through `SimSetup.bonus_attack` / `bonus_max_hp` when the world is built, without mutating shared character data. Consumables still cannot be used.
- The player panel shows `Lv. N    EXP  a / b`. After a first job is chosen, the job name is prefixed (`Combat Ranger    Lv. 16    EXP  a / b`). The results screen shows EXP gained (kills from every stage plus the clear bonus) and a level-up note.
- First class advancement is quest-free at level 15 [ours]. The class window (pause menu Class, or offered once when the character enters town) lets you pick Combat Ranger, Sniping Ranger or Trapping Ranger. The choice is saved on the slot and cannot be undone. Combat, skills and commands are unchanged for now; the job is identity and a hook for later path-specific skills.

## Files

- `game/ui/save_game.gd`, `game/ui/save_slots.gd`, `game/ui/character_select.gd`, `game/ui/skill_book.gd`, `game/ui/skill_window.gd`, `game/ui/gear_book.gd`, `game/ui/inventory_window.gd`, `game/ui/class_book.gd`, `game/ui/class_window.gd`
- Tests: `test/unit/test_save_slots.gd`, `test/unit/test_skill_book.gd`, `test/unit/test_skill_loadout.gd`, `test/unit/test_gear_book.gd`, `test/unit/test_class_book.gd`, `test/view/test_character_select.gd`, `test/view/test_skill_window.gd`, `test/view/test_inventory_window.gd`, `test/view/test_class_window.gd`

Evidence: `docs/evidence/character-select.png`, `docs/evidence/skill-window.png`, `docs/evidence/inventory.png`, `docs/evidence/class-window.png`.
