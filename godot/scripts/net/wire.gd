class_name Wire
extends RefCounted
## The connection through Steam: a lobby to find each other, Steam's relay to talk. No player sees the
## address of another, and no router needs to know. The game starts and runs without any of it: then
## `there()` is false and says why.

signal opened                      # our lobby is there
signal entered                     # we are in someone else's
signal failed(why: String)
signal joined(who: int)            # someone came into the lobby
signal parted(who: int)
signal asked(lobby: int)           # an invitation was accepted
signal got(who: int, bytes: PackedByteArray)

const TEST_APP := 480              # Valve's own, for trying things out, until the game has a number of its own
const NAME := "felony-atlas"
const CHANNEL := 0
const LOOK := 10.0                 # s between two lines about the connections in the log
const SECS := 20.0                 # for opening and entering

static var trouble := ""           # why there is no Steam
static var _steam: Object          # Engine's "Steam", or what the tests put there
static var _up := false

var lobby := 0
var boss := 0                      # who opened it
var _wait := 0.0
var _opening := false
var _data := {}
var _look := LOOK
var _flow := {}                    # who -> [messages out, bytes out, messages in, bytes in, not sent] since the last look

## Is there a Steam to talk to? Asked again each time: it may have been started meanwhile.
static func there() -> bool:
	if _up: return true
	var was := trouble
	var yes := _begin()
	if trouble != was: _log(trouble.to_lower() if trouble else "answers again")
	return yes
static func _log(text: String) -> void: NetLog.note("steam", text)
static func _begin() -> bool:
	if _steam == null and Engine.has_singleton("Steam"): _steam = Engine.get_singleton("Steam")
	if _steam == null: trouble = "THIS COPY CAME WITHOUT STEAM"; return false
	if not _steam.isSteamRunning(): trouble = "STEAM IS NOT RUNNING"; return false
	var own := int(ProjectSettings.get_setting("felony/steam_app", 0))
	var r: Dictionary = _steam.steamInitEx(own if own else TEST_APP, false)
	if r.get("status", 1) != 0:
		push_warning("Steam: %s" % r.get("verbal", "")); trouble = "STEAM DOES NOT ANSWER"
		return false
	_up = true; trouble = ""
	_log("connected as %s, app %d" % [NetLog.who(_steam.getSteamID()), own if own else TEST_APP])
	if _steam.has_signal("relay_network_status"): _steam.connect("relay_network_status", _relay)
	_steam.initRelayNetworkAccess()
	_steam.initFilterText()
	return true
static func _relay(_all: int, _pings: int, config: int, relay: int, text: String) -> void:
	var words := { -102: "cannot try", -101: "failed", -100: "lost", -10: "trying again", 0: "unknown", 1: "never tried", 2: "waiting", 3: "trying", 100: "ready" }
	_log("relay network: %s, its settings: %s. %s" % [words.get(relay, relay), words.get(config, config), text])
## For tests.
static func use(steam: Object) -> void: _steam = steam; _up = false; trouble = ""
static func me() -> int: return _steam.getSteamID() if _up else 0
static func name_of(who: int) -> String:
	if not _up: return ""
	return _steam.getPersonaName() if who == me() else _steam.getFriendPersonaName(who)
## Someone else's words as the reader wants them, which they set in Steam.
static func filter(who: int, text: String) -> String: return _steam.filterText(2, who, text) if _up else text
## Friends in a session one could join: [{ id, name, lobby }].
static func friends() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not there(): return out
	for i: int in maxi(0, _steam.getFriendCount(4)):
		var id: int = _steam.getFriendByIndex(i, 4)
		var g: Dictionary = _steam.getFriendGamePlayed(id)
		if g.get("lobby", 0) and g.get("id", 0) == _steam.getAppID(): out.append({ "id": id, "name": _steam.getFriendPersonaName(id), "lobby": g.lobby })
	return out
## The lobby Steam started the game for.
static func from_start() -> int:
	var a := OS.get_cmdline_args()
	var i := a.find("+connect_lobby")
	return int(a[i + 1]) if i >= 0 and i + 1 < a.size() else 0

func _init() -> void:
	if not there(): return
	for q: Array in [["lobby_created", _created], ["lobby_joined", _entered], ["lobby_chat_update", _changed], ["join_requested", _asked], ["network_messages_session_request", _request], ["network_messages_session_failed", _broken]]: _steam.connect(q[0], q[1])

func open(most: int, only_invited: bool, data: Dictionary) -> void:
	_opening = true; _wait = SECS; _data = data
	_log("opens a lobby for %d, %s" % [most, "by invitation" if only_invited else "for friends"])
	_steam.createLobby(0 if only_invited else 1, most)
func enter(id: int) -> void: _log("enters lobby %d" % id); _wait = SECS; lobby = id; _steam.joinLobby(id)
func _created(result: int, id: int) -> void:
	if not _opening: return
	_opening = false; _wait = 0.0
	_log("lobby %d is open" % id if result == 1 else "no lobby, result %d" % result)
	if result != 1: failed.emit("STEAM COULD NOT OPEN A SESSION"); return
	lobby = id; boss = me()
	_steam.setLobbyData(id, "game", NAME)
	for k: String in _data: _steam.setLobbyData(id, k, _data[k])
	opened.emit()
