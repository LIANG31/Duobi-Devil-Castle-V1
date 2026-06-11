extends Control
## 遊戲流程：開場 → 載入樓層（命運畫面 或 王關戰鬥）→ 命運事件/戰鬥 →
## 戰利品 / 繼續前進（含突發戰鬥）→ 下一層 → 結局/失敗。
## 各過場畫面以程式動態產生；戰鬥載入 Combat.tscn。

const COMBAT := preload("res://scenes/Combat.tscn")
var combat_instance: Node = null

func _ready() -> void:
	show_intro()

# ───────────────────────── 共用工具 ─────────────────────────
func _clear() -> void:
	for c in get_children():
		c.queue_free()
	combat_instance = null

func _dim(col: Color) -> ColorRect:
	var bg := ColorRect.new()
	bg.color = col
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	return bg

# 以目前樓層的背景圖鋪底 + 暈影 + 中央柔光暗帶（讓場景成為亮點，文字仍清楚）
func _stage_bg(dark: float) -> void:
	var path := "res://assets/bg/%s.jpg" % Game.current_stage_data().get("bg", "s01")
	if ResourceLoader.exists(path):
		var tex := TextureRect.new()
		tex.texture = load(path)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(tex)
		# 緩慢呼吸般的微亮（讓畫面有生命感）
		tex.modulate = Color(0.82, 0.82, 0.82)
		var tw := tex.create_tween().set_loops()
		tw.tween_property(tex, "modulate", Color(1, 1, 1), 3.0)
		tw.tween_property(tex, "modulate", Color(0.82, 0.82, 0.82), 3.0)
	# 邊緣暈影
	_overlay("res://assets/ui/vignette.png")
	# 中央柔光暗帶（文字區更清楚，左右露出場景）
	_overlay("res://assets/ui/center_scrim.png")
	# 整體再壓一點點氣氛
	_dim(Color(0.02, 0.01, 0.05, clampf(dark - 0.45, 0.0, 1.0)))

func _overlay(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)

func _label(text: String, fsize: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _button(text: String, cb: Callable, w: int = 280, h: int = 56) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 22)
	b.custom_minimum_size = Vector2(w, h)
	b.pressed.connect(func(): Audio.play("sfx_click"); cb.call())
	return b

func _center_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	add_child(box)
	return box

func _spacer(h: int) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	return s

# 限定寬度、置中、自動換行的文字（台詞用）
func _wrap_label(text: String, fsize: int, col: Color, width: int) -> Label:
	var l := _label(text, fsize, col)
	l.custom_minimum_size = Vector2(width, 0)
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l

# 命運選項按鈕（窄、置中、美化、依關卡色點綴）
func _destiny_option_button(text: String, accent: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 18)
	b.custom_minimum_size = Vector2(250, 50)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var base := Color(0.08, 0.06, 0.12, 0.92)
	var sb := StyleBoxFlat.new()
	sb.bg_color = base
	sb.set_corner_radius_all(25)
	sb.set_border_width_all(2)
	var bc := accent
	bc.a = 0.75
	sb.border_color = bc
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 4
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	b.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate()
	sbh.bg_color = Color(0.16, 0.12, 0.22, 0.96)
	sbh.border_color = accent
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color(0.95, 0.92, 1.0))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.pressed.connect(func(): Audio.play("se_destiny"); cb.call())
	return b

func _hcenter(node: Control) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(node)
	return hb

# ───────────────────────── 開場 ─────────────────────────
func show_intro() -> void:
	_clear()
	Audio.play_music("bgm_main")
	_dim(Color("0a0410"))
	var box := _center_box()
	box.add_child(_label("豆比魔城", 64, Color("e6c3ff")))
	box.add_child(_label("The Curse of Black King", 22, Color("a855f7")))
	box.add_child(_label("闖入魔城的豆比使者，要爬上 20 層、擊敗黑死之王。\n每一層都有命運在等你抉擇。", 18, Color("cbb8e0")))
	box.add_child(_spacer(20))
	box.add_child(_hcenter(_button("開始冒險", _on_start)))

func _on_start() -> void:
	Game.start_new_run()
	load_stage()

