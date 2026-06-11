extends Control
## 戰鬥場景：完整移植 HTML 原型的戰鬥引擎，並加入「拖曳卡牌指定敵人」。
## 玩家生命直接讀寫 Game.hp / Game.max_hp（跨樓層保留）。

signal combat_won
signal combat_lost

# ── 戰鬥內狀態 ──
var max_energy: int = 3
var energy: int = 0
var block: int = 0
var meow: int = 0           # 喵力
var combo: int = 0          # 連擊（每 4 點 +1 能量）
var plague: int = 0         # 瘟疫（降低我方輸出 + 每回合扣血）

var dmg_buff_turn: int = 0
var dmg_multiplier: int = 1
var dmg_multiplier_turns: int = 0
var g03_turns: int = 0
var next_energy_buff: int = 0
var next_turn_draw: int = 0

var special_played: bool = false
var free_cards: bool = false
var draw_on_play: bool = false
var energy_on_draw: bool = false
var p01_active: bool = false
var kitten_army: bool = false

var turn_count: int = 0
var input_locked: bool = true

# ── 牌堆 ──
var deck: Array = []
var hand: Array = []
var discard: Array = []

# ── 場上物件 ──
var enemy_nodes: Array = []
var card_nodes: Array = []
var killed_this_card: bool = false
var r07_killed: bool = false

# ── 拖曳 ──
var dragging_card: Node = null
var hover_target = null

const CARD_SCENE := preload("res://scenes/Card.tscn")
const ENEMY_SCENE := preload("res://scenes/Enemy.tscn")
const HAND_TOP_MARGIN := 200.0    # 手牌區上緣以上視為「出牌區」

## 地平線：我方與敵方精靈「腳底」對齊的全域 y
const GROUND_Y := 430.0
const ENEMY_FEET_LOCAL := 320.0   # 對應 Enemy.gd 的 FEET_Y

## 背景上下位移（可在屬性面板即時調整，讓角色站在背景地板上）
@export var bg_offset_y: float = 0.0:
	set(v):
		bg_offset_y = v
		if is_inside_tree() and _bg:
			_bg.position.y = v

@onready var _bg: TextureRect = $Background
@onready var _deck_info: Label = $TopBar/DeckInfo
@onready var _turn_label: Label = $TopBar/TurnLabel
@onready var _stage_label: Label = $TopBar/StageLabel
@onready var _p_name: Label = $PlayerInfo/NameLabel
@onready var _p_energy: Label = $EnergyOrb/EnergyLabel
@onready var _p_hp: Label = $PlayerInfo/HPLabel
@onready var _p_status: Label = $PlayerInfo/StatusLabel
@onready var _p_bubble: PanelContainer = $PlayerBubble
@onready var _p_bubble_label: Label = $PlayerBubble/Margin/BubbleLabel
@onready var _battler: TextureRect = $PlayerBattler
@onready var _enemy_row: Control = $EnemyRow
@onready var _log: Label = $LogPanel/LogLabel
@onready var _hand: Control = $Hand
@onready var _end_btn: Button = $EndTurnButton
@onready var _fx: Control = $FX
@onready var _arrow: Line2D = $FX/DragArrow

func _ready() -> void:
	_end_btn.pressed.connect(_on_end_turn_pressed)
	resized.connect(_on_resized)
	_arrow.visible = false
	start_combat()

# ───────────────────────── 初始化 ─────────────────────────
func start_combat() -> void:
	var stg: Dictionary = Game.current_stage_data()
	# 背景（可上下位移：bg_offset_y 屬性 + 每關 bgy 微調）
	var bg_path := "res://assets/bg/%s.jpg" % stg.get("bg", "s01")
	if ResourceLoader.exists(bg_path):
		_bg.texture = load(bg_path)
	_bg.position.y = bg_offset_y + float(stg.get("bgy", 0))
	_stage_label.text = "%dF - %s" % [Game.current_stage, stg.get("name", "")]
	# 玩家圖（腳底對齊 GROUND_Y）
	if ResourceLoader.exists("res://assets/char/player.png"):
		_battler.texture = load("res://assets/char/player.png")
	_p_name.text = "豆比使者"
	_position_player()

	# 重置戰鬥狀態
	energy = 0
	block = 0; meow = 0; combo = 0; plague = 0
	dmg_buff_turn = 0; dmg_multiplier = 1; dmg_multiplier_turns = 0
	g03_turns = 0; next_energy_buff = 0; next_turn_draw = 0
	special_played = false; free_cards = false; draw_on_play = false
	energy_on_draw = false; p01_active = false; kitten_army = false
	turn_count = 0

	# 洗牌
	deck = Game.master_deck.duplicate(true)
	deck.shuffle()
	hand.clear(); discard.clear()

	# 產生敵人
	for n in enemy_nodes:
		n.queue_free()
	enemy_nodes.clear()
	for eid in Game.build_enemy_ids_for_stage():
		var e := ENEMY_SCENE.instantiate()
		_enemy_row.add_child(e)
		e.setup(eid)
		enemy_nodes.append(e)
	_layout_enemies()
	call_deferred("_layout_enemies")

	log_msg("戰鬥開始...")
	var is_boss := false
	for e in enemy_nodes:
		if e.data.get("isBoss", false) or e.data.get("isMidBoss", false):
			is_boss = true
	Audio.play_music("bgm_boss" if is_boss else "bgm_battle")
	update_ui()
	start_turn()

