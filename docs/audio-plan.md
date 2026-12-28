# Sound plan

What Felony Atlas has, what it lacks, and where to get it. State: version 1.0.0.

**The short version**

- The game has 65 sound effects. A script made all of them from noise and sine waves. None is a recording. They work, the way a drawing of a sandwich works.
- They can be replaced one by one, without code. Put `<name>.ogg` next to the `.wav`. Done.
- 62 places are silent, or borrow a sound from something else. Every door in the game is a car door. The bicycle makes no sound, and its bell is a tram.
- For most of this there are free recordings, listed below with links and licences. A few things you have to record yourselves: engines, screams, a tram gong.
- Music and voices are yours. The last two chapters say what the game expects.

Priority: **1** heard all the time, or painfully absent. **2** clearly better with it. **3** nice.

Nobody has judged the recordings by ear yet. They were picked by title, description, length and licence. Listen before you fall in love.

## 1. How a file gets into the game

| | One-shot in the world | Loop | Bed (rain, city, birds) and interface |
|---|---|---|---|
| Channels | **mono**, otherwise it has no place in the world | mono | stereo is fine |
| Format | OGG Vorbis, quality 6, 44.1 or 48 kHz | same | same |
| Loudness | peak at -1 dBFS | about -15 dBFS RMS | about -15 dBFS RMS |
| Start | no silence, not even 10 ms | ends exactly where it begins | 60 s and more, or people hear the repetition |
| Echo | record dry: the game adds the echo of streets, tunnels and rooms | dry | as it is |

1. Name it like the old file: `godot/assets/sounds/glass.ogg` replaces `glass.wav`. Leave the `.wav` where it is. The `.ogg` wins.
2. **Several versions:** `punch.ogg`, `punch_2.ogg`, `punch_3.ogg` and so on, without a gap in the numbers. The game plays one at random, never the same twice in a row. A name that ends in a number gets a second one: `crash_1_2.ogg`. Steps simply go on: `step_4.ogg`. As soon as there is one recording, the synthetic version is out. Works for everything except loops.
3. Loops loop by themselves. No box to tick.
4. The game changes the pitch of every one-shot by up to 6 per cent, so that ten shots are not ten identical shots.
5. Keep the originals (WAV, uncut) outside the repository. It is public, and it is big enough.

**What needs code.** Replacing an existing sound needs none. Everything in chapter 4 needs a line or two where it happens.

## 2. Sources and licences

