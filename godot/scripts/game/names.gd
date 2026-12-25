class_name Names
## Names for shops and other firms. The map knows the real ones; in a game with burglary, arson and a
## tank they are replaced by firms that never existed, unless the player wants the real ones (setting
## "names"). Streets, stations, stops, sights and police stations keep theirs: they are places, not firms.
## A house has the same name every time, whoever looks.

const FIRMS: Array[String] = ["bank", "fuel", "charge", "hospital", "clinic", "stadium", "market"]
## Family names by country, made up or at least rare on a shop front.
const FAMILIES := {
	"de": ["Löffelhuber", "Knatterbach", "Grummelt", "Quarkenheim", "Wackelmann", "Dosenberg", "Schnurrbusch", "Krachenfels", "Zwirnhuber", "Pfützner-Ott", "Hosenfeld", "Trödelmann", "Möppke", "Bratzig", "Schlummerhoff", "Kesselflicker"],
	"fr": ["Boutdepain", "Grosbidon", "Lapluie", "Trouvetou", "Beausabot", "Croquignole", "Malpartout", "Dufromage", "Petitpas", "Sansouci"], "it": ["Mezzopane", "Tuttofumo", "Bellagamba", "Pocodoro", "Scarpalunga", "Malcontento", "Buonasera", "Grattacielo"],
	"es": ["Mediopán", "Buenrostro", "Sietevidas", "Malagana", "Pocapena", "Tresbotas", "Cantaclaro", "Siestalarga"], "nl": ["Kaasjager", "Natteregen", "Fietsenhoek", "Van Trommel", "Slaapkop", "Klompenmaker", "Achterdijk", "Pannenkoek"],
	"jp": ["Nemurikawa", "Hashiriyama", "Amefuri", "Omoikane", "Sorairo", "Karakasa", "Nijimori", "Kazenoko"], "pl": ["Pierogowski", "Deszczyk", "Nocnicki", "Kapustka", "Zawijas", "Grzmotek"],
	"se": ["Knäckebrodd", "Snöstrand", "Kaffegren", "Storstövel", "Halvmåne", "Regnlund"], "no": ["Fjellstøvel", "Kaffedal", "Halvnatt", "Regnvik", "Storsokk", "Brunostad"],
	"": ["Crumbleworth", "Bagshot-Lee", "Muddlethorpe", "Pocketson", "Grimbly", "Overcoat", "Wobbleton", "Nickelsworth", "Dunkerby", "Halfacre", "Sidewinder", "Plumtree-Fox", "Oddfellow", "Ketterwick", "Rustwell", "Snodgrove"] }
