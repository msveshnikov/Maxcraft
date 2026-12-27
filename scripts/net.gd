extends Node
## Autoload "Net": a room of one to three people on the relay (server/relay.js).
##
## The host counts the match and tells the others which orders were carried out in every tick. They repeat the same
## steps with the same rules, so little goes over the net and everything moves smoothly. Different processors round
## differently, so twice in five seconds the host also sends a few sums; whoever has parted asks for the whole state.
## When the host leaves, the relay picks another one: it already has the match and goes on from the same tick.

signal changed                                       # the room or the people in it
signal failed(why: String)                           # could not get in, or thrown out
signal begun(cfg: Dictionary, snap: Dictionary)      # a match starts (snap is empty) or goes on

const SERVER := "wss://maxims.top/maxcraft-ws"
const SIDES := ["corp", "ally", "col"]
const LEVELS := ["easy", "normal", "hard"]

var room := ""
var uid := ""
var my_name := ""
var my_id := 0
var host_id := 0
var epoch := 0
var online := false
var people := {}                                     # id -> {uid, name}, without me
var map := "canyons"
var my_maps: Array = App.MAPS                        # a guest tells the host which maps its version has
var lobby := {}                                      # side -> {"kind": human | bot | none, ...}
var playing := false
var cfg := {}                                        # {seed, slots: [{faction, bot, uid, name}]}
var battle: Battle
var server := SERVER
var stat := {"in": 0, "out": 0, "full": 0, "asked": 0}

var _ws: WebSocketPeer
var _fresh := false                                  # makes a new room
var _again := false                                  # comes back to its room
var _retry := 0.0
var _lost := 0.0
var _beat := 0.0
var _queue: Array = []
var _bots: Array = []                                # what the bots of the host had in mind
var _asked := 0.0
var _tries := 0
var _joined_hello := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	server = App.args.get("server", SERVER)
	my_name = App.args.get("name", App.player_name)
	uid = App.args.get("uid", App.uid)

func is_host() -> bool:
	return room == "" or host_id == my_id and my_id != 0

func in_match() -> bool:
	return playing and is_instance_valid(battle)

# ---------------------------------------------------------------- the room

func create() -> void:
	_tries = 0
	_new_room()

func _new_room() -> void:
	_fresh = true
	_again = false
	lobby = {}
	for s in SIDES:
		lobby[s] = {"kind": "bot", "level": App.last.get("level", "easy")}
	lobby[App.last.faction] = {"kind": "human", "uid": uid, "name": my_name}
	_open("%04d" % randi_range(1000, 9999))

func join(code: String) -> void:
	_fresh = false
	_again = false
	lobby = {}
	_open(code)

func leave() -> void:
	room = ""
	online = false
	playing = false
	people = {}
	lobby = {}
	_queue = []
	_bots = []
	battle = null
	if _ws != null:
		_ws.close()
		_ws = null

func _open(code: String) -> void:
	room = code
	online = false
	people = {}
	my_id = 0
	_joined_hello = false
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 20
	_ws.outbound_buffer_size = 1 << 20
	var url := server + ("/" if server.count("/") == 2 else "") + "?room=%s&uid=%s&name=%s&os=%s&v=%s%s%s" % [code, uid.uri_encode(), my_name.uri_encode(), OS.get_name().uri_encode(),
		str(ProjectSettings.get_setting("application/config/version")).uri_encode(), "&new=1" if _fresh else "", "&re=1" if _again else ""]
	if _ws.connect_to_url(url) != OK:
		_ws = null
		if not _again:
			room = ""
			failed.emit("net_err_off")

func _process(dt: float) -> void:
	if room == "":
		return
	if _ws == null:
		_waiting(dt)
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			_beat -= dt
			if _beat <= 0.0:
				_beat = 1.0
				_ws.send_text("{}")
			while _ws != null and _ws.get_available_packet_count() > 0:
				var p := _ws.get_packet()
				stat.in += p.size()
				if _ws.was_string_packet():
					_relay(JSON.parse_string(p.get_string_from_utf8()))
				elif p.size() > 4:
					_message(p.decode_s32(0), bytes_to_var(p.slice(4)))
		WebSocketPeer.STATE_CLOSED:
			var was := online
			_ws = null
			online = false
			if was or _again:
				_again = true
				_fresh = false
				_retry = 0.5
				if was:
					_lost = 0.0
					changed.emit()
			else:
				room = ""
				failed.emit("net_err_off")
		_:
			_waiting(dt)

