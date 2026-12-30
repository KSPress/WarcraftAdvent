extends Node

signal changed(profile_changed: bool)

const SETTINGS := "user://online.cfg"
const CLOUD_FOLDER := "user://online-chronicles"
const MAX_BODY := 8 * 1024 * 1024
const POLL_SECONDS := 8.0

var book: Chronicle
var endpoint := "http://127.0.0.1:8790"
var username := ""
var cached_name := ""
var cached_path := ""
var token := ""
var party: Dictionary = {}
var busy := false
var refresh_when_idle := false
var status := ""
var conflict := false
var trade_conflict := false
var next_sync := 0
var allow_import := false
var online_now := false

func _ready() -> void:
	if OS.has_feature("web"):
		endpoint = str(JavaScriptBridge.eval("window.location.origin"))
	var configured := ConfigFile.new()
	if configured.load(SETTINGS) == OK:
		endpoint = configured.get_value("server", "endpoint", endpoint)
		cached_name = configured.get_value("server", "username", "")
		var profile := str(configured.get_value("server", "profile", ""))
		if valid_key(profile, 64):
			cached_path = CLOUD_FOLDER.path_join(profile + ".cfg")
	var heartbeat := Timer.new()
	heartbeat.wait_time = POLL_SECONDS
	heartbeat.timeout.connect(pulse)
	add_child(heartbeat)
	heartbeat.start()

static func valid_key(value: String, length: int) -> bool:
	return value.length() == length and value.is_valid_hex_number(false)

static func normal_endpoint(address: String) -> String:
	var clean := address.strip_edges().trim_suffix("/")
	var allowed := RegEx.new()
	allowed.compile("^https://[A-Za-z0-9.-]+(:[0-9]{1,5})?$|^http://(localhost|127\\.0\\.0\\.1)(:[0-9]{1,5})?$")
	return clean if allowed.search(clean) != null else ""

func persist_settings() -> void:
	var settings := ConfigFile.new()
	settings.set_value("server", "endpoint", endpoint)
	settings.set_value("server", "username", cached_name)
	settings.set_value("server", "profile", cached_path.get_file().get_basename())
	settings.save(SETTINGS)

