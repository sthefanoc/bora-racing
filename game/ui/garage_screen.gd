class_name GarageScreen extends Control
## Shows the cars and upgrades of the career with their prices, and what each would
## change. Players buy here and choose what to race with. [Garage] does the work and has
## the rules.
##
## Buying takes two presses with a short pause between them, because credits cannot come
## back. Everything else takes one, and one more undoes it.

const PATH := "res://ui/garage_screen.tscn"
## For this long after opening, the screen ignores clicks and presses, like the controls
## screen. After a press on an item, that item ignores more of them for as long, so a
## double press neither buys nor undoes anything.
const GUARD_SECONDS := 0.5
## The list scrolls if it is higher than this, in px.
const MOST_LIST_HEIGHT := 380.0
const STATE_FONT_SIZE := 24

## What the garage offers. Tests put in more, to see that they fit.
var items := Catalog.get_items()

var _buttons: Array[Button] = []
# The text at the right end of each button.
var _states: Array[Label] = []
var _offers: Array[Garage.Offer] = []
# The item that the details describe.
var _shown := 0
# True after the first press on an item that can be bought.
var _is_confirming := false
# How many times in a row saving failed.
var _failed_saves := 0
var _guard_left := GUARD_SECONDS
var _item_guard_left := 0.0

@onready var _balance: Label = $Center/Panel/Rows/Balance
@onready var _content: Control = $Center/Panel/Rows/Content
@onready var _scroll: ScrollContainer = $Center/Panel/Rows/Content/Scroll
@onready var _list: VBoxContainer = $Center/Panel/Rows/Content/Scroll/List
@onready var _title: Label = $Center/Panel/Rows/Content/Details/Title
@onready var _description: Label = $Center/Panel/Rows/Content/Details/Description
@onready var _compared: Label = $Center/Panel/Rows/Content/Details/Compared
@onready var _ratings: GridContainer = $Center/Panel/Rows/Content/Details/Ratings
@onready var _message: Label = $Center/Panel/Rows/Message
@onready var _back: Button = $Center/Panel/Rows/Back


## Opens the garage at the end of the frame, like [method StartScreen.open].
static func open(tree: SceneTree) -> void:
	tree.paused = false
	tree.change_scene_to_file(PATH)


func _ready() -> void:
	_add_items()
	_add_ratings()
	_link_buttons()
	_back.pressed.connect(_leave)
	_back.focus_entered.connect(func() -> void: _show_item(_shown))
	Profile.current.changed.connect(_on_career_changed)
	_show_career()
	if _is_usable():
		_buttons[_get_car_in_use()].grab_focus()


