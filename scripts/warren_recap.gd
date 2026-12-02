extends Label

const ENTRY_OBJECTIVE := "Defeat the Goblin Chieftain"
const EXIT_OBJECTIVE := "Exit portal open"

func start_run(objective: String = ENTRY_OBJECTIVE) -> void:
	text = objective
	show()

func show_boss_defeated() -> void:
	text = "Chieftain defeated. Clear the remaining enemies."

func show_clear(rank: String, rewards: PackedStringArray, next: String = "") -> void:
	text = "Gate Cleared  /  Hunter rank %s\n%s" % [rank, EXIT_OBJECTIVE]
	if not rewards.is_empty():
		text += "\nArmory unlocked: " + ", ".join(rewards)
	if not next.is_empty():
		text += "\nNext: " + next

func clear_run() -> void:
	text = ""
	hide()
