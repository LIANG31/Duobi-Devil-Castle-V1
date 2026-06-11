extends Control
## 手牌卡片：有專屬卡面圖(assets/cards/<id>.png)就用整張卡面，
## 否則用流派色程式化卡框 + 爪印浮水印。負責「拖曳指定敵人」輸入。

var card: Dictionary = {}
var combat: Node = null
var playable: bool = true

var _dragging: bool = false
var _grab_offset: Vector2 = Vector2.ZERO
var home_pos: Vector2 = Vector2.ZERO
var home_rot: float = 0.0
var base_z: int = 0
var _hovering: bool = false

@onready var _art_full: TextureRect = $ArtFull
@onready var _frame: Panel = $Frame
@onready var _art_window: Panel = $ArtWindow
@onready var _emblem: TextureRect = $ArtWindow/Emblem
@onready var _header: Panel = $HeaderBand
@onready var _descbox: Panel = $DescBox
@onready var _name_label: Label = $Name
@onready var _desc_label: Label = $Desc
@onready var _cost_gem: Panel = $CostGem
@onready var _cost_label: Label = $CostGem/CostLabel

const PAW := "res://assets/cards/_paw.png"

func _ready() -> void:
	mouse_entered.connect(_on_hover_enter)
	mouse_exited.connect(_on_hover_exit)

func setup(c: Dictionary, cmb: Node) -> void:
	card = c
	combat = cmb
	_apply_visual()

func _apply_visual() -> void:
	var col: Color = GameData.type_color(card.get("type", "basic"))
	_cost_label.text = str(_display_cost())
	# 費用寶石（依流派上色，與卡面寶石一致）
	var gem := StyleBoxFlat.new()
	gem.bg_color = col.darkened(0.1)
	gem.set_corner_radius_all(15)
	gem.set_border_width_all(2)
	gem.border_color = Color(1, 1, 1, 0.9)
	_cost_gem.add_theme_stylebox_override("panel", gem)

	var art_path := "res://assets/cards/%s.png" % card.get("id", "")
	if ResourceLoader.exists(art_path):
		# 整張卡面模式
		_art_full.texture = load(art_path)
		_art_full.visible = true
		_set_procedural_visible(false)
	else:
		# 程式化卡框模式
		_art_full.visible = false
		_set_procedural_visible(true)
		_name_label.text = card.get("name", "")
		_desc_label.text = card.get("desc", "")
		# 卡框底色（流派色）+ 內描邊
		var fsb := StyleBoxFlat.new()
		fsb.bg_color = col.darkened(0.35)
		fsb.set_corner_radius_all(8)
		fsb.set_border_width_all(3)
		fsb.border_color = col.lightened(0.15)
		_frame.add_theme_stylebox_override("panel", fsb)
		# 爪印浮水印（流派色淡淡的）
		if ResourceLoader.exists(PAW):
			_emblem.texture = load(PAW)
			var em := col.lightened(0.3)
			em.a = 0.22
			_emblem.modulate = em

func _set_procedural_visible(v: bool) -> void:
	_frame.visible = v
	_art_window.visible = v
	_header.visible = v
	_descbox.visible = v
	_name_label.visible = v
	_desc_label.visible = v

func _display_cost() -> int:
	if combat and combat.has_method("effective_cost"):
		return combat.effective_cost(card)
	return int(card.get("cost", 0))

func set_playable(v: bool) -> void:
	playable = v
	modulate = Color.WHITE if v else Color(0.5, 0.5, 0.5, 0.92)

func refresh_cost() -> void:
	_cost_label.text = str(_display_cost())

# ───────── 拖曳 ─────────
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not playable or _dragging:
			return
		if combat and combat.has_method("is_input_locked") and combat.is_input_locked():
			return
		_dragging = true
		_hovering = false
		rotation = 0.0
		scale = Vector2.ONE
		_grab_offset = get_global_mouse_position() - global_position
		z_index = 300
		if combat and combat.has_method("begin_drag"):
			combat.begin_drag(self)

func _input(event: InputEvent) -> void:
	if not _dragging:
		return
	if event is InputEventMouseMotion:
		global_position = get_global_mouse_position() - _grab_offset
		rotation = 0.0
		if combat and combat.has_method("update_drag"):
			combat.update_drag(self, get_global_mouse_position())
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_dragging = false
		z_index = 0
		if combat and combat.has_method("end_drag"):
			combat.end_drag(self, get_global_mouse_position())

func return_home() -> void:
	_hovering = false
	z_index = base_z
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", home_pos, 0.18)
	tw.tween_property(self, "rotation", home_rot, 0.18)
	tw.tween_property(self, "scale", Vector2.ONE, 0.18)

# ───────── 滑鼠懸停：微微上移 + 放大 ─────────
func _on_hover_enter() -> void:
	if _dragging or not playable:
		return
	if combat and combat.has_method("is_input_locked") and combat.is_input_locked():
		return
	_hovering = true
	z_index = 300
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", home_pos + Vector2(0, -30), 0.12)
	tw.tween_property(self, "rotation", 0.0, 0.12)
	tw.tween_property(self, "scale", Vector2(1.16, 1.16), 0.12)

func _on_hover_exit() -> void:
	if _dragging:
		return
	_hovering = false
	z_index = base_z
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", home_pos, 0.14)
	tw.tween_property(self, "rotation", home_rot, 0.14)
	tw.tween_property(self, "scale", Vector2.ONE, 0.14)