func _waiting(dt: float) -> void:
	if not _again:
		return
	_lost += dt
	if _lost > 40.0:                                         # goes on alone, bots take the places of the others
		if in_match():
			_alone()
		else:
			leave()
			failed.emit("net_err_lost")
		return
	if _ws == null:
		_retry -= dt
		if _retry <= 0.0:
			_retry = 2.0
			_open(room)

func _relay(m: Variant) -> void:
	if not m is Dictionary:
		return
	match m.get("t", ""):
		"welcome":
			my_id = int(m.id)
			host_id = int(m.host)
			epoch = int(m.epoch)
			online = true
			_lost = 0.0
			for x: Dictionary in m.peers:
				people[int(x.id)] = {"uid": x.uid, "name": x.name}
			if is_host():
				if in_match(): _take_over()
			else:
				_queue = []
				_hello()
			changed.emit()
		"join":
			people[int(m.id)] = {"uid": m.uid, "name": m.name}
			changed.emit()
		"leave":
			people.erase(int(m.id))
			if is_host():
				_seat_free(m.uid)
			changed.emit()
		"host":
			var was := is_host()
			host_id = int(m.id)
			epoch = int(m.epoch)
			if is_host():
				if in_match(): _take_over()
				else: _check_lobby()
			else:
				if was and in_match(): battle.sim.logging = false
				_queue = []
				_hello()
			changed.emit()
		"no":
			var why: String = m.get("why", "")
			if why == "taken" and _tries < 6:
				_tries += 1
				_ws.close()
				_new_room.call_deferred()
				return
			_ws = null
			var back := _again
			if back and why == "none":
				return
			room = ""
			online = false
			failed.emit({"none": "net_err_none", "full": "net_err_full", "version": "net_err_version"}.get(why, "net_err_off"))

func _hello() -> void:
	_joined_hello = true
	_send(host_id, ["hello", epoch, uid, my_name, in_match(), my_maps])

func _send(to: int, m: Array) -> void:
	if _ws == null or not online:
		return
	var b := PackedByteArray([0, 0, 0, 0])
	b.encode_s32(0, to)
	b.append_array(var_to_bytes(m))
	stat.out += b.size()
	_ws.send(b)

# ---------------------------------------------------------------- the lobby, kept by the host

func side_of(who: String) -> String:
	for s: String in lobby:
		if lobby[s].kind == "human" and lobby[s].uid == who:
			return s
	return ""

## A tap on a side: a free one becomes mine; the host changes what plays there.
func tap_side(s: String) -> void:
	if not is_host():
		_send(host_id, ["take", epoch, s])
	else:
		_take(uid, my_name, s)

func turn_bot(s: String) -> void:
	if not is_host() or lobby[s].kind == "human":
		return
	lobby[s] = next_bot(lobby[s])
	_lobby()

func turn_map() -> void:
	if is_host():
		var all := maps()
		map = all[(all.find(map) + 1) % all.size()]
		_lobby()

## The maps that everybody in the room has. Versions before 0.6.2 say nothing and have the first three.
func maps() -> Array:
	return App.MAPS.filter(func(x: String) -> bool: return my_maps.has(x) and people.values().all(func(p: Dictionary) -> bool: return p.get("maps", App.MAPS).has(x)))

func next_bot(x: Dictionary) -> Dictionary:
	var i := LEVELS.find(x.get("level", "")) if x.kind == "bot" else -1
	return {"kind": "bot", "level": LEVELS[i + 1]} if i < 2 else {"kind": "none"}