func _entered(id: int, _rights: int, _locked: bool, response: int) -> void:
	if _opening or id != lobby or boss == me(): return
	_wait = 0.0
	_log("in lobby %d, its owner is %s" % [id, NetLog.who(_steam.getLobbyOwner(id))] if response == 1 else "not let into lobby %d, response %d" % [id, response])
	if response != 1: lobby = 0; failed.emit("THE SESSION IS FULL OR OVER"); return
	# The test number is everybody's: other games may have lobbies under it.
	if _steam.getLobbyData(id, "game") != NAME: leave(); failed.emit("THAT IS A DIFFERENT GAME"); return
	boss = _steam.getLobbyOwner(id)
	entered.emit()
func _changed(id: int, who: int, _by: int, how: int) -> void:
	if id != lobby or who == me(): return
	_log("%s %s the lobby" % [NetLog.who(who), "entered" if how & 1 else "left" if how & 2 else "lost the connection to" if how & 4 else "was sent out of"])
	if how & 1: _steam.acceptSessionWithUser(who); joined.emit(who)      # they may have asked before we knew them
	else: _steam.closeSessionWithUser(who); parted.emit(who)
func _asked(id: int, _friend: int) -> void: _log("invitation to lobby %d accepted" % id); asked.emit(id)
func members() -> Array[int]:
	var out: Array[int] = []
	if lobby: for i: int in _steam.getNumLobbyMembers(lobby): out.append(_steam.getLobbyMemberByIndex(lobby, i))
	return out
## Only who is in the lobby may talk to us, and a guest only listens to who opened it.
func _may(who: int) -> bool: return lobby != 0 and who != me() and (who == boss if boss != me() else who in members())
func _request(who: int) -> void:
	var yes := _may(who)
	_log("%s wants to talk: %s" % [NetLog.who(who), "yes" if yes else "no, not in our lobby"])
	if yes: _steam.acceptSessionWithUser(who)
func _broken(why: int, who: int, state: int, text: String) -> void:
	_log("connection to %s failed, reason %d, state %d: %s" % [NetLog.who(who), why, state, text])
	push_warning("Steam connection: %s" % text)
	if _may(who): parted.emit(who)

## sure: arrives, and in order. Otherwise perhaps, and at once.
func send(who: int, bytes: PackedByteArray, sure := true) -> void:
	var f := _flows(who)
	f[0] += 1; f[1] += bytes.size()
	var r: Variant = _steam.sendMessageToUser(who, bytes, 8 | 32 if sure else 5, CHANNEL)
	if r is int and r != 1:
		if f[4] == 0: _log("a message to %s was not sent, result %d" % [NetLog.who(who), r])
		f[4] += 1
func _flows(who: int) -> Array:
	if not _flow.has(who): _flow[who] = [0, 0, 0, 0, 0]
	return _flow[who]
const STATES := { 0: "no connection", 1: "connecting", 2: "finding a route", 3: "connected", 4: "closed by them", 5: "broken here", -1: "closing", -2: "closing", -3: "dead" }
## How each connection does. The address Steam knows is not asked for.
func _report(secs: float) -> void:
	for who: int in _flow:
		var f: Array = _flow[who]
		var t := "%s: out %.0f a second, %s/s, in %.0f, %s/s" % [NetLog.who(who), f[0] / secs, NetLog.size(f[1] / secs), f[2] / secs, NetLog.size(f[3] / secs)]
		if f[4]: t += ", %d not sent" % f[4]
		if _steam.has_method("getSessionConnectionInfo"):
			var i: Dictionary = _steam.getSessionConnectionInfo(who, false, true)
			var state := int(i.get("state", i.get("connection_state", 0)))
			t += ", %s, ping %d ms, quality %d %% here, %d %% there, %s waiting" % [STATES.get(state, state), i.get("ping", -1), roundi(i.get("local_quality", 0.0) * 100.0), roundi(i.get("remote_quality", 0.0) * 100.0), NetLog.size(i.get("pending_reliable", 0) + i.get("pending_unreliable", 0))]
		_log(t)
	_flow.clear()
func invite() -> void: if lobby: _steam.activateGameOverlayInviteDialog(lobby)
func set_open(yes: bool) -> void: if lobby and boss == me(): _steam.setLobbyJoinable(lobby, yes)
func poll(dt: float) -> void:
	if not _up: return
	_steam.run_callbacks()
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0: _log("no answer in %d s" % int(SECS)); _opening = false; leave(); failed.emit("STEAM DOES NOT ANSWER"); return
	if lobby == 0: return
	_look -= dt
	if _look <= 0.0: _report(LOOK - _look); _look = LOOK
	for m: Dictionary in _steam.receiveMessagesOnChannel(CHANNEL, 256):
		if _may(m.identity): var f := _flows(m.identity); f[2] += 1; f[3] += m.payload.size(); got.emit(m.identity, m.payload)
		if lobby == 0: return
func leave() -> void:
	if lobby == 0: return
	_log("leaves lobby %d" % lobby)
	_flow.clear(); _look = LOOK
	for who in members(): if who != me(): _steam.closeSessionWithUser(who)
	_steam.leaveLobby(lobby)
	lobby = 0; boss = 0
