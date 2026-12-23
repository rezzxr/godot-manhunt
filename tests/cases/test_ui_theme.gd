extends RefCounted

## Palette sanity. The HUD uses speaker colours to make Pitty readable at a
## glance, so a duplicate colour would hide him in the subtitle line.


static func run() -> Array:
	var checks: Array = []
	checks.append(
		_check(
			"pitty colour distinct",
			UITheme.speaker_color("PITTY") != UITheme.speaker_color("LENNY")
		)
	)
	checks.append(
		_check(
			"lenny colour distinct",
			UITheme.speaker_color("LENNY") != UITheme.speaker_color("DR. RIZOR")
		)
	)
	checks.append(
		_check("unknown speaker fallback", UITheme.speaker_color("NOBODY") == UITheme.TEXT_DIM)
	)
	var panel: PanelContainer = UITheme.make_panel()
	checks.append(_check("panel has style", panel.get_theme_stylebox("panel") != null))
	var label: Label = UITheme.make_label("test", 14, UITheme.TEXT)
	checks.append(_check("label font size applied", label.get_theme_font_size("font_size") == 14))
	panel.free()
	label.free()
	return checks


static func _check(name: String, ok: bool, message: String = "") -> Dictionary:
	return {"name": name, "ok": ok, "message": message}
