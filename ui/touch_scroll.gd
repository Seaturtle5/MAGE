class_name TouchScroll
extends RefCounted
## Scrolling with a finger. Godot scrolls a list when a drag reaches the list
## itself, and lifts the press of a button the drag began on; but a button or a
## piece of text stops the touch, so a drag that starts on one never scrolls
## (in a list that is all buttons, nothing scrolls at all). On a touch screen,
## buttons and text inside a scrolled list let the touch through, text is not
## selected by dragging, and a finger may wander a little before a tap becomes
## a scroll.

const DEADZONE := 12  ## how far (in interface pixels) a tap may move before it scrolls


## Adapts every control now and later in `tree`, on a touch screen only.
static func watch(tree: SceneTree) -> void:
	if not DisplayServer.is_touchscreen_available():
		return
	tree.node_added.connect(func(node: Node) -> void: adapt(node))
	for node in tree.root.find_children("*", "", true, false):
		adapt(node)


## Makes one control fit for finger scrolling.
static func adapt(node: Node) -> void:
	if node is ScrollContainer:
		var scroll := node as ScrollContainer
		if scroll.scroll_deadzone == 0:
			scroll.scroll_deadzone = DEADZONE
		return
	if not (node is BaseButton or node is RichTextLabel) or not _in_scroll(node):
		return
	var control := node as Control
	if control.mouse_filter == Control.MOUSE_FILTER_STOP:
		control.mouse_filter = Control.MOUSE_FILTER_PASS
	if node is RichTextLabel:
		(node as RichTextLabel).selection_enabled = false


static func _in_scroll(node: Node) -> bool:
	var up := node.get_parent()
	while up != null:
		if up is ScrollContainer:
			return true
		up = up.get_parent()
	return false
