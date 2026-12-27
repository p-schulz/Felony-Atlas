# Plan: multiplayer

Status: **stages 0 to 4 are built, stage 5 in a smaller form**, stage 6 is open. What was built differently or left out is at the end of section 9. Numbers marked *est.* are calculated, not measured.

One player opens a session: a city, a seed, a festival, some rules. Others join through Steam.
Everybody plays in the same town. Whoever wants to forms a squad, and squads do jobs that one person cannot.

**Target:** 2 to 8 players, squads of up to 4, friends rather than strangers. Desktop only. Not in this plan: any connection other than Steam's, Android, public servers, ranked play, voice chat (Steam and Discord have it).

## 1. What the code gives us, and what it does not

| Fact | Consequence |
|---|---|
| A world is a map package and a seed (`save_game.gd`). | Good. That is most of what a guest needs to know. |
| Traffic and people run in C++ in fixed steps of 0.1 s; the picture is interpolated between them. | Good. Ten updates per second are what the picture is made of anyway. |
| What people and vehicles look like follows from their number, colour and type. | Good. Appearance costs next to no traffic. |
| The walkable ground of the whole city is always loaded, whatever is drawn. | Good. The host can simulate places it does not see. |
| Missions are data: a list of steps with a type (`custom.gd`, `heist.gd`). | Good. Roles and parallel steps can be added to the data. |
| `Game.player` is one player: 557 uses in 79 files. `Game.classic` (heat, health, police): 374. | The main problem. See section 2. |
| Traffic is simulated in **one** circle around **one** player. | Must become several circles (C++). |
| About 600 calls to the global random generator, frame times in the game logic. | Two computers with the same seed drift apart within seconds. "Send only the keys" (lockstep) is out. |
| Pausing, slow motion, sleeping and bus rides stop or turn the clock. | Not with others in the room. Needs rules, section 8. |

## 2. The central decision: who decides what

**Everything has exactly one owner. The owner simulates it, all others see a copy.**

| Owned by the host | Owned by each player's own machine |
|---|---|
| Clock, weather, festival, day | Their own character and the vehicle they drive |
| Traffic, passers-by, trams, signals | Their health, weapons, money |
| Parked and abandoned vehicles nobody drives | The police and gangs that are after **them** |
| Lamps, signs, hydrants, everything that breaks | Paramedics and firemen they caused |
| Doors, shops, who robbed what and when | Enemies and targets of a mission they lead |

Why this and not a server that calculates everything:

- **The game stays as it is.** On every machine there is still one `Game.player` with one `Game.classic`. The 79 files keep working. The others are added beside it.
- **No delay in one's own steering.** Prediction and correction against a server would mean running 600 lines of movement code twice and hiding the differences.
- **The load is shared.** Three chases run on three machines.

What it costs:

- **A guest can cheat.** Their machine says where they are. The host checks what is cheap to check (speed, distance of a hit, rate of fire, money per minute) and can throw people out. For friends that is enough. For public servers it is not; that would be a different game underneath.
- Two players in one chase have two sets of police. For squads that is solved in section 6.
- When an owner leaves, what they owned goes: their police drive off, their vehicle becomes the host's.

**Ownership changes hands** by asking the host. "I want to get into vehicle 4711": the host takes it out of the traffic or the parked ones and grants it, or somebody was faster. While waiting, the door animation plays, which hides 100 ms well.

**Hits:** whoever shoots decides whether they hit what they saw. The owner of the victim takes the damage off. Two machines colliding: each moves only its own vehicle, and both get the same blow from one message.

## 3. Parts

```
  Host                                             Guest
  ┌───────────────────────────────┐                ┌──────────────────────────────┐
  │ Game as today                 │                │ Game as today                │
  │  + Session  (who is here,     │   snapshots    │  + Session                   │
  │              rules, rights)   │ ─────────────► │  + Traffic as a copy         │
  │  + Traffic with several       │   10 per s     │  + Others (players, their    │
  │    circles                    │                │    police, their vehicles)   │
  │  + Others                     │ ◄───────────── │                              │
  └──────────────┬────────────────┘  own state,    └──────────────┬───────────────┘
                 │                   20 per s                     │
                 └─────────────  Wire: Steam  ────────────────────┘
```

