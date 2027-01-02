extends SceneTree

const ChronicleScript = preload("res://scripts/chronicle.gd")

func _initialize() -> void:
	var book := ChronicleScript.new()
	book.load_catalog()
	var failures := 0
	var selections := 0
	for job: String in book.class_origins:
		var options := book.origin_options(job)
		var basics := book.origin_basics(job)
		if options.size() != 3 or basics.size() != 6:
			failures += 1
			continue
		for index in range(options.size()):
			for package in range(book.origin_packages(job,index).size()):
				var origin := book.resolve_origin(job,{"choice":index,"package":package})
				if origin.is_empty() or origin.abilities.size() != 2: failures += 1
				selections += 1
		for first in range(basics.size()):
			for second in range(first+1,basics.size()):
				var origin := book.resolve_origin(job,{"choice":3,"package":0,
					"abilities":[basics[first].name,basics[second].name],"name":"Custom test"})
				if origin.is_empty() or origin.abilities.size() != 2:
					failures += 1
					continue
				var actor := {"class":job,"class_origin":origin,"known_abilities":origin.abilities.duplicate(),
					"prepared":origin.abilities.duplicate(),"stats":{},"legacy_talents":[]}
				book.sync_prepared(actor)
				if actor.prepared.size() != 2 or not book.ability_ready(actor,origin.abilities[0]) or not book.ability_ready(actor,origin.abilities[1]):
					failures += 1
				selections += 1
		if not book.resolve_origin(job,{"choice":3,"package":0,"abilities":[basics[0].name,basics[0].name]}).is_empty():
			failures += 1
		if not book.resolve_origin(job,{"choice":3,"package":999,"abilities":[basics[0].name,basics[1].name]}).is_empty():
			failures += 1
	print("Origin selections checked: ",selections,"; failures: ",failures)
	quit(0 if failures==0 else 1)
