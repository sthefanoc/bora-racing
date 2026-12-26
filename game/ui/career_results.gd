extends "res://ui/results_screen.gd"
## The results of a career race. Also pays the prize and offers the next event. If the
## prize cannot be saved, the player can try again before leaving.

var _reward: CareerReward

@onready var _reward_text: Label = $Center/Panel/Rows/Reward
@onready var _retry: Button = $Center/Panel/Rows/Retry
@onready var _next: Button = $Center/Panel/Rows/Next
@onready var _others: HBoxContainer = $Center/Panel/Rows/Others
@onready var _garage: Button = $Center/Panel/Rows/Others/Garage


func _ready() -> void:
	super()
	# Side by side, because there is no room for another row.
	_race_again.reparent(_others)
	_others.move_child(_race_again, 0)
	_menu.reparent(_others)
	_garage.pressed.connect(func() -> void: GarageScreen.open(get_tree()))
	_retry.pressed.connect(_on_retry_pressed)
	_next.pressed.connect(func() -> void: CareerRace.open(get_tree(), _get_next_event()))


func _on_results_ready(results: Array[CarResult]) -> void:
	# Not after a restart in the tick of the finish, because nobody sees these results.
	if not is_inside_tree():
		return
	_reward = (race as CareerRace).get_reward(results)
	if _reward != null:
		_reward.pay()
	_show_reward()
	super(results)
	_race_again.text = "Race again"


# The second click of a double click must not land on the button that takes its place.
func _on_retry_pressed() -> void:
	_reward.pay()
	_show_reward()
	_guard_left = GUARD_SECONDS
	_get_first_button().grab_focus()


func _show_reward() -> void:
	var is_paid := _reward != null and _reward.is_paid
	_reward_text.visible = _reward != null
	_retry.visible = _reward != null and not is_paid
	var next := _get_next_event()
	_next.visible = is_paid and next != null \
			and CareerEvents.is_open(next, Profile.current.get_career())
	# Without the prize there is nothing new to spend, and leaving would lose it.
	_garage.visible = is_paid
	_link_buttons()
	if _reward == null:
		return
	if not is_paid:
		_reward_text.text = "Could not save your prize of %d credits.\nIf you leave now, it is lost." \
				% _reward.credits
		_reward_text.modulate = Color.WHITE
		return
	_reward_text.text = "Prize: %d credits. Balance: %d" % [_reward.credits, _reward.balance]
	if _reward.unlocked != null:
		_reward_text.text += "\nUnlocked: %s" % _reward.unlocked.title
	_reward_text.modulate = BEST_COLOR
	if next != null:
		_next.text = "Next event: %s" % next.title


# Whoever lost probably wants another try, and whoever won goes on.
func _get_first_button() -> Button:
	if _retry.visible:
		return _retry
	if _reward == null or _reward.position > 1:
		return _race_again
	return _next if _next.visible else _menu


func _show_winner(results: Array[CarResult]) -> void:
	super(results)
	if _reward != null and _reward.cup != null:
		_title.text = "You won the %s!" % _reward.cup.title


func _get_level_text() -> String:
	return "%s. %s" % [(race as CareerRace).event.title, super()]


func _get_next_event() -> CareerEvent:
	return CareerEvents.find_event((race as CareerRace).event.unlocks)


# Left and right change between the buttons below, up and down between the rows.
func _link_buttons() -> void:
	var first := _retry if _retry.visible else _next
	var others: Array[Button] = [_race_again, _menu]
	if _garage.visible:
		others.insert(1, _garage)
	var order: Array[Button] = others.duplicate()
	if first.visible:
		order.push_front(first)
	for i: int in order.size():
		var button := order[i]
		button.focus_next = button.get_path_to(order[(i + 1) % order.size()])
		button.focus_previous = button.get_path_to(order[i - 1])
		var is_first := button == first
		var place := others.find(button)
		_link(button, SIDE_LEFT, button if is_first else others[maxi(place - 1, 0)])
		_link(button, SIDE_RIGHT, button if is_first else others[mini(place + 1, others.size() - 1)])
		var other := button
		if first.visible:
			other = _race_again if is_first else first
		_link(button, SIDE_TOP, other)
		_link(button, SIDE_BOTTOM, other)


func _link(from: Button, side: Side, to: Button) -> void:
	from.set_focus_neighbor(side, from.get_path_to(to))
