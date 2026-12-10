extends SceneTree

var failed := false

func _initialize() -> void:
	run.call_deferred()

func expect(value: bool, message: String) -> void:
	if not value:
		failed = true
		push_error(message)

func run() -> void:
	var hub = preload("res://hub.tscn").instantiate()
	root.add_child(hub)
	var host := OS.get_environment("WA_TEST_HOST")
	var account := "client_" + str(Time.get_ticks_usec())
	const PASSWORD := "local-fixture-123!"
	(await hub.book.create_hero("Offline Bruni", "Alliance", hub.book.origins.Alliance[0], hub.book.origins.classes[0],
		{"Strength": 3, "Intellect": 0, "Spirit": 0, "Agility": 1}, "9"))
	hub.go("Online")
	await hub.online.login(host, account, PASSWORD, true)
	expect(not hub.online.token.is_empty() and hub.book.party.is_empty(), "The online account must start with its own empty chronicle.")
	for i in range(40):
		if not hub.online.busy:
			break
		await create_timer(0.05).timeout
	hub.online.import_local()
	for i in range(100):
		if hub.book.cloud_revision == 1 and not hub.online.busy:
			break
		await create_timer(0.05).timeout
	expect(hub.book.cloud_revision == 1 and hub.book.hero().get("name") == "Offline Bruni",
		"The Godot client must upload the existing character and commit its revision.")
	await hub.online.change_party("party", HTTPClient.METHOD_POST, {"name": "Smoke Table"})
	expect(hub.online.party.get("members", []).size() == 1 and not str(hub.online.party.get("invite", "")).is_empty(),
		"The authenticated client must create a party and receive its invite.")
	await hub.online.leave_account()
	expect(hub.book.save_path == Chronicle.SAVE and hub.book.hero().get("name") == "Offline Bruni",
		"Signing out must restore the separate local device chronicle.")
	await hub.online.login(host, account, PASSWORD, false)
	expect(hub.book.cloud_revision == 1 and hub.book.hero().get("name") == "Offline Bruni",
		"The signed-in client must be able to reopen the saved character.")
	for i in range(40):
		if not hub.online.busy:
			break
		await create_timer(0.05).timeout
	if not failed:
		print("Verified Godot account creation, device import, cloud reload, invite creation, and offline profile restoration.")
	quit(1 if failed else 0)
