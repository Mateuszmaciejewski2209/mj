class_name ShopPanel
extends Control
## Okno sklepikarza: 5 ofert za złom (w tym bronie i ich ulepszenia), odświeżanie oferty, gra jest wtedy zapauzowana.

const CARD_COUNT := 5

var _offers: Array[Dictionary] = []
var _sold: Array[bool] = []
var _cards: Array[Dictionary] = []
var _scrap_label: Label
var _reroll_btn: Button
var _rerolls := 0
var _offers_wave := -1
var _opened_frame := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Color("2a2230"), Color("e3c26b")))
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	vb.add_child(_label("SKLEPIKARZ", 24, Color("e3c26b")))
	_scrap_label = _label("", 16, Color("c8d2dc"))
	vb.add_child(_scrap_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)
	for i in CARD_COUNT:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _box(Color("3a3044"), Color("5a4a66")))
		row.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)
		var name_l := _label("", 16, Color.WHITE)
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_l.custom_minimum_size = Vector2(150, 0)
		var desc_l := _label("", 14, Color("c8c0d0"))
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_l.custom_minimum_size = Vector2(150, 70)
		var price_l := _label("", 16, Color("ffd45a"))
		var btn := _button("Kup [%d]" % (i + 1))
		btn.pressed.connect(_buy.bind(i))
		cv.add_child(name_l)
		cv.add_child(desc_l)
		cv.add_child(price_l)
		cv.add_child(btn)
		_cards.append({"name": name_l, "desc": desc_l, "price": price_l, "btn": btn})
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 12)
	vb.add_child(bottom)
	_reroll_btn = _button("")
	_reroll_btn.pressed.connect(_reroll)
	bottom.add_child(_reroll_btn)
	var close := _button("Wyjdź [Esc]")
	close.pressed.connect(_close)
	bottom.add_child(close)


func open() -> void:
	var game := Game.inst
	if _offers_wave != game.wave:
		_offers_wave = game.wave
		_rerolls = 0
		_new_offers()
	_refresh()
	position = Vector2.ZERO
	size = get_viewport_rect().size
	visible = true
	_opened_frame = Engine.get_process_frames()


func _process(_delta: float) -> void:
	if not visible:
		return
	for i in CARD_COUNT:
		if Input.is_action_just_pressed("shop_%d" % (i + 1)):
			_buy(i)
	if Input.is_action_just_pressed("shop_reroll"):
		_reroll()
	var reopened := Engine.get_process_frames() == _opened_frame
	if Input.is_action_just_pressed("pause") or (Input.is_action_just_pressed("interact") and not reopened):
		_close()


func _new_offers() -> void:
	_offers = Loot.roll_shop_offers(CARD_COUNT)
	_sold.clear()
	for i in _offers.size():
		_sold.append(false)


func _reroll_cost() -> int:
	return 3 + 2 * _rerolls


func _refresh() -> void:
	var game := Game.inst
	_scrap_label.text = "Twój złom: %d" % game.scrap
	for i in _cards.size():
		var c := _cards[i]
		var btn: Button = c["btn"]
		if i >= _offers.size():
			btn.disabled = true
			continue
		var o := _offers[i]
		var price := Loot.shop_price(o, game.wave)
		(c["name"] as Label).text = o["name"]
		(c["desc"] as Label).text = o["desc"]
		(c["price"] as Label).text = "%d złomu" % price
		btn.text = "Kupione" if _sold[i] else "Kup [%d]" % (i + 1)
		btn.disabled = _sold[i] or game.scrap < price
	_reroll_btn.text = "Odśwież (%d) [F]" % _reroll_cost()
	_reroll_btn.disabled = game.scrap < _reroll_cost()


func _buy(i: int) -> void:
	var game := Game.inst
	if i >= _offers.size() or _sold[i]:
		return
	var price := Loot.shop_price(_offers[i], game.wave)
	if game.scrap < price:
		return
	game.scrap -= price
	Loot.apply_shop_item(_offers[i]["id"], game)
	_sold[i] = true
	_refresh()


func _reroll() -> void:
	var game := Game.inst
	if game.scrap < _reroll_cost():
		return
	game.scrap -= _reroll_cost()
	_rerolls += 1
	_new_offers()
	_refresh()


func _close() -> void:
	Game.inst.hud.close_shop()


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(10)
	return sb


func _label(text: String, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 16)
	return b