# ───────────────────────── 載入樓層 ─────────────────────────
func load_stage() -> void:
	if Game.is_run_complete():
		show_victory()
		return
	# 到達 5 / 10 / 15 樓層：惡魔低語
	if Game.current_stage in [5, 10, 15]:
		Audio.play("se_floor", -4.0)
	if Game.is_fixed_enemy_stage():
		start_combat()        # 王關 / 菁英：直接戰鬥
	else:
		show_destiny()

func next_floor() -> void:
	Game.advance_stage()
	load_stage()

# ───────────────────────── 戰鬥 ─────────────────────────
func start_combat() -> void:
	_clear()
	combat_instance = COMBAT.instantiate()
	combat_instance.combat_won.connect(_on_combat_won)
	combat_instance.combat_lost.connect(_on_combat_lost)
	add_child(combat_instance)

func _on_combat_won() -> void:
	if Game.current_stage >= GameData.STAGES.size():
		show_victory()
	else:
		show_reward()

func _on_combat_lost() -> void:
	show_gameover()

func show_reward() -> void:
	Game.apply_stage_reward()
	var got = Game.add_random_reward_card()
	_clear()
	Audio.play_music("bgm_main")
	_stage_bg(0.58)
	var box := _center_box()
	box.add_child(_label("戰鬥勝利！", 40, Color("ffd54f")))
	var txt := "最大生命 +5，恢復 5 HP"
	if got != null:
		txt += "\n獲得戰利品：[%s]" % got.get("name", "")
	else:
		txt += "\n紫卡已達上限，未獲得卡牌。"
	box.add_child(_label(txt, 20, Color("e0e0e0")))
	box.add_child(_spacer(10))
	box.add_child(_hcenter(_button("繼續前進", next_floor)))

# ───────────────────────── 命運畫面 ─────────────────────────
func show_destiny() -> void:
	var stg: Dictionary = Game.current_stage_data()
	_clear()
	Audio.play_music("bgm_main")
	_stage_bg(0.6)
	var accent := Color(stg.get("color", "ffffff"))
	var box := _center_box()
	box.add_child(_label("%dF" % Game.current_stage, 26, Color("9a9a9a")))
	# 區域名稱（帶關卡色）
	var name_lbl := _label(stg.get("name", ""), 40, accent)
	name_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	name_lbl.add_theme_constant_override("outline_size", 6)
	box.add_child(name_lbl)
	# 區域台詞
	box.add_child(_wrap_label(stg.get("lore", ""), 17, Color("d8d2e6"), 640))
	box.add_child(_spacer(14))
	box.add_child(_label("請選擇你的命運", 16, Color("bdb0d0")))
	box.add_child(_spacer(4))

	var cards := VBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 9)
	box.add_child(cards)

	for type in Game.build_destiny_options():
		var t: String = type
		cards.add_child(_destiny_option_button("？ 探索命運", accent, func(): execute_destiny(t)))

# 命運事件結果畫面（非戰鬥事件用）：顯示結果文字 + 繼續前進
func show_destiny_result(result_text: String) -> void:
	var stg: Dictionary = Game.current_stage_data()
	_clear()
	_stage_bg(0.68)
	var box := _center_box()
	box.add_child(_label("%dF  %s" % [Game.current_stage, stg.get("name", "")], 22, Color("aa9ec2")))
	box.add_child(_spacer(8))
	box.add_child(_wrap_label(result_text, 22, Color("ece2f7"), 620))
	box.add_child(_spacer(16))
	box.add_child(_hcenter(_button("繼續前進", proceed_from_destiny)))

func proceed_from_destiny() -> void:
	if Game.AMBUSH_FLOORS.has(Game.current_stage) and randf() < 0.3:
		show_ambush()
	else:
		next_floor()

func show_ambush() -> void:
	_clear()
	_dim(Color("1a0303"))
	var box := _center_box()
	box.add_child(_label("DANGER", 56, Color("ff2222")))
	box.add_child(_label("後方突然出現一個黑影！\n突發戰鬥！", 22, Color("ffaaaa")))
	await get_tree().create_timer(1.4).timeout
	start_combat()

