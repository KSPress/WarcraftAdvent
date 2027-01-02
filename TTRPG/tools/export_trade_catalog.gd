extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Provide a private destination for the trade catalogue.")
		quit(1)
		return
	var book := Chronicle.new()
	book.load_catalog()
	var result := {}
	for id in book.items:
		var item: Dictionary = book.items[id]
		result[id] = {"name": str(item.get("name",id)), "stack": maxi(1,int(item.get("stack",1))), "bag": clampi(int(item.get("bag",0)),0,256)}
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify(result))
	file.close()
	print("Trade catalogue entries: ", result.size())
	quit()