# ───────────────────────── 回合流程 ─────────────────────────
func start_turn() -> void:
	turn_count += 1
	input_locked = true
	_end_btn.disabled = true

	energy = max_energy + next_energy_buff
	next_energy_buff = 0
	block = 0
	dmg_buff_turn = 0
	special_played = false
	free_cards = false
	draw_on_play = false
	energy_on_draw = false

	if dmg_multiplier_turns > 0:
		dmg_multiplier_turns -= 1
		if dmg_multiplier_turns == 0:
			dmg_multiplier = 1
	if g03_turns > 0:
		block += 10
		energy += 1
		g03_turns -= 1
		spawn_player_text("大眼睛!", true)

	# 小貓軍團
	if kitten_army:
		log_msg(" 小貓軍團發動攻擊！")
		for i in 10:
			var valid := alive_enemies()
			if valid.size() > 0:
				var t = valid[randi() % valid.size()]
				t.data["hp"] -= 3
				spawn_dmg_text(t, 3, GameData.type_color("rare"), "")
				if t.data["hp"] <= 0:
					t.alive = false
		for e in alive_enemies():
			e.data["burn"] += 5
			apply_freeze(e, 5)
		meow += 5
		add_combo(5)
		spawn_player_text("+5喵力", true)
		kitten_army = false

	# 敵人燃燒結算
	for e in alive_enemies():
		var b := int(e.data.get("burn", 0))
		if b > 0:
			e.data["hp"] -= b
			log_msg("燒 %s 受到 %d 點燃燒。" % [e.data["name"], b])
			spawn_dmg_text(e, b, Color("ff3300"), "燒")
			if e.data["hp"] <= 0:
				e.alive = false

	await get_tree().create_timer(0.4).timeout
	resolve_deaths()
	if await _check_end():
		return

	# 計算敵人意圖
	for e in alive_enemies():
		_compute_intent(e)
		e.refresh()

	# 抽牌
	if hand.size() > 0 and _all_rare(hand):
		log_msg(" 滿手紫卡！觸發奇蹟抽牌！")
		draw_cards(6)
	elif turn_count == 1:
		draw_cards(6)
	else:
		draw_cards(1 + next_turn_draw)
		next_turn_draw = 0
		if hand.size() == 0:
			log_msg("手牌全空，自動補滿！")
			draw_cards(6)

	input_locked = false
	_end_btn.disabled = false
	log_msg(" 你的回合開始。")
	update_ui()

func _compute_intent(e) -> void:
	if e.data.get("stun", false):
		e.data["intent"] = "暈 暈眩中"
		e.data["talk"] = "「嗚...被黏住了」"
		e.data["next_atk"] = 0
		return
	if e.data.get("isBoss", false):
		_boss_intent(e)
		return
	var base := randi_range(int(e.data["minAtk"]), int(e.data["maxAtk"]))
	var atk: int = max(0, base - int(e.data.get("freeze", 0)))
	e.data["next_atk"] = atk
	e.data["intent"] = " 準備攻擊 (%d 點傷害)" % atk
	e.data["talk"] = _random_talk(e)

