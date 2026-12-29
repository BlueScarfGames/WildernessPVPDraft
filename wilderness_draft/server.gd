extends Node
# Central lobby: fills a match with 8 humans, or with bots after 30 seconds.
const Cards = preload("res://cards.gd")
const Match = preload("res://match.gd")
var queue := {}  # peer -> class
var matches := {}  # peer -> match
var wait := 30.0
var tick := 0.0

func _ready() -> void:
	var peer := WebSocketMultiplayerPeer.new()
	var error := peer.create_server(9080, "127.0.0.1")  # only Caddy connects, so host port probes cannot reach it
	if error != OK:
		push_error("Cannot listen: %d" % error)
		get_tree().quit(1)
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_disconnected.connect(_leave)
	print("Server listening on 9080")

func _send(peer: int, state: Dictionary) -> void:
	if peer in multiplayer.get_peers():
		get_parent().to_client.rpc_id(peer, state)

func _leave(peer: int) -> void:
	queue.erase(peer)
	if is_instance_valid(matches.get(peer)):
		matches[peer].drop(peer)
	matches.erase(peer)

func receive(peer: int, msg: Array) -> void:
	if msg.size() == 2 and str(msg[0]) == "join":
		if Cards.STARTERS.has(str(msg[1])) and not is_instance_valid(matches.get(peer)):
			if queue.is_empty():
				wait = 30.0
			queue[peer] = str(msg[1])
			tick = 0.0
	elif msg.size() == 2 and str(msg[0]) == "solo":  # just this player and 7 bots, at once
		if Cards.STARTERS.has(str(msg[1])) and not is_instance_valid(matches.get(peer)):
			queue.erase(peer)
			_begin([[peer, str(msg[1])]])
	elif is_instance_valid(matches.get(peer)):
		matches[peer].receive(peer, msg)

func _begin(humans: Array) -> void:
	var game := Match.new()
	game.send = _send
	add_child(game)
	for h in humans:
		matches[h[0]] = game
	game.start(humans)

func _process(delta: float) -> void:
	if queue.is_empty():
		return
	wait -= delta
	tick -= delta
	if queue.size() >= 8 or wait <= 0.0:
		var humans := []
		for peer in queue.keys().slice(0, 8):
			humans.append([peer, queue[peer]])
			queue.erase(peer)
		_begin(humans)
		wait = 30.0
	elif tick <= 0.0:
		tick = 1.0
		for peer in queue:
			_send(peer, {"head": "Matchmaking...", "info": "%d/8 players in the lobby. Bots fill empty seats when the timer ends." % queue.size(),
				"mode": "bank", "data": {}, "row": [], "bag": [], "time": wait, "board": ""})
