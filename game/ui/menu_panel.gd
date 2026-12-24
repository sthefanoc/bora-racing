extends PanelContainer
## The panel of every menu with buttons. While it is open, holding a key down counts
## as one press.
##
## Player 2 drives with the arrow keys, which also move the focus. Without this, a
## key still held from the race would keep moving it.


# Runs before the buttons get the event. Only repeats stop here, so every new press
# works at once.
func _input(event: InputEvent) -> void:
	if event.is_echo() and is_visible_in_tree():
		get_viewport().set_input_as_handled()