func _boss_intent(e) -> void:
	e.data["boss_turn"] = int(e.data.get("boss_turn", 0)) + 1
	var bt: int = e.data["boss_turn"]
	var pct := float(e.data["hp"]) / float(e.data["max_hp"])
	var phase := int(e.data.get("phase", 0))
	if pct <= 0.7 and phase < 1:
		e.data["talk"] = "嗯？你竟然能傷到我？"; e.data["phase"] = 1
	elif pct <= 0.5 and phase < 2:
		e.data["talk"] = "哈哈哈哈！那就讓你見識真正的瘟疫吧！"; e.data["phase"] = 2
	elif pct <= 0.25 and phase < 3:
		e.data["talk"] = "不可能……為什麼你還站著！？"; e.data["phase"] = 3
	elif pct <= 0.1 and phase < 4:
		e.data["talk"] = "但就算我死去，瘟疫也永遠不會消失！"; e.data["phase"] = 4
	else:
		if bt == 1:
			e.data["next_atk"] = 0; e.data["intent"] = " 準備釋放瘟疫"; e.data["talk"] = "「咳嗽吧！腐爛吧！」"
		elif bt == 3:
			e.data["next_atk"] = 10; e.data["intent"] = " 黑死降臨 (造成 10 點傷害)"; e.data["talk"] = "「見證毀滅的力量！」"; e.data["boss_turn"] = 0
		else:
			var atk := randi_range(int(e.data["minAtk"]), int(e.data["maxAtk"]))
			e.data["next_atk"] = atk
			e.data["intent"] = " 準備攻擊 (%d 點傷害)" % atk
			e.data["talk"] = _random_talk(e)

func _random_talk(e) -> String:
	var talks: Array = e.data.get("talks", [])
	if talks.is_empty():
		return ""
	return talks[randi() % talks.size()]

func _on_end_turn_pressed() -> void:
	if input_locked or alive_enemies().size() == 0:
		return
	do_enemy_turn()

func do_enemy_turn() -> void:
	input_locked = true
	_end_btn.disabled = true
	update_ui()
	log_msg(" 換敵人行動！")

	for e in alive_enemies():
		if Game.hp <= 0:
			break
		await get_tree().create_timer(0.55).timeout
		if not e.alive:
			continue
		if e.data.get("stun", false):
			log_msg("暈 %s 無法行動！" % e.data["name"])
			var st := int(e.data.get("stun_turns", 1))
			if st > 1:
				e.data["stun_turns"] = st - 1
			else:
				e.data["stun"] = false
				e.data["stun_turns"] = 0
			e.refresh()
		elif int(e.data.get("next_atk", 0)) > 0:
			var dealt: int = max(0, int(e.data["next_atk"]) - block)
			Game.hp -= dealt
			if block > 0:
				log_msg("甲 減傷，仍受 %d 點傷害。" % dealt)
			else:
				log_msg(" %s 造成 %d 點傷害！" % [e.data["name"], dealt])
			if dealt > 0:
				spawn_player_text(str(dealt), false)
				Audio.play("sfx_enemy", -3.0, randf_range(0.95, 1.05))
			update_ui()
		elif String(e.data.get("intent", "")).contains("釋放瘟疫"):
			log_msg(" 黑死之王釋放瘟疫！")
			plague = 6

	await get_tree().create_timer(0.3).timeout
	if Game.hp > 0 and plague > 0:
		Game.hp -= 3
		log_msg("疫 瘟疫發作，失去 3 生命！")
		spawn_player_text("3", false, "疫")
		update_ui()

	resolve_deaths()
	if await _check_end():
		return
	start_turn()

# ───────────────────────── 抽牌 / 連擊 ─────────────────────────
func draw_single():
	if hand.size() >= 12:
		if deck.size() > 0:
			discard.append(deck.pop_back())
		return null
	if deck.size() == 0:
		if discard.size() == 0:
			return null
		log_msg(" 棄牌堆洗入牌庫。")
		deck = discard.duplicate()
		deck.shuffle()
		discard.clear()
	var c = deck.pop_back()
	hand.append(c)
	if energy_on_draw and turn_count > 1:
		energy += 1
		spawn_player_text("+1能", true)
	return c

func draw_cards(n: int) -> void:
	for i in n:
		draw_single()
	_rebuild_hand()

func add_combo(amount: int) -> void:
	combo += amount
	while combo >= 4:
		combo -= 4
		energy += 1
		spawn_player_text("連+1能", true)

# ───────────────────────── 出牌（含拖曳目標） ─────────────────────────
func effective_cost(c: Dictionary) -> int:
	if free_cards:
		return 0
	if c.get("id", "") == "R13" and special_played:
		return 0
	return int(c.get("cost", 0))

func can_play(c: Dictionary) -> bool:
	return energy >= effective_cost(c)

# 此卡是否需要指定單一敵人目標
func card_needs_target(c: Dictionary) -> bool:
	if c.get("aoe", false):
		return false
	return c.has("dmg") or c.get("multiDmg", false) or c.get("stun", false) or c.has("dot")

