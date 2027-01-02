# Felony Atlas on Steam: from nothing to the green button

As of 28 December 2026. Valve changes rules and waiting times often, so each chapter links the page it comes from. Where this guide and Steamworks disagree, Steamworks wins.
Tax and law: this tells you what to ask, not what the answer is.

**Contents:** [Short version](#1-the-short-version) · [Before you sell anything](#2-before-you-sell-anything) · [Calendar](#3-calendar) · [Registration](#4-registration) · [Tax and paperwork](#5-tax-and-paperwork-in-germany) · [Set up the app](#6-set-up-the-app) · [Build and upload](#7-build-and-upload) · [Store page](#8-the-store-page) · [Texts to paste](#9-texts-to-paste) · [Media](#10-pictures-and-trailers) · [Content survey](#11-content-survey-age-rating-and-ai) · [Price](#12-price) · [Demo](#13-the-demo) · [Playtest](#14-playtest) · [Achievements, cloud, Deck](#15-achievements-cloud-controller-steam-deck) · [Release](#16-review-and-release) · [Afterwards](#17-afterwards) · [Sources](#18-sources)

## 1. The short version

1. Register with Steamworks, pay $100, pass the bank, tax and identity checks. **Do this first.** It is the only part where you wait for others, and new accounts currently wait longer than usual.
2. Finish what blocks a sale ([chapter 2](#2-before-you-sell-anything)). The sound and the map server are the big ones.
3. Put up the store page as Coming Soon, months ahead. It collects wishlists while you work.
4. Release a demo and take it to Next Fest, 14 to 21 June 2027. **The February edition is cancelled.**
5. Submit the build, wait for the review, press the button.

The fixed minimums: 21 days between fee and release, two weeks of public Coming Soon page, one review for the page and one for the build. Valve aims at 3 to 5 business days for a build. In November it admitted to up to 12.

## 2. Before you sell anything

What stands between version 1.0.0 as it is today and a paid release. Ordered by how much it hurts.

| | What | Why it blocks | Who |
|---|---|---|---|
| ☐ | **Sound, music, voices** | Everything you hear is still synthesised. It sounds like it. | You and your colleagues, see [audio-plan.md](audio-plan.md) |
| ☐ | **Map server** | `map_server` in `godot/project.godot` has an address, `85.215.128.121`. Until something answers there, new towns come from the public OpenStreetMap servers. Those are run by volunteers and not meant for a sold game. | Set it up: [map-server.md](map-server.md). Better with a domain before the release |
| ☐ | **The free copies** | Complete builds of 1.0.0 are on GitHub, in public, without a licence file. Selling what lies next to it for free is a hard pitch. | Decide, [see below](#the-github-question) |
| ☐ | **Steam build** | The builds on GitHub contain no Steam. The app ID is 0. | [Chapter 7](#7-build-and-upload) |
| ☐ | **Signed macOS app** | Steam wants it notarised by Apple. That takes a paid Apple Developer account. Today the app is only signed ad hoc. | Sort it out, or release macOS later |
| ☐ | **Screenshots and a gameplay trailer** | Five real screenshots and one trailer with gameplay are mandatory. There are none in the right form yet. | [Chapter 10](#10-pictures-and-trailers) |
| ☐ | **Rights in writing** | From everyone who supplies sound, music or a voice: may be sold, worldwide, without time limit, also in trailers. By e-mail at the least, better signed. | You |
| ☐ | **Map licence** | ODbL allows selling. Attribution is in the game. What it asks for stored and downloaded maps should be read once by somebody who does this for a living. | Lawyer |
| ☐ | **The name** | Search "Felony Atlas" at [DPMA](https://register.dpma.de), [EUIPO](https://www.tmdn.org/tmview/) and on Steam itself before you pay for anything with it on. | You |
| ☐ | **Real hardware** | The system requirements are guesses until the benchmark ran on a weak PC. | You |

Not blocking, as decided: multiplayer and eras. Both stay behind developer mode in 1.0. **So do not mention them on the store page.** Reviewers compare the page with the build, and players do the same with less patience.

### The GitHub question

- **Make the repository private** and delete the releases before the store page goes public. Clean. This is my recommendation.
- **Keep the source public, delete the builds.** Works too, but anyone can build the full game with one command. Without a licence file nobody may legally pass it on. That stops honest people.
- **Leave it all.** Then the store page sells convenience.

Copies already downloaded stay out there either way. Two things hang on this: crash reports point to the public issue list (`report_page`), and release builds come from GitHub Actions, which has a monthly limit of minutes for private repositories.

## 3. Calendar

One realistic path. The Next Fest dates are Valve's, the rest is a proposal.

| When | What |
|---|---|
| **January 2027** | Tax adviser, employer's permission, registration, fee. Order the Apple account if macOS is to be there on day one. |
| **January to March** | Audio, map server, Steam build, first uploads to a private branch, screenshots, trailer. |
| **March** | Store page to review. Allow three weeks. Then Coming Soon goes public. |
| **By 25 April**, 23:59 Pacific | Register for Next Fest. |
| **3 May** | Valve collects trailers for the official Next Fest video. Yours has to be on the page. |
| **By 10 May** | Submit the demo, build and page, if it is to be live for the press preview. |
| **24 May** | Last day to submit it at all. Do not aim for this one. |
| **3 June** | Press preview begins. |
| **14 to 21 June**, 10:00 Pacific | Next Fest. The demo must be live before it starts. |
| **24 June to 8 July** | Summer Sale. Everybody is buying old games. Do not release into it. |
| **July** | Work off what the demo taught you. Submit the full build at least four weeks before release. |
| **August** | Release, Tuesday to Thursday. |
| **Autumn Sale** | Date open. Only games that have been out for at least 30 days can take part. |

A game gets **one** Next Fest in its life, and only before release. The next after June is planned for October 2027. If the audio is not done by May, take October. A demo with placeholder sound burns the one shot.

Whoever wants to be faster: about six to ten weeks from registration to release is possible, if nothing gets bounced and the game is finished. It is not finished.

[Next Fest June 2027](https://partner.steamgames.com/doc/marketing/upcoming_events/nextfest/june_2027) · [Why February is off](https://store.steampowered.com/news/group/4145017/view/696530069632320391) · [All events](https://partner.steamgames.com/doc/marketing/upcoming_events)

## 4. Registration

You need: a Steam account with Steam Guard on the phone, an ID, bank data with IBAN and BIC, your tax number, a card or PayPal for the fee.

1. ☐ Open [partner.steamgames.com/steamdirect](https://partner.steamgames.com/steamdirect) and sign in. Use a Steam account you intend to keep. The fee's invoice goes to whoever pays.
2. ☐ **Who are you?** As a single person choose the individual or "Sole Proprietorship" and enter your **legal first and last name** as the company name. No studio name, no alias. The name that players see as developer is set later and can be anything.
   The contract partner must be whoever owns the game. If you plan a UG or GmbH with your colleagues, found it first. Moving an app later is possible and tedious.
3. ☐ Sign the NDA and the Steam Distribution Agreement. Read the second one. It says what Valve may do and what you promise: that you own everything in there.
4. ☐ Pay **$100**, plus VAT where it applies. Per game, not refundable, not from the Steam wallet. It comes back once the game has made $1,000. From here the **21 days** run.
5. ☐ **Bank:** the account holder must be spelled exactly like the name in step 2.
6. ☐ **Tax interview:** five to ten minutes. As a private person in Germany that ends in a W-8BEN. Enter your German tax ID as foreign TIN and claim the treaty. Get this right the first time: Valve does not pay back what it withheld by then.
7. ☐ **Identity check.** Upload what they ask for. The tax check alone may take up to 30 days.
8. ☐ When everything is green: *Create new app*. You get the **App ID**. Write it down, everything hangs on it.

Turn on Steam Guard for every account in the team. After changes to security settings some rights are locked for three days, and a build can only be set live after release with a phone number or the mobile app attached. Do not change your phone in release week.

**More people:** *Users & Permissions* > invite them, tick only what they need. Do not share your login.

[Onboarding](https://partner.steamgames.com/doc/gettingstarted/onboarding) · [Fee](https://partner.steamgames.com/doc/gettingstarted/appfee) · [Tax questions](https://partner.steamgames.com/doc/finance/taxfaq)

## 5. Tax and paperwork in Germany

Take this list to a tax adviser. One hour is cheaper than guessing.

- ☐ **Employer first.** Whoever has a job usually has to report a paid sideline or have it approved in advance. Ask in writing, and get it in writing that the game is yours and not your employer's. Do this before signing with Valve, because there you guarantee to own the rights.
- ☐ **Trade registration.** Selling a game is usually a *Gewerbe*, registered with your town, then the tax office's questionnaire. An adviser can say whether something else fits.
- ☐ **VAT.** Valve sells to the players and handles their VAT. What you invoice is your share, to an American company. Ask how that is declared, and whether the small business rule makes sense. Its limits: 25,000 euros in the previous year, 100,000 in the current one ([IHK on § 19 UStG](https://www.ihk.de/karlsruhe/fachthemen/steuerrecht/wissenswertes/kleinunternehmerregelung-in-der-umsatzsteuer-2458720)).
- ☐ **US withholding tax.** It concerns only income from US customers. Without a treaty 30 %. The German one, article 12, leaves royalties to the country you live in ([text](https://www.irs.gov/pub/irs-trty/germany.pdf)), which should mean 0 %. **Check the rate that Steamworks shows at the end of the interview.** If it says 30 %, something was entered wrong.
- ☐ **Colleagues.** If they are to be paid or get a share, write down now who gets what. Several people who sell something together may form a partnership without noticing. Valve pays one account and does not divide.
- ☐ **Website.** If the game gets one: imprint and privacy policy. The policy covers the map server (a searched place can be somebody's home) and the crash reports, which the game shows and the player sends.

**When money comes:** by the end of the following month, in US dollars by wire transfer, from $100. The report is under *Sales & Activations*. Your bank may charge for the wire, so a higher minimum payout can pay off. [Payments](https://partner.steamgames.com/doc/finance/payments_salesreporting/faq)

## 6. Set up the app

In Steamworks: *App landing page > Edit Steamworks Settings*. **Nothing counts until you press Publish.** Half of all "invalid app config" riddles are a forgotten Publish.

| Where | What to enter |
|---|---|
| *Application > General* | Name `Felony Atlas`. Supported systems: only those that really have a build. |
| *Installation > General* | Install folder `Felony Atlas`. |
| *Installation > General*, launch options | Windows: `felony-atlas.exe`. Linux: `felony-atlas.x86_64`. macOS: the `.app` itself, not the program inside it. One entry each, with the system and 64-bit set. |
| *Installation > Redistributables* | State that none are needed, if the game starts on a clean Windows. Try that. |
| *SteamPipe > Depots* | Three depots, one per system: Windows, Linux, macOS. All languages in one. |
| *Associated Packages & DLC* | All three depots into the **Developer Comp** package and into the **store package**. Both must hold the same. |
| *Application > macOS* | "App Bundles Are Notarized", once they are. |
| *Community > Icons* | From `docs/store/icons`. |

If a depot is missing from the package, the game downloads and is empty. Everybody does this once.

[Depots](https://partner.steamgames.com/doc/store/application/depots) · [Platforms](https://partner.steamgames.com/doc/store/application/platforms)

## 7. Build and upload

### Build it

Enter the App ID in `godot/project.godot`:

```ini
[felony]
steam_app=1234560
```

Fetch GodotSteam with Valve's libraries. They are not in the repository and must not be:

```bash
python3 tools/build.py steam
```

Libraries and games, on the Mac:

```bash
python3 tools/build.py libs linux windows macos
```

```bash
python3 tools/build.py app linux windows macos
```

The results are in `build/linux`, `build/windows` and `build/macos`. More in [build-and-release.md](build-and-release.md). Do not take the downloads from GitHub: they were built without Steam.

Before each upload, look:

- ☐ the Steam library lies beside the program (`steam_api64.dll`, `libsteam_api.so`)
- ☐ no `steam_appid.txt` in it, that is a crutch for development
- ☐ developer mode is off by default
- ☐ the address in `map_server` answers: `/v1/health`

### Sign it for the Mac

The Mac app needs a Developer ID certificate and Apple's notarisation. In Godot: *Project > Export > macOS*, codesign on with your identity, notarisation on, and two entitlements, or the Steam overlay cannot get in:

- `com.apple.security.cs.disable-library-validation`
- `com.apple.security.cs.allow-dyld-environment-variables`

No app sandbox. The certificate and its password belong in the keychain, never in the repository.

### Upload it

1. ☐ Download the [Steamworks SDK](https://partner.steamgames.com/downloads/list). The uploader is in `sdk/tools/ContentBuilder`: `builder` for Windows, `builder_osx`, `builder_linux`.
2. ☐ Create a **separate Steam account only for uploads**. Rights: *Edit App Metadata* and *Publish App Changes To Steam*, for this app and nothing else.
3. ☐ Create a branch `test` with a password under *SteamPipe > Builds*.
4. ☐ Save this as `scripts/felony.vdf` in the ContentBuilder. Replace the four numbers and the path:

```
"AppBuild"
{
	"AppID"       "1234560"
	"Desc"        "1.0.0"
	"Preview"     "1"            // 1: only checks, uploads nothing
	"SetLive"     ""             // later: "test"
	"ContentRoot" "/path/to/Felony-Atlas/build/"
	"BuildOutput" "../output/"
	"Depots"
	{
		"1234561"                // Windows
		{
			"FileMapping" { "LocalPath" "windows/*" "DepotPath" "." "recursive" "1" }
			"FileExclusion" "*.pdb"
		}
		"1234562"                // Linux
		{
			"FileMapping" { "LocalPath" "linux/*" "DepotPath" "." "recursive" "1" }
		}
		"1234563"                // macOS
		{
			"FileMapping" { "LocalPath" "macos/*" "DepotPath" "." "recursive" "1" }
			"FileExclusion" ".DS_Store"
		}
	}
}
```

5. ☐ Dry run, from `sdk/tools/ContentBuilder/builder_osx`. It asks for the password and the Steam Guard code:

```bash
bash ./steamcmd.sh +login your_build_account +run_app_build ../scripts/felony.vdf +quit
```

6. ☐ Read the list of files in `output`. Everything there, nothing extra? Set `Preview` to `0` and `SetLive` to `test`, run it again.
7. ☐ In Steam: right click on the game > *Properties > Game Versions & Betas* > enter the password > install > play. On all three systems.

`build/macos` holds a zip after the build. Steam needs the unpacked `.app`, so unpack it there and delete the zip before the upload:

```bash
ditto -x -k build/macos/felony-atlas.zip build/macos && rm build/macos/felony-atlas.zip
```

Upload from the Mac: it keeps the permissions and links inside the bundle, Windows does not.

**Going live:** the script can fill `test`, never `default`. For that, go to *SteamPipe > Builds*, choose the build, set it live on `default`. By hand, on purpose. The same page takes you back to the previous build if the new one is broken. Remember where that is.

**Updates** are small. Steam cuts files into pieces of about 1 MB and transfers only the changed ones. Do not encrypt or compress the `.pck` a second time, or every update is a full download.

[Uploading](https://partner.steamgames.com/doc/sdk/uploading) · [Builds](https://partner.steamgames.com/doc/store/application/builds) · [Branches](https://partner.steamgames.com/doc/store/application/branches)

### Copy protection

There is a wrapper from Valve. It stops copying a folder to a friend and nothing beyond that. Skip it. The game is playable offline, and people like that.

## 8. The store page

*App landing page > Edit Store Page.* English is mandatory, German sits beside it as a second language.

| Tab | What |
|---|---|
| Basic info | Name, developer and publisher name, genre **Action**, **Adventure**, **Simulation**, single player, languages, support contact, website |
| Description | Short text and long text, [chapter 9](#9-texts-to-paste) |
| Ratings | Filled by the content survey, [chapter 11](#11-content-survey-age-rating-and-ai) |
| Early Access | No. The story is complete. |
| Graphical assets | [Chapter 10](#10-pictures-and-trailers) |
| Trailers | [Chapter 10](#10-pictures-and-trailers) |
| Special settings | Nothing for now, later the playtest |

**Languages.** Interface and subtitles: English, German. *Full audio* only for the languages your voices actually speak. Tick it when the recordings are in, not before.

**Tags.** At least five, the first ones count most. Use the Tag Wizard. My order:
Open World, Crime, Sandbox, Top-Down, Driving, Action, Singleplayer, Procedural Generation, Story Rich, Dark Humor, Simulation, Destruction, Physics, Violent.
Look at games you want to be shown beside and compare.

**System requirements.** The page wants them per system. Placeholders until you have measured:

| | Minimum | Recommended |
|---|---|---|
| System | Windows 10 64-bit · Ubuntu 22.04 or as new · macOS (test the oldest you own) | Windows 11 · current |
| Processor | 4 cores | 6 cores |
| Memory | 8 GB | 16 GB |
| Graphics | Vulkan or DirectX 12, 4 GB | 6 GB |
| Storage | 1 GB, more with own towns | 2 GB |

The game has a benchmark. Run it on the worst machine you can borrow. Minimum means 30 pictures a second at 1080p on the lowest preset, not "it started".

**Controller.** The wizard asks what works without keyboard. Say "full support" only after playing from start to quit without touching one, including the search for a town: [chapter 15](#15-achievements-cloud-controller-steam-deck).

[Description](https://partner.steamgames.com/doc/store/page/description) · [Tags](https://partner.steamgames.com/doc/store/tags) · [Languages](https://partner.steamgames.com/doc/store/localization)

## 9. Texts to paste

They promise only what version 1.0 contains with developer mode off. No links, no prices, no dates, no other games' names: Valve does not want them there.

### Short description, English

> Type in your home town. The game builds it from real map data: streets, shops, trams, tunnels. Then you steal a car there. An open-world crime sandbox with a city that works, 60 missions, two endings and a fire brigade that comes about half the time.

### Short description, German

> Gib deine Heimatstadt ein. Das Spiel baut sie aus echten Kartendaten: Straßen, Läden, Trams, Tunnel. Dann klaust du dort ein Auto. Eine offene Verbrecherwelt mit einer Stadt, die funktioniert, 60 Missionen, zwei Enden und einer Feuerwehr, die in der Hälfte der Fälle kommt.

### About this game, English

```
[h2]Your town. Your problem.[/h2]
Most crime games give you a city. This one gives you yours. Type in a name, and Felony Atlas builds the place from OpenStreetMap: streets, houses, one-way signs, tram lines, underground stations. 17 cities come with the game and need no internet.

Everyone looks for their own front door first.

[h2]A city that works. Until you arrive.[/h2]
[list]
[*][b]Traffic with rules.[/b] Lights, right of way, buses, trams, trains. The rules apply to everyone but you.
[*][b]People with habits.[/b] They shop, phone, dress for the weather and film your accident.
[*][b]Things break and stay broken.[/b] Flatten a lamp post on Tuesday, find it flat on Friday.
[*][b]Weather that matters.[/b] Rain, fog, storm, snow with ruts and footprints.
[/list]

[h2]Crime, and the other kind of work[/h2]
[list]
[*]Rob shops, plan bank jobs, stop armoured vans, trade goods between districts
[*]Or drive a taxi, an ambulance, a fire engine. Or join the police and get promoted
[*]Cars, lorries, motorcycles, boats, helicopters, the underground. One tank
[*]Five factions who remember what you did for the others
[*]Police that look for the car and the jacket they saw. Change both
[/list]

[h2]The story[/h2]
The city runs on the Atlas, a live map that sets the lights, sends the ambulances and calculates what you will probably do wrong next. When it deletes a street, the bulldozers come. Mika Falk, a courier who never asked questions, has a scanner on the same network. Six acts, 60 missions, two endings.

[h2]Also included[/h2]
[list]
[*]A mission editor
[*]55 achievements, each of which unlocks a cheat
[*]Christmas, with a present cannon
[*]Blood is off by default. Flashing lights, camera shake, text size and every key can be changed
[/list]

Map data © OpenStreetMap contributors, ODbL. The people and companies are invented. The streets are not.
```

### About this game, German

```
[h2]Deine Stadt. Dein Problem.[/h2]
Die meisten Gangsterspiele geben dir eine Stadt. Dieses gibt dir deine. Namen eintippen, und Felony Atlas baut den Ort aus OpenStreetMap: Straßen, Häuser, Einbahnschilder, Tramlinien, U-Bahn-Stationen. 17 Städte liegen bei und brauchen kein Internet.

Alle suchen zuerst ihre eigene Haustür.

[h2]Eine Stadt, die funktioniert. Bis du kommst.[/h2]
[list]
[*][b]Verkehr mit Regeln.[/b] Ampeln, Vorfahrt, Busse, Trams, Züge. Die Regeln gelten für alle außer dir.
[*][b]Leute mit Gewohnheiten.[/b] Sie kaufen ein, telefonieren, ziehen sich nach dem Wetter an und filmen deinen Unfall.
[*][b]Was kaputt ist, bleibt kaputt.[/b] Wer am Dienstag eine Laterne umfährt, findet sie am Freitag noch so vor.
[*][b]Wetter, das zählt.[/b] Regen, Nebel, Sturm, Schnee mit Spurrillen und Fußabdrücken.
[/list]

[h2]Verbrechen und die andere Art von Arbeit[/h2]
[list]
[*]Läden ausrauben, Banküberfälle planen, Geldtransporter stoppen, zwischen Vierteln handeln
[*]Oder Taxi, Krankenwagen und Löschfahrzeug fahren. Oder zur Polizei gehen und befördert werden
[*]Autos, Laster, Motorräder, Boote, Hubschrauber, die U-Bahn. Ein Panzer
[*]Fünf Fraktionen, die sich merken, was du für die anderen getan hast
[*]Polizei, die nach dem Auto und der Jacke sucht, die sie gesehen hat. Wechsle beides
[/list]

[h2]Die Geschichte[/h2]
Die Stadt läuft auf dem Atlas, einer lebenden Karte, die Ampeln schaltet, Krankenwagen schickt und ausrechnet, was du wohl als Nächstes falsch machst. Löscht sie eine Straße, kommen die Bagger. Mika Falk, Kurier und noch nie neugierig gewesen, hat einen Scanner im selben Netz. Sechs Akte, 60 Missionen, zwei Enden.

[h2]Außerdem[/h2]
[list]
[*]Ein Missionseditor
[*]55 Erfolge, von denen jeder einen Cheat freischaltet
[*]Weihnachten, mit Geschenkkanone
[*]Blut ist ab Werk aus. Blitzlicht, Wackeln, Schriftgröße und jede Taste lassen sich ändern
[/list]

Kartendaten © OpenStreetMap-Mitwirkende, ODbL. Personen und Firmen sind erfunden. Die Straßen nicht.
```

Put two or three moving pictures between the sections: a town being built, a chase, a street in snow. Each under 5 MB, all together under 15 MB.

## 10. Pictures and trailers

### Artwork: done

In [`docs/store`](store/README.md), in Steam's sizes, two versions. **a** is the player with a bat in the rain, **b** a car in the air at dusk. Take one for everything. I would take **b**: it still reads at the size of a stamp, and the small capsule is where people decide.

| Steamworks field | File |
|---|---|
| Header capsule, 920 × 430 | `store/header_capsule_*` |
| Small capsule, 462 × 174 | `store/small_capsule_*` |
| Main capsule, 1232 × 706 | `store/main_capsule_*` |
| Vertical capsule, 748 × 896 | `store/vertical_capsule_*` |
| Page background, optional | `store/page_background` |
| Library capsule, 600 × 900 | `library/library_capsule_*` |
| Library header, 920 × 430 | `library/library_header_*` |
| Library hero, 3840 × 1240, no text | `library/library_hero_*` |
| Library logo, transparent | `library/library_logo` |
| App icon, 184 × 184 | `icons/app_icon_*` |
| Shortcut icon | `icons/shortcut_icon_*` |

Missing: an `.icns` for the Mac. On capsules only the picture and the name are allowed: no quotes, no "Demo out now", no prices.

### Screenshots: missing

At least five, better eight to ten. 1920 × 1080 or larger, 16:9, **from actual play, with the interface on**. No artwork, no added text. Since November every picture gets a category; five must be "gameplay". Mark at least five as suitable for all ages, so without blood and without anybody burning.

A list to work off. The first four are what people see without clicking:

1. ☐ A famous spot that people recognise, with traffic, by day
2. ☐ A chase at night in the rain, police lights, heat visible
3. ☐ The town search with a name typed in, or the map being built
4. ☐ A wide view from the tilted camera, cars, crowd, tram
5. ☐ Inside a shop, till open, clerk with hands up
6. ☐ Snow, ruts, footprints, Christmas lights
7. ☐ Underground station with a train
8. ☐ A mission with dialogue and portrait
9. ☐ Helicopter or a lift up a tall building
10. ☐ The city map with a route

The pictures in `docs/images` are from older versions and mostly 1280 × 720. Do not use them. Put a German set beside the English one, the interface shows text.

### Trailers: one of three

| Trailer | State |
|---|---|
| **Gameplay**, 45 to 75 seconds | **Missing and mandatory.** Shown first. |
| Story, 90 seconds, partly drawn | Exists, rendered at 1280 × 720 and 24 pictures a second. Render again larger. |
| City, 76 seconds | Can be recorded from the current version. |

Steam wants up to 1920 × 1080, 30 or 60 pictures a second, at least 5,000 kbit/s, H.264 with AAC. The recorder does that by itself:

```bash
tools/record-trailer.sh 1920x1080 60 build/story.mp4 story
```

```bash
tools/record-trailer.sh 1920x1080 60 build/city.mp4
```

Both only once the real sound is in.

**The gameplay trailer** is recorded by playing (OBS, interface on, 1080p, 60 pictures). A plan:

| Second | What |
|---|---|
| 0 to 4 | Somebody types a town's name. |
| 4 to 9 | The town builds itself, the camera drops into the street. |
| 9 to 20 | Get in, drive, hit something, sirens. |
| 20 to 40 | Quick cuts: shop robbery, tram, helicopter, snow, fire engine, rooftop. |
| 40 to 55 | One chase in one piece, so people see how it plays. |
| 55 to 65 | Three other towns, half a second each. Name. |

The first ten seconds decide. Many watch without sound, so it has to work mute. Steam makes a small preview from the first video, six snippets of one second. The preview picture must be a frame of the video, 1920 × 1080. While a trailer is being converted the game cannot be released, so do not swap it on the last day.

[Store artwork](https://partner.steamgames.com/doc/store/assets/standard) · [Library](https://partner.steamgames.com/doc/store/assets/libraryassets) · [Rules](https://partner.steamgames.com/doc/store/assets/rules) · [Trailers](https://partner.steamgames.com/doc/store/trailer)

## 11. Content survey, age rating and AI

*Edit Store Page > Content Survey.* Answer truthfully and completely. Reviewers play the game with your answers beside them, and some answers cannot be changed after approval without Valve.

**Germany.** Since November 2024 a game without age rating is not shown to customers in Germany. Valve gives the rating itself, from the survey. You need no USK procedure, and you must not claim a USK rating if you have none.

### Violence and the rest

What the game contains and the survey will ask about:

- violence against people, with fists, bats, firearms, explosives, vehicles
- people who burn, scream and lie there charred
- blood, off by default, can be switched on. Disclose it. What is in the files counts, even if nobody sees it.
- crimes as the content: robbery, car theft, smuggling
- drunk characters and a drunk effect
- slot machines as props to be smashed. No gambling, no real money.
- no sex, no nudity, no hate symbols

Draft for the text shown to players:

> The game shows violence against people with firearms, melee weapons, explosives and vehicles, seen from above in a comic style. People can catch fire. Blood is switched off by default and can be turned on. The story is about crime. Characters may be drunk.

> Das Spiel zeigt Gewalt gegen Menschen mit Schusswaffen, Schlagwaffen, Sprengstoff und Fahrzeugen, von oben gesehen und im Comicstil. Menschen können Feuer fangen. Blut ist ab Werk ausgeschaltet und lässt sich einschalten. Die Geschichte handelt von Verbrechen. Figuren können betrunken sein.

Burning civilians is the point where I would expect a question for Germany. My estimate: 85 % it passes with a high rating. Have a switch ready if it does not.

### AI

Valve asks whether content that ships with the game and that players see, hear or read was made with AI. Coding assistants as such are not what it is after. But here story, dialogue, texts, translation, textures, portraits and models came out of work with an AI as well. **That has to be disclosed as "Pre-Generated".** It is shown on the store page.

It will cost some sales. Not saying it costs more once somebody notices. The commit history is open about it, so the page should be too.

A draft. Correct it to what is true on the day you send it:

> Story, dialogue, interface texts and the German translation were written with the help of an AI language model and edited by the developer. Textures, portraits and 3D models were produced by programs that were written with AI assistance; no image generator was used. Sound effects, music and voices were recorded and composed by people. The game generates nothing with AI while running. Its cities come from OpenStreetMap data and conventional algorithms.

- ☐ "edited by the developer" must be true. Read all 60 missions before you sign that.
- ☐ The sentence about sound becomes true when your colleagues are done, not before. If a synthesised sound stays in, say so.
- ☐ "no image generator was used" is how I know it. Remove it if you added pictures from one.

[Survey](https://partner.steamgames.com/doc/gettingstarted/contentsurvey) · [Germany](https://partner.steamgames.com/doc/gettingstarted/contentsurvey/germany)

## 12. Price

- **Proposal: $14.99**, with 10 to 15 % off at launch. The pitch says 14.99 to 19.99. For a first game without a known name take the lower end. You can go down later. Going up annoys people.
- What stays per copy sold in Germany for 14.99 euros: minus 19 % VAT, minus Valve's usual 30 %, leaves about **8.80 euros**, before your own taxes, refunds and discounts.
- Steam suggests prices for the other currencies from the dollar price. Take the suggestions, but look at each one. **A currency without a price means the game is not sold there.**
- The review of the price takes one to two business days.
- The **launch discount** runs 7 to 14 days, 40 % at most, and can only be set up **before** release.
- After release the price stays fixed for 30 days, and the next discount has to wait as well.
- From 20 % off, people with the game on their wishlist get an e-mail. That is the reason so many games are 20 % off.
- One edition, nothing to buy in the game. The soundtrack can later be sold as its own product, if the musicians agree in writing.

[Pricing](https://partner.steamgames.com/doc/store/pricing) · [Discounts](https://partner.steamgames.com/doc/marketing/discounts)

## 13. The demo

**It does not exist yet.** It is a small change in the game, not a new game: a build with the feature `demo` that shuts some doors.

### What should be in it

| In | Out |
|---|---|
| Musterstadt with the tutorial | Acts 2 to 6 |
| One city that comes with the game | The other 16 |
| **One own town, 1 × 1 km** | Larger ones, and a second one |
| Act 1 of the story | Steam achievements. Valve advises against them in demos. |
| All vehicles you can find | Mission editor, developer mode |

The own town has to be in. It is the one thing no other game has, and a demo that says "available in the full version" about it has given away its argument. It needs the map server to survive Next Fest: test it with some load first. If it fails, the demo must fall back to the included city without drama.

At the end: one screen, one button to the store page. No timer, no nagging.

Demo and full game use the same folder for saved games, so a world begun in the demo continues in the full one. Say that on the last screen. It sells.

### How it gets to Steam

1. ☐ In the full game's app: *All associated packages, DLC, demos and tools > Add Demo*. The demo gets **its own App ID**, without another fee.
2. ☐ Own depots, own launch options, own branch, as in [chapter 6](#6-set-up-the-app).
3. ☐ In Godot copy the export presets, enter `demo` under *Custom Features*, set the demo's App ID.
4. ☐ Upload with a script of its own.
5. ☐ **Own store page or not?** Without: a button on the main page, less work. With: its own reviews, and it appears in lists of its own, but wants its own trailer, five screenshots, artwork that says "Demo" and its own survey. Start **without**. It can be added.
6. ☐ Own checklist, own review. Release it with its own button.
7. ☐ Publish the **main** page again, or the demo button does not appear.
8. ☐ Within 14 days after the demo's release you can notify everyone with the game on the wishlist. **Once.** Keep it for the start of Next Fest, so do not release the demo months before.

The main page must be public as Coming Soon before the demo comes out. After release the demo can stay or be switched off. I would leave it.

### Next Fest

1. ☐ Register by 25 April and tick the press preview.
2. ☐ Set the demo live **days** before 14 June, not at 9:55.
3. ☐ Prepare a livestream. A recording of an hour of play is enough, it runs on the page.
4. ☐ In that week: read the forum daily, fix crashes the same day. The crash reports come to you only if people send them, so ask for them.
5. ☐ Afterwards look at the median playtime and where people stop. That is what July is for.

[Demos](https://partner.steamgames.com/doc/store/application/demos) · [Next Fest](https://partner.steamgames.com/doc/marketing/upcoming_events/nextfest)

## 14. Playtest

A second, free extra app, a closed test: people press "Request access" on the main page, you let them in by the hundred. It does not use up Next Fest and does not count as a demo.

Worth it here for two things nobody can test alone: **towns** (every place breaks the generator in its own way) and **graphics cards**.

1. ☐ Main app > *Associated Packages & DLC* > create the playtest. It needs library pictures and an icon, no store page.
2. ☐ Depots and build as usual, pass its short review.
3. ☐ Main page > *Special Settings* > allow sign-ups, publish.
4. ☐ Let in 50, wait a day, read the reports, let in the rest.
5. ☐ Switch it off, and say so beforehand.

April is a good time. Colleagues need no playtest: the branch `test` and a few keys for the main app do it.

[Playtest](https://partner.steamgames.com/doc/features/playtest)

## 15. Achievements, cloud, controller, Steam Deck

What the store page can only promise once it is built. **None of the first three exists yet.**

| | What is missing | Worth it for 1.0? |
|---|---|---|
| **Achievements** | The game has 55 of its own. Steam needs each with an ID, name, text and two icons in English and German, plus a few lines in the game that report them. New games may have up to 100. | **Yes.** People filter for it. The icons are most of the work. |
| **Cloud saves** | Settings in Steamworks only, no code. See below. | **Yes**, but read the catch. |
| **Overlay link to the store** | A few lines, for the demo's last screen. | With the demo. |
| **Controller** | Menus and game work. Typing a town's name on a controller needs Steam's on-screen keyboard. | **Yes**, needed for "full support". |
| **Steam Deck** | Nobody has tried it. Rules: 30 pictures a second at 1280 × 800, letters at least 9 pixels high, the right button symbols, no keyboard ever. | Try it, or borrow one. Valve tests by itself at some point. |

**Cloud, under *Steam Cloud*:** the game stores everything in one folder. Enter these paths, with all subfolders where there are any:

| System | Root | Folder |
|---|---|---|
| Windows | `WinAppDataRoaming` | `Godot/app_userdata/Felony Atlas` |
| macOS | `MacAppSupport` | `Godot/app_userdata/Felony Atlas` |
| Linux | `LinuxXdgDataHome` | `godot/app_userdata/Felony Atlas` |

Set up one root and the other two as overrides, so that a save from the PC arrives on the Deck.

- **Sync:** `worlds/*`, `missions/*`, `achievements.cfg`, `daily.json`
- **Not:** `settings.cfg` (graphics are a matter of the device), `maps`, `cache`, `ground`, `logs`, `reports`, `photos`
- **The catch:** a world stores only what changed, not its town. On a second computer the game then says that the city is missing. It should offer to build it instead. Until it does, leave the cloud off.
- Before the review Valve wants to see that somebody of your team has really saved something to the cloud, and that the cloud's developer mode is off.

[Achievements](https://partner.steamgames.com/doc/features/achievements) · [Cloud](https://partner.steamgames.com/doc/features/cloud) · [Deck](https://partner.steamgames.com/doc/steamdeck/compat)

## 16. Review and release

### Two reviews

1. ☐ **Store page.** Everything in the checklist green > *Mark as ready for review*. Valve asks for at least seven business days before it is to go public. Take three weeks.
2. ☐ Approved? Set it public as **Coming Soon**. That is a second click and does not happen by itself. At least two weeks, better five months.
3. ☐ **Build.** Set it live on `default`, start it through Steam and play **at least five minutes**: the checklist checks that, and it must have been in the last seven days. Then submit. Aim for four weeks before release.
4. ☐ In the note to the reviewers: developer mode is off and hides unfinished parts, where the violence is, how to turn on blood, that the town search needs internet and the included cities do not.

What they bounce most: a system ticked without a build that starts, features on the page that are not in the game, undisclosed content, a logo nobody can read. Submit the full game, not the demo and not a half one.

**The date.** Enter an exact one inside, show players less ("August 2027", or just "2027"). It can be moved until two weeks before. Then it is fixed.

### The day itself

Before:

- ☐ Approved build on `default`, installed fresh from Steam and started on each system
- ☐ Price approved in all currencies, launch discount set
- ☐ No trailer still converting
- ☐ Map server up, disk not full, you know how to restart it
- ☐ Announcement written, English and German
- ☐ You have the phone with Steam Guard, and the right to publish and to manage prices
- ☐ No plans for the evening

Then *Release App > Publish Now > Release Now*. **Steam does not press it for you**, the date only announces it. Around 18:00 German time Europe is home and America awake. Everybody with the game on the wishlist gets an e-mail.

After the first hour: buy it yourself with another account, download, start.

[Releasing](https://partner.steamgames.com/doc/store/releasing) · [Review](https://partner.steamgames.com/doc/store/review_process) · [Dates](https://partner.steamgames.com/doc/store/release_dates)

## 17. Afterwards

- **First 48 hours:** crashes first, everything else later. A small fix the same day beats a large one next week. Always over `test`, then `default`.
- **Reviews:** ten is the first threshold, from there on Steam shows a rating. Do not ask friends to write some and do not give anything for them. Answer bugs, do not argue about taste.
- **Refunds** from people who played less than two hours are normal. The tutorial should therefore get to the point quickly.
- **Every larger update** gets a post with a picture. Steam gives a game five *update visibility rounds*: use one for multiplayer and one for the eras, not for a list of fixes.
- **Discounts:** 20 % at the first seasonal sale, slowly more. Check the waiting times before promising anything.
- **Keys:** for press and streamers, on request only. Most "streamers" who write in the first week sell them on.
- **Android** has nothing to do with Steam. If a free version stays on GitHub, see [chapter 2](#the-github-question).

[Visibility](https://partner.steamgames.com/doc/marketing/visibility) · [Wishlists](https://partner.steamgames.com/doc/marketing/wishlist) · [Keys](https://partner.steamgames.com/doc/features/keys)

## 18. Sources

Valve's documentation, linked at the end of each chapter, read on 27 and 28 December 2026, and its two posts to developers:

- [Updates to the Pre-Release Review Process](https://store.steampowered.com/news/group/4145017/view/696528162820984745), 3 November 2026: five minutes of play, categories for screenshots, up to 12 business days
- [An update on February 2027 Next Fest](https://store.steampowered.com/news/group/4145017/view/696530069632320391), 30 November 2026: cancelled, reviews and sign-ups are slow

On the AI form: [PC Gamer](https://www.pcgamer.com/software/ai/steam-updates-ai-disclosure-form-to-specify-that-its-focused-on-ai-generated-content-that-is-consumed-by-players-not-efficiency-tools-used-behind-the-scenes/), [GamingOnLinux](https://gamingonlinux.com/2026/01/valve-tweak-steam-ai-disclosure-form-for-developers-to-clarify-its-for-content-consumed-by-players).

Opinions, estimates and the calendar are this guide's own. So is every sentence that begins with "I would".
