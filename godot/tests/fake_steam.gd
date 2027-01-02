class_name FakeSteam
extends RefCounted
## Stands in for Steam during the tests: lobbies and messages between two games on this computer (local
## ports), as late and as unreliable as one likes. Never part of an exported game; there is no other way
## to play together than Steam.

signal lobby_created(connect: int, id: int)
signal lobby_joined(id: int, rights: int, locked: bool, response: int)
signal lobby_chat_update(id: int, who: int, by: int, how: int)
signal join_requested(id: int, friend: int)
signal network_messages_session_request(who: int)
signal network_messages_session_failed(why: int, who: int, state: int, text: String)

const PORT := 18200
var id := 0                        # 1, 2, …: also the port
var late := 0.0                    # s, one way
var lossy := 0.0                   # share of the messages that may get lost and do
var running := true
var sent := 0                      # bytes
var game := "felony-atlas"
var _lobby := 0
var _in: Array[int] = []
var _data := {}
var _udp := PacketPeerUDP.new()
var _box: Array[Dictionary] = []
var _due: Array[Dictionary] = []
var _next := {}                    # sender -> number of the next reliable message
var _count := {}
var _early := {}

func _init(n: int) -> void:
	id = n
	if n: _udp.bind(PORT + n, "127.0.0.1", 1 << 20)
func isSteamRunning() -> bool: return running
func steamInitEx(_app: int, _own: bool) -> Dictionary: return { "status": 0, "verbal": "" }
func initRelayNetworkAccess() -> void: pass
func initFilterText() -> bool: return true
func filterText(_c: int, _who: int, t: String) -> String: return t.replace("damn", "****")
func getSteamID() -> int: return id
func getAppID() -> int: return 480
func getPersonaName() -> String: return "Player %d" % id
func getFriendPersonaName(who: int) -> String: return "Player %d" % who
func getFriendCount(_f: int) -> int: return 1
func getFriendByIndex(_i: int, _f: int) -> int: return 1
func getFriendGamePlayed(_who: int) -> Dictionary: return { "id": 480, "lobby": 77 }
func createLobby(_kind: int, _most: int) -> void: _lobby = 77; _in = [id]; (func() -> void: lobby_created.emit(1, 77); lobby_joined.emit(77, 0, false, 1)).call_deferred()
func setLobbyData(_l: int, k: String, v: String) -> void: _data[k] = v
func getLobbyData(_l: int, k: String) -> String: return game if k == "game" else ""
func getLobbyOwner(_l: int) -> int: return 1
func getNumLobbyMembers(_l: int) -> int: return _in.size()
func getLobbyMemberByIndex(_l: int, i: int) -> int: return _in[i]
func setLobbyJoinable(_l: int, _y: bool) -> void: pass
func joinLobby(l: int) -> void: _lobby = l; _in = [1, id]; _raw(1, 1, 0, []); (func() -> void: lobby_joined.emit(l, 0, false, 1)).call_deferred()
func leaveLobby(_l: int) -> void:
	for w in _in: if w != id: _raw(w, 2, 0, [])
	_lobby = 0; _in = []
func getSessionConnectionInfo(_w: int, _c: bool, _s: bool) -> Dictionary: return { "state": 3, "ping": 12, "local_quality": 1.0, "remote_quality": 0.98, "pending_reliable": 0, "pending_unreliable": 0 }
func acceptSessionWithUser(_w: int) -> void: pass
func closeSessionWithUser(_w: int) -> void: pass
func activateGameOverlayInviteDialog(_l: int) -> void: pass
func sendMessageToUser(who: int, bytes: PackedByteArray, flags: int, _ch: int) -> int:
	sent += bytes.size()
	if flags & 8: _count[who] = _count.get(who, 0) + 1; _raw(who, 3, _count[who], bytes)
	elif randf() >= lossy: _raw(who, 4, 0, bytes)
	return 1
## Is there a lobby to enter? Asks until someone has opened one.
var found := false
func look() -> bool: _raw(1, 5, 0, []); run_callbacks(); return found
## The news that someone came in is slower than what they say: nothing promises the order.
func _raw(who: int, kind: int, n: int, bytes: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.put_u8(id); b.put_u8(kind); b.put_u32(n); b.put_data(bytes)
	_due.append({ "at": Time.get_ticks_msec() + late * 1000.0 * randf_range(0.7, 1.3) + (400.0 if kind == 1 and late else 0.0), "to": who, "b": b.data_array })
func run_callbacks() -> void:
	var now := Time.get_ticks_msec()
	for d in _due: if d.at <= now: _udp.set_dest_address("127.0.0.1", PORT + d.to); _udp.put_packet(d.b)
	_due = _due.filter(func(d: Dictionary) -> bool: return d.at > now)
	while _udp.get_available_packet_count() > 0:
		var b := _udp.get_packet()
		var who := b[0]
		match b[1]:
			1: if who not in _in: _in.append(who); lobby_chat_update.emit(_lobby, who, who, 1)
			2: _in.erase(who); lobby_chat_update.emit(_lobby, who, who, 2)
			5: if _lobby: _raw(who, 6, 0, [])
			6: found = true
			4: _box.append({ "identity": who, "payload": b.slice(6) })
			3:
				if not _early.has(who): _early[who] = {}
				_early[who][b.decode_u32(2)] = b.slice(6)
				while _early[who].has(_next.get(who, 0) + 1):
					_next[who] = _next.get(who, 0) + 1
					_box.append({ "identity": who, "payload": _early[who][_next[who]] }); _early[who].erase(_next[who])
func receiveMessagesOnChannel(_ch: int, _most: int) -> Array: var l := _box; _box = []; return l