func play_card(card_node: Node, target) -> void:
	var c: Dictionary = card_node.card
	var cost := effective_cost(c)
	if energy < cost:
		log_msg(" 能量不足！")
		card_node.return_home()
		return

	input_locked = true
	energy -= cost
	hand.erase(c)
	if c.get("type", "") != "basic":
		special_played = true

	# 移除卡片節點
	card_nodes.erase(card_node)
	card_node.queue_free()

	# 進入牌堆 / 消耗
	if c.get("exhaust", false):
		_remove_from_master(c)
	else:
		discard.append(c)

	if draw_on_play:
		draw_single()
	if hand.size() == 0 and not c.get("exhaust", false):
		pass

	log_msg(" 打出【%s】" % c.get("name", ""))
	Audio.play("sfx_card", -3.0)

	r07_killed = false
	await _resolve_card(c, target)

	_rebuild_hand()
	update_ui()

	await get_tree().create_timer(0.35).timeout
	resolve_deaths()
	if await _check_end():
		return
	input_locked = false
	update_ui()

func _resolve_card(c: Dictionary, target) -> void:
	var alive := alive_enemies()
	var targets: Array = []
	if c.get("aoe", false):
		targets = alive
	elif target != null and target.alive:
		targets = [target]
	elif alive.size() > 0:
		targets = [alive[0]]

	# 喵星人降臨 P07：隨機總傷害（範圍）
	if c.has("randomDmgMin"):
		var total_dmg := randi_range(int(c["randomDmgMin"]), int(c["randomDmgMax"]))
		for i in total_dmg:
			var av := alive_enemies()
			if av.size() == 0:
				break
			var t = av[randi() % av.size()]
			t.data["hp"] -= 1
			if t.data["hp"] <= 0:
				t.alive = false
		for e in alive_enemies():
			spawn_dmg_text(e, total_dmg, GameData.type_color("rare"), "")
		spawn_combo_text("%d 點!" % total_dmg)
		update_ui()
		_post_effects(c, targets)
		return

	# 終焉喵炮 P09：燃燒引爆（燒傷×倍率，上限 99）
	if c.has("burnDetonate"):
		var mult := int(c["burnDetonate"])
		for e in alive_enemies():
			var b := int(e.data.get("burn", 0))
			if b > 0:
				deal_damage(e, mini(99, b * mult), "rare", c)
		update_ui()
		_post_effects(c, targets)
		return

	# 貓薄荷狂熱 R06：抽 1~5 張，依抽到數×2 對全體造成傷害
	if c.has("drawDmg"):
		var drew := 0
		for i in randi_range(1, 5):
			if draw_single() != null:
				drew += 1
		var per := drew * int(c["drawDmg"])
		for e in alive_enemies():
			deal_damage(e, per, "attack", c)
		spawn_combo_text("抽%d → %d傷害!" % [drew, per])
		update_ui()
		_post_effects(c, targets)
		return

	# 傷害類
	if c.has("dmg") or c.get("multiDmg", false):
		var base: int = int(c.get("dmg", 0))
		var id: String = c.get("id", "")
		if id == "A01":
			base += meow * 2
		elif id == "A03" and meow >= 1:
			base += 8
		elif id == "R15":
			base += meow * 10
		if c.has("bonusIfBurn") and _any_burning():
			base += int(c["bonusIfBurn"])

		var hits := 1
		if c.get("multiDmg", false):
			hits = randi_range(int(c.get("minHit", 1)), int(c.get("maxHit", 1)))
		if c.get("meowHits", false):
			hits = meow + 2
		if c.has("repeatChance") and randf() < float(c["repeatChance"]):
			hits *= 2
			_player_talk("迴旋喵喵!!!")
		if id == "R01":
			dmg_multiplier = 2
			dmg_multiplier_turns = 1

		var total := 0
		var landed := 0
		if base > 0:
			for h in hits:
				var vt := alive_enemies()
				if vt.size() == 0:
					break
				var hit_targets: Array = []
				if c.get("aoe", false):
					hit_targets = vt
				else:
					if target != null and target.alive:
						hit_targets = [target]
					else:
						hit_targets = [vt[0]]
				for t in hit_targets:
					var dealt := deal_damage(t, base, c.get("type", "basic"), c)
					total += dealt
					landed += 1
					if id == "R07" and t.data["hp"] <= 0:
						r07_killed = true
					if c.has("killMeow") and t.data["hp"] <= 0:
						meow += int(c["killMeow"])
						spawn_player_text("+%d喵" % int(c["killMeow"]), true)
				update_ui()
				if hits > 1:
					await get_tree().create_timer(0.10 if hits <= 8 else 0.05).timeout
			# 連擊總次數 → 敵方頭上顯示「(N) Hit!」
			if landed >= 2:
				var hp_node = target if (target != null and not c.get("aoe", false)) else null
				spawn_hit_count(hp_node, landed)
				if landed >= 5:
					_player_talk("速度！需要更多速度!")
		_post_effects(c, targets)
	else:
		_post_effects(c, targets)

