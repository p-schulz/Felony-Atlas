extends SceneTree
## Packs what tools/shape-heads.py wrote: -- <file>
func _init() -> void:
	var b := FileAccess.get_file_as_bytes(OS.get_cmdline_user_args()[0])
	var n := Vector3i(21, 23, 54)            # Materials.SKULL
	var i := Image.create_from_data(n.x, n.y * n.z, false, Image.FORMAT_RGBH, b)
	print("skulls.res: error %d" % ResourceSaver.save(i, "res://assets/models/skulls.res", ResourceSaver.FLAG_COMPRESS))
	quit()
