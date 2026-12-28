# Felony Atlas: game pitch

![Felony Atlas](images/banner.jpg)

**An open-world crime game set in any real town. Including yours.**

| | |
|---|---|
| **Genre** | Open-world crime sandbox, single player |
| **View** | From above, tilted, or tilted and turning with the player |
| **Platforms** | Windows, macOS, Linux, Android |
| **Engine** | Godot 4.8, with map generator and traffic simulation in C++ |
| **Languages** | English, German |
| **Status** | Playable test version, story complete from start to end |
| **Goal** | Version 1.0 on Steam |

## The idea

Type in the name of a town. The game builds it from OpenStreetMap data: streets, houses, trams, tunnels, shops. Then you steal a car there.

Other crime games offer one city, built by hand at great expense. Felony Atlas offers the city the player already knows. The first thing people do is look for their own front door. The second is less legal.

![A street in Stuttgart, built from map data](images/city.jpg)

## Why it stands out

1. **The place is personal.** Everybody has a home town, a school, an office. The game turns them into a stage, and nobody has to explain why that is funny.
2. **The city is more than a backdrop.** Traffic lights, one-way streets, speed limits, tram lines, underground stations and opening hours come from the map, and the game's rules use them.
3. **The world costs no level design.** A new town takes seconds to minutes to build. 17 cities come with the game and work offline.
4. **It has a tone.** Dry, deadpan, slightly municipal. The fire brigade comes about half the time.

## What you do

**The basic loop:** answer a ringing phone, take a job, get a vehicle, get it done, lose the police, spend the money.

- **Crime.** Rob shops and jewellers, plan bank jobs in stages, stop armoured vans, trade goods between districts.
- **Honest work.** Taxi, ambulance, fire engine and patrol car. Or join the police and rise through five ranks.
- **Getting around.** Cars, lorries, motorcycles, bicycles, boats, helicopters, trams, the underground. One tank.
- **Trouble.** Five levels of heat. The police remember the car and the jacket they saw. Change both and you are a stranger.
- **Ownership.** Businesses, warehouses, safe houses, and districts that change hands between five factions.

<table>
<tr><td width="50%"><img src="images/chase.jpg" alt="A chase at night"><br>Chases, with roadblocks and a helicopter later on</td><td width="50%"><img src="images/rooms.jpg" alt="A café with its roof off"><br>13 kinds of rooms behind real doors</td></tr>
<tr><td width="50%"><img src="images/tunnel.jpg" alt="A road tunnel, cut open"><br>Road tunnels where the real ones are</td><td width="50%"><img src="images/underground.jpg" alt="An underground station"><br>Underground stations, with trains to ride</td></tr>
</table>

## A world that reacts

- **Traffic** follows lights, right of way and bus stops. Jams form, spread and have causes.
- **People** phone, shop, film accidents, call the police or hit back. They dress for the temperature.
- **Weather and seasons** change the road: ruts in the snow, footprints, puddles, bare trees in January.
- **Things break and stay broken.** Cars dent, bonnets come loose, fire spreads. A flattened lamp post is still flat the next day.

<table>
<tr><td width="50%"><img src="images/christmas.jpg" alt="A shopping street at Christmas"><br>Christmas, including a sleigh and a present cannon</td><td width="50%"><img src="images/rain.jpg" alt="A patrol car in the rain at night"><br>Rain, neon and wet asphalt</td></tr>
</table>

## The story

The city runs on the Atlas, a live map that controls the lights, sends the ambulances and calculates what everybody will probably do wrong next. When it deletes a street, the bulldozers come. **Mika Falk**, a courier who asked no questions for eleven years, has a delivery scanner on the same network and learns to use it. Then Mika learns what the scanner was for.

Six acts, 60 missions, two endings, told in cut scenes and on the way. In survey view the player sees the city as the Atlas does and switches its lights, barriers, lamps, cameras and engines, or deletes the street they stand in. The missions are written for no particular place: they find suitable streets in whatever town is loaded. Five factions remember what the player did, and that decides who still calls.

