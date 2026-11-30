class_name DoorData
extends CharacterData
## A stage door (docs/systems/09-dungeons.md): the last thing in a dungeon
## stage. It counts as a target like a monster but never acts. It cannot be
## hurt while any monster of the stage is alive. Once its HP reaches 0 it
## breaks, and after `break_delay_ticks` the stage ends (the game fades and
## teleports to the next stage).
##
## Elsword has character-sized doors and bigger ones that need more damage
## (wikiwiki.jp/ersword, Ara: "キャラサイズの扉"). The exact HP and sizes are
## not published, so the values in data/doors/*.tres are [ours].

enum Size { SMALL, LARGE }

## Which look the view uses (the hurtbox sets the real size).
@export var size: Size = Size.SMALL
## Ticks from the break to the stage exit (teleport). Not documented. [est]
## Hit-stop pauses the count, like Elsword where skill blackouts delay the
## stage move (wikiwiki.jp/elswordstart, ゲーム仕様関連).
@export_range(1, 600, 1, "suffix:ticks") var break_delay_ticks: int = 90


func validate() -> Array[String]:
	var problems: Array[String] = super()
	if ai != AiKind.NONE:
		problems.append("a door has no AI")
	if moveset != null:
		problems.append("a door has no moves")
	if respawn_ticks != 0:
		problems.append("a broken door does not come back (respawn_ticks 0)")
	if break_delay_ticks < 1:
		problems.append("break_delay_ticks must be >= 1")
	return problems
