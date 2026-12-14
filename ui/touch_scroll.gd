class_name TouchScroll
extends RefCounted
## Scrolling with a finger. Godot scrolls a list when a drag reaches the list
## itself, and lifts the press of a button the drag began on; but a button, a
## panel or a piece of text stops the touch, so a drag that starts on one never
## scrolls (in a list that is all buttons or cards, nothing scrolls at all). On
## a touch screen, everything inside a scrolled list lets the touch through,
## except what uses a drag itself (a text field, a slider); text is not
## selected by dragging, and a finger may wander a little before a tap becomes
## a scroll.

const SLOP_DP := 8.0  ## how far a tap may move before it scrolls, in Android's own measure (1/160 inch)
const DEADZONE_MIN := 10  ## the same in interface pixels: never less than this,
const DEADZONE_MAX := 28  ## and never more


## Adapts every control now and later in `tree`, on a touch screen only.
static func watch(tree: SceneTree) -> void:
	if not DisplayServer.is_touchscreen_available():
		return
	tree.node_added.connect(func(node: Node) -> void:
		if node is ScrollContainer:
			adapt(node)
		elif node is Control:
			# After the code that added it has finished setting it up.
			_adapt_later.call_deferred(node))
	for node in tree.root.find_children("*", "Control", true, false):
		adapt(node)


static func _adapt_later(node: Node) -> void:
	if is_instance_valid(node) and node.is_inside_tree():
		adapt(node)


## Makes one control fit for finger scrolling.
static func adapt(node: Node) -> void:
	if node is ScrollContainer:
		var scroll := node as ScrollContainer
		if scroll.scroll_deadzone == 0:
			scroll.scroll_deadzone = deadzone(scroll)
		return
	if not node is Control or _drags_itself(node) or not _in_scroll(node):
		return
	var control := node as Control
	if control.mouse_filter == Control.MOUSE_FILTER_STOP:
		control.mouse_filter = Control.MOUSE_FILTER_PASS
	if node is RichTextLabel:
		(node as RichTextLabel).selection_enabled = false
	elif node is BaseButton and (node as BaseButton).action_mode == BaseButton.ACTION_MODE_BUTTON_PRESS:
		# A button that acts when it is touched (a drop-down list) would open
		# under the finger that came to scroll: it acts when the finger lifts.
		(node as BaseButton).action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE


## How far a finger may move on `control`'s screen before a tap is a scroll, in
## interface pixels: a fixed distance on the glass, whatever the screen's
## sharpness and the interface's size.
static func deadzone(control: Control) -> int:
	var window := control.get_window() if control.is_inside_tree() else null
	if window == null:
		return DEADZONE_MIN
	var dpi := DisplayServer.screen_get_dpi(window.current_screen)
	var scale := window.get_final_transform().get_scale().x
	if dpi <= 0 or scale <= 0.0:
		return DEADZONE_MIN
	return clampi(roundi(SLOP_DP * dpi / 160.0 / scale), DEADZONE_MIN, DEADZONE_MAX)


## Whether a drag on this control is the control's own business.
static func _drags_itself(node: Node) -> bool:
	return node is LineEdit or node is TextEdit or node is Slider or node is ScrollBar \
			or node is SpinBox or node is ItemList or node is Tree


static func _in_scroll(node: Node) -> bool:
	var up := node.get_parent()
	while up != null:
		if up is ScrollContainer:
			return true
		up = up.get_parent()
	return false
