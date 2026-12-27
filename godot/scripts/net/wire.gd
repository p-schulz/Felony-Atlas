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
const SECS := 20.0                 # for opening and entering

static var trouble := ""           # why there is no Steam
static var _steam: Object          # Engine's "Steam", or what the tests put there
static var _up := false

var lobby := 0
var boss := 0                      # who opened it
var _wait := 0.0
var _opening := false
var _data := {}

## Is there a Steam to talk to? Asked again each time: it may have been started meanwhile.
static func there() -> bool:
	if _up: return true
	if _steam == null and Engine.has_singleton("Steam"): _steam = Engine.get_singleton("Steam")
	if _steam == null: trouble = "THIS COPY CAME WITHOUT STEAM"; return false
	if not _steam.isSteamRunning(): trouble = "STEAM IS NOT RUNNING"; return false
	var own := int(ProjectSettings.get_setting("felony/steam_app", 0))
	var r: Dictionary = _steam.steamInitEx(own if own else TEST_APP, false)
	if r.get("status", 1) != 0:
		push_warning("Steam: %s" % r.get("verbal", "")); trouble = "STEAM DOES NOT ANSWER"
		return false
	_up = true; trouble = ""
	_steam.initRelayNetworkAccess()
	_steam.initFilterText()
	return true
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
	_steam.createLobby(0 if only_invited else 1, most)
func enter(id: int) -> void: _wait = SECS; lobby = id; _steam.joinLobby(id)
func _created(result: int, id: int) -> void:
	if not _opening: return
	_opening = false; _wait = 0.0
	if result != 1: failed.emit("STEAM COULD NOT OPEN A SESSION"); return
	lobby = id; boss = me()
	_steam.setLobbyData(id, "game", NAME)
	for k: String in _data: _steam.setLobbyData(id, k, _data[k])
	opened.emit()
func _entered(id: int, _rights: int, _locked: bool, response: int) -> void:
	if _opening or id != lobby or boss == me(): return
	_wait = 0.0
	if response != 1: lobby = 0; failed.emit("THE SESSION IS FULL OR OVER"); return
	# The test number is everybody's: other games may have lobbies under it.
	if _steam.getLobbyData(id, "game") != NAME: leave(); failed.emit("THAT IS A DIFFERENT GAME"); return
	boss = _steam.getLobbyOwner(id)
	entered.emit()
func _changed(id: int, who: int, _by: int, how: int) -> void:
	if id != lobby or who == me(): return
	if how & 1: _steam.acceptSessionWithUser(who); joined.emit(who)      # they may have asked before we knew them
	else: _steam.closeSessionWithUser(who); parted.emit(who)
func _asked(id: int, _friend: int) -> void: asked.emit(id)
func members() -> Array[int]:
	var out: Array[int] = []
	if lobby: for i: int in _steam.getNumLobbyMembers(lobby): out.append(_steam.getLobbyMemberByIndex(lobby, i))
	return out
## Only who is in the lobby may talk to us, and a guest only listens to who opened it.
func _may(who: int) -> bool: return lobby != 0 and who != me() and (who == boss if boss != me() else who in members())
func _request(who: int) -> void: if _may(who): _steam.acceptSessionWithUser(who)
func _broken(_why: int, who: int, _state: int, text: String) -> void:
	push_warning("Steam connection: %s" % text)
	if _may(who): parted.emit(who)

## sure: arrives, and in order. Otherwise perhaps, and at once.
func send(who: int, bytes: PackedByteArray, sure := true) -> void: _steam.sendMessageToUser(who, bytes, 8 | 32 if sure else 5, CHANNEL)
func invite() -> void: if lobby: _steam.activateGameOverlayInviteDialog(lobby)
func set_open(yes: bool) -> void: if lobby and boss == me(): _steam.setLobbyJoinable(lobby, yes)
func poll(dt: float) -> void:
	if not _up: return
	_steam.run_callbacks()
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0: _opening = false; leave(); failed.emit("STEAM DOES NOT ANSWER"); return
	if lobby == 0: return
	for m: Dictionary in _steam.receiveMessagesOnChannel(CHANNEL, 256):
		if _may(m.identity): got.emit(m.identity, m.payload)
		if lobby == 0: return
func leave() -> void:
	if lobby == 0: return
	for who in members(): if who != me(): _steam.closeSessionWithUser(who)
	_steam.leaveLobby(lobby)
	lobby = 0; boss = 0
