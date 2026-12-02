class_name GamepadMap
extends RefCounted
## Xbox-style labels for the [ours] controller bindings. PlayStation names
## (Cross, Circle, Square, Triangle) are the same face-button positions.
## InputSampler already reads these through Godot actions, so the sim does
## not need a second path.

const LABELS: Dictionary[StringName, String] = {
	&"left": "Stick / D-pad",
	&"right": "Stick / D-pad",
	&"up": "Stick / D-pad",
	&"down": "Stick / D-pad",
	&"attack_z": "A button",
	&"attack_x": "X button",
	&"interact": "B button",
	&"skill_1": "LB",
	&"skill_2": "RB",
	&"skill_3": "LT",
	&"skill_4": "RT",
	&"awaken": "Y button",
	&"pause_menu": "Start",
}


static func for_action(action: StringName) -> String:
	return LABELS.get(action, "")