func deal_damage(target, amount: int, type: String, c: Dictionary) -> int:
	if target == null or not target.alive:
		return 0
	var dmg := amount
	if plague > 0:
		dmg = max(0, dmg - plague)
	if dmg > 0:
		dmg += meow
	if dmg_buff_turn > 0:
		dmg += dmg_buff_turn
	var mult := 1
	if dmg_multiplier > 1 and type == "attack":
		mult = dmg_multiplier
	dmg *= mult

	target.data["hp"] -= dmg
	if c.get("multiDmg", false) or c.get("id", "") in ["R07", "R05"]:
		add_combo(1)
	spawn_dmg_text(target, dmg, GameData.type_color(type), "")
	target.play_hit_flash()
	var sfx := "sfx_hit2" if combo > 2 else "sfx_hit"
	Audio.play(sfx, -4.0, clampf(1.0 + combo * 0.02, 1.0, 1.55) * randf_range(0.97, 1.03))
	if target.data["hp"] <= 0:
		target.data["hp"] = 0
		target.alive = false
	target.refresh()
	return dmg

func _post_effects(c: Dictionary, targets: Array) -> void:
	var vt := targets.filter(func(t): return t != null and t.alive)

	if c.has("dot"):
		for e in vt:
			if c.get("dotType", "") == "burn":
				e.data["burn"] += int(c["dot"])
				spawn_dmg_text(e, int(c["dot"]), Color("ff3300"), "燒")
			elif c.get("dotType", "") == "freeze":
				apply_freeze(e, int(c["dot"]))
			e.refresh()
	if c.get("stun", false):
		for e in vt:
			e.data["stun"] = true
			spawn_dmg_text(e, 0, Color("ffff00"), "暈")
			e.refresh()
	if c.has("randomStun"):
		var pool := vt.duplicate()
		pool.shuffle()
		for i in min(int(c["randomStun"]), pool.size()):
			pool[i].data["stun"] = true
			spawn_dmg_text(pool[i], 0, Color("ffff00"), "暈")
			pool[i].refresh()

	if c.get("stunAll", false):
		var turns := int(c.get("stunTurns", 1))
		for e in alive_enemies():
			e.data["stun"] = true
			e.data["stun_turns"] = turns
			e.data["next_atk"] = 0
			spawn_dmg_text(e, 0, Color("ffff00"), "暈")
			e.refresh()
	if c.has("randFreeze"):
		for e in alive_enemies():
			apply_freeze(e, randi_range(int(c["randFreeze"][0]), int(c["randFreeze"][1])))
	if c.has("draw") or c.has("drawRand"):
		var dc := int(c.get("draw", 0))
		if c.has("drawRand"):
			dc = randi_range(int(c["drawRand"][0]), int(c["drawRand"][1]))
		var special := 0
		for i in dc:
			var d = draw_single()
			if d != null and d.get("type", "") != "basic":
				special += 1
		if special > 0:
			if c.has("energyOnSpecialDraw"):
				energy += int(c["energyOnSpecialDraw"])
				spawn_player_text("+%d能" % int(c["energyOnSpecialDraw"]), true)
			if c.get("stunOnSpecialDraw", false):
				for e in alive_enemies():
					e.data["stun"] = true
					e.refresh()
			if c.has("meowOnSpecialDraw"):
				meow += int(c["meowOnSpecialDraw"])
				spawn_player_text("+%d喵" % int(c["meowOnSpecialDraw"]), true)

	if c.has("selfDmg"):
		Game.hp -= int(c["selfDmg"])
		spawn_player_text(str(int(c["selfDmg"])), false)
	if c.has("block"):
		block += int(c["block"])
		Audio.play("sfx_block", -5.0)
	if c.get("id", "") == "G03":
		g03_turns = 2
	if c.has("energyBuff"):
		next_energy_buff += int(c["energyBuff"])
	if c.has("heal"):
		Game.hp = min(Game.max_hp, Game.hp + int(c["heal"]))
		spawn_player_text(str(int(c["heal"])), true)
		Audio.play("se_heal", -3.0)
	if c.has("healPct"):
		var hp_amt := int(Game.max_hp * float(c["healPct"]))
		Game.hp = min(Game.max_hp, Game.hp + hp_amt)
		spawn_player_text(str(hp_amt), true)
		Audio.play("se_heal", -3.0)
	if c.has("buffMeow"):
		meow += int(c["buffMeow"])
	if c.has("buffMeowRand"):
		var bm := randi_range(int(c["buffMeowRand"][0]), int(c["buffMeowRand"][1]))
		if bm > 0:
			meow += bm
			spawn_player_text("+%d喵" % bm, true)
	if c.get("drawOnPlay", false):
		draw_on_play = true
	if c.has("nextTurnDraw"):
		next_turn_draw += int(c["nextTurnDraw"])
	if c.get("buffP01", false):
		p01_active = true
	if c.get("extraTurnAnim", false):
		energy += 3
		draw_cards(max(0, 6 - hand.size()))
	if c.get("freeCards", false):
		free_cards = true
	if c.get("kittenArmy", false):
		kitten_army = true
	if c.get("energyOnDraw", false):
		energy_on_draw = true

	# 擊殺回能（R04 / R07）
	if c.get("killEnergyRestore", false) and _someone_died_recently():
		energy = max_energy
		spawn_player_text("滿能!", true)
	if r07_killed:
		energy = max_energy
		spawn_player_text("滿能!", true)
		r07_killed = false

