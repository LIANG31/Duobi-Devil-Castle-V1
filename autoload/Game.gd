extends Node
## 一次冒險（run）的持久狀態：牌庫、生命、目前樓層。
## 戰鬥場景會讀取這裡的資料，戰鬥結束再寫回。

var max_hp: int = 40
var hp: int = 40
var current_stage: int = 1          # 1..20
var master_deck: Array = []          # 持有的所有卡牌（每張是一個 Dictionary，含唯一 uid）
var _uid_counter: int = 0

func generate_uid() -> int:
	_uid_counter += 1
	return _uid_counter

# 開始一場新冒險
func start_new_run() -> void:
	max_hp = 40
	hp = 40
	current_stage = 1
	_uid_counter = 0
	master_deck.clear()
	for id in GameData.INIT_DECK:
		add_card_to_deck(id)

func add_card_to_deck(id: String) -> Dictionary:
	var card := GameData.get_card(id)
	card["uid"] = generate_uid()
	master_deck.append(card)
	return card

# 取得目前樓層資料
func current_stage_data() -> Dictionary:
	return GameData.STAGES[current_stage - 1]

# 依照目前樓層產生本場敵人清單（回傳敵人 id 陣列）
func build_enemy_ids_for_stage() -> Array:
	var stg: Dictionary = current_stage_data()
	if stg.has("fixedEnemy"):
		return [stg["fixedEnemy"]]
	var pool: Array = stg["enemies"]
	var count := _enemy_count_for_floor(current_stage)
	var result: Array = []
	for i in count:
		result.append(pool[randi() % pool.size()])
	return result

func _enemy_count_for_floor(flr: int) -> int:
	if flr <= 2:
		return 1
	if flr >= 3 and flr <= 8:
		return 2 if randf() > 0.5 else 1
	# 後段：較高機率多隻
	if randf() > 0.8:
		return 3
	return 2 if randf() > 0.4 else 1

# 戰鬥勝利後的固定獎勵：+5 maxHP、回 5 HP
func apply_stage_reward() -> void:
	max_hp += 5
	hp = min(max_hp, hp + 5)

func advance_stage() -> void:
	current_stage += 1

func is_run_complete() -> bool:
	return current_stage > GameData.STAGES.size()

# 從戰利品池抽 n 張不重複的候選卡（給三選一用）
func roll_reward_choices(n: int = 3) -> Array:
	var pool: Array = GameData.REWARD_POOL.duplicate()
	pool.shuffle()
	var out: Array = []
	for i in min(n, pool.size()):
		out.append(GameData.get_card(pool[i]))
	return out

# ───────────────────────── 命運系統 ─────────────────────────
# 會出現突發戰鬥的樓層
const AMBUSH_FLOORS := [1, 3, 7, 9, 11, 13, 17]

# 命運事件權重池（D01=遭遇敵人 機率最高）
const DESTINY_POOL := [
	"D01","D01","D01",
	"D02","D02","D03","D03",
	"D04","D04","D05",
	"D06","D06","D07","D08",
	"D09","D09","D10","D10",
	"D11","D11","D12","D12",
]

func has_rare() -> bool:
	for c in master_deck:
		if c.get("type", "") == "rare":
			return true
	return false

# 產生 n 張候選卡（特殊卡；每組最多 1 張紫卡；已持有紫卡則完全不出紫卡）
func generate_card_choices(n: int) -> Array:
	var rares: Array = GameData.REWARD_POOL.filter(func(id): return GameData.CARD_DB[id]["type"] == "rare")
	var specials: Array = GameData.REWARD_POOL.filter(func(id): return GameData.CARD_DB[id]["type"] != "rare")
	rares.shuffle()
	specials.shuffle()
	var picks: Array = []
	# 最多 1 張紫卡（且未持有紫卡時）
	if not has_rare() and rares.size() > 0 and randf() < 0.5:
		picks.append(rares[0])
	for id in specials:
		if picks.size() >= n:
			break
		picks.append(id)
	picks.shuffle()
	var out: Array = []
	for id in picks:
		out.append(GameData.get_card(id))
	return out

# 全部稀有卡（D09 用）
func generate_rare_choices() -> Array:
	var ids := ["P01","P02","P03","P04","P05","P06","P07","P08","P09"]
	ids.shuffle()
	var out: Array = []
	for id in ids.slice(0, 3):
		out.append(GameData.get_card(id))
	return out

# 加入一張卡（紫卡上限 1 張，超過回傳 null）
func add_card_capped(card: Dictionary):
	if card.get("type", "") == "rare" and has_rare():
		return null
	var c: Dictionary = card.duplicate(true)
	c["uid"] = generate_uid()
	master_deck.append(c)
	return c

# 戰鬥後自動獲得 1 張隨機戰利品卡（紫卡上限）
func add_random_reward_card():
	var pool: Array = GameData.REWARD_POOL.duplicate()
	if has_rare():
		pool = pool.filter(func(id): return GameData.CARD_DB[id]["type"] != "rare")
	return add_card_capped(GameData.get_card(pool[randi() % pool.size()]))

# 隨機失去一張卡（D05），回傳被移除的卡
func remove_random_card():
	if master_deck.is_empty():
		return null
	return master_deck.pop_at(randi() % master_deck.size())

func delete_card_at(idx: int):
	if idx >= 0 and idx < master_deck.size():
		return master_deck.pop_at(idx)
	return null

# 本層命運卡數量（stage 可指定 options，否則 3~5 張）
func destiny_option_count() -> int:
	var stg := current_stage_data()
	return int(stg.get("options", randi_range(3, 5)))

# 產生本層命運選項清單（type 字串陣列）
func build_destiny_options() -> Array:
	var count := destiny_option_count()
	var options: Array = ["D01"]
	if current_stage == 2:
		options.append("D01")
	var pool: Array = DESTINY_POOL.duplicate()
	if has_rare():
		pool = pool.filter(func(id): return id != "D09")
	var guard := 0
	while options.size() < count and guard < 200:
		guard += 1
		var r = pool[randi() % pool.size()]
		if not options.has(r) or pool.size() < count:
			options.append(r)
	options.shuffle()
	return options

func is_fixed_enemy_stage() -> bool:
	return current_stage_data().has("fixedEnemy")