# ───────────────────────── 命運事件 ─────────────────────────
func execute_destiny(type: String) -> void:
	match type:
		"D01":
			start_combat()
		"D02":
			_event_pick_add("一隻神秘黑貓從天花板跳下來。\n「這個借你，記得還喵。」", "獲得")
		"D03":
			_event_pick_add("烏鴉叼來三張閃亮卡牌。\n命運正在重寫草稿。", "命運交織")
		"D12":
			_event_pick_add("黑貓信使把一張泛黃卡牌塞到你手裡。\n「輪到你挑戰魔城了喵。」", "傳承了")
		"D04":
			Game.hp = min(Game.max_hp, Game.hp + 5)
			Audio.play("se_heal", -2.0)
			show_destiny_result("企鵝修士遞給你一瓶神秘魚油。\n恢復 5 點生命！")
		"D07":
			Game.hp = Game.max_hp
			Audio.play("se_heal", -2.0)
			show_destiny_result("企鵝修士遞來一整桶魚油，味道糟到靈魂出竅。\n生命完全恢復！")
		"D11":
			Game.max_hp += 3
			Game.hp += 3
			Audio.play("se_heal", -2.0)
			show_destiny_result("你發現一顆發光的巨大魚罐頭。\n最大生命 +3！")
		"D05":
			var lost = Game.remove_random_card()
			Audio.play("se_debuff")
			if lost != null:
				show_destiny_result("「保管費！」小惡魔偷走一張卡牌。\n失去 [%s]" % lost.get("name", ""))
			else:
				show_destiny_result("牌庫已空，惡魔失望地離開。")
		"D06":
			Game.hp -= 5
			Audio.play("se_debuff")
			if Game.hp <= 0:
				show_gameover(); return
			_event_pick_add("天花板掉下一顆南瓜正中腦袋！\n但南瓜裡竟然有寶物！", "失去 5 HP，獲得")
		"D10":
			Game.hp -= 8
			Audio.play("se_debuff")
			if Game.hp <= 0:
				show_gameover(); return
			_event_pick_add("老舊盔甲突然動了起來，你撞上了另一套盔甲。", "受到 8 點傷害，獲得")
		"D08":
			_event_delete("黑色垃圾桶長出一張嘴：「有不要的東西嗎？」")
		"D09":
			_event_d09()

# 三選一加入卡牌
func _event_pick_add(lore: String, verb: String) -> void:
	show_picker("選擇 1 張卡牌加入", lore, Game.generate_card_choices(3), false,
		func(card, _idx):
			var c = Game.add_card_capped(card)
			var nm = c.get("name", card.get("name", "")) if c != null else card.get("name", "")
			Audio.play("se_holy", -2.0)
			show_destiny_result("%s [%s]" % [verb, nm])
	)

# 刪除一張卡牌
func _event_delete(lore: String) -> void:
	if Game.master_deck.is_empty():
		show_destiny_result("牌庫已空，沒有可以丟掉的東西。")
		return
	show_picker("選擇 1 張卡牌刪除", lore, Game.master_deck, true,
		func(card, idx):
			Game.delete_card_at(idx)
			show_destiny_result("已刪除 [%s]" % card.get("name", ""))
	)

# D09 二選一
func _event_d09() -> void:
	_clear()
	_stage_bg(0.66)
	var box := _center_box()
	box.add_child(_label("黑貓法師：「免費的魔法最貴喵。」", 20, Color("e6d8f5")))
	box.add_child(_spacer(10))
	box.add_child(_hcenter(_button("① 獲得稀有卡牌，失去 5 HP", _d09_rare, 360, 60)))
	box.add_child(_hcenter(_button("② 恢復 5 HP，刪除 1 張牌", _d09_heal_delete, 360, 60)))

func _d09_rare() -> void:
	Game.hp -= 5
	if Game.hp <= 0:
		show_gameover(); return
	show_picker("選擇稀有卡牌", "黑暗魔力湧現……", Game.generate_rare_choices(), false,
		func(card, _idx):
			var c = Game.add_card_capped(card)
			Audio.play("se_holy", -2.0)
			if c != null:
				show_destiny_result("失去 5 HP，獲得 [%s]" % card.get("name", ""))
			else:
				show_destiny_result("失去 5 HP，但你已有紫卡，魔法落空了。")
	)

func _d09_heal_delete() -> void:
	Game.hp = min(Game.max_hp, Game.hp + 5)
	if Game.master_deck.is_empty():
		show_destiny_result("恢復 5 HP（牌庫已空，無可刪除）。")
		return
	show_picker("選擇 1 張卡牌刪除", "恢復了元氣，是時候斷捨離。", Game.master_deck, true,
		func(card, idx):
			Game.delete_card_at(idx)
			show_destiny_result("恢復 5 HP，刪除 [%s]" % card.get("name", ""))
	)