func _someone_died_recently() -> bool:
	for e in enemy_nodes:
		if not e.alive:
			return true
	return false

# ───────────────────────── 狀態 / 結算 ─────────────────────────
func apply_freeze(e, amount: int) -> void:
	if not e.alive:
		return
	e.data["freeze"] = int(e.data.get("freeze", 0)) + amount
	spawn_dmg_text(e, amount, Color("00e5ff"), "凍")
	if int(e.data["freeze"]) >= 5:
		e.data["stun"] = true
		e.data["freeze"] -= 5
		e.data["next_atk"] = 0
		log_msg("凍 %s 冰凍疊滿，陷入暈眩！" % e.data["name"])
	e.refresh()

func resolve_deaths() -> void:
	# 九命怪貓
	if Game.hp <= 0 and p01_active:
		Game.hp = 1
		energy += 9
		p01_active = false
		log_msg(" 九條命觸發！保留 1HP 並反擊！")
		spawn_player_text("復活!", true)
		for e in alive_enemies():
			e.data["hp"] -= 20
			spawn_dmg_text(e, 20, GameData.type_color("rare"), "")
			if e.data["hp"] <= 0:
				e.alive = false
			e.refresh()

	for e in enemy_nodes:
		if not e.alive and e.visible and not e.data.get("_dead_done", false):
			e.data["_dead_done"] = true
			e.play_death()
	_layout_enemies()
	update_ui()

func _check_end() -> bool:
	if Game.hp <= 0:
		input_locked = true
		log_msg(" GAME OVER 喵~")
		Audio.stop_music()
		Audio.play("sfx_defeat")
		await get_tree().create_timer(0.6).timeout
		combat_lost.emit()
		return true
	if alive_enemies().size() == 0:
		input_locked = true
		log_msg(" 戰鬥勝利！")
		Audio.stop_music()
		Audio.play("se_victory")
		await get_tree().create_timer(0.8).timeout
		combat_won.emit()
		return true
	return false

func alive_enemies() -> Array:
	return enemy_nodes.filter(func(e): return e.alive)

func _layout_enemies() -> void:
	# 右側水平排開；所有敵人「腳底」對齊 GROUND_Y；存活者平滑移動補位
	var living := enemy_nodes.filter(func(e): return e.alive)
	var n := living.size()
	if n == 0:
		return
	var area := _enemy_row.size
	var slot_w := area.x / float(n)
	var feet_y := (GROUND_Y - _enemy_row.position.y) - ENEMY_FEET_LOCAL
	for i in n:
		var e = living[i]
		var cx := slot_w * (i + 0.5)
		var target := Vector2(cx - 115.0, feet_y)
		if e.position.distance_to(target) > 1.0 and e.modulate.a > 0.5:
			var tw = e.create_tween()
			tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(e, "position", target, 0.25)
		else:
			e.position = target