const FORMS := { "de": ["%s", "%s", "%s & Sohn", "%s & Töchter", "Beim %s", "%s seit 1974", "Gebrüder %s"], "": ["%s", "%s", "%s & Sons", "%s & Daughters", "%s's", "%s since 1974", "%s Bros."] }
const PUNS := {
	"de": {
		"FOOD": ["Zum müden Dackel", "Zur letzten Kelle", "Goldener Löffel", "Der volle Teller", "Zum halben Hahn", "Schwarzer Topf"], "CAFE": ["Café Kaffeesatz", "Krümel", "Bohne sieben", "Café Halbacht", "Tante Milla"],
		"BAR": ["Letzte Runde", "Schiefe Laterne", "Kaltes Eck", "Nachtfalter"], "PUB": ["Der nasse Hund", "Zum krummen Glas", "Anker & Fass"], "CLUB": ["Kellerkind", "Bassbunker", "Nulluhr", "Stromausfall"],
		"CINEMA": ["Lichtspiele Mond", "Flimmerkiste", "Rex Palast"], "+": ["Löwenzahn-Apotheke", "Eulen-Apotheke", "Kamillen-Apotheke", "Apotheke am Pflaster", "Igel-Apotheke"], "BANK": ["Bank für Kleingeld", "Pfennigbank", "Atlas Kreditbank", "Tresor & Partner", "Notgroschen-Bank"],
		"GAS": ["Tropfen Tank", "Vollgas", "Sprit & Söhne", "Oktan 24"], "ICE": ["Eiszeit", "Kalte Kugel", "Gelato Nordpol"], "PIZZA": ["Pizza Pronto Presto", "Zum schiefen Ofen", "Vier Ecken"], "BURGER": ["Bulettenwerk", "Doppeldecker", "Fettfleck"],
		"SUSHI": ["Roll Kommando", "Kalter Fisch", "Reis & Schein"], "KEBAB": ["Drehmoment", "Spieß Gesellen", "Alles mit scharf"], "NOODLES": ["Nudelholz", "Lange Leitung", "Wok am Sonntag"], "CHICKEN": ["Hahn im Korb", "Flügelschlag"],
		"MARKET": ["Tütenmarkt", "Kaufgut", "Schnapp", "Vorrat", "Marktkorb"], "24/7": ["Spätstück", "Immer Offen", "Nachtschicht"], "BAKERY": ["Kruste", "Brot & Krümel", "Backfisch", "Teigwerk"], "MEAT": ["Die Wurstseite", "Fleisch & Blume"],
		"HAIR": ["Schnittstelle", "Haarscharf", "Kopfsache", "Vier Haareszeiten", "Kamm Over"], "BEAUTY": ["Glanzstück", "Zweites Gesicht"], "FASHION": ["Knopf & Kragen", "Stoffwechsel", "Faden Verloren", "Saum"], "SHOES": ["Sohlenheil", "Auf großem Fuß", "Schnürwerk"],
		"GARAGE": ["Schraube Locker", "Zweite Hand", "Blechschaden"], "CARS": ["Nur ein Vorbesitzer", "Autohaus Tacho"], "ELECTRO": ["Kurzschluss", "Steckdose"], "PHONES": ["Kein Netz", "Handy Kap"], "LIQUOR": ["Flaschengeist", "Korken & Kater"], "TATTOO": ["Tinte Tut Weh", "Unter die Haut"],
		"OPTIC": ["Durchblick", "Scharfe Sache"], "FLOWERS": ["Stiel & Blüte", "Vergissmeinnie"], "BOOKS": ["Eselsohr", "Seite 99", "Kapitel Eins"], "GOLD": ["Glanz & Gloria", "Karat"], "KIOSK": ["Kiosk am Eck", "Blatt & Bonbon"], "LAUNDRY": ["Schleudergang", "Weiße Weste"],
		"PAWN": ["Schnell Zu Geld", "Onkel Pfand"], "HOTEL": ["Hotel Atlas", "Hotel zum Nachtzug", "Hotel Kissen", "Hotel Drei Türen"], "HOSTEL": ["Rucksack", "Zwölf Betten"], "ROOMS": ["Pension Schnarch", "Pension Morgenrot"], "GYM": ["Muskelkater", "Schweiß & Eisen"],
		"CASINO": ["Rot oder Schwarz", "Glücksritter"], "THEATRE": ["Kleine Bühne", "Vorhang Zu"], "EXCHANGE": ["Kurs & Knapp"], "hospital": ["Atlas-Klinikum", "Klinik am Verband", "Spital Zur Naht"], "stadium": ["Kurve-Arena"], "market": ["Wochenmarkt"], "SHOP": ["Krimskrams", "Dies & Das", "Sieben Sachen", "Allerlei"] },
	"": {
		"FOOD": ["The Tired Dachshund", "The Last Ladle", "Golden Spoon", "The Full Plate", "Black Kettle", "Second Helping"], "CAFE": ["Coffee Grounds", "Crumbs", "Bean Seven", "Half Past Eight", "Aunt Milla"],
		"BAR": ["Last Call", "The Crooked Lantern", "Cold Corner", "Night Moth"], "PUB": ["The Wet Dog", "The Bent Glass", "Anchor & Barrel"], "CLUB": ["Basement Kid", "Bass Bunker", "Zero Hour", "Power Cut"],
		"CINEMA": ["Moon Pictures", "The Flicker", "Rex Palace"], "+": ["Dandelion Pharmacy", "Owl Pharmacy", "Camomile Pharmacy", "Plaster & Pill"], "BANK": ["Bank of Small Change", "Penny Trust", "Atlas Credit", "Vault & Partners", "Rainy Day Bank"],
		"GAS": ["Drop", "Full Throttle", "Octane 24", "Last Gallon"], "ICE": ["Ice Age", "Cold Scoop", "North Pole Gelato"], "PIZZA": ["Pizza Pronto Presto", "The Crooked Oven", "Four Corners"], "BURGER": ["Patty Works", "Double Decker", "Grease Spot"],
		"SUSHI": ["Roll Call", "Cold Fish", "Rice & Shine"], "KEBAB": ["Torque", "Spin Doctor", "Extra Hot"], "NOODLES": ["Long Story", "Wok on Sunday", "Use Your Noodle"], "CHICKEN": ["Wing It", "The Early Bird"],
		"MARKET": ["Bagful", "Goodbuy", "Grab", "Larder", "Basket Case"], "24/7": ["Night Shift", "Never Shut", "Insomnia"], "BAKERY": ["Crust", "Bread & Crumb", "Dough Works", "Upper Crust"], "MEAT": ["The Wurst Side", "Prime Suspect"],
		"HAIR": ["Shear Luck", "Close Shave", "Head Office", "Curl Up"], "BEAUTY": ["Second Face", "Polished"], "FASHION": ["Button & Collar", "Loose Thread", "Hemline", "Material Witness"], "SHOES": ["Sole Survivor", "Big Foot", "Laced"],
		"GARAGE": ["Screw Loose", "Second Gear", "Minor Dents"], "CARS": ["One Careful Owner", "Odometer Motors"], "ELECTRO": ["Short Circuit", "Socket"], "PHONES": ["No Signal", "Hang Up"], "LIQUOR": ["Bottle Imp", "Cork & Hangover"], "TATTOO": ["Ink Hurts", "Skin Deep"],
		"OPTIC": ["Seeing Things", "20/20"], "FLOWERS": ["Stem & Bloom", "Forget You Not"], "BOOKS": ["Dog Ear", "Page 99", "Chapter One"], "GOLD": ["Carat", "Glitter & Sons"], "KIOSK": ["Corner Kiosk", "Paper & Candy"], "LAUNDRY": ["Spin Cycle", "Clean Slate"],
		"PAWN": ["Quick Cash", "Uncle's"], "HOTEL": ["Hotel Atlas", "Night Train Hotel", "The Pillow", "Three Doors Hotel"], "HOSTEL": ["The Backpack", "Twelve Beds"], "ROOMS": ["Snore House", "Red Morning Rooms"], "GYM": ["Sore Loser", "Sweat & Iron"],
		"CASINO": ["Red or Black", "House Wins"], "THEATRE": ["The Little Stage", "Final Curtain"], "EXCHANGE": ["Rate & Run"], "hospital": ["Atlas General", "Bandage Memorial", "Stitches Hospital"], "stadium": ["Corner Flag Arena"], "market": ["Street Market"], "SHOP": ["Odds & Ends", "This & That", "Seven Things", "Sundries"] } }