# ───────────────────────── 卡牌選擇 overlay ─────────────────────────
func show_picker(title: String, sub: String, cards: Array, delete_mode: bool, on_pick: Callable) -> void:
	if not delete_mode:
		Audio.play("se_getcard", -2.0)
	var overlay := Panel.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.01, 0.04, 0.97)
	overlay.add_theme_stylebox_override("panel", sb)
	add_child(overlay)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	overlay.add_child(box)

	box.add_child(_label(title, 30, Color("ffd54f") if not delete_mode else Color("ff7777")))
	box.add_child(_label(sub, 15, Color("dddddd")))
	box.add_child(_spacer(10))

	if cards.size() <= 6:
		# 置中單列
		var cc := CenterContainer.new()
		cc.size_flags_horizontal = Control.SIZE_FILL
		box.add_child(cc)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		cc.add_child(row)
		for i in cards.size():
			var card: Dictionary = cards[i]
			var idx := i
			row.add_child(_make_card_button(card, func():
				overlay.queue_free()
				on_pick.call(card, idx)
			))
	else:
		# 牌多（刪牌）→ 可水平捲動
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(0, 240)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		box.add_child(scroll)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(row)
		for i in cards.size():
			var card: Dictionary = cards[i]
			var idx := i
			row.add_child(_make_card_button(card, func():
				overlay.queue_free()
				on_pick.call(card, idx)
			))

func _make_card_button(card: Dictionary, on_pressed: Callable) -> Control:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(150, 210)
	var art_path := "res://assets/cards/%s.png" % card.get("id", "")
	if ResourceLoader.exists(art_path):
		# 真實卡面：整張卡圖
		btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		var hov := StyleBoxFlat.new()
		hov.bg_color = Color(1, 1, 1, 0.0)
		hov.set_corner_radius_all(10)
		hov.set_border_width_all(3)
		hov.border_color = Color(1, 0.95, 0.6, 1)
		btn.add_theme_stylebox_override("hover", hov)
		btn.add_theme_stylebox_override("pressed", hov)
		var tex := TextureRect.new()
		tex.texture = load(art_path)
		tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(tex)
		btn.pressed.connect(func(): Audio.play("se_pick"); on_pressed.call())
		return btn

	# 無卡面 → 流派色卡框
	var col: Color = GameData.type_color(card.get("type", "basic"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = col.darkened(0.25)
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(2)
	sb.border_color = Color(1, 1, 1, 0.4)
	btn.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate()
	sbh.border_color = Color(1, 1, 1, 1)
	btn.add_theme_stylebox_override("hover", sbh)
	btn.add_theme_stylebox_override("pressed", sbh)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 8
	vb.offset_top = 8
	vb.offset_right = -8
	vb.offset_bottom = -8
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(header)
	var cost := _label(str(card.get("cost", 0)), 18, Color.WHITE)
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(cost)
	var nm := _label("  " + card.get("name", ""), 15, Color.WHITE)
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(nm)

	var desc := _label(card.get("desc", ""), 12, Color.WHITE)
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(desc)

	btn.pressed.connect(func(): Audio.play("se_pick"); on_pressed.call())
	return btn

# ───────────────────────── 結局 / 失敗 ─────────────────────────
func show_gameover() -> void:
	_clear()
	_dim(Color("0a0204"))
	var box := _center_box()
	box.add_child(_label("GAME OVER 喵~", 48, Color("ff4444")))
	box.add_child(_label("在魔城的深處，豆比的旅程到此結束……", 18, Color("9ca3af")))
	box.add_child(_spacer(10))
	box.add_child(_hcenter(_button("重新挑戰", show_intro)))

func show_victory() -> void:
	_clear()
	_dim(Color("05040a"))
	var box := _center_box()
	box.add_child(_label("通關．真結局", 48, Color("a855f7")))
	box.add_child(_label("黑死之王已被擊敗，魔城的詛咒就此解除。\n豆比使者成為了傳說。", 20, Color("e0e0e0")))
	box.add_child(_spacer(10))
	box.add_child(_hcenter(_button("再玩一次", show_intro)))
