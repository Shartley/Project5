extends Label

const ENTRY_OBJECTIVE := "Defeat the Goblin Chieftain"
const EXIT_OBJECTIVE := "Exit portal open"

func start_run() -> void:
	text = ENTRY_OBJECTIVE
	show()

func show_boss_defeated() -> void:
	text = "Chieftain defeated. Clear the remaining enemies."

func show_clear(rank: String, rewards: PackedStringArray) -> void:
	text = "Gate Cleared  /  Hunter rank %s\n%s" % [rank, EXIT_OBJECTIVE]
	if not rewards.is_empty():
		text += "\nArmory unlocked: " + ", ".join(rewards)

func clear_run() -> void:
	text = ""
	hide()
