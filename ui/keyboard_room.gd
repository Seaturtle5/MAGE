class_name KeyboardRoom
extends RefCounted
## Phones: the on-screen keyboard makes the game's window shorter (Android
## resizes the app to the room above it), and the interface, scaled by the
## window's height, would shrink to fit. While the keyboard is open the
## interface keeps its size and its layout instead: what does not fit lies
## behind the keyboard, and the screen slides up so the field being typed in
## stays in sight. A window that gets wider, narrower or taller is simply the
## new size.

const MARGIN := 16.0  ## room kept between the field and the keyboard

var design: Vector2  ## the size the interface is designed for (the project's viewport size)
var full_window := Vector2i.ZERO  ## the window while the keyboard is closed
var full_view := Vector2.ZERO  ## the interface's size then, which it keeps while the keyboard is open
var open := false  ## whether the window is shorter for the keyboard now
var scale := 1.0  ## the interface's scale beyond its usual one while the keyboard is open


func _init(design_size: Vector2) -> void:
	design = design_size


## The window is now `window` pixels. Works out whether the keyboard took part
## of it and how much the interface must be scaled to keep its size (`scale`).
func resized(window: Vector2i) -> void:
	if full_window == Vector2i.ZERO or window.x != full_window.x or window.y >= full_window.y or window.y <= 0:
		full_window = window
		open = false
		scale = 1.0
		return
	open = true
	# Godot scales the design to the window by the tighter of width and height.
	var full_fit := minf(window.x / design.x, full_window.y / design.y)
	var now_fit := minf(window.x / design.x, window.y / design.y)
	scale = full_fit / now_fit


## How far to slide the interface up so that `field` (its place in the
## interface, before sliding) is above the keyboard, with `view_height` of the
## interface left in sight. The field's top is not slid out of sight.
func slide_for(field: Rect2, view_height: float) -> float:
	if not open:
		return 0.0
	var needed := field.end.y + MARGIN - view_height
	var most := minf(field.position.y - MARGIN, full_view.y - view_height)
	return clampf(needed, 0.0, maxf(0.0, most))