| Source | Licence | Credit | Use it for |
|---|---|---|---|
| **[BigSoundBank](https://bigsoundbank.com)**, Joseph Sardin | CC0 ([licences](https://bigsoundbank.com/licenses.html)) | not required | almost everything. 3,500 recordings, one person, one microphone, France |
| **[The Designer's Choice](https://archive.org/search?query=creator%3A%22Nicholas+A.+Judy%22&and%5B%5D=mediatype%3A%22audio%22)**, Nicholas A. Judy, at the Internet Archive | marked CC0, but see below | not required | doors, things, metal, water, shops |
| **[Sonniss GDC bundles](https://sonniss.com/gameaudiogdc)** | royalty-free, commercial use, no resale of the sounds, no AI training | not required | weapons, engines, crashes, jets. Professional, and many gigabytes per year |
| **[Kenney](https://kenney.nl/assets/category:Audio)** | CC0 | not required | interface clicks, footsteps |
| **[Freesound](https://freesound.org)** | **differs per file.** Set the filter to Creative Commons 0 | depends | the one odd thing nobody else has |

**How to get the BigSoundBank files.** The site asks that programs do not collect its sounds, so none were downloaded here. By hand it is quick: free account, open the links below, add to favourites, then "Download favorites" gives you one ZIP with all WAVs ([their guide](https://bigsoundbank.com/articles/download-use-sounds-and-music-f12.html)). Each page linked here was checked: it says CC0. A few others on the site are for personal use only. If it helps the game, [send the man some money](https://bigsoundbank.com/donation.html).

**About The Designer's Choice.** Most collections carry the CC0 mark; Foley, Footsteps and Food carry none, only the text "royalty-free, personal and commercial". Each also contains a `License.txt` that is stricter than CC0: games are allowed, reselling the sounds is not, nor are projects of governments or police forces. Follow the stricter text and you are safe either way. Do not put the raw files into the repository as a collection. Only files that name the recorder in the title are listed here. A dozen of them clip; `docs/audio-cues.xlsx` says which. Some others are called "Old Recording" or "Classic Universal Studios", and no licence of his covers those.

**Do not use**

- **BBC Sound Effects.** Free for private and educational use. A game that costs money needs a paid licence.
- Anything "free" on YouTube, and archive.org uploads of old commercial libraries. Somebody owns those.
- From BigSoundBank: phone ringtones, the SNCF jingle, laser swords, the famous film scream, the carillon that plays a film theme. The recording is free. The tune, or the trouble, is not.
- NonCommercial (NC) licences. Steam is commercial, even if nobody buys it.

**Keep a list.** File, source, link, author, licence, date. One line each, from the first day. `docs/audio-cues.xlsx` has columns for it. Valve does not ask. The one person who does will ask two years later.

## 3. The 65 sounds that exist: replace these

All in `godot/assets/sounds/`. Numbers are pages at BigSoundBank, titles are files by The Designer's Choice.

### Engines and vehicles (loops)

| Sound | Heard at | Prio | Recordings | Note |
|---|---|---|---|---|
| `engine_car` | Player and traffic: cars; also motorcycle (pitch x1.5) and speedboat | **1** | [0291](https://bigsoundbank.com/s0291.html) [0290](https://bigsoundbank.com/s0290.html) [0966](https://bigsoundbank.com/s0966.html) [0600](https://bigsoundbank.com/s0600.html) [0534](https://bigsoundbank.com/s0534.html)<br>[Start, Idle, Toyota Highlander](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/CAR/VEHCar-Samsung%20Galaxy%20Smartphone%2C%20CU_Start%2C%20Idle%2C%20Toyota%20Highlander_Nicholas%20Judy_TDC.wav)<br>[Toyota Highlander, Revving](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/CAR/VEHCar-Tascam%20DR05%20Recorder_Toyota%20Highlander%2C%20Revving_The%20Designer%27s%20Choice_GNRL2.wav) | The most heard sound in the game. Needs a held rev, not an acceleration. See "Engines" below. |
| `engine_diesel` | Van, truck, bus | **1** | [1145](https://bigsoundbank.com/s1145.html) [1442](https://bigsoundbank.com/s1442.html) [1443](https://bigsoundbank.com/s1443.html) [0967](https://bigsoundbank.com/s0967.html) | 1145 is a held diesel van. Cut two steady seconds. |
| `roll` | Tyres and air, own car; pass-by of others | **1** | [0505](https://bigsoundbank.com/s0505.html) [3099](https://bigsoundbank.com/s3099.html) [3098](https://bigsoundbank.com/s3098.html) [3097](https://bigsoundbank.com/s3097.html) [2987](https://bigsoundbank.com/s2987.html)<br>[Toyota Highlander, Pass By](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/GENERIC%20BY/VEHBy-Tascam%20DR05%20Recorder%2C%20CU_Toyota%20Highlander%2C%20Pass%20By_The%20Designer%27s%20Choice_GNRL2.wav) | Interior recordings at 50, 80 and 90 km/h. |
| `skid` | Tyres sliding, volume by slip | **1** | [2368](https://bigsoundbank.com/s2368.html) [2369](https://bigsoundbank.com/s2369.html) [2370](https://bigsoundbank.com/s2370.html) [2371](https://bigsoundbank.com/s2371.html) [0500](https://bigsoundbank.com/s0500.html)<br>[Tires, Screeching, Simulation, Hot Water Bottle Thru Tiles](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/SKID/VEHSkid-Samsung%20Galaxy%20Smartphone%2C%20CU_Tires%2C%20Screeching%2C%20Simulation%2C%20Hot%20Water%20Bottle%20Thru%20Tiles_Nicholas%20Judy_TDC.wav) | Loop needs an even squeal: 0500 has 17 to choose from. |
| `engine_tank` | Tank | **2** | [2147](https://bigsoundbank.com/s2147.html) [2151](https://bigsoundbank.com/s2151.html) [2149](https://bigsoundbank.com/s2149.html) | Excavator engine plus rubber track pass, two octaves of imagination. |
| `rotor` | Police and roof helicopters | **2** | [0264](https://bigsoundbank.com/s0264.html) [0263](https://bigsoundbank.com/s0263.html) [2732](https://bigsoundbank.com/s2732.html) | 0264 is outside, 0263 inside. |
| `siren_hilo` | Police, fire, ambulance: Germany and most of Europe | **2** | [1464](https://bigsoundbank.com/s1464.html) [2030](https://bigsoundbank.com/s2030.html) [0886](https://bigsoundbank.com/s0886.html) | The recordings are French, some with another interval. The synthetic one plays 440 and 585 Hz, which is right for Germany. Keep it or record a real one. |
| `siren_wail` | Same, for US, CA, AU, NZ, GB, IE | **2** | [Police Siren, Going Off](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/SIREN/VEHSirn-Samsung%20Galaxy%20Smartphone_Police%20Siren%2C%20Going%20Off_Nicholas%20Judy_TDC.wav) | American, as it should be. |
| `rail` | Trains, underground | **2** | [3416](https://bigsoundbank.com/s3416.html) [3341](https://bigsoundbank.com/s3341.html) [1062](https://bigsoundbank.com/s1062.html) [0092](https://bigsoundbank.com/s0092.html) [3596](https://bigsoundbank.com/s3596.html) | Take the steady middle of a pass, no horn. |
| `tram` | Trams; also the e-scooter | **2** | [3539](https://bigsoundbank.com/s3539.html) [3541](https://bigsoundbank.com/s3541.html) [3372](https://bigsoundbank.com/s3372.html) [3538](https://bigsoundbank.com/s3538.html) | 3538 and 3540 have the start-up whine. |
| `sleigh` | Santa sleigh | **3** | [0585](https://bigsoundbank.com/s0585.html) [1124](https://bigsoundbank.com/s1124.html)<br>[Sleigh Bells Jingling, Fast, Looped](https://archive.org/download/Designers-Choice-Collection-Bells/BELLS/HANDBELL/BELLHand-Samsung%20Galaxy%20Smartphone%2C%20CU_Sleigh%20Bells%20Jingling%2C%20Fast%2C%20Looped_Nicholas%20Judy_TDC.wav) |  |

### Weather, water, places (loops)

| Sound | Heard at | Prio | Recordings | Note |
|---|---|---|---|---|
| `city` | Bed of the streets by day | **1** | [2722](https://bigsoundbank.com/s2722.html) [0608](https://bigsoundbank.com/s0608.html) [1713](https://bigsoundbank.com/s1713.html) [3030](https://bigsoundbank.com/s3030.html) | 8 s repeats audibly. Use 60 s or more. French voices are in it: choose a stretch without words. |
| `rain` | Rain bed | **1** | [1289](https://bigsoundbank.com/s1289.html) [1290](https://bigsoundbank.com/s1290.html) [1019](https://bigsoundbank.com/s1019.html)<br>[Heavy](https://archive.org/download/Designers-Choice-Collection-Rain/RAIN/GENERAL/RAIN-Samsung%20Galaxy%20Smartphone%2C%20CU_Heavy_Nicholas%20Judy_TDC.wav) | Without thunder: the game adds its own. |
| `fire` | Burning cars, bushes, people | **1** | [0987](https://bigsoundbank.com/s0987.html) [0988](https://bigsoundbank.com/s0988.html) [0989](https://bigsoundbank.com/s0989.html) [0031](https://bigsoundbank.com/s0031.html)<br>[Campfire Crackling](https://archive.org/download/Designers-Choice-Collection-Fire/FIRE/BURNING/FIREBurn-Samsung%20Galaxy%20Smartphone%2C%20CU_Campfire%20Crackling_Nicholas%20Judy_TDC.wav) |  |
| `phone` | Ringing phone booth: where jobs come from | **1** | [3364](https://bigsoundbank.com/s3364.html) [3365](https://bigsoundbank.com/s3365.html) [3302](https://bigsoundbank.com/s3302.html) | 3364 and 3365 are a real phone booth. Do not take any phone maker's ringtone. |
| `birds` | Day, green areas | **2** | [3575](https://bigsoundbank.com/s3575.html) [0999](https://bigsoundbank.com/s0999.html) [0100](https://bigsoundbank.com/s0100.html) [1906](https://bigsoundbank.com/s1906.html) | Not the American collection: a blue jay in Stuttgart is noticed by exactly the wrong people. |
| `crickets` | Night, summer | **2** | [1020](https://bigsoundbank.com/s1020.html) [0425](https://bigsoundbank.com/s0425.html) [3187](https://bigsoundbank.com/s3187.html)<br>[Crickets, Evening](https://archive.org/download/Designers-Choice-Collection-Ambiences/AMBIENCES/INSECT/AMBInsc-Samsung%20Galaxy%20Smartphone%2C%20CU_Crickets%2C%20Evening_Nicholas%20Judy_TDC.wav) |  |
| `wind` | Height, speed, helicopter; low pitched as underground bed | **2** | [0904](https://bigsoundbank.com/s0904.html) [0146](https://bigsoundbank.com/s0146.html) [1450](https://bigsoundbank.com/s1450.html)<br>[Thru Trees, Rustling, Faint Crickets](https://archive.org/download/Designers-Choice-Collection-Wind/WIND/VEGETATION/WINDVege-Samsung%20Galaxy%20Smartphone%2C%20CU_Thru%20Trees%2C%20Rustling%2C%20Faint%20Crickets_Nicholas%20Judy_TDC.wav) |  |
| `water` | Broken hydrants, boats, shores | **2** | [0507](https://bigsoundbank.com/s0507.html) [2754](https://bigsoundbank.com/s2754.html) [1522](https://bigsoundbank.com/s1522.html)<br>[Water Hose, Jet Mode](https://archive.org/download/Designers-Choice-Collection-Water/WATER/SPRAY/WATRSpray-Samsung%20Galaxy%20Smartphone%2C%20MCU_Water%20Hose%2C%20Jet%20Mode_Nicholas%20Judy_TDC.wav)<br>[Water Gutter](https://archive.org/download/Designers-Choice-Collection-Water/WATER/FLOW/WATRFlow-Samsung%20Galaxy%20Smartphone%2C%20CU_Water%20Gutter_Nicholas%20Judy_TDC.wav) | Hydrant and boat should become two sounds. |

### Weapons (one-shots)

| Sound | Heard at | Prio | Recordings | Note |
|---|---|---|---|---|
| `shot` | Pistol | **1** | [0437](https://bigsoundbank.com/s0437.html) [0438](https://bigsoundbank.com/s0438.html) | Own shot, own tail: layer dry shot plus street echo. |
| `smg` | Sub-machine gun, per bullet | **1** | [0437](https://bigsoundbank.com/s0437.html) | No free burst found. Shorten 0437 to 120 ms or take it from Sonniss. |
| `rifle` | Rifle | **1** | [0397](https://bigsoundbank.com/s0397.html) | 2853 and 2854 are called rifle, the text says shotgun. |
| `shotgun` | Shotgun | **1** | [2853](https://bigsoundbank.com/s2853.html) [2854](https://bigsoundbank.com/s2854.html) [0532](https://bigsoundbank.com/s0532.html) |  |
| `punch` | Fist, kick, bat hitting | **1** | [2459](https://bigsoundbank.com/s2459.html) [2460](https://bigsoundbank.com/s2460.html) [2461](https://bigsoundbank.com/s2461.html) [2462](https://bigsoundbank.com/s2462.html) [2463](https://bigsoundbank.com/s2463.html) [2464](https://bigsoundbank.com/s2464.html)<br>[Boxing Glove Hits](https://archive.org/download/Designers-Choice-Collection-Fight/FIGHT/IMPACT/FGHTImpt-Samsung%20Galaxy%20Smartphone%2C%20CU_Boxing%20Glove%20Hits_Nicholas%20Judy_TDC.wav)<br>[Smacks, Hand](https://archive.org/download/Designers-Choice-Collection-Fight/FIGHT/IMPACT/FGHTImpt-Blue%20Snowball%20Microphone%2C%20CU_Smacks%2C%20Hand_The%20Designer%27s%20Choice_GNRL2.wav) | Ten punches, one series: ideal for variants. |
| `explosion` | Cars, rockets, grenades; fireworks at high pitch | **1** | [1808](https://bigsoundbank.com/s1808.html) [1807](https://bigsoundbank.com/s1807.html) [1023](https://bigsoundbank.com/s1023.html) | Layer: 1808 for the bang, 1023 for the distance, thunder for the weight. |
| `launch` | Rocket launcher, present cannon, fireworks | **2** | [1807](https://bigsoundbank.com/s1807.html)<br>[Skyrockets Whistling, Reverberant](https://archive.org/download/Designers-Choice-Collection-Fireworks/FIREWORKS/RECREATIONAL/FRWKRec-Blue%20Snowball%20Microphone%2C%20CU_Skyrockets%20Whistling%2C%20Reverberant_Nicholas%20Judy_TDC.wav) | Three things, one sound. |
| `flame` | Flamethrower | **2** | [0048](https://bigsoundbank.com/s0048.html) [0162](https://bigsoundbank.com/s0162.html)<br>[Aerosol Can](https://archive.org/download/Designers-Choice-Collection-Air/AIR/HISS/AIRHiss-Blue%20Snowball%20Microphone%2C%20CU_Aerosol%20Can_Nicholas%20Judy_TDC.wav)<br>[Gas Stove, Ignite](https://archive.org/download/Designers-Choice-Collection-Fire/FIRE/IGNITE/FIREIgn-Samsung%20Galaxy%20Smartphone_Gas%20Stove%2C%20Ignite_Nicholas%20Judy_TDC.wav) | Aerosol plus fire. |
| `swing` | Fist, bat, throwing | **2** | [2962](https://bigsoundbank.com/s2962.html) [2961](https://bigsoundbank.com/s2961.html)<br>[Swishes, Big, Low](https://archive.org/download/Designers-Choice-Collection-Swooshes/SWOOSHES/SWISH/SWSH-Blue%20Snowball%20Microphone%2C%20CU_Swishes%2C%20Big%2C%20Low_Nicholas%20Judy_TDC.wav)<br>[Stick, Small, Swishes, X4](https://archive.org/download/Designers-Choice-Collection-Swooshes/SWOOSHES/SWISH/SWSH-Blue%20Snowball%20Microphone%2C%20CU_Stick%2C%20Small%2C%20Swishes%2C%20X4_Nicholas%20Judy_TDC.wav) |  |
| `cannon` | Tank cannon | **2** | [1808](https://bigsoundbank.com/s1808.html) [1807](https://bigsoundbank.com/s1807.html) | A gun that scares birds, recorded at 10 and 150 m. |
| `hit_metal` | Bullet on metal, trailer coupling, cameras | **2** | [0530](https://bigsoundbank.com/s0530.html)<br>[Air Conditioner Hit](https://archive.org/download/Designers-Choice-Collection-Metal/METAL/IMPACT/METLImpt-Samsung%20Galaxy%20Smartphone%2C%20CU_Air%20Conditioner%20Hit_Nicholas%20Judy_TDC.wav)<br>[Back Porch Railing Hit 01](https://archive.org/download/Designers-Choice-Collection-Metal/METAL/IMPACT/METLImpt-Samsung%20Galaxy%20Smartphone%2C%20CU_Back%20Porch%20Railing%20Hit%2001_Nicholas%20Judy_TDC.wav) |  |

### Impacts and things (one-shots)

| Sound | Heard at | Prio | Recordings | Note |
|---|---|---|---|---|
| `crash_1` | Bump, below 7 m/s | **1** | [1772](https://bigsoundbank.com/s1772.html) [1773](https://bigsoundbank.com/s1773.html)<br>[Sign, Hit](https://archive.org/download/Designers-Choice-Collection-Metal/METAL/IMPACT/METLImpt-Samsung%20Galaxy%20Smartphone%2C%20CU_Sign%2C%20Hit_Nicholas%20Judy_TDC.wav)<br>[Giant Tub](https://archive.org/download/Designers-Choice-Collection-Metal/METAL/IMPACT/METLImpt-Samsung%20Galaxy%20Smartphone%2C%20CU_Giant%20Tub_Nicholas%20Judy_TDC.wav) |  |
| `crash_2` | Crash, 7 to 15 m/s | **1** | [1774](https://bigsoundbank.com/s1774.html) [1776](https://bigsoundbank.com/s1776.html)<br>[Hubcap, Drop, Spin](https://archive.org/download/Designers-Choice-Collection-Metal/METAL/IMPACT/METLImpt-Samsung%20Galaxy%20Smartphone%2C%20CU_Hubcap%2C%20Drop%2C%20Spin_Nicholas%20Judy_TDC.wav) | Layer sheet metal, plastic, glass. |
| `crash_3` | Crash above 15 m/s | **1** | [1778](https://bigsoundbank.com/s1778.html) [1777](https://bigsoundbank.com/s1777.html) [0387](https://bigsoundbank.com/s0387.html)<br>[Sledgehammer, Two Shovels, Hubcap](https://archive.org/download/Designers-Choice-Collection-Metal/METAL/IMPACT/METLImpt-Samsung%20Galaxy%20Smartphone%2C%20CU_Sledgehammer%2C%20Two%20Shovels%2C%20Hubcap_Nicholas%20Judy_TDC.wav) | No clean car crash found that is certainly free. Build it in layers, or Sonniss. |
| `glass` | Windows, windscreens; also the molotov | **1** | [0148](https://bigsoundbank.com/s0148.html) [0771](https://bigsoundbank.com/s0771.html) [0387](https://bigsoundbank.com/s0387.html) |  |
| `body` | Every fall and every person hit by a car | **1** | [2452](https://bigsoundbank.com/s2452.html) [2453](https://bigsoundbank.com/s2453.html) [2454](https://bigsoundbank.com/s2454.html) [2455](https://bigsoundbank.com/s2455.html) [2456](https://bigsoundbank.com/s2456.html)<br>[Bodyfall, On Grass](https://archive.org/download/Designers-Choice-Collection-Fight/FIGHT/BODYFALL/FGHTBf-Samsung%20Galaxy%20Smartphone%2C%20CU_Bodyfall%2C%20On%20Grass_Nicholas%20Judy_TDC.wav)<br>[Bodyfall, Snow](https://archive.org/download/Designers-Choice-Collection-Fight/FIGHT/BODYFALL/FGHTBf-Samsung%20Galaxy%20Smartphone%2C%20CU_Bodyfall%2C%20Snow_Nicholas%20Judy_TDC.wav) | Five recordings of one kind: variants. |
| `door_open` | EVERY door: cars, houses, shops, trams | **1** | [1524](https://bigsoundbank.com/s1524.html) [1526](https://bigsoundbank.com/s1526.html)<br>[Car Door, Open](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/DOOR/VEHDoor-Samsung%20Galaxy%20Smartphone_Car%20Door%2C%20Open_Nicholas%20Judy_TDC.wav) | Car only. See the missing doors. |
| `door_shut` | Same | **1** | [0971](https://bigsoundbank.com/s0971.html) [1276](https://bigsoundbank.com/s1276.html)<br>[Car Door, Close](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/DOOR/VEHDoor-Samsung%20Galaxy%20Smartphone_Car%20Door%2C%20Close_Nicholas%20Judy_TDC.wav) |  |
| `horn_car` | Cars, impatient traffic | **1** | [0258](https://bigsoundbank.com/s0258.html) [0257](https://bigsoundbank.com/s0257.html) [0850](https://bigsoundbank.com/s0850.html) [0969](https://bigsoundbank.com/s0969.html) [3504](https://bigsoundbank.com/s3504.html)<br>[Toyota Highlander, Honking, Various, Outdoors](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/HORN/VEHHorn-Samsung%20Galaxy%20Smartphone%2C%20CU_Toyota%20Highlander%2C%20Honking%2C%20Various%2C%20Outdoors_Nicholas%20Judy_TDC.wav) | Several horns, one per car type. |
| `tram_bell` | Tram, underground; level crossing; bicycle and scooter at pitch 2.3 | **1** | [0899](https://bigsoundbank.com/s0899.html)<br>[Rope Hung Bell, Ringing](https://archive.org/download/Designers-Choice-Collection-Bells/BELLS/LARGE/BELLLrg-Samsung%20Galaxy%20Smartphone%2C%20CU_Rope%20Hung%20Bell%2C%20Ringing_Nicholas%20Judy_TDC.wav) | 0899 is a level crossing. A tram gong: record it, stop by stop, on any city street. |
| `pole` | Lamp posts, signs, dents | **2** | [1771](https://bigsoundbank.com/s1771.html) [1108](https://bigsoundbank.com/s1108.html)<br>[Pipe, Drop](https://archive.org/download/Designers-Choice-Collection-Metal/METAL/IMPACT/METLImpt-Samsung%20Galaxy%20Smartphone%2C%20CU_Pipe%2C%20Drop_Nicholas%20Judy_TDC.wav)<br>[Back Porch Railing Hit 02](https://archive.org/download/Designers-Choice-Collection-Metal/METAL/IMPACT/METLImpt-Samsung%20Galaxy%20Smartphone%2C%20CU_Back%20Porch%20Railing%20Hit%2002_Nicholas%20Judy_TDC.wav) |  |
| `splash` | Falling into water, fire hose | **2** | [1519](https://bigsoundbank.com/s1519.html) [1520](https://bigsoundbank.com/s1520.html) [1521](https://bigsoundbank.com/s1521.html)<br>[Water, Jump In, Splash](https://archive.org/download/Designers-Choice-Collection-Water/WATER/SPLASH/WATRSplsh-Samsung%20Galaxy%20Smartphone%2C%20CU_Water%2C%20Jump%20In%2C%20Splash_Nicholas%20Judy_TDC.wav) |  |
| `starter` | Starting the engine | **2** | [0189](https://bigsoundbank.com/s0189.html) [0966](https://bigsoundbank.com/s0966.html) [0967](https://bigsoundbank.com/s0967.html)<br>[Start, Idle, Toyota Highlander](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/CAR/VEHCar-Samsung%20Galaxy%20Smartphone%2C%20CU_Start%2C%20Idle%2C%20Toyota%20Highlander_Nicholas%20Judy_TDC.wav) |  |
| `horn_big` | Bus, truck, tank, locomotive | **2** | [2721](https://bigsoundbank.com/s2721.html) [3594](https://bigsoundbank.com/s3594.html) [3593](https://bigsoundbank.com/s3593.html) [1827](https://bigsoundbank.com/s1827.html) | Locomotive needs its own. |
| `pickup` | Cash, weapons, presents, robbery | **2** | [0193](https://bigsoundbank.com/s0193.html) [0339](https://bigsoundbank.com/s0339.html)<br>[Keys Jingling](https://archive.org/download/Designers-Choice-Collection-Objects/OBJECTS/KEYS/OBJKey-Blue%20Snowball%20Microphone%2C%20CU_Keys%20Jingling_Nicholas%20Judy_TDC.wav) |  |
| `oar` | Rowing boat | **3** | [1514](https://bigsoundbank.com/s1514.html) [1513](https://bigsoundbank.com/s1513.html) | 1514 is a minute of rowing: cut single strokes. |

### People and animals (one-shots)

| Sound | Heard at | Prio | Recordings | Note |
|---|---|---|---|---|
| `step_1..step_3` | Walking on anything | **1** | [0514](https://bigsoundbank.com/s0514.html) [1318](https://bigsoundbank.com/s1318.html) [1319](https://bigsoundbank.com/s1319.html)<br>[Footsteps On Concrete](https://archive.org/download/Designers-Choice-Collection-Footsteps/FOOTSTEPS/HUMAN/FEETHmn-Samsung%20Galaxy%20Smartphone%2C%20MCU_Footsteps%20On%20Concrete_Nicholas%20Judy_TDC.wav) | Cut single steps. Three is few: aim for eight. |
| `scream` | Only people on fire | **1** | [2361](https://bigsoundbank.com/s2361.html) | Belongs to the voice recordings. 2361 for the meantime. |
| `step_snow` | Snow; also bushes | **2** | [3363](https://bigsoundbank.com/s3363.html) [2890](https://bigsoundbank.com/s2890.html) [0208](https://bigsoundbank.com/s0208.html)<br>[Footsteps, Snow, Crunchy](https://archive.org/download/Designers-Choice-Collection-Footsteps/FOOTSTEPS/HUMAN/FEETHmn-Samsung%20Galaxy%20Smartphone%2C%20CU_Footsteps%2C%20Snow%2C%20Crunchy_Nicholas%20Judy_TDC.wav) |  |
| `bark` | Dogs | **2** | [2955](https://bigsoundbank.com/s2955.html) [0682](https://bigsoundbank.com/s0682.html) [2353](https://bigsoundbank.com/s2353.html)<br>[Large Dog, Barking](https://archive.org/download/Designers-Choice-Collection-Animals/ANIMALS/DOG/ANMLDog-Samsung%20Galaxy%20Smartphone%2C%20CU_Large%20Dog%2C%20Barking_The%20Designer%27s%20Choice_GNRL1.wav)<br>[Cavalier Poodle, Barking](https://archive.org/download/Designers-Choice-Collection-Animals/ANIMALS/DOG/ANMLDog-Samsung%20Galaxy%20Smartphone%2C%20CU_Cavalier%20Poodle%2C%20Barking_The%20Designer%27s%20Choice_GNRL1.wav) | Big and small dog, separately. |
| `flutter` | Pigeons flying up | **2** | [0840](https://bigsoundbank.com/s0840.html) [0476](https://bigsoundbank.com/s0476.html)<br>[Pigeon, Flap Away, Simulated](https://archive.org/download/Designers-Choice-Collection-Wings/WINGS/BIRD/WINGBird-Blue%20Snowball%20Microphone%2C%20MCU_Pigeon%2C%20Flap%20Away%2C%20Simulated_Nicholas%20Judy_TDC.wav) |  |
| `land` | Landing after a jump | **3** | [0514](https://bigsoundbank.com/s0514.html)<br>[Footsteps On Concrete](https://archive.org/download/Designers-Choice-Collection-Footsteps/FOOTSTEPS/HUMAN/FEETHmn-Samsung%20Galaxy%20Smartphone%2C%20MCU_Footsteps%20On%20Concrete_Nicholas%20Judy_TDC.wav) | Two steps on top of each other. |
| `sleigh_bells` | Santa hit | **3** | [0585](https://bigsoundbank.com/s0585.html)<br>[Sleigh Bells Jingle, Single](https://archive.org/download/Designers-Choice-Collection-Bells/BELLS/HANDBELL/BELLHand-Samsung%20Galaxy%20Smartphone%2C%20CU_Sleigh%20Bells%20Jingle%2C%20Single_Nicholas%20Judy_TDC.wav) |  |

### Interface and thunder (no place, no echo)

| Sound | Heard at | Prio | Recordings | Note |
|---|---|---|---|---|
| `thunder` | Lightning | **2** | [3113](https://bigsoundbank.com/s3113.html) [3115](https://bigsoundbank.com/s3115.html) [3114](https://bigsoundbank.com/s3114.html) [3180](https://bigsoundbank.com/s3180.html)<br>[Lightning, Strike, Booming Thunder Roll](https://archive.org/download/Designers-Choice-Collection-Weather/WEATHER/THUNDER/THUN-Samsung%20Galaxy%20Smartphone%2C%20CU_Lightning%2C%20Strike%2C%20Booming%20Thunder%20Roll_Nicholas%20Judy_TDC.wav) | Without rain. |
| `menu_move`<br>`menu_ok`<br>`menu_back` | Menus | **2** | [Button, Rectangular, Press](https://archive.org/download/Designers-Choice-Collection-Mechanical/MECHANICAL/CLICK/MECHClik-Blue%20Snowball%20Microphone%2C%20CU_Button%2C%20Rectangular%2C%20Press_Nicholas%20Judy_TDC.wav)<br>[Lamp Switch, Click On, Off](https://archive.org/download/Designers-Choice-Collection-Mechanical/MECHANICAL/SWITCH/MECHSwtch-Samsung%20Galaxy%20Smartphone_Lamp%20Switch%2C%20Click%20On%2C%20Off_Nicholas%20Judy_TDC.wav) | A set. Design it, do not collect it: same world as the menu music. |
| `good`<br>`bad`<br>`title` | Banners | **2** | – | Music, one or two seconds each. Yours: same key as the menu theme. |
| `shutter` | Photo mode, speed cameras | **3** | [2391](https://bigsoundbank.com/s2391.html)<br>[Canon DL 9000, Shutter](https://archive.org/download/Designers-Choice-Collection-Communications/COMMUNICATIONS/CAMERA/COMCam-Blue%20Snowball%20Microphone%2C%20CU_Canon%20DL%209000%2C%20Shutter_Nicholas%20Judy_TDC.wav) |  |
| `paper` | The newspaper | **3** | [Magazine, Page Flip](https://archive.org/download/Designers-Choice-Collection-Objects/OBJECTS/BOOK/OBJBook-Samsung%20Galaxy%20Smartphone%2C%20CU_Magazine%2C%20Page%20Flip_Nicholas%20Judy_TDC.wav)<br>[Newspaper, Page Flip](https://archive.org/download/Designers-Choice-Collection-Paper/PAPER/HANDLE/PAPRHndl-Samsung%20Galaxy%20Smartphone%2C%20MCU_Newspaper%2C%20Page%20Flip_Nicholas%20Judy_TDC.wav) |  |
| `type` | Text appearing | **3** | [2842](https://bigsoundbank.com/s2842.html)<br>[Typewriter](https://archive.org/download/Designers-Choice-Collection-Communications/COMMUNICATIONS/TYPEWRITER/COMType-Samsung%20Galaxy%20Smartphone%2C%20CU_Typewriter_Nicholas%20Judy_TDC.wav) | Until there are voices. |
| `click` | Switches, dry weapon, drinks | **3** | [0036](https://bigsoundbank.com/s0036.html)<br>[Light Switch, Button](https://archive.org/download/Designers-Choice-Collection-Mechanical/MECHANICAL/CLICK/MECHClik-Blue%20Snowball%20Microphone%2C%20CU_Light%20Switch%2C%20Button_Nicholas%20Judy_TDC.wav) |  |

## 4. What is missing, and where

62 gaps. "Now" is what the player hears today. The last column says where in `godot/scripts` it would go. The file names are proposals.

### On foot and fighting

| Missing | Now | Prio | Recordings | File | Goes into, note |
|---|---|---|---|---|---|
| Footsteps on wood, tiles, grass, gravel, metal stairs, puddles | concrete everywhere | **1** | [1515](https://bigsoundbank.com/s1515.html) [0376](https://bigsoundbank.com/s0376.html) [0854](https://bigsoundbank.com/s0854.html) [1253](https://bigsoundbank.com/s1253.html) [1117](https://bigsoundbank.com/s1117.html) [0510](https://bigsoundbank.com/s0510.html)<br>[Footsteps, Rocky Surface](https://archive.org/download/Designers-Choice-Collection-Footsteps/FOOTSTEPS/HUMAN/FEETHmn-Samsung%20Galaxy%20Smartphone%2C%20CU_Footsteps%2C%20Rocky%20Surface_Nicholas%20Judy_TDC.wav)<br>[Cold Puddle, Splashes](https://archive.org/download/Designers-Choice-Collection-Footsteps/FOOTSTEPS/HUMAN/FEETHmn-Samsung%20Galaxy%20Smartphone%2C%20CU_Cold%20Puddle%2C%20Splashes_Nicholas%20Judy_TDC.wav) | `step_wood_`<br>`step_grass_`<br>`step_gravel_`<br>`step_metal_`<br>`step_wet_` | player on foot; the ground is known there |
| Reloading, cocking, empty magazine | click or nothing | **1** | [1988](https://bigsoundbank.com/s1988.html) [1989](https://bigsoundbank.com/s1989.html) [1990](https://bigsoundbank.com/s1990.html) [1984](https://bigsoundbank.com/s1984.html) [1985](https://bigsoundbank.com/s1985.html) [1992](https://bigsoundbank.com/s1992.html) | `reload_pistol`<br>`reload_long`<br>`dry` | weapons.gd. Pistol is complete. Long guns: Sonniss. |
| Footsteps of other people | silence | **2** | [0093](https://bigsoundbank.com/s0093.html) [0094](https://bigsoundbank.com/s0094.html)<br>[Joggers, Two, Run By](https://archive.org/download/Designers-Choice-Collection-Footsteps/FOOTSTEPS/HUMAN/FEETHmn-Samsung%20Galaxy%20Smartphone%2C%20CU_Joggers%2C%20Two%2C%20Run%20By_Nicholas%20Judy_TDC.wav) | `step_*` | peds.gd; nearest three only |
| Bullet passing, ricochet | silence | **2** | – | `whiz`<br>`ricochet` | weapons.gd: shots at the player. Nothing certainly free found. Sonniss. |
| Shots far away | quieter shot | **2** | [1023](https://bigsoundbank.com/s1023.html) [1806](https://bigsoundbank.com/s1806.html) | `shot_far` | sound.gd: by distance. Distant thud instead of a quiet bang. |
| Bat hitting | punch | **2** | [1084](https://bigsoundbank.com/s1084.html)<br>[Board Hits](https://archive.org/download/Designers-Choice-Collection-Wood/WOOD/IMPACT/WOODImpt-Samsung%20Galaxy%20Smartphone%2C%20CU_Board%20Hits_Nicholas%20Judy_TDC.wav) | `bat_hit` | fists |
| Kick, push, clothes | punch, nothing | **2** | [2467](https://bigsoundbank.com/s2467.html) [2468](https://bigsoundbank.com/s2468.html)<br>[Swish, Impact, Fight](https://archive.org/download/Designers-Choice-Collection-Cloth/CLOTH/IMPACT/CLOTHImpt-Samsung%20Galaxy%20Smartphone%2C%20CU_Swish%2C%20Impact%2C%20Fight_Nicholas%20Judy_TDC.wav)<br>[Glove Slap](https://archive.org/download/Designers-Choice-Collection-Cloth/CLOTH/IMPACT/CLOTHImpt-Blue%20Snowball%20Microphone%2C%20CU_Glove%20Slap_Nicholas%20Judy_TDC.wav) | `kick`<br>`shove` | fists |
| Molotov: lighting, breaking, catching fire | glass plus high explosion | **2** | [0049](https://bigsoundbank.com/s0049.html) [1271](https://bigsoundbank.com/s1271.html) [0148](https://bigsoundbank.com/s0148.html)<br>[Lighter, Try To Light](https://archive.org/download/Designers-Choice-Collection-Fire/FIRE/IGNITE/FIREIgn-Samsung%20Galaxy%20Smartphone%2C%20CU_Lighter%2C%20Try%20To%20Light_The%20Designer%27s%20Choice_GNRL1.wav)<br>[Match Strike](https://archive.org/download/Designers-Choice-Collection-Fire/FIRE/IGNITE/FIREIgn-Samsung%20Galaxy%20Smartphone%2C%20CU_Match%20Strike_Nicholas%20Judy_TDC.wav) | `molotov` | weapons.gd |
| Swimming, drowning, head under water | splash, then a low pass | **2** | [0150](https://bigsoundbank.com/s0150.html) [3430](https://bigsoundbank.com/s3430.html) [1210](https://bigsoundbank.com/s1210.html)<br>[Bathtub Bubbles](https://archive.org/download/Designers-Choice-Collection-Water/WATER/BUBBLES/WATRBubl-Samsung%20Galaxy%20Smartphone%2C%20CU_Bathtub%20Bubbles_Nicholas%20Judy_TDC.wav)<br>[Swirling, Bunch Of Clattering](https://archive.org/download/Designers-Choice-Collection-Water/WATER/MOVEMENT/WATRMvmt-Blue%20Snowball%20Microphone%2C%20CU_Swirling%2C%20Bunch%20Of%20Clattering_Nicholas%20Judy_TDC.wav) | `swim`<br>`drown`<br>`underwater`<br>loop | player in the water |
| Shell cases on the ground | silence | **3** | [1355](https://bigsoundbank.com/s1355.html) [1356](https://bigsoundbank.com/s1356.html) [1357](https://bigsoundbank.com/s1357.html) [1361](https://bigsoundbank.com/s1361.html) [1362](https://bigsoundbank.com/s1362.html) [1367](https://bigsoundbank.com/s1367.html) | `shell` | weapons.gd. Free, and nobody else will thank you for it. |
| Grenade: pin, bounce | silence | **3** | [1108](https://bigsoundbank.com/s1108.html)<br>[Bolt, Drop](https://archive.org/download/Designers-Choice-Collection-Metal/METAL/IMPACT/METLImpt-Blue%20Snowball%20Microphone%2C%20CU_Bolt%2C%20Drop_Nicholas%20Judy_TDC.wav) | `grenade_pin`<br>`grenade_bounce` | weapons.gd |
| Out of breath, heart at low health | silence | **3** | [1103](https://bigsoundbank.com/s1103.html) [1345](https://bigsoundbank.com/s1345.html) [1930](https://bigsoundbank.com/s1930.html) | `breath`<br>`heart`<br>loop | player |
| Ears ringing after an explosion | silence | **3** | [1388](https://bigsoundbank.com/s1388.html) | `tinnitus` | fx explosion near the player. One file, big effect. Quiet, please. |

### Vehicles

| Missing | Now | Prio | Recordings | File | Goes into, note |
|---|---|---|---|---|---|
| Motorcycle engine | car engine at pitch 1.5 | **1** | [0281](https://bigsoundbank.com/s0281.html) [0603](https://bigsoundbank.com/s0603.html) [0884](https://bigsoundbank.com/s0884.html) [0906](https://bigsoundbank.com/s0906.html)<br>[Motorcycle, Pass By](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/MOTORCYCLE/VEHMoto-Samsung%20Galaxy%20Smartphone_Motorcycle%2C%20Pass%20By_Nicholas%20Judy_TDC.wav) | `engine_moto`<br>loop | Sound.engine_of |
| Bicycle: chain, freewheel, brakes | silence | **1** | [0140](https://bigsoundbank.com/s0140.html) [1282](https://bigsoundbank.com/s1282.html) [1087](https://bigsoundbank.com/s1087.html) [1088](https://bigsoundbank.com/s1088.html) | `bike_roll`<br>`bike_brake`<br>loop | Sound.engine_of returns "". 0140 is a spinning wheel, one minute. |
| Bicycle bell | tram bell at pitch 2.3 | **1** | [0275](https://bigsoundbank.com/s0275.html) [0028](https://bigsoundbank.com/s0028.html) [1042](https://bigsoundbank.com/s1042.html) [1102](https://bigsoundbank.com/s1102.html)<br>[Bicycle, Ring](https://archive.org/download/Designers-Choice-Collection-Bells/BELLS/MISC/BELLMisc-Samsung%20Galaxy%20Smartphone%2C%20CU_Bicycle%2C%20Ring_Nicholas%20Judy_TDC.wav) | `bell_bike` | Sound.horn |
| E-scooter motor | tram | **2** | [Car, RC, Motor](https://archive.org/download/Designers-Choice-Collection-Toys/TOYS/MECHANICAL/TOYMech-Blue%20Snowball%20Microphone%2C%20CU_Car%2C%20RC%2C%20Motor_Nicholas%20Judy_TDC.wav)<br>[Servo Motor, Desk, Raise](https://archive.org/download/Designers-Choice-Collection-Motors/MOTORS/SERVO/MOTRSrvo-Samsung%20Galaxy%20Smartphone%2C%20CU_Servo%20Motor%2C%20Desk%2C%20Raise_Nicholas%20Judy_TDC.wav) | `engine_scooter`<br>loop | Sound.engine_of. Record one: they are lying around everywhere. |
| Boat motor | car engine | **2** | [0697](https://bigsoundbank.com/s0697.html) [0696](https://bigsoundbank.com/s0696.html) | `engine_boat`<br>loop | Sound.engine_of. Ferry, too big. Record or Sonniss. |
| Tyres on gravel, grass, snow, wet road | roll | **2** | [1284](https://bigsoundbank.com/s1284.html) [1285](https://bigsoundbank.com/s1285.html) [0574](https://bigsoundbank.com/s0574.html) | `roll_gravel`<br>`roll_wet`<br>`roll_snow`<br>loop | sound.gd, own car. 0574: truck on a wet road. |
| Gear shift, handbrake | silence | **2** | [3100](https://bigsoundbank.com/s3100.html) [3101](https://bigsoundbank.com/s3101.html) [3103](https://bigsoundbank.com/s3103.html) [3104](https://bigsoundbank.com/s3104.html) [3510](https://bigsoundbank.com/s3510.html)<br>[Parking, Set or Release, Fast](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/BRAKE/VEHBrake-Samsung%20Galaxy%20Smartphone%2C%20CU_Parking%2C%20Set%20or%20Release%2C%20Fast_Nicholas%20Judy_TDC.wav) | `gear`<br>`handbrake` | sound.gd: revs() knows the gear |
| Rain on the car roof | street rain | **2** | [1293](https://bigsoundbank.com/s1293.html) [1294](https://bigsoundbank.com/s1294.html) [1297](https://bigsoundbank.com/s1297.html)<br>[On Car Roof](https://archive.org/download/Designers-Choice-Collection-Rain/RAIN/GLASS/RAINGlas-Samsung%20Galaxy%20Smartphone%2C%20CU_On%20Car%20Roof_Nicholas%20Judy_TDC.wav)<br>[Rainy Night In Car](https://archive.org/download/Designers-Choice-Collection-Rain/RAIN/INTERIOR/RAINInt-Samsung%20Galaxy%20Smartphone%2C%20CU_Rainy%20Night%20In%20Car_Nicholas%20Judy_TDC.wav) | `rain_roof`<br>loop | acoustics.gd: inside a car. Best ratio of effort to atmosphere on this list. |
| Car alarm after a hit | silence | **2** | – | `car_alarm`<br>loop | parked cars that are hit. Take horn_car, twice a second, for 20 s. That is what a car alarm is. |
| Aeroplanes over airport | silence | **2** | [3004](https://bigsoundbank.com/s3004.html) [3005](https://bigsoundbank.com/s3005.html) [2478](https://bigsoundbank.com/s2478.html) [0501](https://bigsoundbank.com/s0501.html) | `plane`<br>loop | airport tiles. Propeller only. Jets: Sonniss. |
| Train passing at speed, horn of the locomotive | rail, bus horn | **2** | [3415](https://bigsoundbank.com/s3415.html) [3339](https://bigsoundbank.com/s3339.html) [0120](https://bigsoundbank.com/s0120.html) | `train_pass`<br>`horn_loco` | trains. 3415 begins with the horn. |
| Indicator, wipers | silence | **3** | [3110](https://bigsoundbank.com/s3110.html) [3108](https://bigsoundbank.com/s3108.html) [3112](https://bigsoundbank.com/s3112.html) [3111](https://bigsoundbank.com/s3111.html)<br>[Windshield Wipers, Interior](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/MECHANISM/VEHMech-Samsung%20Galaxy%20Smartphone%2C%20CU_Windshield%20Wipers%2C%20Interior_Nicholas%20Judy_TDC.wav) | `blinker`<br>`wipers`<br>loop | own car only |
| Reversing beeper of trucks and buses | silence | **3** | [2984](https://bigsoundbank.com/s2984.html) [1298](https://bigsoundbank.com/s1298.html) [1913](https://bigsoundbank.com/s1913.html)<br>[Single, Generic](https://archive.org/download/Designers-Choice-Collection-Beeps/BEEPS/GENERAL/BEEP-Samsung%20Galaxy%20Smartphone%2C%20CU_Single%2C%20Generic_The%20Designer%27s%20Choice_GNRL1.wav) | `beeper`<br>loop | traffic. 2984 loops already. |
| Loose bonnet, dragging bumper, flat tyre | silence | **3** | [1486](https://bigsoundbank.com/s1486.html) [0756](https://bigsoundbank.com/s0756.html)<br>[Movements, Squeaks, Squeals](https://archive.org/download/Designers-Choice-Collection-Metal/METAL/FRICTION/METLFric-Samsung%20Galaxy%20Smartphone%2C%20CU_Movements%2C%20Squeaks%2C%20Squeals_Nicholas%20Judy_TDC.wav) | `rattle`<br>`drag`<br>loop | damage model |
| Pulling the driver out | door, body | **3** | [Swish, Impact, Fight](https://archive.org/download/Designers-Choice-Collection-Cloth/CLOTH/IMPACT/CLOTHImpt-Samsung%20Galaxy%20Smartphone%2C%20CU_Swish%2C%20Impact%2C%20Fight_Nicholas%20Judy_TDC.wav)<br>[Seatbelt, Click, Release, Zuzzes](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/MECHANISM/VEHMech-Samsung%20Galaxy%20Smartphone%2C%20CU_Seatbelt%2C%20Click%2C%20Release%2C%20Zuzzes_Nicholas%20Judy_TDC.wav) | `carjack` | entering. Plus a voice. |

### Doors, shops, interiors

| Missing | Now | Prio | Recordings | File | Goes into, note |
|---|---|---|---|---|---|
| House door | car door | **1** | [1702](https://bigsoundbank.com/s1702.html) [1703](https://bigsoundbank.com/s1703.html) [1704](https://bigsoundbank.com/s1704.html) [1705](https://bigsoundbank.com/s1705.html)<br>[Close, Reverberant](https://archive.org/download/Designers-Choice-Collection-Doors/DOORS/WOOD/DOORWood-Samsung%20Galaxy%20Smartphone%2C%20CU_Close%2C%20Reverberant_Nicholas%20Judy_TDC.wav)<br>[Front, Open, Close, Squeaks](https://archive.org/download/Designers-Choice-Collection-Doors/DOORS/WOOD/DOORWood-Samsung%20Galaxy%20Smartphone%2C%20CU_Front%2C%20Open%2C%20Close%2C%20Squeaks_Nicholas%20Judy_TDC.wav) | `door_house` | interiors: entering |
| Shop door with bell | car door | **1** | [3046](https://bigsoundbank.com/s3046.html)<br>[Shop, Open, Close, Bells Jingle](https://archive.org/download/Designers-Choice-Collection-Doors/DOORS/WOOD/DOORWood-Samsung%20Galaxy%20Smartphone%2C%20CU_Shop%2C%20Open%2C%20Close%2C%20Bells%20Jingle_Nicholas%20Judy_TDC.wav) | `door_shop` | shops. Exactly what is written on it. |
| Tram, bus and train doors, warning tone | car door | **1** | [2153](https://bigsoundbank.com/s2153.html) [2967](https://bigsoundbank.com/s2967.html) [0909](https://bigsoundbank.com/s0909.html) | `door_train`<br>`chime_doors` | stations, stops. 2153 and 2967 are Paris. Fine for a prototype, record your own for Stuttgart. |
| Cash register, card payment | pickup | **1** | [1417](https://bigsoundbank.com/s1417.html) [3527](https://bigsoundbank.com/s3527.html) [0579](https://bigsoundbank.com/s0579.html)<br>[Credit or Debit Card, Swipe Thru Machine](https://archive.org/download/Designers-Choice-Collection-Machines/MACHINES/MISC/MACHMisc-Samsung%20Galaxy%20Smartphone%2C%20CU_Credit%20or%20Debit%20Card%2C%20Swipe%20Thru%20Machine_Nicholas%20Judy_TDC.wav)<br>[Cash Register, Drawer, Open, Close, Bell](https://archive.org/download/Designers-Choice-Collection-Toys/TOYS/MECHANICAL/TOYMech-Blue%20Snowball%20Microphone%2C%20CU_Cash%20Register%2C%20Drawer%2C%20Open%2C%20Close%2C%20Bell_Nicholas%20Judy_TDC.wav) | `register` | shops |
| Shop alarm during a robbery | silence. The dispatcher says "The alarm is running." | **1** | [3411](https://bigsoundbank.com/s3411.html) [3413](https://bigsoundbank.com/s3413.html) [2249](https://bigsoundbank.com/s2249.html) [1592](https://bigsoundbank.com/s1592.html) | `alarm_shop`<br>loop | robbery. A promise the game makes and does not keep. |
| Restaurant, bar, cafe | muffled street | **1** | [0480](https://bigsoundbank.com/s0480.html) [0481](https://bigsoundbank.com/s0481.html) [3376](https://bigsoundbank.com/s3376.html) [3377](https://bigsoundbank.com/s3377.html) [2561](https://bigsoundbank.com/s2561.html) [0624](https://bigsoundbank.com/s0624.html)<br>[Restaurant Or Bar Walla](https://archive.org/download/Designers-Choice-Collection-Ambiences/AMBIENCES/RESTAURANT%20%26%20BAR/AMBRest-Samsung%20Galaxy%20Smartphone%2C%20CU_Restaurant%20Or%20Bar%20Walla_The%20Designer%27s%20Choice_GNRL1.wav) | `in_bar`<br>loop | indoors.gd. French again. A murmur has no nationality when it is quiet. |
| Drinking, glasses, pouring | click | **1** | [1323](https://bigsoundbank.com/s1323.html) [2888](https://bigsoundbank.com/s2888.html) [1932](https://bigsoundbank.com/s1932.html) [1721](https://bigsoundbank.com/s1721.html) [0117](https://bigsoundbank.com/s0117.html) [2123](https://bigsoundbank.com/s2123.html)<br>[Glass Ding 05](https://archive.org/download/designers-choice-collection-food-drink/FOOD%20%26%20DRINK/GLASSWARE/FOODGware-Samsung%20Galaxy%20Smartphone%2C%20CU_Glass%20Ding%2005_Nicholas%20Judy_TDC.wav) | `drink`<br>`clink`<br>`pour` | bars. Belongs to the new drunk effect. |
| Underground station | wind at pitch 0.55 | **1** | [0093](https://bigsoundbank.com/s0093.html) [0094](https://bigsoundbank.com/s0094.html) [0090](https://bigsoundbank.com/s0090.html) [0092](https://bigsoundbank.com/s0092.html) [3042](https://bigsoundbank.com/s3042.html) | `station`<br>loop | acoustics.gd: underground. Bed plus arriving train plus gong plus announcement (voice). |
| Automatic sliding door | car door | **2** | [0336](https://bigsoundbank.com/s0336.html)<br>[Automatic Door, Slide Open, Closed](https://archive.org/download/Designers-Choice-Collection-Doors/DOORS/ELECTRIC/DOORElec-Samsung%20Galaxy%20Smartphone%2C%20CU_Automatic%20Door%2C%20Slide%20Open%2C%20Closed_Nicholas%20Judy_TDC.wav) | `door_slide` | supermarket, office |
| Vault, jewellery case | glass | **2** | [0378](https://bigsoundbank.com/s0378.html) [0773](https://bigsoundbank.com/s0773.html)<br>[Combination Lock, Unlocking](https://archive.org/download/Designers-Choice-Collection-Mechanical/MECHANICAL/LOCK/MECHLock-Samsung%20Galaxy%20Smartphone%2C%20CU_Combination%20Lock%2C%20Unlocking_Nicholas%20Judy_TDC.wav) | `vault`<br>`smash_case` | jeweller, bank |
| Supermarket | muffled street | **2** | [0578](https://bigsoundbank.com/s0578.html) [0579](https://bigsoundbank.com/s0579.html)<br>[Grocery Store, Checkout Counter, Footsteps, Beeps, Groceries](https://archive.org/download/Designers-Choice-Collection-Ambiences/AMBIENCE/PUBLIC%20PLACE/AMBPubl-Samsung%20Galaxy%20Smartphone%2C%20CU_Grocery%20Store%2C%20Checkout%20Counter%2C%20Footsteps%2C%20Beeps%2C%20Groceries_Nicholas%20Judy_TDC.wav)<br>[Footsteps Perspective_Shopping Cart Wheels Rolling, Looped](https://archive.org/download/Designers-Choice-Collection-Objects/OBJECTS/WHEELED/OBJWhled-Samsung%20Galaxy%20Smartphone%2C%20Footsteps%20Perspective_Shopping%20Cart%20Wheels%20Rolling%2C%20Looped_Nicholas%20Judy_TDC.wav) | `in_market`<br>loop | indoors.gd: per kind of room |
| Warehouse, factory | muffled street | **2** | [0502](https://bigsoundbank.com/s0502.html) [1032](https://bigsoundbank.com/s1032.html) [3598](https://bigsoundbank.com/s3598.html) [0984](https://bigsoundbank.com/s0984.html)<br>[Large, Running, Manitowec](https://archive.org/download/Designers-Choice-Collection-Machines/MACHINES/FAN/MACHFan-Samsung%20Galaxy%20Smartphone%2C%20CU_Large%2C%20Running%2C%20Manitowec_The%20Designer%27s%20Choice_GNRL1.wav) | `in_hall`<br>loop | indoors.gd |
| Club music through the wall | muffled street | **2** | – | `club`<br>loop | indoors.gd. Yours: a techno song with a low pass at 150 Hz. The game can do the filter. |
| Lift, escalator | silence | **2** | [3064](https://bigsoundbank.com/s3064.html) [3065](https://bigsoundbank.com/s3065.html) [3066](https://bigsoundbank.com/s3066.html) [1711](https://bigsoundbank.com/s1711.html)<br>[Elevator, Doors Closing, Operating, Opening](https://archive.org/download/Designers-Choice-Collection-Machines/MACHINES/ELEVATOR/MACHElev-Samsung%20Galaxy%20Smartphone%2C%20CU_Elevator%2C%20Doors%20Closing%2C%20Operating%2C%20Opening_Nicholas%20Judy_TDC.wav)<br>[Escalator, Running, Looped](https://archive.org/download/Designers-Choice-Collection-Machines/MACHINES/ESCALATOR/MACHEscl-Samsung%20Galaxy%20Smartphone%2C%20CU_Escalator%2C%20Running%2C%20Looped_Nicholas%20Judy_TDC.wav) | `lift`<br>`escalator`<br>loop | stations, offices |
| Office | muffled street | **3** | [1734](https://bigsoundbank.com/s1734.html) [0063](https://bigsoundbank.com/s0063.html) [0174](https://bigsoundbank.com/s0174.html)<br>[Copier, Copying Paper, Printing Out](https://archive.org/download/Designers-Choice-Collection-Machines/MACHINES/OFFICE/MACHOffc-Samsung%20Galaxy%20Smartphone_Copier%2C%20Copying%20Paper%2C%20Printing%20Out_Nicholas%20Judy_TDC.wav)<br>[Typing](https://archive.org/download/Designers-Choice-Collection-Computers/COMPUTERS/KEYBOARD%20%26%20MOUSE/CMPTKey-Blue%20Snowball%20Microphone%2C%20CU_Typing_Nicholas%20Judy_DC01.wav) | `in_office`<br>loop | indoors.gd. Build from single sounds. |

### Streets and events

| Missing | Now | Prio | Recordings | File | Goes into, note |
|---|---|---|---|---|---|
| Panic | silence | **1** | – | `panic` | peds.gd: fleeing. Voice. The biggest hole in the game: a shootout nobody comments on. |
| Bells of a church, on the hour | silence | **2** | [0135](https://bigsoundbank.com/s0135.html) [0994](https://bigsoundbank.com/s0994.html) [0829](https://bigsoundbank.com/s0829.html) [3445](https://bigsoundbank.com/s3445.html) [3446](https://bigsoundbank.com/s3446.html)<br>[Rope Hung Bell, Ringing](https://archive.org/download/Designers-Choice-Collection-Bells/BELLS/LARGE/BELLLrg-Samsung%20Galaxy%20Smartphone%2C%20CU_Rope%20Hung%20Bell%2C%20Ringing_Nicholas%20Judy_TDC.wav) | `church` | churches; clock exists |
| Level crossing | tram bell at pitch 1.3 | **2** | [1064](https://bigsoundbank.com/s1064.html) [0899](https://bigsoundbank.com/s0899.html) | `crossing`<br>loop | crossings |
| Construction site | silence | **2** | [1636](https://bigsoundbank.com/s1636.html) [1637](https://bigsoundbank.com/s1637.html) [1638](https://bigsoundbank.com/s1638.html) [0552](https://bigsoundbank.com/s0552.html) [3125](https://bigsoundbank.com/s3125.html) [2148](https://bigsoundbank.com/s2148.html)<br>[Hammer, Hammering A Nail, Pounding](https://archive.org/download/Designers-Choice-Collection-Tools/TOOLS/HAND/TOOLHand-Samsung%20Galaxy%20Smartphone_Hammer%2C%20Hammering%20A%20Nail%2C%20Pounding_Nicholas%20Judy_TDC.wav) | `site`<br>loop | construction sites |
| Market, crowd, demonstration | silence | **2** | [2728](https://bigsoundbank.com/s2728.html) [3379](https://bigsoundbank.com/s3379.html) [2969](https://bigsoundbank.com/s2969.html) [2970](https://bigsoundbank.com/s2970.html) [0108](https://bigsoundbank.com/s0108.html) | `crowd`<br>loop | markets, seasonal events |
| Fire engine: hose, extinguisher | splash | **2** | [0324](https://bigsoundbank.com/s0324.html)<br>[Water Hose, Jet Mode](https://archive.org/download/Designers-Choice-Collection-Water/WATER/SPRAY/WATRSpray-Samsung%20Galaxy%20Smartphone%2C%20MCU_Water%20Hose%2C%20Jet%20Mode_Nicholas%20Judy_TDC.wav)<br>[Steam Release, Acme Windmaster](https://archive.org/download/Designers-Choice-Collection-Air/AIR/HISS/AIRHiss-Blue%20Snowball%20Microphone%2C%20CU_Steam%20Release%2C%20Acme%20Windmaster_Nicholas%20Judy_TDC.wav) | `hose`<br>loop | fire crew |
| Fence, wood, plastic, bins breaking | pole | **2** | [1299](https://bigsoundbank.com/s1299.html) [1300](https://bigsoundbank.com/s1300.html) [2895](https://bigsoundbank.com/s2895.html) [2897](https://bigsoundbank.com/s2897.html) [1266](https://bigsoundbank.com/s1266.html)<br>[Board Drop 01](https://archive.org/download/Designers-Choice-Collection-Wood/WOOD/IMPACT/WOODImpt-Samsung%20Galaxy%20Smartphone%2C%20CU_Board%20Drop%2001_Nicholas%20Judy_TDC.wav)<br>[Item, Plastic, Drop](https://archive.org/download/Designers-Choice-Collection-Plastic/PLASTIC/IMPACT/PLASImpt-Blue%20Snowball%20Microphone%2C%20CU_Item%2C%20Plastic%2C%20Drop_Nicholas%20Judy_TDC.wav)<br>[Item, Drop Into Trash Can](https://archive.org/download/designers-choice-collection-foley_202508/FOLEY/PROP/FOLYProp-Blue%20Snowball%20Microphone%2C%20CU_Item%2C%20Drop%20Into%20Trash%20Can_Nicholas%20Judy_TDC.wav) | `break_wood`<br>`break_plastic`<br>`bin` | props.gd: by material. Now a park bench sounds like a lamp post. |
| Petrol station | water | **3** | [0524](https://bigsoundbank.com/s0524.html)<br>[Truck, Gas Cap, Twist, Off, On](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/MECHANISM/VEHMech-Samsung%20Galaxy%20Smartphone%2C%20CU_Truck%2C%20Gas%20Cap%2C%20Twist%2C%20Off%2C%20On_Nicholas%20Judy_TDC.wav) | `pump`<br>loop | petrol stations |
| Car wash | silence | **3** | [Car Wash, Machines, Inside Car](https://archive.org/download/Designers-Choice-Collection-Machines/MACHINES/MISC/MACHMisc-Samsung%20Galaxy%20Smartphone%2C%20CU_Car%20Wash%2C%20Machines%2C%20Inside%20Car_Nicholas%20Judy_TDC.wav) | `car_wash`<br>loop | car wash |
| Vending machine | pickup | **3** | [0339](https://bigsoundbank.com/s0339.html)<br>[Coca Cola Freestyle Machine, Dispensing Soda](https://archive.org/download/Designers-Choice-Collection-Machines/MACHINES/APPLIANCE/MACHAppl-Samsung%20Galaxy%20Smartphone%2C%20CU_Coca%20Cola%20Freestyle%20Machine%2C%20Dispensing%20Soda_Nicholas%20Judy_TDC.wav)<br>[Soda Bottle Open, Element Only](https://archive.org/download/Designers-Choice-Collection-Air/AIR/HISS/AIRHiss-Blue%20Snowball%20Microphone%2C%20CU_Soda%20Bottle%20Open%2C%20Element%20Only_Nicholas%20Judy_TDC.wav) | `vending` | vending machines |
| Ambulance: doors, stretcher | car door | **3** | [1277](https://bigsoundbank.com/s1277.html) [1510](https://bigsoundbank.com/s1510.html) [1511](https://bigsoundbank.com/s1511.html)<br>[Big Cart Wheels, Rolling, Looped](https://archive.org/download/Designers-Choice-Collection-Objects/OBJECTS/WHEELED/OBJWhled-Samsung%20Galaxy%20Smartphone%2C%20CU_Big%20Cart%20Wheels%2C%20Rolling%2C%20Looped_Nicholas%20Judy_TDC.wav)<br>[Semitruck, Trailer, Unlatch, Open, Close, Latch](https://archive.org/download/Designers-Choice-Collection-Vehicles/VEHICLES/MECHANISM/VEHMech-Samsung%20Galaxy%20Smartphone%2C%20CU_Semitruck%2C%20Trailer%2C%20Unlatch%2C%20Open%2C%20Close%2C%20Latch_Nicholas%20Judy_TDC.wav) | `stretcher` | medics |
| Tree and bush | step_snow, pole | **3** | [1301](https://bigsoundbank.com/s1301.html)<br>[Tree, Branches, Break](https://archive.org/download/Designers-Choice-Collection-Vegetation/VEGETATION/TREE/VEGETree-Samsung%20Galaxy%20Smartphone_Tree%2C%20Branches%2C%20Break_Nicholas%20Judy_TDC.wav)<br>[Bush, Rustle](https://archive.org/download/Designers-Choice-Collection-Vegetation/VEGETATION/MISC/VEGEMisc-Samsung%20Galaxy%20Smartphone%2C%20CU_Bush%2C%20Rustle_The%20Designer%27s%20Choice_GNRL3.wav) | `break_tree` | props.gd |
| Cats, crows, owls, gulls, ducks | silence | **3** | [1890](https://bigsoundbank.com/s1890.html) [0817](https://bigsoundbank.com/s0817.html) [0956](https://bigsoundbank.com/s0956.html) [3464](https://bigsoundbank.com/s3464.html) [0429](https://bigsoundbank.com/s0429.html) [2573](https://bigsoundbank.com/s2573.html)<br>[Kitten, Meow](https://archive.org/download/Designers-Choice-Collection-Animals/ANIMALS/CAT%20DOMESTIC/ANMLCat-Blue%20Snowball%20Microphone%2C%20CU_Kitten%2C%20Meow_Nicholas%20Judy_TDC.wav) | `cat`<br>`crow`<br>`owl`<br>`gull`<br>`duck` | wildlife |
| Wind turbines, substations, neon signs | silence | **3** | [0064](https://bigsoundbank.com/s0064.html) [2118](https://bigsoundbank.com/s2118.html) [2119](https://bigsoundbank.com/s2119.html) [0086](https://bigsoundbank.com/s0086.html)<br>[Ballast, Hum](https://archive.org/download/Designers-Choice-Collection-Electricity/ELECTRICITY/BUZZ%20%26%20HUM/ELECBuzz-Samsung%20Galaxy%20Smartphone%2C%20CU_Ballast%2C%20Hum_Nicholas%20Judy_TDC.wav) | `hum`<br>loop | power, neon at night |

### Seasons and rare things

| Missing | Now | Prio | Recordings | File | Goes into, note |
|---|---|---|---|---|---|
| Fireworks: rise, bang, crackle | launch, high explosion | **2** | [2672](https://bigsoundbank.com/s2672.html) [0831](https://bigsoundbank.com/s0831.html) [1050](https://bigsoundbank.com/s1050.html) [1137](https://bigsoundbank.com/s1137.html)<br>[Fireworks, Pop, Whistle](https://archive.org/download/Designers-Choice-Collection-Fireworks/FIREWORKS/RECREATIONAL/FRWKRec-Samsung%20Galaxy%20Smartphone%2C%20CU_Fireworks%2C%20Pop%2C%20Whistle_Nicholas%20Judy_TDC.wav)<br>[Skyrockets Whistling, Reverberant](https://archive.org/download/Designers-Choice-Collection-Fireworks/FIREWORKS/RECREATIONAL/FRWKRec-Blue%20Snowball%20Microphone%2C%20CU_Skyrockets%20Whistling%2C%20Reverberant_Nicholas%20Judy_TDC.wav)<br>[Fireworks, Crackling, Sizzling, Long Sequence](https://archive.org/download/Designers-Choice-Collection-Fireworks/FIREWORKS/RECREATIONAL/FRWKRec-Samsung%20Galaxy%20Smartphone%2C%20CU_Fireworks%2C%20Crackling%2C%20Sizzling%2C%20Long%20Sequence_Nicholas%20Judy_TDC.wav) | `fw_rise`<br>`fw_bang`<br>`fw_crackle` | feast.gd |
| Halloween pumpkin | silence: a bug, fixed (crash_1 stands in) | **3** | [0148](https://bigsoundbank.com/s0148.html)<br>[Tree, Branches, Break](https://archive.org/download/Designers-Choice-Collection-Vegetation/VEGETATION/TREE/VEGETree-Samsung%20Galaxy%20Smartphone_Tree%2C%20Branches%2C%20Break_Nicholas%20Judy_TDC.wav) | `pumpkin` | feast.gd. Melon plus hammer. Buy two melons. |
| Christmas market | silence | **3** | [2142](https://bigsoundbank.com/s2142.html) [0585](https://bigsoundbank.com/s0585.html) | `xmas`<br>loop | December. Music is yours. Traditional songs are free, recordings of them are not. |
| Hover cars, 2089 (developer mode) | car engine | **3** | [3546](https://bigsoundbank.com/s3546.html) [2118](https://bigsoundbank.com/s2118.html)<br>[Drone, Flying](https://archive.org/download/Designers-Choice-Collection-Aircraft/AIRCRAFT/RADIO%20CONTROLLED/AERORadio-Samsung%20Galaxy%20Smartphone%2C%20CU_Drone%2C%20Flying_The%20Designer%27s%20Choice_GNRL1.wav) | `engine_hover`<br>loop | eras. Not in 1.0. Low priority on purpose. |
| Horse carriages (developer mode) | – | **3** | [1854](https://bigsoundbank.com/s1854.html) [0611](https://bigsoundbank.com/s0611.html) [0286](https://bigsoundbank.com/s0286.html)<br>[Footsteps, Horse, Wood, Simulated](https://archive.org/download/Designers-Choice-Collection-Footsteps/FOOTSTEPS/HORSE/FEETHors-Blue%20Snowball%20Microphone%2C%20CU_Footsteps%2C%20Horse%2C%20Wood%2C%20Simulated_Nicholas%20Judy_TDC.wav) | `hooves`<br>loop | eras. Same. |

## 5. What you should record yourselves

A phone in a quiet place beats a synthesiser. A small recorder with a wind shield beats the phone.

| What | How | Why not from the internet |
|---|---|---|
| **Engines** | Car standing, bonnet closed, microphone at the exhaust and one at the engine. Hold 1,000, 2,000, 3,000 and 4,000 revs for ten seconds each. The same for a diesel van and a motorcycle | Free recordings accelerate and drive away. The game needs a steady note and bends it itself, from 0.4 to 1.7 times the pitch. One recording survives that badly, four that fade into each other survive it well (needs code) |
| **Screams, panic, falls** | Two or three people, one evening, tolerant neighbours | See chapter 7 |
| **Tram, doors, gong** | At the stop, ten minutes | Stuttgart sounds like Stuttgart. Paris does not |
| **E-scooter, boat motor** | Ride one, hold the recorder down low, out of the wind | Nothing usable found |
| **Street beds, 2 min each** | Pedestrian zone, main road, park, at day and at night | The free ones speak French |
| **Crash, in layers** | Sheet metal, a crate, a bin, glass in a bag. Scrapyard if you know one | Free car crashes usually come out of somebody's film |

Announcements and jingles in stations belong to the transport company. Record the doors, not the tune. Street recordings with understandable conversations stay at home.

## 6. Music: what the game expects

| Where | Folder | Now |
|---|---|---|
| Night Drive FM (synthwave) | `godot/assets/radio/nightdrive` | 2 songs, 51 to 57 s |
| Warehouse Radio (techno) | `.../techno` | 2 songs, 52 to 54 s |
| Block 90 (hip-hop) | `.../hiphop` | 2 songs, 48 to 51 s |
| Cafe Atlas (jazz) | `.../jazz` | 2 songs, 57 to 70 s |
| Rust 101 (rock) | `.../rock` | 2 songs, 42 to 48 s |
| Pursuit, from two stars | `.../chase`, **does not exist** | borrows from Warehouse Radio |

- Any number of files per folder, OGG or MP3, any name. A name that starts with `talk` is an announcement; songs and announcements take turns.
- 44.1 kHz stereo. The present files are 32 kHz mono, and it shows.
- Goal for 1.0: four to five songs per station, two to three minutes. Below that people know the station by heart before they know the town.
- **Pursuit music** opens a low-pass filter as the heat rises. It needs highs that can be taken away, a steady beat, no quiet intro, and an end that fits its beginning.
- **`techno/song_1` has a second job.** It is the menu music, and the trailer is cut to it: 128 beats per minute, one cut per bar of 1.875 s, 54 s long. Same tempo and length, and the trailer still fits. Otherwise the cut has to be redone.
- **`nightdrive/song_1` and `rock/song_2` as well.** The story trailer is cut to them: 104 beats per minute (bars 1 to 17), then 168 (bars 1 to 15 and 17 to 28).
- `nightdrive/song_1` runs under the intro of a new town.
- Small pieces, 1 to 3 s, in one key: `good` (done), `bad` (wasted, busted), `title` (new area), plus the menu sounds.
- Only things you wrote. No samples from records. On streams the music of a game gets checked by machines, and machines have no sense of humour.

## 7. Voice: what the game expects

**Police radio.** 60 lines in `godot/assets/dispatch/<name>.ogg`, spoken by a speech program. The game joins them: level, what happened, vehicle, direction, a unit answers. So: same distance to the microphone, same mood, no pause at the start, falling tone at the end of each. The radio filter goes on afterwards. Record clean.

Texts: `DISPATCH` in `tools/bake-radio.mjs`.

| Lines | Names | Speaker |
|---|---|---|
| 5 | `level_1` to `level_5` | control room |
| 11 | `crime_shot`, `_knockdown`, `_robbery`, `_carjack`, `_wreck`, `_police`, `_cannon`, `_ram`, `_explosive`, `_arson`, `_brawl` | control room |
| 13 | `on_foot`, `in_car`, `in_van`, `in_bus`, `in_truck`, `in_tank`, `in_speedboat`, `in_rowboat`, `in_heli`, `in_motorcycle`, `in_bicycle`, `in_scooter`, `in_police` | control room |
| 8 | `dir_0` (east) to `dir_7` (south east), against the clock | control room |
| 15 | `copy_1..4`, `seen_1..4`, `lost_1..3`, `arrest_1..2`, `out_1`, `clear_1` | two or three officers |
| 8 | `idle_1` to `idle_8`, the jokes | all |

**Radio hosts.** Two `talk` files per station, 5 to 8 s. Five stations, five hosts. Six each would be better.

**Missing completely**

| Who | What | Takes | Prio |
|---|---|---|---|
| People in the street | scream, "hey", run away, call the police, hit by a car, falling, in pain | 4 voices, 5 takes of each | **1** |
| Drivers | thrown out of the car, honked at, rammed | 4 voices, 3 takes | **1** |
| The player | effort, pain, falling, drowning. No words: everybody plays someone else | 1 or 2 voices, 5 takes | **1** |
| People on fire | `scream`, replaces the synthetic one | 4 takes, short. Look after your voices | **1** |
| Officers | "Stop", "Hands up", out of breath | 2 voices, 4 takes | 2 |
| Shop staff | greeting, hold-up, "take it" | 3 voices, 3 takes | 2 |
| Underground | doors closing, next station. Without names of stations, or it never ends | 1 voice | 2 |
| Paramedics, fire brigade | arriving, giving up | 2 voices | 3 |
| Story | about 700 lines, 9,300 words: on the phone, in person (cut scenes) and as a passenger. Now text with a typing noise. Texts: [story.md](story.md), or `godot/story/story.json` | 14 roles. Most: Rosa 147, Mika 123, Mira 62, Dex 46, Kessler 41, Yasmin 38, Ama 36, Brandt 36. Several evenings | 2, but the one people quote |

Decide first: **English only, or German too?** The texts exist in both. The game plays one set of voices at present. Two sets are twice the work and a small change in the code. Suggestion: story and radio in English with subtitles, screams in human.

Before anyone speaks: one page signed by everyone, saying the recordings may be used in this game, its trailers and its successors, without limit in time, paid or not. Friendships are older than contracts. That is exactly why.

## 8. Order of work

1. **Priority 1 of chapter 3.** No code needed. City bed, engine, tyres, punches, shots, glass, doors, footsteps. An afternoon of clicking, two days of cutting.
2. **Versions:** the rest of the punches, falls and steps. Ten punches beat one punch ten times.
3. **Priority 1 of chapter 4:** footsteps on wood, reloading, motorcycle engine, bicycle, bicycle bell, house door, shop door with bell, tram, cash register, shop alarm during a robbery, restaurant, drinking, underground station, panic.
4. **One evening of screaming.**
5. Music and radio hosts, while the above is going on.
6. **Mix, with everything in.** Start with the footsteps and set the rest against them. Listen on headphones, on a television, on a phone. Then play for an hour and note every sound that annoys you. That list is worth more than this one.

## 9. Credits

CC0 asks for nothing. Do it anyway, and name only those you used:

> Sound effects: Joseph Sardin (bigsoundbank.com), Nicholas A. Judy (The Designer's Choice), Sonniss GDC Game Audio Bundle.
