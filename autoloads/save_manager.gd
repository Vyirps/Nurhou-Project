extends Node

const SAVE_PATH = "user://save.cfg"
const LEADERBOARD_SECTION := "leaderboard"
const MAX_ENTRIES := 10

var config = ConfigFile.new()

func _ready():
	config.load(SAVE_PATH)

func save_data(section: String, key: String, value):
	config.set_value(section, key, value)
	config.save(SAVE_PATH)

func load_data(section: String, key: String, default_value = null):
	return config.get_value(section, key, default_value)

# ---------- Leaderboard ----------
# One list per player name + difficulty, stored already sorted best-first and capped at
# MAX_ENTRIES. Rank is not saved: it's the entry's position in the list (index + 1), so it
# can never go stale when a newer score pushes older ones down.
#
# Each entry: { "score": int, "date": String, "stage": int, "cleared": bool }
# "cleared" is true when the run beat every stage (shown as WIN instead of STAGE #).

# Records a finished run. Returns everything the score screen needs:
# {
#   "player_name": String, "difficulty": Difficulty.Type,
#   "score": int, "date": String, "stage": int, "cleared": bool,
#   "rank": int,          # 1..10, or -1 when the score didn't make the top 10 (not saved)
#   "saved": bool,
#   "leaderboard": Array, # the top 10 after this run, best first (entries as above)
# }
func submit_score(player_name: String, difficulty: Difficulty.Type, score: int, stage: int, cleared := false) -> Dictionary:
	var entry := {
		"score": score,
		"date": _today(),
		"stage": stage,
		"cleared": cleared,
	}
	var scores := get_scores(player_name, difficulty)

	# first slot this score beats; ties go below the older entry
	var index := scores.size()
	for i in scores.size():
		if score > int(scores[i]["score"]):
			index = i
			break

	var saved := index < MAX_ENTRIES
	if saved:
		scores.insert(index, entry)
		if scores.size() > MAX_ENTRIES:
			scores.resize(MAX_ENTRIES)
		save_data(LEADERBOARD_SECTION, _key(player_name, difficulty), scores)

	return {
		"player_name": player_name,
		"difficulty": difficulty,
		"score": score,
		"date": entry["date"],
		"stage": stage,
		"cleared": cleared,
		"rank": index + 1 if saved else -1,
		"saved": saved,
		"leaderboard": scores,
	}

# Top scores for a player and difficulty, best first (up to MAX_ENTRIES). A copy, safe to modify.
func get_scores(player_name: String, difficulty: Difficulty.Type) -> Array:
	var stored = load_data(LEADERBOARD_SECTION, _key(player_name, difficulty), [])
	return (stored as Array).duplicate(true) if stored is Array else []

# The entry at a 1-based rank, or {} when there isn't one.
func get_entry(player_name: String, difficulty: Difficulty.Type, rank: int) -> Dictionary:
	var scores := get_scores(player_name, difficulty)
	if rank < 1 or rank > scores.size():
		return {}
	return scores[rank - 1]

func get_high_score(player_name: String, difficulty: Difficulty.Type) -> int:
	return int(get_entry(player_name, difficulty, 1).get("score", 0))

func get_score(player_name: String, difficulty: Difficulty.Type, rank: int) -> int:
	return int(get_entry(player_name, difficulty, rank).get("score", 0))

func get_date(player_name: String, difficulty: Difficulty.Type, rank: int) -> String:
	return str(get_entry(player_name, difficulty, rank).get("date", ""))

func get_stage(player_name: String, difficulty: Difficulty.Type, rank: int) -> int:
	return int(get_entry(player_name, difficulty, rank).get("stage", 0))

func is_cleared(player_name: String, difficulty: Difficulty.Type, rank: int) -> bool:
	return bool(get_entry(player_name, difficulty, rank).get("cleared", false))

func _key(player_name: String, difficulty: Difficulty.Type) -> String:
	return "%s/%s" % [player_name, Difficulty.Type.keys()[difficulty]]

func _today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%02d/%02d/%04d" % [d.month, d.day, d.year]   # MM/DD/YYYY