const SAME := { "MOTEL": "HOTEL", "bank": "BANK", "fuel": "GAS", "charge": "GAS", "clinic": "hospital" }

static func invented(word: String, country: String, x: float, y: float) -> String:
	var dice := absi(hash([word, roundi(x), roundi(y), "name"]))
	var tongue := "de" if country in ["de", "at", "ch", "li"] else ""
	var puns: Array = PUNS[tongue].get(SAME.get(word, word), PUNS[tongue].SHOP)
	# A firm that is called after its owner is likelier than a joke, but not by much.
	if not word in ["+", "hospital", "clinic", "stadium", "market"] and dice % 100 < 52:
		var family := country if FAMILIES.has(country) else tongue
		var l: Array = FAMILIES[family]
		var forms: Array = FORMS[tongue]
		return forms[(dice >> 12) % forms.size()] % l[(dice >> 18) % l.size()]
	return puns[(dice >> 8) % puns.size()]

## city: places.json as World keeps it. Changes the names in it.
static func apply(city: Dictionary, country: String) -> void:
	var real: bool = Settings.get_value("names") == "real"
	for part: Array in [[city.get("shops", []), "word"], [city.get("list", []), "kind"]]:
		for q: Dictionary in part[0]:
			if not q.has("name") or part[1] == "kind" and not q.kind in FIRMS: continue
			if not real: q.name = invented(q[part[1]], country, q.x, q.y)
