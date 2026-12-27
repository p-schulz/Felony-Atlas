<p align="center"><img src="docs/images/banner.jpg" alt="Felony Atlas" width="100%"></p>

<p align="center"><b>I made a crime game out of OpenStreetMap. Your street is probably in it.</b><br>
Top-down sandbox. Real cities. Poor judgement.</p>

<p align="center">
<a href="https://github.com/p-schulz/Felony-Atlas/releases"><b>Download</b></a> ·
<a href="#features">Features</a> ·
<a href="#the-full-list">The full list</a> ·
<a href="#the-story">Story</a> ·
<a href="#controls">Controls</a> ·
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
<b>Weather</b><br>Rain, fog, storm and snow. The snow gets ruts where people drive. Somebody spent real time on this. There is also a menu for festivals. [It does things](#festivals).</td>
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
<b>Things to waste money on</b><br>Garages, gun shops, clothes, food, safe houses. They sit where the real city has its shops. The bakery near you may have changed its range.</td>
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
<b>The fire brigade</b><br>Comes about half the time, with three people and hoses. Nobody asks who started it.</td>
</tr>
<tr>
<td><img src="docs/images/torch.jpg" alt="People on fire run past the player with their arms in the air"><br>
<b>Poor decisions, visible from afar</b><br>Whoever catches fire screams and runs for five seconds. It has never helped anyone.</td>
<td><img src="docs/images/postbox.jpg" alt="A yellow post box and a bin beside a bench in Stuttgart"><br>
<b>The actual post box</b><br>Where it stands in real life. Also bottle banks, parking meters and cigarette machines. None of them survive a van.</td>
</tr>
</table>

### The full list

Sorted, because the old list wasn't.

<p align="center">
<a href="#the-city">City</a> ·
<a href="#weather-and-light">Weather and light</a> ·
<a href="#getting-around">Getting around</a> ·
<a href="#on-foot">On foot</a> ·
<a href="#public-transport-and-below">Transport and below</a> ·
<a href="#weapons-and-damage">Weapons</a> ·
<a href="#police">Police</a> ·
<a href="#crime">Crime</a> ·
<a href="#honest-work-and-money">Work and money</a> ·
<a href="#factions-and-story">Factions</a> ·
<a href="#people-and-street-life">Street life</a> ·
<a href="#things-to-find">Things to find</a> ·
<a href="#festivals">Festivals</a> ·
<a href="#christmas">Christmas</a> ·
<a href="#looks-sound-and-settings">Settings</a>
</p>

#### The city

- **Any town.** Yours too, built from OpenStreetMap. Results depend on how bored your local mappers were.
- **Junctions.** Mappers draw a big crossing as four small ones. The generator now notices that it is one crossing. The drivers still don't.
- **Pavements.** They stop at the road, reach the crossing and have lowered kerbs. Roundabouts are round. We had to write code for that.
- **Your address.** Type it in, start there. The commute is gone at last.
- **Up to 4 × 4 kilometres of it.** On a PC. The streets load around you as you go, so there is no loading screen to rob you of the moment.
- **The world does not end at the edge.** Hills, fields and suburbs go on behind it, with lights on at night. You can't go there. It's the countryside, you'd be back in ten minutes.
- **Worlds are saved.** The lamp post you flattened on Tuesday is still flat on Friday.
- **Real shops, real opening hours.** It's Germany. On Sundays you rob nobody.
- **Churches.** Spires, onion domes, flying buttresses, stained glass that glows at night. The clocks are right twice a day.
- **Aerials, dishes, cell masts, radio towers.** On the roofs, with a red light on top at night. Reception is still bad in the subway.
- **Red tiled roofs, stairs to the top, bridges between them.** Over a thousand stairs in Stuttgart alone. Fire safety finally paid off.
- **Lit windows have rooms behind them.** With tenants who go to bed at some point. You can't go up there. It's just nice to know.
- **Walk-in ground floors.** 13 kinds: supermarkets, cafés, bars, banks, a clinic, a police station and more. With clerks, guests and furniture. The floors are dirty on purpose.
- **Trees with leaves.** And branches. Nine kinds, some in planters. In winter only the firs and pines keep theirs. We looked out of the window.
- **Breakable street furniture.** Benches, bins, food stands, bus shelters, yellow post boxes, bottle banks, parking meters, that one grey cabinet. Mapped by volunteers, optional to you.
- **Pavements with kerbstones, footpaths with setts.** Somebody laid every stone in little arcs. You will notice this once and never again.
- **Industry.** Chimneys that smoke, cooling towers, silos, tank farms, warehouses with lorries at the dock, ports with cranes and more containers than sense. All the places crime films end in.
- **Construction sites.** Scaffolding you can climb, a digger, a mixer, a toilet cabin. Nobody is working. It's authentic.
- **Level crossings.** With barriers. The train does not brake. This is not a bug, it's a train.
- **Multi-storey car parks.** You can drive up. All the way. The way down is shorter if you're in a hurry.
- **Café terraces.** Tables, chairs, parasols, guests. Everything is loose except the guests' opinion of you.
- **Taxi ranks.** Get driven for once. Or take the taxi. They leave the keys in.
- **Noise barriers.** Along motorways where people live. They keep the noise out and, up to a point, you.
- **Allotments, campsites, open-air pools.** Sheds, beans, tents, caravans, a five metre board. German summer, minus the rain. Plus the rain.
- **Airports.** Runways with lights, terminals, jet bridges, a radar that turns. Every flight is delayed. Permanently.
- **Autobahn signs.** Blue ones, with the real exits and the real destinations. You will still miss yours.
- **Concrete motorways.** Slabs, tar joints, hard shoulder. You can almost hear the ka-thunk.
- **Guard rails.** They hold. Up to a point. The point is 75 km/h.
- **A city map with navigation.** Press M, click somewhere, and the way there follows the actual streets. In a crime game.
- **Sights.** The real ones. Photograph them for money. Technically this is education.

#### Weather and light

- **Rain, fog, storm and snow.** Puddles collect, wheels leave ruts, boots leave prints.
- **Day and night.** With neon, headlights, street lamps, and rush hours at the hours you'd expect.
- **Seasons for the trees.** Blossom, autumn colours, sticks. Firs and pines sit winter out in green, with snow on top.
- **People dress for it.** Coats, scarves and gloves in January, shorts in July. There is an actual temperature. The city now has better sense than half of its real residents.

#### Getting around

- **Corners are physics now.** The faster you go, the less the wheel has to say. Brake in the middle of one and the rear overtakes you. Steer against it, look like it was planned.
- **Cars, vans, lorries, buses.** They have gears, they dent, they catch fire. Any of them can be yours. That's the premise.
- **Motorcycles, bicycles, e-scooters.** You fall off. It hurts your dignity only.
- **Helicopters.** On flat roofs you can actually reach, by stairs or over a bridge.
- **Boats.** Speedboats and rowing boats, at every shore with enough water.
- **A tank.** I'm not telling you where. The game will.
- **Trailers and caravans.** Back up, couple, drive off. You can sleep in the caravan. Somebody else had plans for it.
- **Towing.** Vans and lorries take the car behind them on the rope. Whose car is not checked.
- **Crashes with mass.** Cars push cars into cars. Then smoke, then fire, then a lesson about distance.
- **Fuel.** Optional. For people who find crime too relaxing.
- **Street races.** Three rivals, nobody closed the road. Bicycles are allowed. That's on you.

#### On foot

- **Climbing.** Up to 21 metres, by drainpipe. Health and safety has left the project.
- **Swimming.** About 60 metres of it. After that you drown. There is an achievement for it, of course.
- **Falling over.** Proper ragdolls, including yours. Knees now bend in one direction only, which took longer than we like to admit. A light hit makes people stumble instead, and some of them even catch themselves. Those who don't get up again on their own, which used to be a problem.
- **Fist fights.** Standing still: punch, punch, kick. On the move: a shove. People take about five of those before they've had enough, three with the bat, and they can be shoved until you get bored.
- **Ragdoll test site.** A square full of volunteers in yellow, on the title screen. Grab them, throw them, send a car, push them down the stairs or into a wall of crates, switch gravity to Moon. No police, no achievements, no paperwork.

#### Public transport and below

- **Trams and trains.** Buy a ticket, don't buy a ticket, or take the lever. The replacement bus will be along shortly.
- **Road tunnels.** Where the real ones are, with ramps, lamps and a traffic jam. The helicopter loses you in there. So does the radio. The patrol cars don't.
- **Overhead wires.** On real masts, along the real lines. The first car has a pantograph. Someone will notice.
- **The underground.** The actual tunnels and stations, down actual stairs. Tiles, benches, escalators that work, people staring at phones. The trains stop now. You can ride them. The police still don't follow you down.
- **Sewers.** For towns without tunnels. Sorry.

#### Weapons and damage

- **Ten of them.** Fists, baseball bat, pistol, submachine gun, shotgun, assault rifle, Molotov, grenade, rocket launcher, flamethrower. Alphabetical order was not considered.
- **Body armour and first aid.** Lying around the city, as in no city ever.
- **Snow remembers.** Footprints, tyre tracks, the spot where you fell over. They are real tracks by real idiots, and they fade after a few minutes.
- **Cars remember.** Dents where you hit something, a bonnet that comes up, doors that hang, a bumper that drags, a windscreen with a spider in it. At some point parts of it stay behind. The garage fixes all of that and has opinions.
- **Taking a car with somebody in it.** Doors open now. Show the driver a gun, take them by the collar, take the seat. Without a gun you skip the first part.
- **Shooting from the wheel.** Pistol and submachine gun. The rocket launcher didn't fit through the window.

#### Police

- **Five levels of heat.** From a patrol car to a you problem.
- **They have a memory.** They look where they last saw you, for the car and the jacket they saw. Change both and you are a stranger.
- **Roadblocks and a helicopter.** From heat four. With a searchlight. And, at five, a rifle.
- **Speed cameras.** At the real spots. With the real speed limits. You wanted realism.
- **Surveillance cameras.** They saw that. They can also be shot, which they see too.
- **Car washes.** Fifteen dollars, six seconds, one star less. Not while they're watching.
- **Sheds and tents.** Garden plots and campsites. Get in, stay quiet, hope the officer doesn't like gardening.
- **Witnesses.** Pedestrians call it in, film it, or hit back. Nobody saw it? Didn't happen.
- **Or join them.** Walk into a station and sign up. Five ranks, from Cadet to Commissioner. Traffic stops at the window, with excuses. Stolen cars, foot chases, armed calls. Three complaints and you are suspended. Three is generous.
- **Real stations and hospitals.** That's where you wake up after "Busted" and "Wasted".

#### Crime

- **Shop robberies.** Walk up with a gun. The money comes slowly, the police don't. One owner in four has a gun as well.
- **Jewellers.** The till is the boring part. The showcases are glass, a bat is a bat, and what lay inside goes into your pockets. Then somebody has to buy it, and every trader pays something else.
- **Banks, in stages.** Look around, find a crew, a car, a way in and a way out. The way out is the part people forget.
- **Armoured vans.** They drive around with money. You see where this is going.
- **Goods.** Buy cheap in one district, sell in another. Prices change daily. It's an MBA, but honest.
- **A man who wants three cars.** Particular ones. In one piece. Scratches are deducted.

#### Honest work and money

- **Taxi, ambulance, police, fire engine.** Get in, press Caps Lock, do the job. It pays worse than crime. Also realistic. Every police or ambulance job you finish buys 15 seconds for the next one.
- **Businesses.** Buy a bar. It pays every night, until someone from another faction comes to redecorate.
- **Offices and warehouses.** Also for sale. A warehouse holds as much as a lorry, and nobody asks what.
- **Garages.** Repair, and paint in a colour the police haven't met yet.
- **Gun shops, clothes, food, pharmacies.** At least one pharmacy is always open. As in real life, it's the other one.
- **Safe houses with a wardrobe** and room for two cars. More than most flats in Stuttgart.

#### Factions and story

- **Musterstadt.** A tutorial town, on the title screen, no download. One square kilometre with a square, an underground, a motorway ring, factories, a harbour, a lake and three jewellers in one street. Rosa has five extra jobs there, one for each thing you would otherwise find out by accident. No such place exists, which is why the underground is on time.
- **Rosa's lessons.** Five small jobs for the first ten minutes. A tutorial, but she pays, and nobody says "press X to look at the sky".
- **Three acts, 19 missions, two endings.** [More below](#the-story).
- **Standing.** Five factions remember what you did. It decides who still calls.
- **Turf.** They share the real districts. Be nice and they wave. Be yourself and they shoot.
- **Gang wars.** Streets change owners. Also yours, while you're away buying a sandwich.
- **A crew.** Two people who shoot at what you shoot at. They want to be paid.
- **A mission editor.** In the main menu. Fifteen kinds of steps, your own dialogue, on any map. Missions are small files, so you can send them to people. Sorry, people.
- **Missions that don't end.** The phone keeps ringing. Forever. Sounds like a job. Pick a trade:
  - **Contracts.** A name, a jacket colour, a street. Quiet pays extra. Sometimes they sit in an office, in the furthest room. It's always the furthest room.
  - **Beatings.** Fists or a bat only. The client wants his money back, not a funeral.
  - **Wrecking.** Crates, slot machines, printing presses, barrels. One of these explodes, guess.
  - **Carrying.** Into a building, out of it, across town, into the next one. Onto the counter, not the doorstep.

#### People and street life

- **Traffic with rules.** Lights, right of way, bus stops, cyclists who stop at red. I know. Suspend your disbelief.
- **Traffic jams.** They spread. They have causes. You are usually one of them.
- **Pedestrians with faces.** They blink, look around, check their watch and put their hands in their pockets. They have fingers now. You will still only see them for four seconds.
- **Pedestrians on e-scooters.** On the pavement. At you.
- **Local services.** Police, ambulances and fire engines look like the country you are in, down to the uniforms. You get arrested in the right colours.
- **Paramedics.** One time in four. If the ambulance is stuck, they run.
- **Festivals, markets, demonstrations, roadworks.** Streets close, stalls go up. Guess which one lasts longest.
- **Dogs, pigeons, foxes.** You cannot hurt them. We checked what the internet would say.
- **A newspaper.** Every morning, about what you did. They never print your side.

#### Things to find

- **Hidden packages, stunt ramps, rampages.** 20, some, and 5 per city. You know the drill. It's 2001 somewhere.
- **A task of the day.** The same one for everybody. Days in a row pay more. Yes, we know how that works.
- **Achievements.** 57 of them. Each one unlocks a cheat, so crime does pay, eventually. [The list](docs/achievements.md), if you like spoilers.
- **Cheats.** 57 as well. Never wanted, super punch, a fire engine out of nowhere.
- **An opening film for every new world.** Your town from above, one of its streets, a ringing phone, you. Shot on location, because it is your town. Any key skips it, we know you.
- **Photo mode and replay.** The last twelve seconds, from the angle where it looked intended.

#### Festivals

- **Eight of them.** New Year's Eve, Carnival, Easter, Midsummer, an autumn fair, Halloween, Thanksgiving and Christmas. The game looks at the calendar, or you pick one in the Festivals menu, any time, while playing. Easter in November is between you and your conscience.
- **The town dresses up.** Bunting, lanterns, wreaths, pumpkins and hay bales on the shopping streets, and one large thing per square: a clock tower, a jester, an egg, a maypole, a tent, a pumpkin. All of it wins against cars.
- **So do the people.** Witches, skeletons, clowns, rabbits, lederhosen, turkeys. The bank robber in the devil costume is you.
- **Something to find at each.** Eggs, sweets, gingerbread hearts. Pumpkins to smash, one in five of which has a fuse. Bonfires to jump over. Turkeys that have to be caught first. Money for each, a costume for the set.
- **Fireworks.** Over the roofs on New Year's Eve, all at once at midnight. Also as a weapon, which is not what the packaging says.

#### Christmas

- **The whole town is decorated.** Fir garlands across the shopping streets, bows, stars, lights in the shop windows, wrapped lamp posts, candles on the café tables, strings of bulbs in the park. The council clearly had budget left.
- **One big tree per square.** Ten metres, with presents. It wins against any car. The snowmen do not.
- **Two pedestrians in a hundred are Santa.** While it is Christmas. Hit one, by whatever means, and you get his magic.
- **A sleigh with four reindeer.** Caps Lock on foot, or the Sleigh button. It flies.
- **A present cannon.** Endless. Gift-wrapped. It explodes.
- **The costume comes with a job.** Work button in the sleigh. Presents go down chimneys, parcels go to doors, by cannon or by hand. What lands on target is a gift. What misses is still an explosive.
- **Nothing hurts you or the sleigh** until Christmas is over. The police can still arrest you. They have no sense of occasion.

#### Looks, sound and settings

- **Grit.** Violet nights, dusty days, wet asphalt that mirrors every lamp and siren. If you liked it clean, there is a switch. We are not hurt.
- **Neon, canopies, graffiti, fire escapes.** Stuttgart has never looked so guilty.
- **Pitches, fences, barriers.** Football, basketball, tennis, with nets one can see through and goals one can drive into. No referee.
- **Cars from before airbags.** Angular saloons, estates with fake wood, a coupe with stripes. There are people in them now, with seats. They saw what you did.
- **Car radio.** Five stations, your own music, and a police band that gets more nervous the worse you behave.
- **Echo where there should be one.** Tunnels, stations, large rooms. Indoors the street gets dull, under water everything does. Under water you have other problems.
- **Chase music.** Starts at two stars and gets louder with each. It is not a reward.
- **Comic words.** With an off switch.
- **Blows with weight.** The clock stops for a blink when something lands, the controller shakes, an arc tells you who did it. Low on health, the world loses its colour. So would you.
- **Your own clock.** A day takes six minutes, 24, a real one, or never ends. Or the game takes the time from your computer. Then the shops are shut when yours are.
- **A sky.** Tilt the camera down and there is one. Clouds, stars, a moon with the right phase, sunsets nobody asked for. From above you still only see roofs.
- **People with habits.** They phone, smoke, carry shopping, stop to chat. Crash and they film it. Nearly hit them and they jump, then shake a fist. Fair.
- **Small weather.** Wipers in the rain, windows down and elbows out in summer, breath in the frost. Nobody asked, everybody notices.
- **A weapon wheel.** Hold the button, time crawls, pick your bad idea in peace. Works with mouse, stick and thumb.
- **Buttons that look like buttons.** Xbox, PlayStation, Nintendo or keycaps, whatever you are holding.
- **An invoice after every job.** Time, hits, damage, bonus. Being fast, accurate and unhurt pays. Pick two.
- **Ink outlines.** Every car, person and bin gets a black line. Pairs well with the comic words. There is a switch if you hate it.
- **Facades with things on them.** Balconies, sills, shutters, awnings, air conditioners. Somebody left a chair out.
- **Hydrants.** Drive over one and it does exactly what films promised. It also puts out your car, if you park well.
- **Bushes, ferns, wild flowers.** In parks, meadows and woods. Please do not drive through them. You will drive through them.
- **Fire that spreads.** Grass, bushes, trees, cars, house fronts. One Molotov is now a landscaping decision. Rain helps.
- **A fire brigade.** Shows up about half the time. With helmets, hoses and no questions.
- **People catch fire.** They scream, run five seconds in no useful direction and fall over well done. Stop, drop and roll is not implemented.
- **Shop signs.** The kebab place around the corner has its sign, under a name nobody can sue us for. Prefer the real ones? There is a switch. The adverts are for companies that legally do not exist.
- **Three cameras.** Straight down, tilted, or tilted and turning with you (F). Right stick, a finger or Page Up / Down sets the angle, down to nearly level. You can see yourself between tall houses now. So can the police.
- **Contrast, saturation, shade, glow, retro pixels, blood.** Sliders and switches. Knock yourself out.
- **Roads too narrow?** Shrink all cars and people to as little as half their size. The houses add floors to match. We don't judge.
- **Keyboard, mouse, gamepad, touch.** The whole game, menus included. Gamepads on Android too, so your handheld may finally have a purpose.
- **Change every key.** Keyboard, mouse, gamepad. The game will call the key by its new name and never mention the old one again.
- **Graphics from toaster to space heater.** Four presets, resolution, draw distance, level of detail, frame limit, the usual suspects. Or let it benchmark your machine and pick for you. F3 shows whose fault the stutter is.
- **Four questions before you start.** Language, brightness, text size, controls. Then it leaves you alone.
- **Bigger text, bigger interface, no flashing lights, no shaking.** For eyes with opinions.
- **16 cities in the box.** Amsterdam to Zurich. Built in seconds, no internet needed.
- **English and German.** Es gibt keine Ausrede.

## The story

Yes, there is one. You are **Mika Falk**, a courier. Eleven years of not asking questions, and then you deliver one wrong
parcel. Meanwhile someone is redrawing the city map, and the houses on it change owners. Apparently you're involved now.

Three acts, 19 missions, two decisions, two endings. Five factions keep track of what you did for them, and to them: the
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
| Work: taxi, ambulance, police, fire | Caps Lock | Work |
| Call the sleigh, on foot | Caps Lock | Sleigh |
| Deliver presents, in the sleigh | Caps Lock | Presents |
| Radio, horn | I, H | Radio, Horn |
| Menu | Escape | Menu |

**Gamepad:** left stick walks and steers, right stick turns and tilts the camera (from above it aims), RT fires or accelerates, LT
aims or brakes, Y gets you into cars. Works on Android handhelds as well, in theory: tell us how it went. The full list is in the game under Controls, where nobody will look.

## Play it

<img src="docs/images/phone.jpg" alt="The game with touch controls on a phone" width="50%" align="right">

**Android:** get the APK from the [releases](https://github.com/p-schulz/Felony-Atlas/releases), open it on the phone and
allow the installation. Needs Android 7 and a 64-bit phone. It's an early test version, so set expectations accordingly.

**Linux:** get the `.tar.gz` from the [releases](https://github.com/p-schulz/Felony-Atlas/releases), unpack it, start
`felony-atlas.x86_64`. Needs a 64-bit PC and a graphics card with Vulkan. You use Linux, you've been through worse.

**Windows:** get the `.zip` from the [releases](https://github.com/p-schulz/Felony-Atlas/releases) (0.3.2 or newer), unpack it, start
`felony-atlas.exe`. Windows will warn you about an unknown publisher. That's us. More info, Run anyway.

<br clear="right">

## FAQ

**Is this GTA?**
No. It's from above, it has buses that stop at bus stops, and the lawyers would like you to read the title again.

**Is my house in it?**
If it's on OpenStreetMap, yes. If it isn't, you can add it there. That helps everyone, not just people with a rocket launcher.

**Multiplayer?**
Half a yes. Up to eight friends in one city through Steam: you see each other, ram each other and chat about whose fault it was. Guests get empty streets for now, and the downloads come without Steam, so you have to build it yourself (`python3 tools/build.py steam`). [The rest is a plan](docs/multiplayer-plan.md).

**My city looks wrong.**
Could be the map, could be the game. [Open an issue](https://github.com/p-schulz/Felony-Atlas/issues), name the place, and
we'll find out whose fault it is.

**Can I help?**
Yes. One script, `tools/build.py`, builds everything on your own computer, see [building and testing](docs/building.md). Then look at [where things stand](docs/progress.md). The [devlog](docs/devlog.md) shows how it looked before, if you need encouragement.

## Credits

Map data © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), ODbL. They did the hard part. Elevation
from Terrain Tiles on AWS Open Data. Made with [Godot](https://godotengine.org). Fonts: Bangers, Oswald, Pacifico, Lobster, Righteous, Playfair Display, Alfa Slab One and Bebas Neue, SIL Open Font License;
Special Elite, Apache 2.0. Pictograms on shop signs from [Material Design Icons](https://pictogrammers.com), Apache 2.0. Felony Atlas grew out of the browser prototype [osm_web-view](https://github.com/p-schulz/osm_web-view).

Work of fiction. Please return the cars.
