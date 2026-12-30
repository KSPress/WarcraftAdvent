extends Node
## Separate from quest VoiceOver; audio bytes come from the owner's supplied MP3s.
signal played(effect: String)
const DAMAGE := ["damage1","damage2","damage3"]
const EFFECTS := ["button","dice","damage1","damage2","damage3","alliance","horde","human","orc","stat"]
const LEVELS := {"button":-6.0,"dice":-4.0,"damage1":-3.0,"damage2":-3.0,"damage3":-3.0,"alliance":-5.0,"horde":-5.0,"human":-3.0,"orc":-3.0,"stat":-5.0}
var streams: Dictionary = {}
var players: Dictionary = {}
var enabled := true
var volume := 0.75
var remaining_damage: Array = []
var last_damage := ""
var sound_owner: Node

func _ready() -> void:
	for effect in EFFECTS:
		var source = JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_%s.json"%effect))
		if not source is Dictionary: continue
		var stream := AudioStreamMP3.load_from_buffer(Marshalls.base64_to_raw(source.get("mp3","")))
		if stream == null: continue
		streams[effect] = stream
		var player := AudioStreamPlayer.new()
		player.name = "Effect_"+effect
		player.stream = stream
		player.max_polyphony = 2 if effect=="button" else 1
		add_child(player)
		players[effect] = player
	apply_settings(enabled,volume)

func register_buttons(owner: Node) -> void:
	sound_owner = owner
	get_tree().node_added.connect(on_node_added)
	for node in owner.find_children("*","BaseButton",true,false):
		on_node_added(node)

func on_node_added(node: Node) -> void:
	if node is BaseButton and is_instance_valid(sound_owner) and sound_owner.is_ancestor_of(node):
		if not node.pressed.is_connected(button_pressed):
			node.pressed.connect(button_pressed)

func button_pressed() -> void:
	play_effect("button")

func apply_settings(active: bool, level: float) -> void:
	enabled = active
	volume = clampf(level,0.0,1.0)
	for effect in players:
		var player: AudioStreamPlayer = players[effect]
		player.volume_db = linear_to_db(maxf(volume,0.0001)) + float(LEVELS.get(effect,0.0))
		if not enabled or volume<=0.0: player.stop()

func play_effect(effect: String) -> void:
	if not enabled or volume<=0.0 or not players.has(effect): return
	# Faction and greeting variants share their respective channels, so rapid choices do not overlap.
	if effect in ["alliance","horde"]:
		for key in ["alliance","horde"]:
			if players.has(key): players[key].stop()
	elif effect in ["human","orc"]:
		for key in ["human","orc"]:
			if players.has(key): players[key].stop()
	players[effect].play()
	played.emit(effect)

func play_damage() -> void:
	if not enabled or volume<=0.0: return
	if remaining_damage.is_empty():
		remaining_damage = DAMAGE.duplicate()
		remaining_damage.shuffle()
		if remaining_damage.front()==last_damage:
			remaining_damage.push_back(remaining_damage.pop_front())
	last_damage = remaining_damage.pop_front()
	play_effect(last_damage)

func gameplay_effect(kind: String) -> void:
	if kind=="damage": play_damage()
	elif kind=="stat": play_effect("stat")
