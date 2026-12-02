class_name GameSettings
extends RefCounted
## Player-facing options for the reworked opening. Lives as game.settings.

## Which stick moves the player: "right" or "left". The other stick snap-turns.
var move_stick := "right"
## "full" uses the body for the laws and quest reps; "buttons" uses controller buttons.
var body_moves := "full"
## "both" or "one": "one" forces the one-controller layout. It also applies by itself while
## only one controller is tracked.
var controllers := "both"
## "on" or "off": use hand tracking when the controllers are put down.
var hands := "on"
## Tip texts already shown this session.
var tips_seen: Dictionary = {}


func other_stick() -> String:
	return "left" if move_stick == "right" else "right"