func _position_player() -> void:
	_battler.offset_left = 150.0
	_battler.offset_right = 310.0
	_battler.offset_top = GROUND_Y - 190.0
	_battler.offset_bottom = GROUND_Y
	_player_talk("上吧，喵！")

func _player_talk(t: String) -> void:
	if t == "":
		_p_bubble.visible = false
		return
	_p_bubble.visible = true
	_p_bubble_label.text = t
	await get_tree().process_frame
	var bs: Vector2 = _p_bubble.size
	_p_bubble.position = Vector2(230.0 - bs.x * 0.5, (GROUND_Y - 190.0) - bs.y - 6.0)
	await get_tree().create_timer(2.5).timeout
	if _p_bubble_label.text == t:
		_p_bubble.visible = false

func _all_rare(arr: Array) -> bool:
	for c in arr:
		if c.get("type", "") != "rare":
			return false
	return arr.size() > 0

func _remove_from_master(c: Dictionary) -> void:
	for i in range(Game.master_deck.size() - 1, -1, -1):
		if Game.master_deck[i].get("uid", -1) == c.get("uid", -2):
			Game.master_deck.remove_at(i)
			break

# ───────────────────────── 手牌排版 ─────────────────────────
func _rebuild_hand() -> void:
	for n in card_nodes:
		if is_instance_valid(n):
			n.queue_free()
	card_nodes.clear()
	var draw_pt := Vector2(50, size.y - 90)   # 出牌點（左下牌庫方向）
	for c in hand:
		var node := CARD_SCENE.instantiate()
		_hand.add_child(node)
		node.setup(c, self)
		node.position = draw_pt
		node.modulate.a = 0.0
		card_nodes.append(node)
	_layout_hand()
	update_ui()

func _layout_hand() -> void:
	var n := card_nodes.size()
	if n == 0:
		return
	var card_w := 116.0
	# 扇形展開（輕微弧度）：中間高兩側略低、幾乎不遮到文字
	var center_x := size.x * 0.5
	var base_y := size.y - 172.0
	var max_span := 720.0
	var step := minf(118.0, max_span / float(n))
	var max_angle := deg_to_rad(3.2)        # 扇形旋轉（變小）
	var lift := 5.0                          # 兩側下沉（變小）
	for i in n:
		var node = card_nodes[i]
		var off := i - (n - 1) / 2.0
		var x := center_x + off * step - card_w * 0.5
		var y := base_y + absf(off) * absf(off) * lift
		var rot := off * max_angle
		node.pivot_offset = Vector2(card_w * 0.5, 84.0)
		node.home_pos = Vector2(x, y)
		node.home_rot = rot
		node.base_z = i
		node.z_index = i
		# 動態重排：滑入定位
		var tw = node.create_tween()
		tw.set_parallel(true)
		tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(node, "position", node.home_pos, 0.28).set_delay(i * 0.03)
		tw.tween_property(node, "rotation", rot, 0.28).set_delay(i * 0.03)
		tw.tween_property(node, "modulate:a", 1.0, 0.2).set_delay(i * 0.03)

func _on_resized() -> void:
	_layout_hand()
	_layout_enemies()

# ───────────────────────── 拖曳處理 ─────────────────────────
func is_input_locked() -> bool:
	return input_locked

func begin_drag(card_node: Node) -> void:
	dragging_card = card_node
	if card_needs_target(card_node.card):
		_arrow.visible = true

func update_drag(card_node: Node, mouse: Vector2) -> void:
	if card_needs_target(card_node.card):
		_arrow.visible = true
		_arrow.clear_points()
		var start = card_node.global_position + card_node.size * 0.5
		_arrow.add_point(start)
		_arrow.add_point(mouse)
		hover_target = _enemy_under(mouse)
		_arrow.default_color = Color(0.3, 1, 0.3, 0.9) if hover_target else Color(1, 0.85, 0.2, 0.8)
		for e in enemy_nodes:
			e.modulate = Color(1.3, 1.3, 1.0) if e == hover_target else Color.WHITE

func end_drag(card_node: Node, mouse: Vector2) -> void:
	_arrow.visible = false
	_arrow.clear_points()
	for e in enemy_nodes:
		e.modulate = Color.WHITE
	dragging_card = null
	var c: Dictionary = card_node.card

	if not can_play(c):
		log_msg(" 能量不足！")
		card_node.return_home()
		return

	if card_needs_target(c):
		var tgt = _enemy_under(mouse)
		if tgt != null and tgt.alive:
			play_card(card_node, tgt)
		else:
			card_node.return_home()
	else:
		# 非指向卡：拖到手牌區上方即可施放
		if mouse.y < size.y - HAND_TOP_MARGIN:
			play_card(card_node, null)
		else:
			card_node.return_home()