| New | What it does |
|---|---|
| `scripts/net/wire.gd` | The connection through Steam: open, enter, send (reliable or not), receive, leave. The only file that knows Steam. The tests put a stand-in under it (`tests/fake_steam.gd`) that is not part of an exported game. |
| `scripts/net/session.gd` | `Game.session`. Lobby, list of players, rules, rights, joining and leaving. `null` when playing alone. |
| `scripts/net/packets.gd` | Every message with its number, layout and limits. Written and read in one place. |
| `scripts/net/others.gd` | The other players and what they own: smoothing, drawing, collisions, names above heads. |
| `scripts/net/ledger.gd` | Lasting changes since the first day: what is broken, taken, moved. A newcomer gets it whole, the others get what is new. |
| `scripts/net/squad.gd` | Groups, section 6. |
| `scripts/ui/chat.gd` | Section 5. |
| `core/src/traffic/` | Several circles (`set_foci`), `pack(x, y, r)` writes a snapshot, `unpack(bytes)` fills a copy that does not think for itself. `vehicles_near`, `peds_near` and the drawing work on the copy unchanged. |

**Not Godot's own `@rpc` and `MultiplayerSynchronizer`:** they are made for scenes with nodes. Here 700 people are entries in one C++ array.

**A star, not a web:** guests talk to the host only. The host checks what it passes on, and nobody can speak for anyone else.

**One player alone** goes through none of this. `Game.session == null`, no copy, no delay.

### What goes over the wire

| Message | How often | Way |
|---|---|---|
| Own player: place, heading, speed, pose, weapon, aim | 20 per s | may get lost |
| Vehicles and people near the guest | 10 per s within 60 m, 2 to 5 per s beyond | may get lost |
| Shots, hits, explosions, doors, horns | when it happens | reliable |
| Something broke, was taken, was robbed | when it happens | reliable, in order, into the ledger |
| Clock, weather | every 5 s and on change | reliable |
| Chat, squad, mission | when it happens | reliable, in order |

Counted at the starting place in Stuttgart, 250 m around the player: 111 vehicles and 550 people at noon, 169 and 554 in the evening rush, some 65 of them within 60 m.
Bandwidth from that, *est.*, at 10 bytes each and the rates above: **20 to 40 KB/s per guest**, so 7 guests need about 2 Mbit/s upload at the host. Most home connections have that. If it is too much: people who walk straight on are only sent when they turn, which should save about half.

Smoothing: others are drawn 100 to 150 ms in the past, between two known places. At 50 km/h that is 2 m. One notices it when ramming, hardly otherwise.

## 4. Opening and joining a session

**Host:** `MULTIPLAYER` in the title menu, then `OPEN A SESSION`.
City and seed as for a new world, or an existing world. Players (2 to 8). Who may join: friends, or only who is invited. Rules: section 8. A running world can be opened as well, from the game menu.

**Guest:** picks a friend who has a session open, in the same menu, or accepts an invitation in Steam.

**What happens then**

1. **Greeting.** Version of the game, version of the protocol. The name comes from Steam. Does not fit: a sentence that says what is wrong, not "connection failed".
2. **The city.** The host names map, checksum and half size. Same file here: done. Otherwise the guest is told which one is missing. From stage 3 on the game fetches it, from the map server if there is one, else from the host. *Between 13 and 50 MB for the three that ship; with those nothing is sent.* The ground is worked out by the guest, as at any first visit.
3. **The state.** Seed, day, hour, weather, festival, ledger, players. *Est.* below 200 KB.
4. **On the street** near the host or the own squad, while the others go on playing.

Lost connection: the place is kept for two minutes with money, weapons and squad. The game tries again by itself.
**The host leaves: the session ends**, everybody keeps what they earned. Handing over to another machine is possible later, because the ledger is everywhere, but it is the most fragile part of any such game and not worth starting with.

### Steam, and nothing else

Playing together goes through Steam on Windows, Linux and macOS. There is no joining by address, no search in the local network, no relay of our own, and no multiplayer on Android.

