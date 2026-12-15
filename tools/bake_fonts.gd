extends SceneTree
# Bake font data once, independently of the editor's parallel import queue.
func _initialize():
	for base in ["FieldBold","FieldBook","Anton-Regular"]:
		var font=FontFile.new()
		var source="res://../checks/font_source/"+base+".ttf"
		if base=="Anton-Regular":source="res://../tools/Anton-Regular.ttf"
		font.data=FileAccess.get_file_as_bytes(source)
		if font.data.is_empty() or not font.has_char("A".unicode_at(0)):
			push_error(source)
			quit(1)
			return
		font.disable_embedded_bitmaps=true
		font.hinting=TextServer.HINTING_LIGHT
		var dest="res://fonts/"+base+".res"
		var err=ResourceSaver.save(font,dest,ResourceSaver.FLAG_COMPRESS)
		if err!=OK:
			push_error(error_string(err))
			quit(1)
			return
		print("Baked ",dest," bytes ",font.data.size())
	quit()
