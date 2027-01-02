<p align="center"><img src="docs/images/banner.jpg" alt="Felony Atlas" width="100%"></p>

<p align="center"><b>I made a crime game out of OpenStreetMap. Your street is probably in it.</b><br>
Top-down sandbox. Real cities. Poor judgement.</p>

<p align="center">
<a href="https://github.com/p-schulz/Felony-Atlas/releases"><b>Download</b></a> ·
<a href="#features">Features</a> ·
<a href="#multiplayer-test-phase">Multiplayer</a> ·
<a href="#the-story">Story</a> ·
<a href="#controls">Controls</a> ·
<a href="#console">Console</a> ·
<a href="#play-it">Play it</a> ·
<a href="docs/devlog.md">Devlog</a> ·
<a href="docs/pitch.md">Pitch</a> ·
<a href="#faq">FAQ</a>
</p>

<p align="center"><img src="docs/images/city.jpg" alt="The player on a zebra crossing in Stuttgart, a driver who has to wait, and a dog" width="100%"></p>

**TL;DR:** Type in the name of a town. The game builds it from map data. You steal a car there.

Longer version: you pick up ringing phones, deliver things nobody describes in detail, and the police have opinions about
it. The streets, houses, trams and trees are the real ones. It starts in Stuttgart, because it had to start somewhere.

## Features