# Runs before the buttons get the event.
func _input(event: InputEvent) -> void:
	if _guard_left > 0.0 and event.is_pressed() \
			and (event is InputEventMouseButton or event.is_action(&"ui_accept")):
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_guard_left = maxf(_guard_left - delta, 0.0)
	_item_guard_left = maxf(_item_guard_left - delta, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if _is_confirming:
			_show_item(_shown)
		else:
			_leave()


func _leave() -> void:
	StartScreen.open(get_tree(), StartScreen.CAREER_PATH)


func _on_item_focused(index: int) -> void:
	_item_guard_left = 0.0
	_show_item(index)
	# The first item also brings the headline above it into view.
	var above := _list.get_child(_buttons[index].get_index() - 1) as Label
	if above != null:
		_scroll.ensure_control_visible(above)
	_scroll.ensure_control_visible(_buttons[index])


# Pointing at an item shows it, so there is no need to press it first. Only a real move
# counts: scrolling can bring an item under a mouse that nobody touches.
func _on_item_input(event: InputEvent, index: int) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and motion.relative != Vector2.ZERO and not _buttons[index].has_focus():
		_buttons[index].grab_focus()


func _on_item_pressed(index: int) -> void:
	if _item_guard_left > 0.0:
		return
	_item_guard_left = GUARD_SECONDS
	var offer := _offers[index]
	var item := offer.item
	match offer.state:
		Garage.State.TOO_EXPENSIVE:
			_show_item(index)
		Garage.State.AVAILABLE:
			if _is_confirming:
				_finish(Garage.buy(item.id), "Bought! It is ready for your next race")
			else:
				_is_confirming = true
				_states[index].text = "Buy for %d?" % item.price
				_message.text = "Press again to buy it. You will have %s left" \
						% _count(Profile.current.get_career().credits - item.price)
		Garage.State.OWNED:
			if item is CarModel:
				_finish(Garage.select_car(item.id), "This is your car now")
			else:
				_finish(Garage.equip(item.id), "It is on your car now")
		Garage.State.IN_USE:
			if item is Upgrade:
				_finish(Garage.remove(item.id), "Taken off. You still own it")


## Shows what came of a request for the shown item.
func _finish(result: Garage.Result, success: String) -> void:
	var was_confirming := _is_confirming
	# The career in memory may be newer now, whatever the result.
	_show_career()
	match result:
		Garage.Result.DONE:
			_failed_saves = 0
			_message.text = success
		Garage.Result.NOT_SAVED:
			_failed_saves += 1
			# Already confirmed, unless the career changed meanwhile.
			_is_confirming = was_confirming
			if _failed_saves > 1:
				# Some trouble, like a file from a newer version, only ends with a restart.
				_message.text = "Still could not save. If this goes on, restart the game"
			elif _offers[_shown].state == Garage.State.AVAILABLE and not _is_confirming:
				_message.text = "Could not save, so nothing changed. Press to buy it"
			else:
				_message.text = "Could not save, so nothing changed. Press again to retry"
		Garage.Result.ALREADY_OWNED:
			_message.text = "You already own it"
		Garage.Result.UNKNOWN_ITEM, Garage.Result.NOT_OWNED:
			_message.text = "This is not possible right now"
		# The message for the item already says how many credits are missing, and the one
		# for an unusable career what to do.


# Another copy of the game may have changed it. The focus stays where it is.
func _on_career_changed() -> void:
	_show_career()


func _show_career() -> void:
	var career := Profile.current.get_career()
	_content.visible = _is_usable()
	_balance.visible = _is_usable()
	_balance.text = _count(career.credits)
	_offers.clear()
	for i: int in items.size():
		_offers.append(Garage.get_offer(items[i], career))
	_show_item(_shown)
	if not _is_usable():
		_back.grab_focus()
		_message.text = "Your career could not be loaded. Go back to try again or start over"


## Describes an item and what it changes. A purchase that was not confirmed is off.
func _show_item(index: int) -> void:
	_shown = index
	_is_confirming = false
	for i: int in _states.size():
		_states[i].text = _get_state_text(_offers[i])
	_title.text = items[index].title
	_description.text = items[index].description
	# On Back a press does something else.
	_message.text = _get_hint(_offers[index]) if _buttons[index].has_focus() else ""

	var now := Loadout.from_career(Profile.current.get_career())
	var then := now.switch_to(items[index])
	if items[index] == now.car:
		_compared.text = "Your car now"
	elif items[index] is Upgrade and items[index] in now.upgrades:
		_compared.text = "Now, and without it"
	else:
		_compared.text = "Now, and with it"
	var before := CarRatings.get_ratings(now.get_stats())
	var after := CarRatings.get_ratings(then.get_stats())
	for i: int in before.size():
		(_ratings.get_child(3 * i + 1) as RatingBar).show_ratings(before[i], after[i])
		(_ratings.get_child(3 * i + 2) as Label).text = str(before[i]) \
				if before[i] == after[i] else "%d → %d" % [before[i], after[i]]


func _get_state_text(offer: Garage.Offer) -> String:
	match offer.state:
		Garage.State.TOO_EXPENSIVE:
			return "Costs %d, %d missing" % [offer.item.price, offer.missing_credits]
		Garage.State.AVAILABLE:
			return "Buy for %d" % offer.item.price
		Garage.State.OWNED:
			return "Owned, not in use"
	return "In use"


## Returns what a press on the item would do.
func _get_hint(offer: Garage.Offer) -> String:
	var is_car := offer.item is CarModel
	match offer.state:
		Garage.State.TOO_EXPENSIVE:
			return "You need %s more" % _count(offer.missing_credits)
		Garage.State.AVAILABLE:
			return "Press to buy it"
		Garage.State.OWNED:
			return "Press to race with this car" if is_car else "Press to put it on your car"
	return "You race with this car" if is_car else "Press to take it off"


func _count(credits: int) -> String:
	return "1 credit" if credits == 1 else "%d credits" % credits


func _is_usable() -> bool:
	return Profile.current.load_result != Profile.LoadResult.UNUSABLE


func _get_car_in_use() -> int:
	return maxi(items.find(Loadout.from_career(Profile.current.get_career()).car), 0)


func _add_items() -> void:
	for i: int in items.size():
		if i == 0 or items[i] is CarModel != items[i - 1] is CarModel:
			_add_label(_list, "Cars" if items[i] is CarModel else "Upgrades")
		var button := Button.new()
		button.name = String(items[i].id)
		button.text = items[i].title
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_entered.connect(_on_item_focused.bind(i))
		button.gui_input.connect(_on_item_input.bind(i))
		button.pressed.connect(_on_item_pressed.bind(i))
		_list.add_child(button)
		_buttons.append(button)
		var state := _add_label(button, "")
		state.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_states.append(state)
	_scroll.custom_minimum_size.y = minf(_list.get_combined_minimum_size().y, MOST_LIST_HEIGHT)


func _add_ratings() -> void:
	for title: String in CarRatings.TITLES:
		_add_label(_ratings, title)
		var bar := RatingBar.new()
		bar.custom_minimum_size = Vector2(110, 19)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_ratings.add_child(bar)
		# Wide enough for the longest text, so that nothing moves from item to item.
		_add_label(_ratings, "").custom_minimum_size.x = 110.0


func _add_label(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", STATE_FONT_SIZE)
	parent.add_child(label)
	return label


# Up and down go through all items and Back, and around. Left and right do nothing.
func _link_buttons() -> void:
	var ring: Array[Button] = _buttons.duplicate()
	ring.append(_back)
	for i: int in ring.size():
		var next := ring[(i + 1) % ring.size()]
		ring[i].focus_neighbor_bottom = ring[i].get_path_to(next)
		next.focus_neighbor_top = next.get_path_to(ring[i])
		ring[i].focus_neighbor_left = ^"."
		ring[i].focus_neighbor_right = ^"."