func _take(who: String, name_: String, s: String) -> void:
	if not lobby.has(s) or lobby[s].kind == "human":
		return
	var old := side_of(who)
	if old != "":
		lobby[old] = lobby[s]                                    # what played there takes the old place
	lobby[s] = {"kind": "human", "uid": who, "name": name_}
	_lobby()

func _lobby() -> void:
	if is_host() and not maps().has(map):
		map = "canyons"
	_send(0, ["lobby", epoch, lobby, map])
	changed.emit()

func _check_lobby() -> void:
	for s: String in lobby:
		if lobby[s].kind == "human" and lobby[s].uid != uid and not people.values().any(func(p: Dictionary) -> bool: return p.uid == lobby[s].uid):
			lobby[s] = {"kind": "bot", "level": "normal"}
	_lobby()

func can_start() -> bool:
	return is_host() and online and lobby.values().filter(func(x: Dictionary) -> bool: return x.kind != "none").size() > 1

func start() -> void:
	if not can_start():
		return
	var slots := []
	for s in SIDES:
		var x: Dictionary = lobby[s]
		slots.append({"faction": "" if x.kind == "none" else s, "bot": x.get("level", "") if x.kind == "bot" else "", "uid": x.get("uid", ""), "name": x.get("name", "")})
	slots.shuffle()
	cfg = {"seed": randi() % 1000000, "slots": slots, "map": map}
	_send(0, ["start", epoch, cfg])
	_begin({})

func _begin(snap: Dictionary) -> void:
	playing = true
	_queue = []
	_bots = []
	begun.emit(cfg, snap)

## The match is over: everybody goes back to the room.
func to_lobby() -> void:
	playing = false
	battle = null
	_queue = []
	if is_host():
		_check_lobby()
	else:
		_hello()

func my_slot() -> int:
	for i in cfg.slots.size():
		if cfg.slots[i].uid == uid:
			return i
	return 0

# ---------------------------------------------------------------- messages of the players

func _message(from: int, m: Variant) -> void:
	if not m is Array or m.size() < 2 or not m[0] is String:
		return
	if m[1] != epoch:                                          # from the time of another host
		return
	if from == host_id:
		_from_host(m)
	elif is_host():
		_from_player(from, m)

func _from_host(m: Array) -> void:
	match m[0]:
		"lobby":
			lobby = m[2]
			map = m[3]
			if not in_match(): playing = false
			changed.emit()
		"start":
			cfg = m[2]
			if in_match(): battle = null
			_begin({})
		"t", "s":
			if playing: _queue.append(m)
		"full":
			stat.full += 1
			cfg = m[2]
			var d: Variant = bytes_to_var((m[3] as PackedByteArray).decompress_dynamic(20000000, FileAccess.COMPRESSION_DEFLATE))
			if not d is Dictionary:
				return
			if in_match():
				_queue.append(["full", epoch, d])
			else:
				_begin(d)
		"err":
			if in_match(): battle.refused(m[2])
		"pause":
			if in_match(): battle.net_pause(m[2], m[3])

func _from_player(from: int, m: Array) -> void:
	var who: Dictionary = people.get(from, {})
	if who.is_empty():
		return
	match m[0]:
		"hello":
			who.maps = m[5] if m.size() > 5 and m[5] is Array else App.MAPS.slice(0, 3)
			if in_match() and not who.maps.has(cfg.get("map", "canyons")):
				return                                             # an old version cannot open this map, it waits in the room
			if in_match():
				_seat_back(who.uid)
				_give_all(from, true)
				if battle.paused: _send(from, ["pause", epoch, true, ""])
			else:
				if side_of(who.uid) == "":
					for kind in ["bot", "none"]:
						for s in SIDES:
							if side_of(who.uid) == "" and lobby.has(s) and lobby[s].kind == kind:
								_take(who.uid, who.name, s)
				_lobby()
		"take":
			if not playing: _take(who.uid, who.name, str(m[2]))
		"cmd":
			var i := _slot_of(who.uid)
			if in_match() and i >= 0 and m[2] is Dictionary and m[2].get("c") is String and m[2].c != "seat":
				var err := battle.sim.command(i, m[2])
				if err != "":
					_send(from, ["err", epoch, err])
		"need":
			if in_match(): _give_all(from, false)
		"pause":
			if in_match():
				battle.net_pause(m[2], who.name)
				_send(0, ["pause", epoch, m[2], who.name])

