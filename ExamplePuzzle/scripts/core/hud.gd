class_name Hud
extends CanvasLayer
## On-screen text, the time-energy bar, the screen tint and story cards.

# Indexed by TimeFlow.Mode: NORMAL, STOP, REWIND, FORWARD.
const TINTS: Array[Color] = [
	Color(0, 0, 0, 0),
	Color(0.4, 0.6, 1.0, 0.2),
	Color(0.7, 0.4, 1.0, 0.2),
	Color(1.0, 0.75, 0.3, 0.16),
]
const MODE_TEXT: Array[String] = [
	"",
	"   TIME STOPPED",
	"   << REWINDING",
	"   >> FAST-FORWARD",
]

var _tint: ColorRect
var _info: VBoxContainer
var _title: Label
var _clock: Label
var _abilities: Label
var _items: Label
var _hub := false
var _energy: ProgressBar
var _status: Label
var _hint: Label
var _toast: Label
var _toast_time := 0.0
var _story: ColorRect
var _story_label: Label


func _ready() -> void:
	_tint = ColorRect.new()
	_tint.color = Color(0, 0, 0, 0)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_tint)

	_info = VBoxContainer.new()
	_info.position = Vector2(18, 14)
	add_child(_info)
	_title = _label(_info, 26)
	_clock = _label(_info, 18)
	_energy = ProgressBar.new()
	_energy.custom_minimum_size = Vector2(240, 16)
	_energy.max_value = 1.0
	_energy.step = 0.001
	_energy.show_percentage = false
	_info.add_child(_energy)
	_abilities = _label(_info, 18)
	_items = _label(_info, 18)
	_items.modulate = Color(1.0, 0.9, 0.65)

	_status = _label(self, 24)
	_status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_status.offset_top = 18
	_status.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_hint = _label(self, 16)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.offset_left = 18
	_hint.offset_top = -34
	_hint.modulate = Color(1, 1, 1, 0.75)

	_toast = _label(self, 24)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_toast.offset_bottom = -48
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM

	_story = ColorRect.new()
	_story.color = Color(0.08, 0.1, 0.16, 0.9)
	_story.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_story.visible = false
	add_child(_story)
	_story_label = Label.new()
	_story_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 160)
	_story_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_story_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_label.add_theme_font_size_override("font_size", 26)
	_story.add_child(_story_label)


func show_info(on: bool) -> void:
	_info.visible = on
	_status.visible = on
	_hint.visible = on


## In the hub there's no clock or powers to show.
func set_hub(on: bool) -> void:
	_hub = on
	_clock.visible = not on
	_abilities.visible = not on


func set_items(text: String) -> void:
	_items.text = text


func set_title(text: String) -> void:
	_title.text = text


func set_hint(text: String) -> void:
	_hint.text = text


func set_status(text: String, color := Color.WHITE) -> void:
	_status.text = text
	_status.modulate = color


func toast(text: String, seconds := 4.0) -> void:
	_toast.text = text
	_toast_time = seconds


func show_story(text: String, footer := "[ Enter to continue ]") -> void:
	_story_label.text = text + ("\n\n" + footer if footer != "" else "")
	_story_label.add_theme_font_size_override("font_size", 21 if text.length() > 420 else 26)
	_story.visible = true


func hide_story() -> void:
	_story.visible = false


func _process(delta: float) -> void:
	_tint.color = _tint.color.lerp(TINTS[TimeFlow.mode], minf(1.0, 10.0 * delta))
	_clock.text = "Clock %6.1f%s" % [TimeFlow.time, MODE_TEXT[TimeFlow.mode]]

	var has_power := TimeFlow.can_stop or TimeFlow.can_scrub
	_energy.visible = has_power and not _hub
	_energy.value = TimeFlow.energy
	_energy.modulate = Color(1.0, 0.5, 0.5) if TimeFlow.exhausted else Color.WHITE

	var lines: PackedStringArray = []
	if TimeFlow.can_stop:
		lines.append("Hold Space: stop time")
	if TimeFlow.can_scrub:
		lines.append("Hold Q: rewind (leaves an echo)    Hold E: fast-forward")
	if not has_power:
		lines.append("No time powers yet. Find the glowing field.")
	_abilities.text = "\n".join(lines)

	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time, 0.0, 1.0)


func _label(parent: Node, font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.15))
	parent.add_child(l)
	return l