func _enemy_under(pos: Vector2):
	for e in enemy_nodes:
		if e.alive and e.get_global_rect().has_point(pos):
			return e
	return null

# ───────────────────────── UI / 特效 ─────────────────────────
func update_ui() -> void:
	_deck_info.text = " 抽牌:%d | 棄牌:%d" % [deck.size(), discard.size()]
	_turn_label.text = "%d 回合" % turn_count
	_p_hp.text = "%d/%d" % [Game.hp, Game.max_hp]
	_p_energy.text = "%d/%d" % [energy, max_energy]

	var st: Array = []
	if meow > 0: st.append("喵%d" % meow)
	if combo > 0: st.append("連%d" % combo)
	if block > 0: st.append("甲%d" % block)
	if plague > 0: st.append("疫%d" % plague)
	if dmg_multiplier > 1: st.append("倍x%d" % dmg_multiplier)
	if next_energy_buff > 0: st.append("下回能+%d" % next_energy_buff)
	_p_status.text = "狀態正常" if st.is_empty() else " ".join(st)

	# 卡片可用狀態
	for node in card_nodes:
		if is_instance_valid(node):
			node.set_playable((not input_locked) and can_play(node.card))
			node.refresh_cost()

func log_msg(text: String) -> void:
	var lines := _log.text.split("\n")
	var arr := Array(lines)
	arr.append(text)
	while arr.size() > 4:
		arr.pop_front()
	_log.text = "\n".join(PackedStringArray(arr))

func spawn_player_text(val: String, heal: bool, icon: String = "") -> void:
	var lbl := Label.new()
	lbl.text = icon + ("+" if heal else "-") + val
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override("font_color", Color("44ff44") if heal else Color("ff4444"))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 6)
	_fx.add_child(lbl)
	lbl.global_position = _battler.global_position + Vector2(20, 40)
	_float_and_free(lbl)

func spawn_dmg_text(enemy, dmg, color: Color, icon: String) -> void:
	var lbl := Label.new()
	lbl.text = "%s%s" % [icon, str(dmg)] if str(dmg) != "0" else icon
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 6)
	_fx.add_child(lbl)
	var jitter := Vector2(randf_range(-26, 26), randf_range(-18, 10))
	lbl.global_position = enemy.global_position + enemy.size * 0.5 + Vector2(-10, -20) + jitter
	_float_and_free(lbl)

func spawn_combo_text(text: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 42)
	lbl.add_theme_color_override("font_color", Color("ffeb3b"))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 8)
	_fx.add_child(lbl)
	lbl.global_position = Vector2(size.x * 0.5 - 80, size.y * 0.4)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 60, 1.6)
	tw.tween_property(lbl, "modulate:a", 0.0, 1.6).set_delay(0.6)
	tw.chain().tween_callback(lbl.queue_free)

func _float_and_free(lbl: Label) -> void:
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 55, 1.1)
	tw.tween_property(lbl, "modulate:a", 0.0, 1.1).set_delay(0.3)
	tw.chain().tween_callback(lbl.queue_free)

func _any_burning() -> bool:
	for e in alive_enemies():
		if int(e.data.get("burn", 0)) > 0:
			return true
	return false

# 連擊總次數：在敵方頭上彈出「(N) Hit!」
func spawn_hit_count(enemy, n: int) -> void:
	var lbl := Label.new()
	lbl.text = "%d Hit!" % n
	lbl.add_theme_font_size_override("font_size", 40)
	lbl.add_theme_color_override("font_color", Color("ffd54f"))
	lbl.add_theme_color_override("font_outline_color", Color(0.4, 0.1, 0, 1))
	lbl.add_theme_constant_override("outline_size", 8)
	_fx.add_child(lbl)
	if enemy != null and is_instance_valid(enemy):
		lbl.global_position = enemy.global_position + Vector2(enemy.size.x * 0.5 - 40, 30)
	else:
		lbl.global_position = Vector2(size.x * 0.62, size.y * 0.32)
	lbl.scale = Vector2(0.4, 0.4)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.25)
	tw.tween_property(lbl, "position:y", lbl.position.y - 50, 1.4)
	tw.tween_property(lbl, "modulate:a", 0.0, 1.4).set_delay(0.7)
	tw.chain().tween_callback(lbl.queue_free)