- **Lobby:** for friends (they see it and can join by themselves) or by invitation only. Steam's relay connects both sides, so no port has to be opened and no player sees the address of another.
- **Invitations** from the game menu or Steam's friends list. Accepting one starts the game with `+connect_lobby <number>`, or arrives as an event when it already runs ([Steamworks](https://partner.steamgames.com/doc/api/ISteamMatchmaking)).
- **Binding:** [GodotSteam](https://github.com/GodotSteam/GodotSteam) 4.24, a GDExtension under the MIT licence. Checked: it loads in Godot 4.8. `python3 tools/build.py steam` fetches it. It brings Valve's own library files, which are not in this public repository. The game starts and passes its tests without it, and the menu then says why there is no multiplayer.
- **App ID:** `felony/steam_app` in `project.godot`. 0 means Valve's test number 480, which everybody may use for trying things out; a lobby carries the name of the game so that one does not end up in somebody else's. **A release needs a number of its own** (a paid registration), also because Steam starts "Spacewar" on invitations under 480 when the game does not already run.

### Strangers' data

From the moment others can send us bytes, this is a program that reads bytes from strangers.

- Every message has a maximum size, every number a range, every sender a rate limit. What does not fit is dropped, not repaired.
- A map package from a host goes into the C++ reader. That reader has only seen friendly files so far. **It has to be hardened and tested with broken files before stage 3 ends**, or only maps from the map server and the shipped ones are allowed.
- Missions somebody wrote themselves go through the checks that `custom.gd` already has.
- No code, no scenes, no resources of Godot over the wire, ever.

## 5. Chat

**Key: Enter opens, Enter sends, Escape closes.** Every letter key is taken. Enter is a second key for "use" today; during a session it belongs to the chat, and E stays "use". It can be changed like all keys (`keys.gd`).

- **Shift+Enter** writes to the squad only (stage 4). In the open line, Tab switches between ALL and SQUAD. The colour says which one it is.
- **Bottom left, above the speed.** The last six lines, fading after eight seconds, back when the line is open. Gritty style, no window. The game goes on; the character stands still or the vehicle rolls.
- **Controller** (stage 4)**:** a wheel with ready sentences ("Over here", "Need a car", "Police", "Wait", "Go", "Sorry"). They arrive translated, in the language of whoever reads them.
- **A marker** on the city map or the street is a message as well: "Alex: here".
- **Things the game says** in the same place, in grey: who came, who left, who was arrested. Public shame is a feature.

| Command | |
|---|---|
| `/s text` | to the squad |
| `/w name text` | to one player |
| `/invite name`, `/accept`, `/leave` | squad |
| `/mute name` | their lines are not shown here |
| `/kick name`, `/ban name` | host only |
| `/help` | the list |

Rules: 160 characters, five lines in ten seconds, control characters out, and text is always shown as text: no BBCode, no links to click. Steam's own word filter, as each reader has set it there.
Every player can mute. The host can remove. **Nothing is stored**, neither on disk nor on a server. Chat can be switched off as a whole, also by the host.

## 6. Squads

**Making one:** the list of players (game menu) has INVITE next to each name, as does the chat. The other one sees it for 30 seconds and accepts with one key.
Whoever invites first is the leader. Up to four. A player is in one squad or in none; several squads in one session are fine, which is where it gets interesting.

**What belongs to a squad**

| | |
|---|---|
| **Seen** | Name, colour and health above the head and at the edge of the screen; on both maps. A marker of the leader is a route for all. |
| **Vehicles** | Riding along. That is new: today a vehicle has a driver and nobody else. Seats by type, passengers can shoot from the window (pistol, SMG). |
| **Heat** | Shared: the highest of the squad counts, and **one** machine (the leader's) owns the police for all. No four times five cars. Who is far away and out of sight for long enough drops out of it. |
| **Money** | Rewards of a mission are split evenly. Everything else is one's own. Giving somebody money: yes, face to face. |
| **Down** | In a squad one is not wasted at once: 20 seconds on the ground, and somebody can help up. Then the hospital as usual. |
| **Again** | Coming back near the squad instead of at the hospital, not during a chase. |
| **Shots at each other** | Off within the squad by default. Explosions do not ask. |

The leader can hand over, remove, and start missions. If the leader's connection is lost, the next one takes over; a mission under way starts its current step again.

Between squads, by rule of the session: **friendly** (no damage), **open** (damage, and a crime like any other), **rivals** (turf counts). Default: friendly.

## 7. Missions for a group

**Principle: the mission runs on the leader's machine**, as today. The others get its state: step, target, time, who does what. Their machines report what happened there. `Jobs` and `Story` stay single.

What the mission data learns:

| New field | Meaning |
|---|---|
| `players: [2, 4]` | how many it is for |
| `roles` | names with a task; chosen before it starts |
| `together: [...]` | several steps at the same time instead of one after the other |
| `who: "all" / "any" / "driver"` | who has to do it |
| `sync: 2.0` | two do something within so many seconds |
| `scale` | enemies, time and money by number of players |
| `fail: "one" / "all"` | when it is lost |

**Who starts one:** the leader, at the usual places. Everybody in the squad gets a call from the same person at the same time. Then a table: roles, vehicles, READY. A missing player can be replaced by hired crew (`crew.gd` has them), so two people can do the heist for four, less well.

### The bank, for two to four

The heist exists for one person: van, tools, vault, escape. With several it becomes what it always wanted to be.

**Preparation**, in any order and at the same time, by different people:

| Task | What it gives |
|---|---|
| Steal a van and have it repainted | Needed. Without it nobody carries anything. |
| Take the thermal lance off the Night Shift | Needed. |
| *Photograph the cameras around the bank* | The police come 20 seconds later. |
| *Put a second car somewhere on the way* | The van is known after five minutes. The car is not. |
| *Hold the tram at the crossing* | One street is closed for whoever follows. It has to be somebody who can drive a tram. |

**The roles**

| Role | At the bank | After |
|---|---|---|
| **Vault** | Opens it and carries the bags. Slow with a bag, and cannot shoot. | Must reach the van. |
| **Door** | Keeps the customers on the floor. Look away and one of them phones. | Goes last. |
| **Wheel** | Keeps the van running and in a place where it is not wedged in. | Drives. The one everybody complains about. |
| **Eyes** | From a roof or by helicopter: marks police on everybody's map. | Shoots tyres, or lands somewhere. |

With two: Vault and Door, the van waits. With three: no Eyes.

**The run**

1. **Everybody in place.** READY from all.
2. **The switch.** Alarm box outside and lock inside within two seconds. Missed: loud from the start.
3. **The vault.** Money by the second as today, in **bags**. Each one is money that can be lost, dropped and picked up again. Police in waves. The squad decides when it is enough, which is the best argument of the evening.
4. **Out.** Everybody and at least one bag in the van. Whoever is left behind can follow, or is arrested and costs their share.
5. **Away.** Shared heat 4 and up. Change cars, tunnel, tram, underground, by water: the city knows many ways.
6. **Dividing it up.** Evenly, minus what the crew gets, plus something for the roles that worked. Then the paper prints a picture.

**Failed** when all are down or arrested, or no bag is left. Not when one is.

### More of them

| Mission | Players | The point |
|---|---|---|
| **The Armoured One** | 2–4 | One blocks the street, one holds the tail, two open it. It drives a real route. |
| **Moving House** | 2–4 | A convoy of three vans through hostile districts. All three arrive, or half the money. |
| **Last Train** | 2–3 | Somebody drives the tram, the others keep whoever wants to get on off it. |
| **Air Mail** | 2–4 | One flies the helicopter low, one stands on a flat roof with the parcel, the rest explain it to the police. |
| **Four Corners** | 3–4 | Four switches in four parts of the city, within ten seconds of each other. The most honest test of a friendship. |
| **District Meeting** | 2–4 against a gang or another squad | Turf war with several places to hold at once. |
| **Relay** | 2–8 | A street race with a change of vehicle and driver. Also squad against squad. |
| **Big Fire** | 2–4 | Fire engine, ambulance, two hoses. Legal, for a change. |
| **The festival** | all | Eggs, pumpkins and turkeys as a contest between everybody in the session. Costs almost nothing, the hunt exists. |

Missions out of the editor can use the new fields, so a squad can write its own.

## 8. Rules that change in company

| Alone | In a session |
|---|---|
| The menu stops the game | It does not. A character in the menu is marked and, out of trouble, safe. |
| Slow motion at jumps and last blows | Only the picture, not the time |
| Sleeping turns the clock | Heals and saves. The clock turns when all sleep. |
| Bus and taxi take minutes | The ride does, the clock does not |
| Traffic stopped, hour, weather by key | Host only |
| Cheats | Host decides: off (default), for all. Achievements count without them only. |
| Films, photo mode | On one's own screen; the character is marked as busy |
| Real time as clock | The host's |
| Story | The host's, others help. Later perhaps per player. |
| Size of cars and people | The host's, for all: it changes collisions |

**Saving:** the host's world keeps the state of each guest, by a number that belongs to their game: money, weapons, clothes, place. Who comes back next week finds their things.
Nothing is taken from one world into another. So nobody arrives with a tank and nine million. Achievements stay with the person, everywhere.

## 9. Stages

Each one runs on its own, playing alone stays as it is, and each ends with something one can try with two computers.

| # | Stage | Contents | Size | Done when |
|---|---|---|---|---|
| **0** | **Foundation** | **Built.** `Wire` with Steam: lobby, invitations, relay. `packets`, `session`, greeting, version check. Two games on one machine from the tests, over a stand-in for Steam, with delay and loss made artificially. | S | two instances know each other's names, at 150 ms and 5 % loss too |
| **1** | **Seeing each other** | **Built.** Guests load city and seed; others on foot and in vehicles, smooth, with name and collision. **Chat**, list of players. Traffic only at the host's. | M | walking and driving through one city together, and talking |
| **2** | **One city** | **Built.** C++: several circles, snapshots, copy. Getting into vehicles, parked cars, trams. Clock, weather, signals. | **L** | both see the same bus, and only one of them can steal it |
| **3** | **Consequences** | **Built**, except for fetching maps. Shots, hits, explosions, fire, ragdolls, police per player, ledger, joining late, reconnecting, saving guests. Hardened map reader. | **L** | a chase with a spectator who arrives in the middle of it |
| **4** | **Squads** | **Built.** Invitations, shared heat, passengers, helping up, markers, rules between squads. | M | four in one car, one of them driving |
| **5** | **Group missions** | **Four jobs built**, no roles, no editor. New fields, roles, READY, bags. The bank first, then two more, then the editor. | L | the bank with two, three and four players |
| **6** | **Ready to sell** | Own App ID, the build through Steam, what the friends list shows, handling of bad connections, a round of play tests. | M | strangers' computers, one evening, no list of excuses |

Order: 0 to 3 are fixed. **Stage 2 is the one that decides.** If the snapshots do not hold what the calculation says, it shows there, before missions and squads are built on it.

A first version worth releasing: **0 to 4**. The bank follows as the reason to come back.

### Built differently, or not at all

- **The police of a squad** stay with whoever they are after. Everybody in the squad has the highest heat, and the number of cars is divided among them. One machine owning all of them would have meant rewriting the chase.
- **No ledger file.** What broke is in the host's save anyway; a newcomer gets that list.
- **The bank** has no fixed roles. Who stands at the vault fills bags, up to three do so at once. Who stands near the door keeps the police calm. Bags are a sum, not things one can drop.
- **Four jobs**: the bank, Four Corners, Moving House, the Armoured One. The others in section 7 and the editor's part are still ideas. Two rules from section 6 too: "rivals", and a new leader taking over a mission.
- **Ready sentences** are in the menu, not on a wheel.
- **No map transfer.** Both need the same file. So the hardened map reader has not become necessary either.
- Indoors, underground and in trains one is not seen by the others.
- A guest's missions, shops and houses are their own only for as long as the session lasts. Money, weapons and health are kept in the host's world.
- **Coming back** after a lost connection takes a click (`BACK INTO THE SESSION`), within two minutes at the same place.

**macOS** needs newly built libraries from stage 2 on, all players the same version. The game says so at the greeting instead of behaving strangely.

## 10. Checking

- Two and four instances without a picture in one test run: join, drive, steal the same vehicle at once, leave, come back. With delay, loss and packets in the wrong order.
- After a minute both sides are compared: ledger, clock, vehicles within 60 m. Differences are listed with their owner.
- Random and broken bytes into every reader.
- The parity check of the traffic stays as it is: one circle behaves as before.
- What tests cannot say is whether it is fun and whether ramming feels right. That takes people, two connections and an evening.

## 11. Risks

| Risk | How likely | What then |
|---|---|---|
| The assumption "there is one player" sits in more places than expected | certain | Stages 1 and 3 are where it shows. Owning things locally keeps most of it harmless. |
| Host's processor with several busy circles | likely | Overlapping circles are merged; smaller circles |
| Ramming each other feels soft | likely | The heavier one decides; more often sent when close; accept the rest |
| Steam is down, or somebody does not have it | rare | They play alone. That is the price of having one way only. |
| Steam binding late for a new Godot | possible | `wire.gd` is one file; Steam's interface can be bound in our own C++ library |
| Somebody spoils the session | certain with strangers | Mute, remove, invited only, friends as default |

## 12. Decisions wanted

| Question | Suggested |
|---|---|
| How many players? | 8, squads of 4 |
| Cooperative or against each other? | Cooperative first; damage between squads as a rule, off by default |
| Whose story? | The host's |
| Which connection? | **Decided:** Steam only, desktop only |
| Valve's libraries in the releases on GitHub? | Not before the licence terms are read; until then who builds the game fetches them |