<table>
<tr>
<td width="50%"><img src="docs/images/chase.jpg" alt="A police car on the heels of the player at night"><br>
<b>Five levels of heat</b><br>Level one is a patrol car. Level five is a you problem.</td>
<td width="50%"><img src="docs/images/medics.jpg" alt="Two paramedics carry a stretcher to their ambulance"><br>
<b>Paramedics</b><br>They show up one time in four. Still better than expected. Yes, you can steal the ambulance. No, they don't like it.</td>
</tr>
<tr>
<td><img src="docs/images/snow.jpg" alt="Vans in the snow, with ruts and drifts on the road"><br>
<b>Weather</b><br>Rain, fog, storm and snow. The snow gets ruts where people drive. Somebody spent real time on this. There is also a menu for festivals. [It does things](docs/features.md#festivals).</td>
<td><img src="docs/images/rain.jpg" alt="A patrol car with its siren on, in the rain at night"><br>
<b>Day and night</b><br>The sun goes down, the neon comes on, the puddles do their thing. Every game needs puddles now. It's the law.</td>
</tr>
<tr>
<td><img src="docs/images/blast.jpg" alt="A car explodes next to the player"><br>
<b>Physics, roughly</b><br>Cars smoke, then burn, then stop being cars. Stand further away than this guy.</td>
<td><img src="docs/images/comic.jpg" alt="Comic words such as BOOM and KRUNCH over the street"><br>
<b>Comic words</b><br>Explosions say BOOM. Bins say KLONK. There is an off switch, for people who hate joy.</td>
</tr>
<tr>
<td><img src="docs/images/shop.jpg" alt="A gun shop at night, lit windows above it"><br>
<b>Things to waste money on</b><br>Garages, gun shops, clothes, barbers, food, safe houses. They sit where the real city has its shops. The bakery near you may have changed its range.</td>
<td><img src="docs/images/menu.jpg" alt="The main menu: a wet street at night with a patrol car"><br>
<b>A main menu</b><br>It rains, a patrol car waits, nobody is happy. Sets expectations correctly.</td>
</tr>
<tr>
<td><img src="docs/images/citymap.jpg" alt="The city map with a route, districts tinted in the colours of the factions"><br>
<b>The whole city, on paper</b><br>With a route. The colours show whose streets they are. The city council was not asked.</td>
<td><img src="docs/images/robbery.jpg" alt="A robbery: the owner of a shop with raised hands"><br>
<b>Withdrawals without a card</b><br>Stay longer, get more. The police work on the same principle.</td>
</tr>
<tr>
<td><img src="docs/images/underground.jpg" alt="An underground station cut open from above: platform, stairs, a yellow tram"><br>
<b>What is under it</b><br>The real stations, down real stairs. The trams stop here now. Good for losing the police. Less good for standing on the track.</td>
<td><img src="docs/images/paper.jpg" alt="A newspaper with a headline about a stolen tram"><br>
<b>The press</b><br>Every morning, about what you did yesterday. They get the numbers right, which is annoying.</td>
</tr>
<tr>
<td colspan="2"><img src="docs/images/tunnel.jpg" alt="A red car in a road tunnel at night, the city above it cut open"><br>
<b>Road tunnels</b><br>The city opens up so you can see where you are going. The helicopter does not get this service.</td>
</tr>
<tr>
<td colspan="2"><img src="docs/images/rooms.jpg" alt="A café from above with its roof off: counter, tables, booths and the kitchen behind"><br>
<b>Rooms behind doors</b><br>Shops, offices, banks, a police station. You can walk in now. They would prefer you didn't.</td>
</tr>
<tr>
<td><img src="docs/images/mall.jpg" alt="The hall of a shopping mall from above: a globe, escalators, benches and shops with glass fronts"><br>
<b>Shopping malls</b><br>Two floors, about twenty shops, doors in several streets. In from one, out into another. The guards have noticed the pattern.</td>
<td><img src="docs/images/garage.jpg" alt="A red car in the garage of a safe house, seen through a hole in the front of the building"><br>
<b>A garage of your own</b><br>Next to every safe house that has room for one. Repairs are free in there. What you leave in the street is towed.</td>
</tr>
<tr>
<td><img src="docs/images/festival.jpg" alt="A street closed for a festival, with striped stalls, from above"><br>
<b>Street festivals</b><br>The street is closed, the traffic isn't happy. Markets, demonstrations and roadworks do the same without the music.</td>
<td><img src="docs/images/caravan.jpg" alt="A red car with a caravan"><br>
<b>Somebody else's holiday</b><br>Couple a caravan, drive off, sleep in it. Reversing is left to you.</td>
</tr>
<tr>
<td><img src="docs/images/christmas.jpg" alt="A shopping street at Christmas: fir garlands with bows and stars across it, wrapped lamp posts, snow"><br>
<b>Christmas, municipal edition</b><br>Garlands, stars, a ten-metre tree on the square. The council clearly had budget left. The tree wins against cars.</td>
<td><img src="docs/images/roofs.jpg" alt="A red and white radio tower on a flat roof, other masts and hills behind it"><br>
<b>Reception</b><br>Aerials, dishes and radio towers on the roofs. Still no signal in the subway.</td>
</tr>
<tr>
<td><img src="docs/images/sky.jpg" alt="Evening sky with clouds, stars and a half moon over a square with old brick houses"><br>
<b>A sky</b><br>Tilt the camera and look up. The moon has the right phase. Somebody checked, nobody asked.</td>
<td><img src="docs/images/habits.jpg" alt="Pedestrians in winter coats with shopping bags and phones"><br>
<b>People with things to do</b><br>They phone, shop, smoke and chat. Crash next to them and they film it. For the insurance, surely.</td>
</tr>
<tr>
<td><img src="docs/images/santa.jpg" alt="Pedestrians dressed up as Santa Claus next to the player"><br>
<b>Santa, repeatedly</b><br>Two pedestrians in a hundred, at Christmas. You know what you have to do. You shouldn't, but you know.</td>
<td><img src="docs/images/sleigh.jpg" alt="The player flies a red sleigh with four reindeer over the snowy city"><br>
<b>The consequences</b><br>A sleigh, four reindeer and a cannon for presents. Crime has never been this seasonal.</td>
</tr>
<tr>
<td colspan="2"><img src="docs/images/festivals.jpg" alt="Six festivals: Halloween, Easter, Carnival, a fair, Midsummer and New Year's Eve"><br>
<b>The rest of the year</b><br>Seven more festivals, by the calendar or whenever you like. The council found more budget.</td>
</tr>
<tr>
<td><img src="docs/images/stop.jpg" alt="A traffic stop: a ring with four answers over the car that was pulled over"><br>
<b>The other side of the window</b><br>Join the police. Pull people over. Listen to why it's different in their case.</td>
<td><img src="docs/images/editor.jpg" alt="The mission editor in the menu, with a list of steps"><br>
<b>A mission editor</b><br>For everyone who thinks they could write this better. Go on, then.</td>
</tr>
<tr>
<td><img src="docs/images/fire.jpg" alt="A meadow with flowering bushes on fire next to a paved path"><br>
<b>Parks, briefly</b><br>Bushes, ferns and flowers, all of them flammable. So is the lawn. So are most things.</td>
<td><img src="docs/images/brigade.jpg" alt="A fire engine and its crew spray water at burning grass"><br>
<b>The fire brigade</b><br>Comes to most fires and to one exploded car in four, with three people and hoses. Nobody asks who started it.</td>
</tr>
<tr>
<td><img src="docs/images/torch.jpg" alt="People on fire run past the player with their arms in the air"><br>
<b>Poor decisions, visible from afar</b><br>Whoever catches fire screams and runs for five seconds. It has never helped anyone.</td>
<td><img src="docs/images/postbox.jpg" alt="A yellow post box and a bin beside a bench in Stuttgart"><br>
<b>The actual post box</b><br>Where it stands in real life. Also bottle banks, parking meters and cigarette machines. None of them survive a van.</td>
</tr>
</table>

### The short list

| | |
|---|---|
| **The city** | Any town on OpenStreetMap, up to 4 × 4 km. Real streets, shops and opening hours. Ground floors and shopping malls you can walk into, roofs you can climb or take the lift to, industry, ports, airports, Autobahn. Worlds are saved, including what you did to them. |
| **Weather and time** | Rain, fog, storm, snow with tracks in it. Day, night, seasons, and people who dress for them. |
| **Vehicles** | A garage that keeps them, a tow truck that does not. Cars, lorries, buses, motorcycles, bicycles, e-scooters, boats, helicopters, trailers, trams, trains and one tank. They dent, shed parts, burn and explode. |
| **On foot** | Climbing up to three metres, standing on other people's cars, swimming (briefly), fist fights, ragdolls. A test site for the ragdolls. |
| **Below** | The real road tunnels, underground stations and trains. |
| **Weapons** | Twelve, from fists to rocket launcher. Fire spreads. |
| **Police** | Five levels of heat, a memory, roadblocks, a helicopter, cameras. Or join them and make a career of it. |
| **Crime** | Robberies, jewellers, malls by day and by night, bank jobs in stages, armoured vans, smuggling, contracts. |
| **Honest work** | Taxi, ambulance, fire engine, businesses, property. It pays worse. |
| **Story** | 60 missions in six acts, two endings, told on comic pages under a blood-red sky, five factions with districts and grudges. A tutorial town, endless side jobs and a mission editor. |
| **Hacking** | A scanner that sees the city as its own map does: everybody's name, job and likelihood of a felony. Lights, barriers, lamps, cameras and engines do what you say. Streets can be deleted. |
| **Street life** | Traffic with rules, pedestrians with habits, paramedics, a fire brigade, dogs you cannot hurt and a daily newspaper. |
| **Festivals** | Eight, from New Year's Eve to Christmas, by the calendar or by menu. One comes with a flying sleigh. |
| **Extras** | 57 achievements with 57 cheats, hidden packages, stunts, street races, photo mode, five radio stations. |
| **Multiplayer** | Up to eight friends in one city, through Steam. Squads, and four jobs for people who can count to three together. [In testing](#multiplayer-test-phase). |
| **Settings** | Keyboard, mouse, gamepad, touch, every key changeable. Bigger text, no flashing, graphics from toaster to space heater. English and German. |

[The long list](docs/features.md) has every item and more jokes than necessary.

## The story

Yes, there is one. You are **Mika Falk**, a courier. Eleven years of not asking questions, and then you deliver one wrong
parcel. The city runs on the **Atlas**, a live map that controls the lights, sends the ambulances and knows what you will
probably do wrong next. When it deletes a street, nobody comes there any more, except the bulldozers. Your delivery scanner
hangs on the same network, and somebody forgot to lock it. Apparently you're involved now.

Six acts, 60 missions, two endings, a dozen people with opinions. They wait on street corners, ride along and talk in cut
scenes, which any key skips, because we have met players. One run has at most 56 of the missions; the rest is for people who
made other mistakes. Five factions keep track of what you did for them, and to them: the
**Couriers**, **Kessler & Daughters**, the **Ring**, the **Cartographers** and the **Night Shift**. Annoy one of them and
the phone stops ringing. This is considered realistic.

<p align="center"><img src="docs/images/night.jpg" alt="Dusk over Stuttgart, the first windows are lit" width="100%"></p>

## Controls

| | Keyboard and mouse | Touch |
|---|---|---|
| Walk and drive | W A S D | Stick on the left |
| Enter, leave, answer | E | Enter |
| Aim and fire | Mouse | Fire |
| Jump, handbrake | Space | Jump, Brake |
| Helicopter up, down | Space, Shift | Up, Down |
| Choose a weapon | 1 to 0, or hold the key for the next one | Arms |
| Camera: tilt it, turn it with you | T, F | 3D |
| Camera angle | Page Up / Down, Alt + wheel | Drag on the right |
| City map | M | Map |
| Scanner: map, missions, messages, settings | Backspace or F1 | App |
| Survey view, once the story hands it out | C, held or pressed | Scan |
| In survey view: switch it, delete the street | E, M | Enter, Map |
| Work: taxi, ambulance, police, fire | Caps Lock | Work |
| Call the sleigh, on foot | Caps Lock | Sleigh |
| Deliver presents, in the sleigh | Caps Lock | Presents |
| Walk sideways, in turn mode | Ctrl held, with W, A, S, D | |
| Radio, horn | I, H | Radio, Horn |
| Menu | Escape | Menu |

**Gamepad:** left stick walks and steers, right stick turns and tilts the camera (from above it aims), RT fires or accelerates, LT
walks sideways or brakes, Y gets you into cars, pushing the right stick is the horn or, held, the survey view. In menus and shops A selects and B goes back; Controls > Gamepad swaps them, for people raised by Nintendo. Works on Android handhelds as well, in theory: tell us how it went. The full list is in the game under Controls, where nobody will look.

## Console

For testing. That is what we wrote down as the reason.

<p align="center"><img src="docs/images/console.jpg" alt="The console over the city: kinds of places, a van ordered, heat set to three" width="100%"></p>

It needs developer mode: `OPTIONS` > `GRAPHICS` > `TOOLS` > `DEVELOPER MODE`. Then **F7** opens it, or `CONSOLE` in the same place. Tab completes a word,
up and down bring back earlier lines, F7 or Escape closes it. The city goes on meanwhile, so perhaps not in the middle of the road.

`<this>` has to be there, `[this]` may be. `help <command>` lists what fits behind a command.

| Getting around | |
|---|---|
| `tp <x> <y>` | Takes you there, with your car. |
| `tp <kind of place>` | To the nearest one: `garage`, `guns`, `food`, `bar`, `medic`, `clothes`, `barber`, `jewel`, `mall`, `bank`, `house`, `firm`, `office`, `depot`, `station`, `clinic`, `trader`, `buyer`, `fuel`, `wash`, `race`, `stop`, `rank`. |
| `unstick` | To the nearest free spot of the street. The same as `FIX ME` in the menu. |
| `tp home` `car` `mission` `marker` | To your safe house, the last car you used, the next step of the mission, your marker on the map. |
| `pos` | Where you are, also into the clipboard. Useful for reports: paste it into the issue. |
| `places` | All kinds of places, how many, and how far the nearest is. |
| `up [m]` | Lifts you up, 30 m if you say nothing. What happens next is physics. |

| You | |
|---|---|
| `money <dollars>` | More of it. With a minus, less. |
| `health [0-100]` | Health, armour and breath. 0 does what you think. |
| `god` | Nothing hurts you, on or off. |
| `climb` | Climbing whole fronts of houses, on or off. |
| `give <weapon> [rounds]` | `bat`, `pistol`, `smg`, `shotgun`, `rifle`, `molotov`, `grenade`, `rocket`, `flame`, `crowbar`, `wrench`, `gift`, `firework`. |
| `give all` | For the indecisive. |
| `heat <0-5>` | How much the police want you. |
| `cheat [name]` | Any cheat, earned or not. Without a name: the list. |
| `own [all]` | The nearest safe house is yours, or all of them. This is not how it works in Stuttgart. |

| Vehicles | |
|---|---|
| `car [type]` | One next to you: `car`, `van`, `bus`, `truck`, `motorcycle`, `bicycle`, `scooter`, `trailer`, `caravan`, `tank`, `heli`. |
| `fix` | Repairs the one you sit in. |
| `tow` | Tows away everything you left somewhere. |

| The city | |
|---|---|
| `time <hour>` | The clock, such as `21.5` or `21:30`. |
| `speed <percent>` | How fast everything runs, 5 to 400. |
| `weather <name>` | `clear`, `overcast`, `wet`, `snowy`, `fog`, `rain`, `storm`, `snow`, `blizzard`, or `cycle` for whatever comes. |
| `season <name>` | `spring`, `summer`, `autumn`, `winter`. |

| The story | |
|---|---|
| `missions` | All of them, and which are done. Spoilers, obviously. |
| `mission <id>` | Starts it, without the phone. |
| `skip` | The current step counts as done. |
| `fail` | Gives the current job up. |
| `save` | Saves the world, also far from home. |

| The rest | |
|---|---|
| `help [command]` | All of this, in the game, where it is also up to date. |
| `set <setting> [value]` | Any setting of the game. Without a value: what it is. |
| `perf` | The profiler. |
| `net [lines]` | The network log: map servers, place names, Steam. 30 lines, or as many as you say, and where the file is. |
| `net on`, `net off` | Whether new lines appear in the console by themselves. They do at first. |
| `clear`, `close` | Empties the console, closes it. |

In story mode `god` and `cheat` stay locked until the story has been told once. With others in the city only `help`, `pos`, `places`, `perf`, `net`, `clear` and `close` work,
because the others were not asked.

## Play it

<img src="docs/images/phone.jpg" alt="The game with touch controls on a phone" width="50%" align="right">

**Android:** get the APK from the [releases](https://github.com/p-schulz/Felony-Atlas/releases), open it on the phone and
allow the installation. Needs Android 7 and a 64-bit phone. It's an early test version, so set expectations accordingly.

**Linux:** get the `.tar.gz` from the [releases](https://github.com/p-schulz/Felony-Atlas/releases), unpack it, start
`felony-atlas.x86_64`. Needs a 64-bit PC and a graphics card with Vulkan. You use Linux, you've been through worse.

**Windows:** get the `.zip` from the [releases](https://github.com/p-schulz/Felony-Atlas/releases) (0.3.2 or newer), unpack it, start
`felony-atlas.exe`. Windows will warn you about an unknown publisher. That's us. More info, Run anyway.

**macOS:** get the `.zip` from the [releases](https://github.com/p-schulz/Felony-Atlas/releases), unpack it, start the app. macOS refuses the first
time: System Settings > Privacy & Security > Open Anyway.

<br clear="right">

## Multiplayer (test phase)

Up to eight people in one city, through Steam. It has passed its tests on one computer and has never met real
players. That is where you come in.

**What you need**
- Windows, Linux or a Mac. No phones.
- Steam, running and logged in, one account per computer. You and the host have to be friends on Steam. In real life is optional.
- The same version of the game as everybody else, **built on your own computer**. The downloads do not contain Steam yet.

**1. Build the game, once.** You need [Git](https://git-scm.com) and [Python](https://www.python.org) 3.9 or newer, on a Mac also
the command line tools of Xcode (`xcode-select --install`). The script fetches everything else, some 1.5 GB of it, so take a break.
On Windows write `python` instead of `python3`.

```bash
git clone https://github.com/p-schulz/Felony-Atlas.git
cd Felony-Atlas
python3 tools/build.py steam
python3 tools/build.py app
```

The game is then in `build/windows`, `build/linux` or `build/macos`. For a newer version: `git pull`, then the last command again. Everybody at once, please.

**2. Everybody switches on developer mode, once:** `OPTIONS` > `GRAPHICS` > `TOOLS` > `DEVELOPER MODE`. Without it there is no `MULTIPLAYER` in
the menu. That is on purpose: what is not finished stays out of the way of people who just want to steal a bus.

**3. One of you is the host.** Start Steam, start the game, `MULTIPLAYER`. Choose how many may come and whether friends can join by
themselves or by invitation only, then `NEW WORLD`. Take **Stuttgart**: everybody has it. A city you built yourself only works if
the others have the very same file. When the city runs, Escape > `MULTIPLAYER` > `INVITE`. A running world can be opened there as well.

**4. The others join.** Start Steam, start the game, open `MULTIPLAYER`. The host is listed under `FRIENDS IN A SESSION`: click.
Or accept the invitation in Steam, but **only after opening that page**. Until the game has its own number at Steam it borrows
Valve's test number. That is why your friends list claims that you are playing Spacewar, and why an invitation accepted too early starts Spacewar.

**In the city:** Enter writes to everybody, `/w name text` to one, `/mute name` spares you one, `/help` lists the rest. The host can
also `/kick name`. The menu does not stop the game. When the host leaves, it is over for everybody. Guests find their money and weapons
again when they come back to the same world.

**A squad** is up to four people who trust each other, or say so. `MULTIPLAYER`, a name, `INVITE INTO MY SQUAD`. Then you share the police,
get into each other's cars with E, shoot out of the passenger window, and pick each other up: stand next to whoever is on the ground, they have 20 seconds.
Whoever leads also finds `JOBS TOGETHER` there: a bank, four switches, three vans, and an armoured car that does not stop when asked.

| Works | Does not |
|---|---|
| One city: the same bus, and only one of you can steal it | Seeing each other indoors, underground or in trains |
| Shots, explosions, fires, broken lamps, for everybody | Hurting each other, unless the host sets `EACH OTHER` to `OPEN` |
| Seeing the others' police. Also being run over by them | The story together: everybody has their own |
| Coming back within two minutes after the line broke | Sending a city: everybody needs the same file |

**If it does not work**

| The game says | Do this |
|---|---|
| Nothing. There is no `MULTIPLAYER` in the menu | Developer mode is off, see step 2. |
| THIS COPY CAME WITHOUT STEAM | It is a download, or step 1 lost its `steam` line. |
| STEAM IS NOT RUNNING | Start it, log in, `TRY AGAIN`. |
| THEIR GAME IS ANOTHER VERSION THAN YOURS | `git pull` and build again, both of you. |
| YOU DO NOT HAVE THIS CITY | The host takes Stuttgart. |
| THE LIBRARIES OF THIS COPY ARE TOO OLD FOR THAT | `python3 tools/build.py libs`, then `app` again. On a Mac this is normal after an update. |
| Nothing. Your friend is not in the list | Are you friends on Steam? Has the city finished loading there? Is it set to invited only? |

**Tell us** what happened in an [issue](https://github.com/p-schulz/Felony-Atlas/issues): who was host, how many you were, which systems, the number of MS
in the list of players (the delay), and whether ramming felt right. "It was fine" also counts. The log is in
`%APPDATA%\Godot\app_userdata\Felony Atlas\logs` on Windows, `~/.local/share/godot/app_userdata/Felony Atlas/logs` on Linux and
`~/Library/Application Support/Godot/app_userdata/Felony Atlas/logs` on a Mac. It may contain names of folders on your computer, so read it before you post it.

## FAQ

**Is this GTA?**
No. It's from above, it has buses that stop at bus stops, and the lawyers would like you to read the title again.

**Is my house in it?**
If it's on OpenStreetMap, yes. If it isn't, you can add it there. That helps everyone, not just people with a rocket launcher.

**Multiplayer?**
In testing. It hides behind developer mode and comes without Steam in the box. [Here is how](#multiplayer-test-phase).

**My city looks wrong.**
Could be the map, could be the game. [Open an issue](https://github.com/p-schulz/Felony-Atlas/issues), name the place, and
we'll find out whose fault it is.

**Can I help?**
Yes. One script, `tools/build.py`, builds everything on your own computer, see [building and testing](docs/building.md). Then look at [where things stand](docs/progress.md). The [devlog](docs/devlog.md) shows how it looked before, if you need encouragement.

## Credits

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), ODbL. They did the hard part. Elevation
from Terrain Tiles on AWS Open Data. Movements of people after the [Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html) 1 and 2 by Quaternius (CC0). Pistol, bat, tools, megaphone, boxes and most of the furniture after models from [Poly Haven](https://polyhaven.com) (CC0). Heads and hands after two scans from the [Human Base Meshes](https://www.blender.org/download/demo-files/) by Blender Studio and Dan Ulrich (CC0), shapes of heads from [MakeHuman](https://static.makehumancommunity.org/) (CC0). Made with [Godot](https://godotengine.org). Fonts: League Gothic, Barlow Condensed, Bangers, Oswald, Pacifico, Lobster, Righteous, Playfair Display, Alfa Slab One and Bebas Neue, SIL Open Font License;
Special Elite, Apache 2.0. Pictograms on shop signs from [Material Design Icons](https://pictogrammers.com), Apache 2.0. Felony Atlas grew out of the browser prototype [osm_web-view](https://github.com/p-schulz/osm_web-view).

Work of fiction. Please return the cars.
