extends Control
## 敵人單位：手動排版。精靈「腳底」固定在 FEET_Y，方便和我方對齊同一地平線。
## 對白在上、名稱/HP/狀態在下。

const UNIT_W := 230.0
const FEET_Y := 320.0      # 精靈底部（腳）在單位內的 y

var data: Dictionary = {}
var alive: bool = true

@onready var _sprite: TextureRect = $Sprite
@onready var _bubble: PanelContainer = $Bubble
@onready var _bubble_label: Label = $Bubble/Margin/BubbleLabel
@onready var _info: VBoxContainer = $Info
@onready var _name_label: Label = $Info/NameLabel
@onready var _hp_label: Label = $Info/HPLabel
@onready var _status_label: Label = $Info/StatusLabel
@onready var _intent_label: Label = $Info/IntentLabel

func setup(enemy_id: String) -> void:
	data = GameData.get_enemy(enemy_id)
	data["max_hp"] = data["hp"]
	data["burn"] = 0
	data["freeze"] = 0
	data["stun"] = false
	data["next_atk"] = 0
	data["intent"] = ""
	data["talk"] = ""
	data["phase"] = 0
	data["boss_turn"] = 0
	alive = true
	var s := Vector2(182, 192)
	if data.get("isBoss", false):
		s = Vector2(270, 280)
	elif data.get("isMidBoss", false):
		s = Vector2(220, 230)
	var path := "res://assets/enemies/%s.png" % enemy_id.to_lower()
	if ResourceLoader.exists(path):
		_sprite.texture = load(path)
	_arrange(s)
	refresh()

func _arrange(s: Vector2) -> void:
	_sprite.custom_minimum_size = s
	_sprite.size = s
	_sprite.position = Vector2(UNIT_W * 0.5 - s.x * 0.5, FEET_Y - s.y)
	pivot_offset = Vector2(UNIT_W * 0.5, FEET_Y - s.y * 0.5)
	_info.position = Vector2(0, FEET_Y + 8)
	_info.custom_minimum_size.x = UNIT_W
	_info.size.x = UNIT_W
	call_deferred("_place_bubble", s)

func _place_bubble(s: Vector2) -> void:
	var bs: Vector2 = _bubble.size
	var sprite_top := FEET_Y - s.y
	_bubble.position = Vector2(UNIT_W * 0.5 - bs.x * 0.5, maxf(0.0, sprite_top - bs.y - 4.0))

func refresh() -> void:
	_name_label.text = data.get("name", "?")
	_hp_label.text = "%d/%d" % [data.get("hp", 0), data.get("max_hp", 0)]
	_intent_label.text = data.get("intent", "")
	var st: Array = []
	if int(data.get("burn", 0)) > 0:
		st.append("燒%d" % int(data["burn"]))
	if int(data.get("freeze", 0)) > 0:
		st.append("凍%d" % int(data["freeze"]))
	if data.get("stun", false):
		st.append("暈")
	_status_label.text = " ".join(st)
	var talk: String = data.get("talk", "")
	if talk != "":
		_bubble.visible = true
		_bubble_label.text = talk
		call_deferred("_place_bubble", _sprite.custom_minimum_size)
	else:
		_bubble.visible = false

func set_talk(t: String) -> void:
	data["talk"] = t
	refresh()

func play_hit_flash() -> void:
	var tw := create_tween()
	modulate = Color(2.2, 0.7, 0.7)
	tw.tween_property(self, "modulate", Color.WHITE, 0.22)
	var base := position
	var tw2 := create_tween()
	tw2.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	scale = Vector2(1.16, 0.86)
	tw2.tween_property(self, "scale", Vector2.ONE, 0.35)
	var tw3 := create_tween()
	tw3.tween_property(self, "position", base + Vector2(10, 0), 0.04)
	tw3.tween_property(self, "position", base - Vector2(9, 0), 0.04)
	tw3.tween_property(self, "position", base, 0.05)

func play_death() -> void:
	alive = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, 0.6)
	tw.tween_property(self, "position:y", position.y - 40, 0.6)
	tw.tween_property(self, "scale", Vector2(0.6, 0.6), 0.6)
	await tw.finished
	# 動畫結束後徹底移除，避免殘影留在畫面上
	visible = false
	position = Vector2(-9999, -9999)
