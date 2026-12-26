extends SceneTree
const Maps=preload("res://map_format.gd")
func _initialize():
	var cfg=ConfigFile.new()
	cfg.load("user://campaign.cfg")
	for key in cfg.get_section_keys("maps"):
		var source=cfg.get_value("maps",key)
		var first=Maps.decode(source)
		if first.has("error"):
			print("AUDIT ",key," source ",first.error)
			continue
		var check1=Maps.check(first.items,first.floating)
		var wire=Maps.encode(first.items,first.extent,first.theme,first.floating,first.bg)
		var second=Maps.decode(wire)
		print("AUDIT ",key," bytes ",wire.to_utf8_buffer().size()," first check ",check1," second decode ",second.get("error","OK")," second check ",Maps.check(second.items,second.floating) if not second.has("error") else "-")
	quit()