![Characters: courier, dispatcher, car thief, racer, a voice on the phone, and those on the other side](devlog/portraits.jpg)

## What keeps people playing

- **Another town.** Every address is a new map.
- **Jobs without end.** Generated contracts, deliveries, wrecking and beatings, plus a task of the day.
- **55 achievements,** each of which unlocks a cheat.
- **A mission editor** with 15 kinds of steps. Missions are small files that can be shared and played on any map.
- **Photo mode, replay and an opening film** shot in the player's own town. Good material for clips.

## Who it is for

- **Fans of classic top-down crime games** who miss the view and the pace.
- **Sandbox players** who want systems that collide with each other.
- **Map people.** Everyone who has ever looked up their own house from above.

### Comparable games

| Game | What it shows | What Felony Atlas adds |
|---|---|---|
| [American Fugitive](https://gematsu.com/2019/04/american-fugitive-launches-may-21-for-ps4-and-pc-may-23-for-switch-and-may-24-for-xbox-one) (2019, $19.99) | A small team can bring open-world crime from above to PC and consoles | Real towns, public transport, both sides of the law |
| [The Precinct](https://steamdb.info/app/490110/) (2025, $29.99) | Demand for a city sandbox of this size: "Very Positive" on Steam, with about 7,900 reviews | Any city instead of one, crime as well as police work |
| [Infection Free Zone](https://store.steampowered.com/app/1465460/Infection_Free_Zone/) (Early Access 2024) | A whole game can be built on playing in your own town | Street level, action instead of strategy |

*Prices and reviews as found in December 2026.*

## Where it stands

**Done**

- The full loop: story, jobs, economy, police, factions, saved worlds
- Towns of up to 4 × 4 km on a PC, loaded in tiles while playing
- Keyboard, mouse, gamepad and touch, with remappable controls
- Graphics presets, a built-in benchmark, options for text size, flashing lights and camera shake
- Automatic builds and more than 1,200 automatic checks

**Not done**

- **Sound.** Effects, music and voices are synthesised placeholders.
- **Balance.** Prices, damage and time limits are first guesses and need players.
- **Tests on real hardware,** above all phones, graphics cards and gamepads.
- **Store release.** Steam page, demo, signed builds.

## The way to 1.0

| Step | Result |
|---|---|
| **1. Sound** | Recorded effects, original music, voices |
| **2. Playtest** | Closed test, balance, performance on a range of machines |
| **3. Map service** | Own server for map data, so that any address works reliably |
| **4. Steam page and demo** | Trailer, wishlists, one city free to play |
| **5. Release** | Version 1.0 on Steam, then Android |

**Proposed model:** one purchase, no advertising, no microtransactions. A price between $14.99 and $19.99 fits the comparison above. More cities are not sold separately. They belong to the people who mapped them.

## Risks, and what is done about them

| Risk | Answer |
|---|---|
| Map quality differs from town to town | The generator fills gaps with plausible houses and details. 17 cities and a tutorial town come with the game. |
| Map data has a licence (ODbL) | Attribution is built in. Duties for stored and shared maps get a legal check before the release. |
| Real places, real names | Shops carry invented names by default, adverts are for companies that do not exist, and uniforms avoid real crests. |
| Violence in a recognisable town | A stylised comic look, a switch for blood, and no real people. Age rating before the release. |
| Large scope for a small team | The features are there. From here it is polish, sound and testing. |

## What is needed

- **Sound:** a sound designer, a composer and voices
- **Testing:** players, and a range of PCs and phones
- **Publishing:** store presence, age ratings, legal check, community
- **Running costs:** a server for the map data

## See for yourself

- **Play it:** [test builds](https://github.com/p-schulz/Felony-Atlas/releases)
- **How it grew:** [devlog with pictures](devlog.md)
- **The script:** [story and characters](story.md)
- **The way to the shop:** [Steam release guide](steam-release.md)
- **Contact:** [open an issue](https://github.com/p-schulz/Felony-Atlas/issues)

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), ODbL. A work of fiction. Please return the cars.
