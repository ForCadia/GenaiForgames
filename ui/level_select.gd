extends VBoxContainer
# Mission select: one picture card per mission, cut from that mission's own sky.
# Text is kept to names and numbers; the pictures say the rest.
const F := preload("res://ui/ui_factory.gd")
const STYLE := preload("res://ui/menu_style.gd")
const CAMPAIGNS := preload("res://campaign_data.gd")
const CARD := Vector2(190,112)
const THUMBS := [
	preload("res://background.png"),
	preload("res://assets/backgrounds/signal/far.png"),
	preload("res://assets/backgrounds/ashfall/far.png"),
	preload("res://assets/backgrounds/stormfront/far.png"),
	preload("res://assets/backgrounds/toxic/far.png"),
]
const LOCKED_TINT := Color(0.35,0.38,0.44)
var game: Node
var back: Callable
var build_button: Button
var wallet_label: Label
var first_button: Button
var mission_buttons: Array[Button] = []
var difficulty_buttons: Dictionary = {}
var profile_label: Label

func _ready() -> void:
	custom_minimum_size.x = 600
	add_theme_constant_override("separation",10)
	var header := F.box(self,true)
	F.label(header,"MISSIONS","LargeLabel").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile_label = F.label(header,"","MutedLabel")
	profile_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",15)
	grid.add_theme_constant_override("v_separation",12)
	add_child(grid)
	for index in range(CAMPAIGNS.LEVELS.size()):
		var button := _card(grid,index)
		mission_buttons.append(button)
		if index == 0: first_button = button
	# The sixth cell holds the upgrade tree, so the grid stays a clean 3 x 2.
	build_button = STYLE.primary(F.button(grid,"",func(): game.start_screen.show_build(true)))
	build_button.custom_minimum_size = CARD
	var build_box := F.box(build_button)
	build_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	build_box.alignment = BoxContainer.ALIGNMENT_CENTER
	build_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var build_title := F.label(build_box,"UPGRADES","LargeLabel")
	build_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	build_title.modulate = STYLE.AMBER
	var wallet_row := F.box(build_box,true)
	wallet_row.alignment = BoxContainer.ALIGNMENT_CENTER
	wallet_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var coin := TextureRect.new()
	coin.texture = preload("res://assets/retro_shooter/coin_icon.tres")
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin.custom_minimum_size = Vector2(20,20)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wallet_row.add_child(coin)
	wallet_label = F.label(wallet_row,"","AmberLabel")

	var endless := F.box(self,true)
	endless.add_theme_constant_override("separation",12)
	var endless_title := F.label(endless,"ENDLESS","SmallLabel")
	endless_title.custom_minimum_size.x = 90
	endless_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for id in ["easy","normal","hard"]:
		var button := F.button(endless,id.to_upper(),func(): game.start_endless(id))
		button.custom_minimum_size = Vector2(150,48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		difficulty_buttons[id] = button

	var center := CenterContainer.new()
	add_child(center)
	STYLE.primary(F.button(center,"BACK",back)).custom_minimum_size.x = 200
	refresh()

# A picture of the mission's sky with its number and name over the bottom edge.
func _card(parent: Node, index: int) -> Button:
	var button := F.button(parent,"",func(): game.start_level(index))
	button.custom_minimum_size = CARD
	button.clip_contents = true
	var picture := TextureRect.new()
	picture.texture = THUMBS[index]
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT,SIDE_TOP]: picture.set_offset(side,3)
	for side in [SIDE_RIGHT,SIDE_BOTTOM]: picture.set_offset(side,-3)
	button.add_child(picture)
	var strip := ColorRect.new()
	strip.color = Color(0.02,0.03,0.05,0.78)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	strip.offset_top = -30
	strip.offset_left = 3
	strip.offset_right = -3
	strip.offset_bottom = -3
	button.add_child(strip)
	var row := F.box(strip,true)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.add_theme_constant_override("separation",8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var number := F.label(row,"%02d" % (index+1),"AmberLabel")
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var title := F.label(row,str(CAMPAIGNS.LEVELS[index].name),"SmallLabel")
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	button.set_meta("picture",picture)
	button.set_meta("title",title)
	return button

func refresh() -> void:
	var endless_open: bool = game.endless_unlocked()
	for id in difficulty_buttons:
		var button: Button = difficulty_buttons[id]
		button.disabled = not endless_open
		button.modulate = LOCKED_TINT if button.disabled else Color.WHITE
	wallet_label.text = tr("%d G") % game.progression.coins
	profile_label.text = "DEV" if game.play_profile == "development" else ("GUEST" if game.play_profile == "guest" else game.progression.profile_name.left(16))
	for index in range(mission_buttons.size()):
		var button := mission_buttons[index]
		button.disabled = not game.mission_unlocked(index)
		var picture: TextureRect = button.get_meta("picture")
		picture.modulate = LOCKED_TINT if button.disabled else Color.WHITE
		var title: Label = button.get_meta("title")
		title.text = "LOCKED" if button.disabled else str(CAMPAIGNS.LEVELS[index].name)