func _slot_of(who: String) -> int:
	for i in cfg.get("slots", []).size():
		if cfg.slots[i].uid == who and who != "":
			return i
	return -1

func _give_all(to: int, with_known: bool) -> void:
	var d := battle.sim.snapshot()
	if not with_known:
		d.erase("known")
	_send(to, ["full", epoch, cfg, var_to_bytes(d).compress(FileAccess.COMPRESSION_DEFLATE)])

# ---------------------------------------------------------------- the match

func command(c: Dictionary) -> void:
	_send(host_id, ["cmd", epoch, c])

func pause(on: bool) -> void:
	_send(0 if is_host() else host_id, ["pause", epoch, on] + ([my_name] if is_host() else []))

## The host has made a tick.
func told(sim: Sim) -> void:
	_send(0, ["t", epoch, sim.tick, sim.log.slice(0, sim.split), sim.log.slice(sim.split)])
	sim.log.clear()
	if sim.tick % 20 == 0:
		_send(0, ["s", epoch, sim.tick, sim.sums(), sim.bots.map(func(b: Bot) -> Dictionary: return b.save())])

func backlog() -> int:
	return _queue.size()

## One tick of the host repeated. False: nothing has come yet.
func follow(sim: Sim) -> bool:
	while not _queue.is_empty():
		var m: Array = _queue.pop_front()
		match m[0]:
			"t":
				if m[2] <= sim.tick:
					continue
				if m[2] > sim.tick + 1:
					_ask()
					continue
				sim.step(m[3], m[4])
				return true
			"s":
				_bots = m[4]
				if m[2] == sim.tick and Sim.parted(sim.sums(), m[3]):
					_ask()
			"full":
				_asked = 0.0
				sim.sync(m[2])
				_bots = m[2].bots
	return false

func _ask() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _asked > 1.5:
		_asked = now
		stat.asked += 1
		_send(host_id, ["need", epoch])

## I am the host now: finish what has come, wake the bots, give the seats of the missing people to bots, tell everybody.
func _take_over() -> void:
	var sim := battle.sim
	while follow(sim):
		battle._after_tick()
	_queue = []
	if sim.bots.is_empty():
		for d: Dictionary in _bots:
			if sim.players[d.pid].bot != "":
				sim.bots.append(Bot.new().restore(sim, d))
	sim.logging = true
	sim.log.clear()
	for i in cfg.slots.size():
		var s: Dictionary = cfg.slots[i]
		if s.uid != "" and s.uid != uid:
			if people.values().any(func(p: Dictionary) -> bool: return p.uid == s.uid): _seat_back(s.uid)
			else: _seat_free(s.uid)
		elif s.uid == uid:
			_seat_back(uid)
	for id: int in people:
		_give_all(id, false)

func _seat_free(who: String) -> void:
	if not in_match():
		var s := side_of(who)
		if s != "":
			lobby[s] = {"kind": "bot", "level": "normal"}
			_lobby()
		return
	var i := _slot_of(who)
	var sim := battle.sim
	if i < 0 or sim.players[i].bot != "" or not sim.players[i].alive:
		return
	sim.command(i, {"c": "seat", "bot": "normal"})
	var b := Bot.new().setup(sim, i)
	b.st.wave_at = maxf(b.st.wave_at, sim.time)
	b.st.next = sim.time + 1.0
	sim.bots.append(b)

func _seat_back(who: String) -> void:
	var i := _slot_of(who)
	var sim := battle.sim
	if i < 0 or sim.players[i].bot == "":
		return
	sim.bots = sim.bots.filter(func(b: Bot) -> bool: return b.pid != i)
	sim.command(i, {"c": "seat", "bot": ""})

func _alone() -> void:
	people = {}
	_take_over()
	battle.sim.logging = false
	battle.net = false
	battle.hud.say("net_alone", true)
	leave()
