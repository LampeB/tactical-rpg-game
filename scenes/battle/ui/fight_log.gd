extends RichTextLabel
## What happened in the fight, in words, on a strip of night. Hidden until asked for.

const _ROOM := Vector2(620, 420)
const _NOTES_START := "["  ## lines for the log file only


func _init() -> void:
	bbcode_enabled = true
	scroll_following = true
	size = _ROOM
	custom_minimum_size = _ROOM
	add_theme_font_override("normal_font", CampKit.READING)
	add_theme_font_size_override("normal_font_size", UIThemes.scaled_font_size(21))
	add_theme_color_override("default_color", DesignTokens.BONE)
	var night := StyleBoxFlat.new()
	night.bg_color = Color(DesignTokens.INK, 0.85)
	night.set_content_margin_all(18)
	add_theme_stylebox_override("normal", night)
	visible = false


func add_message(message: String, color: Color = Color.WHITE) -> void:
	if message.begins_with(_NOTES_START):
		return
	push_color(DesignTokens.BONE.lerp(color, 0.45))
	add_text(message.strip_edges() + "\n")
	pop()