func request(method: HTTPClient.Method, path: String, data: Dictionary = {}) -> Dictionary:
	var transport := HTTPRequest.new()
	transport.timeout = 16
	transport.max_redirects = 0
	transport.body_size_limit = MAX_BODY
	add_child(transport)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if not token.is_empty():
		headers.append("Authorization: Bearer " + token)
	var payload := "" if data.is_empty() else JSON.stringify(data)
	var sent := transport.request(endpoint + "/api/" + path, headers, method, payload)
	if sent != OK:
		transport.queue_free()
		return {"code": 0}
	var result: Array = await transport.request_completed
	transport.queue_free()
	if int(result[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"code": 0}
	var response = JSON.parse_string(result[3].get_string_from_utf8())
	if response is Dictionary:
		response.code = int(result[1])
		return response
	return {"code": int(result[1])}

func message(response: Dictionary) -> String:
	if int(response.code) == 0:
		return "The host is unavailable. Changes on this device remain saved."
	return str(response.get("error", "The host could not complete this request."))

func login(address: String, name: String, password: String, register: bool) -> void:
	if busy or not token.is_empty():
		return
	var host := normal_endpoint(address)
	if host.is_empty():
		status = "Enter the host’s HTTPS address, or localhost on this desktop."
		changed.emit(false)
		return
	busy = true
	endpoint = host
	var auth := await request(HTTPClient.METHOD_POST, "auth/register" if register else "auth/login",
		{"username": name, "password": password})
	var server := str(auth.get("server", ""))
	var account := str(auth.get("account", ""))
	var session := str(auth.get("token", ""))
	if int(auth.code) != 200 or not valid_key(server, 32) or not valid_key(account, 32) or not valid_key(session, 64):
		complete(message(auth))
		return
	token = session
	var remote := await request(HTTPClient.METHOD_GET, "chronicle")
	if int(remote.code) != 200:
		token = ""
		complete(message(remote))
		return
	var error := DirAccess.make_dir_recursive_absolute(CLOUD_FOLDER)
	if error != OK and error != ERR_ALREADY_EXISTS:
		await request(HTTPClient.METHOD_POST, "auth/logout")
		token = ""
		complete("This device could not create its account save folder.")
		return
	username = str(auth.get("username", name))
	cached_name = username
	cached_path = CLOUD_FOLDER.path_join(server + account + ".cfg")
	persist_settings()
	var cache := Chronicle.read_profile(cached_path)
	var revision := int(remote.get("revision", 0))
	var incoming: Dictionary = remote.get("snapshot") if remote.get("snapshot") is Dictionary else {}
	conflict = not cache.is_empty() and cache.dirty and cache.revision != revision
	trade_conflict = conflict and int(cache.snapshot.get("trade_version",0)) != int(incoming.get("trade_version",0))
	if not cache.is_empty() and cache.dirty:
		book.open_profile(cached_path, cache.snapshot, cache.revision, true)
	else:
		book.open_profile(cached_path, incoming, revision)
		book.save(false)
	var local := Chronicle.read_profile(Chronicle.SAVE)
	allow_import = revision == 0 and book.party.is_empty() and not local.get("snapshot", {}).get("party", []).is_empty()
	online_now = true
	complete("A newer version is on the host. Choose which copy to keep." if conflict else "Signed in as " + username + ".", true)
	pulse.call_deferred()

func complete(notice: String, profile_changed: bool = false) -> void:
	busy = false
	status = notice
	changed.emit(profile_changed)

func open_cached() -> void:
	if busy or not token.is_empty():
		return
	var cache := Chronicle.read_profile(cached_path)
	if cache.is_empty():
		complete("This device has no saved account chronicle.")
		return
	book.open_profile(cached_path, cache.snapshot, cache.revision, cache.dirty)
	username = cached_name
	complete("Playing from the cached account. Sign in to sync.", true)

func leave_account() -> void:
	if busy:
		return
	busy = true
	if not token.is_empty():
		await request(HTTPClient.METHOD_POST, "auth/logout")
	token = ""
	username = ""
	party = {}
	conflict = false
	trade_conflict = false
	allow_import = false
	online_now = false
	var local := Chronicle.read_profile(Chronicle.SAVE)
	book.open_profile(Chronicle.SAVE, local.get("snapshot", {}))
	complete("Using this device’s offline chronicle.", true)

func import_local() -> void:
	if token.is_empty() or busy or not allow_import or not book.party.is_empty() or book.cloud_revision != 0:
		return
	var local := Chronicle.read_profile(Chronicle.SAVE)
	if local.is_empty():
		return
	book.open_profile(cached_path, local.snapshot, 0, true)
	book.trade_version = 0
	book.save(false)
	allow_import = false
	changed.emit(true)
	pulse.call_deferred()

func sync(forced: bool = false) -> void:
	var saved := JSON.stringify(book.snapshot())
	if saved.to_utf8_buffer().size() >= MAX_BODY - 1024:
		status = "This chronicle exceeds the online save limit. Its local copy is safe."
		return
	var reply := await request(HTTPClient.METHOD_PUT, "chronicle",
		{"revision": book.cloud_revision, "snapshot": book.snapshot()})
	match int(reply.code):
		200:
			book.cloud_revision = int(reply.revision)
			book.cloud_dirty = saved != JSON.stringify(book.snapshot())
			book.save(false)
			if forced:
				status = "Cloud save updated."
			elif not book.cloud_dirty:
				status = "Cloud save up to date."
		409:
			conflict = true
			trade_conflict = "completed trade" in str(reply.get("error",""))
			status = "A trade updated the cloud save. Preserve your offline edits and load the cloud copy." if trade_conflict else "A newer version is on the host. Choose which copy to keep."
		_:
			status = message(reply)

func resolve_conflict(keep_device: bool) -> void:
	if not conflict or busy or token.is_empty():
		return
	busy = true
	var remote := await request(HTTPClient.METHOD_GET, "chronicle")
	if int(remote.code) != 200:
		complete(message(remote))
		return
	var incoming_version := int(remote.get("snapshot",{}).get("trade_version",0)) if remote.get("snapshot") is Dictionary else 0
	if keep_device and incoming_version != book.trade_version:
		trade_conflict = true
		complete("A completed trade changed the cloud save. Load the cloud copy; the device copy is archived.")
		return
	if keep_device:
		book.cloud_revision = int(remote.revision)
		conflict = false
		await sync(true)
		complete(status)
	else:
		var backup := ConfigFile.new()
		backup.set_value("party", "state", book.snapshot())
		var filename := cached_path.get_basename() + "-backup-%d.cfg" % Time.get_ticks_msec()
		if backup.save(filename) != OK:
			complete("Could not preserve the device copy. The cloud copy was not applied.")
			return
		book.open_profile(cached_path, remote.snapshot if remote.snapshot is Dictionary else {}, int(remote.revision))
		book.save(false)
		conflict = false
		trade_conflict = false
		complete("Cloud copy loaded. The device copy was archived.", true)

func pulse() -> void:
	if token.is_empty() or busy:
		return
	busy = true
	var previous_status := status
	if book.cloud_dirty and not conflict:
		await sync()
	var profile_changed := false
	if not conflict and not book.cloud_dirty:
		var check := await request(HTTPClient.METHOD_GET, "chronicle/status")
		if int(check.code)==200 and int(check.get("revision",0))>book.cloud_revision and not book.cloud_dirty:
			var cloud := await request(HTTPClient.METHOD_GET, "chronicle")
			if int(cloud.code)==200 and not book.cloud_dirty and cloud.get("snapshot") is Dictionary:
				book.open_profile(cached_path,cloud.snapshot,int(cloud.revision))
				book.save(false)
				status = "Cloud chronicle updated."
				profile_changed = true
	var update := await request(HTTPClient.METHOD_GET, "party")
	busy = false
	var redraw := refresh_when_idle
	refresh_when_idle = false
	if int(update.code) == 200:
		var incoming: Dictionary = update.get("party") if update.get("party") is Dictionary else {}
		var was_online := online_now
		online_now = true
		if party != incoming or not was_online or profile_changed:
			party = incoming
			changed.emit(profile_changed)
		elif redraw or status != previous_status:
			changed.emit(false)
	elif int(update.code) == 401:
		token = ""
		party = {}
		online_now = false
		complete("Session expired. Your account changes remain available on this device.")
	elif online_now or redraw:
		online_now = false
		complete(message(update))

func change_party(path: String, method: HTTPClient.Method, data: Dictionary = {}) -> void:
	if token.is_empty() or busy:
		return
	busy = true
	var reply := await request(method, path, data)
	if int(reply.code) == 200:
		party = reply.get("party") if reply.get("party") is Dictionary else {}
		complete("Party updated.")
	else:
		complete(message(reply))

func trade_targets() -> Array:
	var targets: Array = []
	for member: Dictionary in party.get("members", []):
		if member.username == username:
			continue
		if not member.has("characters"):
			# Older hosts advertise only the active character.
			if not str(member.get("trade_hero","")).is_empty():
				targets.append(member)
			continue
		for character: Dictionary in member.characters:
			targets.append({"username":member.username, "online":member.online,
				"trade_hero":character.identity, "character":character})
	return targets

func offer_trade(recipient: Dictionary, actor_id: String, item_id: String, qty: int, price: int) -> void:
	if token.is_empty() or busy or conflict or not online_now:
		return
	busy = true
	if book.cloud_dirty: await sync()
	if conflict or book.cloud_dirty or book.hero().get("identity","")!=actor_id:
		complete("Sync the selected character before offering a trade.")
		return
	var result := await request(HTTPClient.METHOD_POST,"trade",{"recipient":recipient.username,"fromHero":actor_id,"toHero":recipient.trade_hero,"item":item_id,"qty":qty,"price":price,"revision":book.cloud_revision})
	if int(result.code)==200:
		party = result.get("party",{})
		complete("Trade offer sent. The recipient must accept it.")
	else:
		complete(message(result))

func respond_trade(id: String, decision: String) -> void:
	if token.is_empty() or busy or conflict or not online_now:
		return
	busy = true
	if book.cloud_dirty: await sync()
	if conflict or book.cloud_dirty:
		complete("Sync your character before responding to a trade.")
		return
	var result := await request(HTTPClient.METHOD_POST,"trade/respond",{"id":id,"decision":decision,"revision":book.cloud_revision})
	if int(result.code)!=200:
		complete(message(result))
		return
	party = result.get("party",{})
	var newer := int(result.get("revision",0))>book.cloud_revision and result.get("snapshot") is Dictionary
	if newer and book.cloud_dirty:
		conflict = true
		trade_conflict = true
		complete("The trade completed. Archive device changes and load the updated cloud copy.")
		return
	if newer:
		book.open_profile(cached_path,result.snapshot,int(result.revision))
		book.save(false)
	complete("Trade %s." % ("accepted" if decision=="accept" else "declined" if decision=="decline" else "cancelled"),newer)
