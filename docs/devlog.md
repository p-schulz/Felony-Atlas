# Devlog

How a browser prototype became this, in the order it happened. Most pictures are test shots taken while the work was going on,
which is why the early ones look like evidence. Where a "now" picture was taken again later from the same spot, it says so.

Nobody planned to show the first ones to anybody.

For the technical version there is [progress.md](progress.md).

1. [The port](#1-the-port)
2. [People](#2-people)
3. [Vehicles](#3-vehicles)
4. [The menu](#4-the-menu)
5. [Comic words](#5-comic-words)
6. [One street, three times](#6-one-street-three-times)
7. [Night](#7-night)
8. [Snow and rain](#8-snow-and-rain)
9. [Explosions](#9-explosions)
10. [Roofs and stairs](#10-roofs-and-stairs)
11. [Trees](#11-trees)
12. [Things that fly, things that float](#12-things-that-fly-things-that-float)
13. [The underground](#13-the-underground)
14. [Road tunnels](#14-road-tunnels)
15. [Buildings as one solid](#15-buildings-as-one-solid)
16. [Outlines and paving](#16-outlines-and-paving)
17. [Parks, on fire](#17-parks-on-fire)
18. [The gritty look](#18-the-gritty-look)
19. [Liveries](#19-liveries)
20. [Blinded by the light](#20-blinded-by-the-light)
21. [Industry and the Autobahn](#21-industry-and-the-autobahn)
22. [Shadows nobody saw](#22-shadows-nobody-saw)
23. [Rooms behind doors](#23-rooms-behind-doors)
24. [Hair at 200 metres](#24-hair-at-200-metres)
25. [Cancelled appointments](#25-cancelled-appointments)
26. [Falling over, properly](#26-falling-over-properly)
27. [Ten places you drive past](#27-ten-places-you-drive-past)
28. [A town that does not exist](#28-a-town-that-does-not-exist)
29. [Measuring instead of guessing](#29-measuring-instead-of-guessing)
30. [Doors](#30-doors)
31. [Dents](#31-dents)
32. [Snow, again](#32-snow-again)
33. [Explosions, again](#33-explosions-again)
34. [Churches](#34-churches)
35. [The end of the world](#35-the-end-of-the-world)
36. [Dressed for the weather](#36-dressed-for-the-weather)
37. [Impact](#37-impact)
38. [Something to look up at](#38-something-to-look-up-at)
39. [Habits](#39-habits)
40. [Interface, again](#40-interface-again)
41. [Christmas, municipal edition](#41-christmas-municipal-edition)
42. [Trees in winter](#42-trees-in-winter)
43. [Reception](#43-reception)
44. [Corners](#44-corners)
45. [The tank, properly](#45-the-tank-properly)
46. [One crossing is one crossing](#46-one-crossing-is-one-crossing)
47. [Pavements and circles](#47-pavements-and-circles)
48. [What it sounds like in a tunnel](#48-what-it-sounds-like-in-a-tunnel)
49. [Police cars that arrive](#49-police-cars-that-arrive)
50. [Eight reasons to celebrate](#50-eight-reasons-to-celebrate)
51. [Small print](#51-small-print)
52. [Other people](#52-other-people)
53. [2089](#53-2089)
54. [Horns, sirens, drinks](#54-horns-sirens-drinks)
55. [A story with a map in it](#55-a-story-with-a-map-in-it)
56. [The second trailer](#56-the-second-trailer)
57. [Things that trembled](#57-things-that-trembled)
58. [Going up](#58-going-up)
59. [Tyre tracks on grass](#59-tyre-tracks-on-grass)
60. [1.0.0](#60-100)
61. [Pictures instead of questions](#61-pictures-instead-of-questions)
62. [A skull, a throat, some cloth](#62-a-skull-a-throat-some-cloth)
63. [Haarmony](#63-haarmony)
64. [A third less](#64-a-third-less)
65. [Beep](#65-beep)
66. [Rain, by lamplight](#66-rain-by-lamplight)
67. [Closer to the cars](#67-closer-to-the-cars)
68. [Something to hold](#68-something-to-hold)
69. [Six opinions about a menu](#69-six-opinions-about-a-menu)
70. [Blood Sky](#70-blood-sky)
71. [One face, three attempts](#71-one-face-three-attempts)
72. [Three ways to play](#72-three-ways-to-play)
73. [Edges one can trust](#73-edges-one-can-trust)
74. [Are you sure?](#74-are-you-sure)
75. [The trailer, partly drawn](#75-the-trailer-partly-drawn)
76. [The tram goes down](#76-the-tram-goes-down)
77. [Steps](#77-steps)
78. [Two scans](#78-two-scans)
79. [Ink](#79-ink)
80. [From film to page](#80-from-film-to-page)
81. [Dark deco](#81-dark-deco)
82. [Six skulls](#82-six-skulls)
83. [Something to do](#83-something-to-do)
84. [The paint box](#84-the-paint-box)
85. [Things to hold](#85-things-to-hold)
86. [Furniture](#86-furniture)
87. [Only what moves](#87-only-what-moves)
88. [A hole in the roof](#88-a-hole-in-the-roof)
89. [How hard would you like it](#89-how-hard-would-you-like-it)
90. [Practice](#90-practice)
91. [Five people with a grudge](#91-five-people-with-a-grudge)
92. [628 numbers](#92-628-numbers)
93. [The way down is the way down](#93-the-way-down-is-the-way-down)
94. [Reading the map](#94-reading-the-map)
95. [No place like it](#95-no-place-like-it)
96. [Rain that was not there](#96-rain-that-was-not-there)
97. [Nothing, but cloudy](#97-nothing-but-cloudy)
98. [Show your teeth](#98-show-your-teeth)
99. [The customer is holding a controller](#99-the-customer-is-holding-a-controller)
100. [A city painted black](#100-a-city-painted-black)
101. [Your street, as scenery](#101-your-street-as-scenery)
102. [Towed](#102-towed)
103. [Commands](#103-commands)
104. [An alphabet of crime](#104-an-alphabet-of-crime)
105. [Stairs to a wall](#105-stairs-to-a-wall)
106. [Closed for stocktaking](#106-closed-for-stocktaking)
107. [Everybody has a shadow](#107-everybody-has-a-shadow)

## 1. The port

*22 December*

The original is a three.js page that turns OpenStreetMap into a city and lets you steal its cars. The simulation of traffic, people and
trams went to C++ as a Godot extension, and was compared with the JavaScript until 60 seconds of traffic differed by less than a
millionth of a millimetre. Then the map generator went to C++ too, which made it about five times as fast. After that the port was allowed to
have opinions of its own. The first was that roads have curves: mappers draw them as straight pieces, so the generator
now lays a curve through the points.

<table><tr>
<td width="100%"><img src="devlog/port.jpg" alt="The first day: curved roads, flat everything else. The portrait of the caller is a grey circle."><br><sub>The first day: curved roads, flat everything else. The portrait of the caller is a grey circle.</sub></td>
</tr></table>

<table><tr>
<td width="100%"><img src="devlog/portraits.jpg" alt="Ten drawn portraits"><br><sub>A day later the callers had faces. One is a telephone.</sub></td>
</tr></table>

## 2. People

*22 to 25 December*

**First version:** a head, a jacket and two trouser legs, taken over from the prototype. From above, fine. From anywhere else, a chess piece.

**Second version:** sixteen rounded parts with knees, elbows and ragdoll physics, later with coats, skirts, hair and patterned clothes. They could
fall down convincingly. Standing next to each other they looked like a shop window.

**Now:** one skin over 22 bones. The body is shaped as a distance field and meshed in three levels of detail. Faces are painted, eyes move and blink,
and feet stay where they were put down. The first women of this version had the chin of a boxer, which was pointed out and corrected.

<table><tr>
<td width="50%"><img src="devlog/people-1.jpg" alt="First version. The legs are on loan."><br><sub>First version. The legs are on loan.</sub></td>
<td width="50%"><img src="devlog/people-2.jpg" alt="Second version: joints, coats, the same three pullovers."><br><sub>Second version: joints, coats, the same three pullovers.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/people-3.jpg" alt="Now: seams, zips, boots, hands that close."><br><sub>Now: seams, zips, boots, hands that close.</sub></td>
<td width="50%"><img src="devlog/faces.jpg" alt="The faces. They have seen things."><br><sub>The faces. They have seen things.</sub></td>
</tr></table>

## 3. Vehicles

*22 to 24 December*

**First version:** boxes with a car painted on them. The paint did the work.

Then a Python script learned to sculpt: bodies are shaped from curves, with wheel arches, pillars and bumpers, before the paint goes on.
That gave smooth cars from no particular decade. So four angular ones from the seventies and eighties followed, and every second car is one of them.
Seats and driver behind the glass are not modelled. The shader follows your view through the window and works out what it would hit.

<table><tr>
<td width="50%"><img src="devlog/cars-1.jpg" alt="First version: painted boxes."><br><sub>First version: painted boxes.</sub></td>
<td width="50%"><img src="devlog/cars-2.jpg" alt="The sculpted bodies, before paint."><br><sub>The sculpted bodies, before paint.</sub></td>
</tr></table>

<table><tr>
<td width="100%"><img src="devlog/cars-3.jpg" alt="Now, retaken on the same kind of car park."><br><sub>Now, retaken on the same kind of car park.</sub></td>
</tr></table>

## 4. The menu

*22 to 24 December*

**First version:** a form. It had everything, like a form.

**Second version:** a menu from the nineties, with fat pixels and bevelled steel, because somebody asked for it.

**Now:** a wet street at night with a patrol car waiting. No pixels, because the same somebody asked for that.

<table><tr>
<td width="50%"><img src="devlog/menu-1.jpg" alt="First version: tax return."><br><sub>First version: tax return.</sub></td>
<td width="50%"><img src="devlog/menu-2.jpg" alt="Second version: 1994."><br><sub>Second version: 1994.</sub></td>
</tr></table>

<table><tr>
<td width="100%"><img src="devlog/menu-3.jpg" alt="Now: it rains."><br><sub>Now: it rains.</sub></td>
</tr></table>

## 5. Comic words

*22 December*

Every sound near the player is reported to a table, and the table turns some of them into words. BOOM is one line in it, so is KLONK.
"Wasted" and "Busted" print the whole picture in ink dots. This one hardly changed since the first evening. Some things are right at once.

<table><tr>
<td width="50%"><img src="devlog/comic-1.jpg" alt="All words at the same time. Does not happen in the game. Usually."><br><sub>All words at the same time. Does not happen in the game. Usually.</sub></td>
<td width="50%"><img src="devlog/comic-2.jpg" alt="Busted."><br><sub>Busted.</sub></td>
</tr></table>

## 6. One street, three times

*23 to 25 December*

The same junction in Stuttgart, the same camera.

**First version:** one concrete front, one pavement, one roof, repeated until the city was full.

**Second version:** all surfaces painted anew by a script, with relief. Fronts are put together from bays, with doors and shop windows at street level.

**Now:** kerbstones, window sills, worn paint on the road, patched asphalt, floors as high as the people need them, and light with a colour.

<table><tr>
<td width="50%"><img src="devlog/street-1.jpg" alt="First version, on 23 December."><br><sub>First version, on 23 December.</sub></td>
<td width="50%"><img src="devlog/street-2.jpg" alt="Fifteen minutes later."><br><sub>Fifteen minutes later.</sub></td>
</tr></table>

<table><tr>
<td width="100%"><img src="devlog/street-3.jpg" alt="Now, retaken from the same spot."><br><sub>Now, retaken from the same spot.</sub></td>
</tr></table>

## 7. Night

*22 to 24 December*

**First version:** light was a picture of light, painted on the ground. Cheap and pretty, and it shone through walls. The office block on the right shows
the other problem: every window was the same window.

**Second version:** real light sources for lamps, headlights, tail lights and sirens. Correct, and everything between the lamps was black.

**Now:** the lamps peak lower and reach further, and the night is violet instead of black. Windows have rooms behind them, with tenants, blinds and different bedtimes.

<table><tr>
<td width="50%"><img src="devlog/night-1.jpg" alt="First version: painted light, one window for all."><br><sub>First version: painted light, one window for all.</sub></td>
<td width="50%"><img src="devlog/night-2.jpg" alt="Second version: real light, real darkness."><br><sub>Second version: real light, real darkness.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/grit-3.jpg" alt="Before the change of light. Same street, same lamp."><br><sub>Before the change of light. Same street, same lamp.</sub></td>
<td width="50%"><img src="devlog/grit-4.jpg" alt="After it."><br><sub>After it.</sub></td>
</tr></table>

## 8. Snow and rain

*22 to 24 December*

**First version:** the ground was white, evenly, like in a catalogue. Now snow lies in drifts, wheels press ruts into it, boots leave prints, and rain collects in puddles
where the road is low.

Flakes and drops used to be tied to the player, so in a fast car the weather came along. Now they are fixed to the world and you drive through them.

<table><tr>
<td width="100%"><img src="devlog/snow-1.jpg" alt="First version: evenly white."><br><sub>First version: evenly white.</sub></td>
</tr></table>

## 9. Explosions

*23 December*

**First version:** orange balls. No picture survives, which is for the best. The new particles are moved by the graphics card alone, so there can be many of them: flash, fire that turns into smoke, sparks, bits that land somewhere. The first attempt was mostly white and had to be talked down.

<table><tr>
<td width="50%"><img src="devlog/blast-1.jpg" alt="First attempt with the new particles: overexposed."><br><sub>First attempt with the new particles: overexposed.</sub></td>
<td width="50%"><img src="devlog/blast-2.jpg" alt="A quarter of an hour later: a car, formerly."><br><sub>A quarter of an hour later: a car, formerly.</sub></td>
</tr></table>

## 10. Roofs and stairs

*23 December*

**First version:** all roofs were flat, because hardly anyone maps their shape. Stuttgart objected.

Now old apartment houses get red tiles, chimneys and a ridge along the street they belong to. The address decides which street that is.
Flat roofs got stairs up from the street, and bridges between them. Fewer stairs than before, though: they don't go up a roof with tiles.

<table><tr>
<td width="50%"><img src="devlog/roofs-1.jpg" alt="First version: flat, everywhere."><br><sub>First version: flat, everywhere.</sub></td>
<td width="50%"><img src="devlog/roofs-2.jpg" alt="After: 809 red roofs in the centre alone."><br><sub>After: 809 red roofs in the centre alone.</sub></td>
</tr></table>

## 11. Trees

*23 December*

**First version:** green lumps on sticks. Good enough from a helicopter, and there were no helicopters.

Now there are nine kinds that grow in C++ when a map loads: trunk, limbs, twigs, leaves, three shapes each. A street mostly has one kind, a park has a mix.
Trees on pavement stand in planters. In the options they can have seasons.

<table><tr>
<td width="50%"><img src="devlog/trees-1.jpg" alt="First version, seen from inside the problem."><br><sub>First version, seen from inside the problem.</sub></td>
<td width="50%"><img src="devlog/trees-2.jpg" alt="After: spruce, pine, linden, birch."><br><sub>After: spruce, pine, linden, birch.</sub></td>
</tr></table>

## 12. Things that fly, things that float

*23 December*

Helicopters stand on flat roofs one can reach by stairs. The police have one too, with a searchlight. The first boats came half an hour after that, and with them the discovery that
the player could drive a car into a lake without any consequences. There are consequences now, and an achievement.

<table><tr>
<td width="50%"><img src="devlog/heli.jpg" alt="A helicopter on a roof with stairs."><br><sub>A helicopter on a roof with stairs.</sub></td>
<td width="50%"><img src="devlog/boat.jpg" alt="A speedboat, with wake."><br><sub>A speedboat, with wake.</sub></td>
</tr></table>

## 13. The underground

*23 to 25 December*

**First version:** the real tunnels, as bare tubes with a track in them. You got in by pressing a button at a painted door. Trams passed through and never stopped,
because there was nothing to stop at.

**Then stairs:** real holes in the pavement, where the map has an entrance and there is room for one. The step you take on the street goes on underground.

**Now:** a hall for every mapped platform, with tiles, benches, lamps, stairs, a level above and passages to the exits. Nobody models doors or platform edges.
A plan is a list of floors with a height, and a wall appears wherever a floor ends at nothing. Trains stop, people get off.

<table><tr>
<td width="50%"><img src="devlog/metro-1.jpg" alt="First version: a tube, a tram, darkness."><br><sub>First version: a tube, a tram, darkness.</sub></td>
<td width="50%"><img src="devlog/metro-2.jpg" alt="The stairs. No button needed."><br><sub>The stairs. No button needed.</sub></td>
</tr></table>

<table><tr>
<td width="100%"><img src="devlog/metro-3.jpg" alt="Now: a station."><br><sub>Now: a station.</sub></td>
</tr></table>

## 14. Road tunnels

*23 December*

The generator used to leave them out, so main roads ended at a wall. Now they run from portal to portal with ramps, lamps and traffic.
The hard part was seeing anything: the city is above you. So it is cut open in a round window around the player, streets, houses and all.

<table><tr>
<td width="50%"><img src="devlog/tunnel-1.jpg" alt="The first cut through the road above."><br><sub>The first cut through the road above.</sub></td>
<td width="50%"><img src="devlog/tunnel-2.jpg" alt="The same thing at night, with lamps in it."><br><sub>The same thing at night, with lamps in it.</sub></td>
</tr></table>

## 15. Buildings as one solid

*23 December*

**First version:** every house was a box of its own. Where two touched, two walls stood in the same place and flickered, and roofs lay on roofs.

Now houses are joined like solids: what is inside a neighbour goes. In one square kilometre of Stuttgart, 6,605 m² of walls stood twice. Now it's 3.

<table><tr>
<td width="50%"><img src="devlog/union-1.jpg" alt="Before: two roofs, both of the opinion that they are on top."><br><sub>Before: two roofs, both of the opinion that they are on top.</sub></td>
<td width="50%"><img src="devlog/union-2.jpg" alt="After: one roof."><br><sub>After: one roof.</sub></td>
</tr></table>

## 16. Outlines and paving

*24 December*

Vehicles, people and small things got an ink line, streets and houses did not. Everything with a line is drawn a second time, a little larger, black and inside out, so only the rim shows. The herringbone paving was accurate
and far too busy, so the stones got larger.

<table><tr>
<td width="50%"><img src="devlog/paving-1.jpg" alt="Before."><br><sub>Before.</sub></td>
<td width="50%"><img src="devlog/paving-2.jpg" alt="After, slightly further away: ink lines, larger stones."><br><sub>After, slightly further away: ink lines, larger stones.</sub></td>
</tr></table>

<table><tr>
<td width="100%"><img src="devlog/paving-3.jpg" alt="A day later, with shop signs, an awning and an invented café."><br><sub>A day later, with shop signs, an awning and an invented café.</sub></td>
</tr></table>

## 17. Parks, on fire

*24 December*

Parks were lawns with trees. Now bushes, ferns, flowers and tall grass grow along their edges, worked out when the map loads. They burn, and so does the grass, and the fire moves on.
That called for a fire brigade. It comes about half the time.

<table><tr>
<td width="50%"><img src="devlog/fire-1.jpg" alt="First version: one kind of bush, already in trouble."><br><sub>First version: one kind of bush, already in trouble.</sub></td>
<td width="50%"><img src="devlog/fire-2.jpg" alt="After: flowers, and the same trouble."><br><sub>After: flowers, and the same trouble.</sub></td>
</tr></table>

## 18. The gritty look

*24 December*

The game was clean and a bit grey. The new look has warm, dusty days and violet nights, dirt in the corners, cracks, tar seams, litter and posters, and streets that stay damp for a while and mirror the neon.
The old one is still there under Options > Graphics > Style, for people with tidy flats.

<table><tr>
<td width="50%"><img src="devlog/grit-1.jpg" alt="Before."><br><sub>Before.</sub></td>
<td width="50%"><img src="devlog/grit-2.jpg" alt="After, a little closer."><br><sub>After, a little closer.</sub></td>
</tr></table>

## 19. Liveries

*24 December*

**First version:** one ambulance for the whole planet. Now police, medics and fire brigade wear what is usual in the country of the map: fourteen of them, and one for everywhere else. Words and colours follow the country, crests are left out on purpose.

<table><tr>
<td width="100%"><img src="devlog/livery-1.jpg" alt="First version: international."><br><sub>First version: international.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/livery-2.jpg" alt="After: Germany."><br><sub>After: Germany.</sub></td>
<td width="50%"><img src="devlog/livery-3.jpg" alt="The United Kingdom."><br><sub>The United Kingdom.</sub></td>
</tr></table>

## 20. Blinded by the light

*24 December*

The trailer had a shot of a car coming towards the camera in the rain. It came out white. All of it. Headlights mirrored in a wet road are hundreds of times brighter than white, and the glow spread that over the whole picture.
Now there is a limit.

<table><tr>
<td width="50%"><img src="devlog/glare-1.jpg" alt="Before. There is a car in this picture."><br><sub>Before. There is a car in this picture.</sub></td>
<td width="50%"><img src="devlog/glare-2.jpg" alt="After. There it is."><br><sub>After. There it is.</sub></td>
</tr></table>

## 21. Industry and the Autobahn

*25 December*

Everything outside the centre was a house or a lawn. Now there are factories, tank farms, ports, power plants and airports, built from what the map says and from what nobody bothers to map, such as containers.

The motorway got concrete slabs, blue signs with real exits, guard rails and a wall in the middle. A test picture of it had grass growing in a lane right before an exit: the ground between two parting roads was cut in half, which took a piece out of the lane beside it.
Now the road stays wide until the other one has left. That helped in town as well.

<table><tr>
<td width="50%"><img src="devlog/works.jpg" alt="A factory with a saw-tooth roof, and containers."><br><sub>A factory with a saw-tooth roof, and containers.</sub></td>
<td width="50%"><img src="devlog/motorway.jpg" alt="A concrete motorway with rails on both sides."><br><sub>A concrete motorway with rails on both sides.</sub></td>
</tr></table>

## 22. Shadows nobody saw

*25 December*

All cars used to cast real shadows. Now only yours does, the others keep the soft one underneath. The surprise was that most of the cost were people: every lamp drew everybody in town. Lamps now ignore whoever is far away, which saves a third of the triangles in shadow by day and two fifths at night.

<table><tr>
<td width="50%"><img src="devlog/shadow-1.jpg" alt="Before."><br><sub>Before.</sub></td>
<td width="50%"><img src="devlog/shadow-2.jpg" alt="After. That is the point."><br><sub>After. That is the point.</sub></td>
</tr></table>

## 23. Rooms behind doors

*25 December*

Shops used to be a menu at a door. Now 13 kinds of ground floors lie behind the doors: a rectangle is cut into rooms, the rooms are cut again, and every room fills itself by rules. The address seeds the dice, so a door always leads to the same place.
They exist only while you are inside, and the city is not drawn meanwhile.

**First version:** black. The rooms were all there, but so was the soil that belongs to the road tunnels, a black sheet nine kilometres wide, right between camera and floor.

**Second version:** visible, and suspiciously clean. All floors looked freshly delivered.

**Now:** wood has grain, tiles are chipped, dirt sits in the joints, plaster has scratches and stains, and the lamps are dimmed enough to see it.

<table><tr>
<td width="50%"><img src="devlog/rooms-1.jpg" alt="First version. A police station."><br><sub>First version. A police station.</sub></td>
<td width="50%"><img src="devlog/rooms-2.jpg" alt="Second version. The same police station, professionally cleaned."><br><sub>Second version. The same police station, professionally cleaned.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/rooms-3.jpg" alt="Now. The cleaners have been let go."><br><sub>Now. The cleaners have been let go.</sub></td>
<td width="50%"><img src="devlog/rooms-4.jpg" alt="A café with its kitchen."><br><sub>A café with its kitchen.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/rooms-5.jpg" alt="A warehouse. It can be yours."><br><sub>A warehouse. It can be yours.</sub></td>
<td width="50%"><img src="devlog/rooms-6.jpg" alt="A supermarket."><br><sub>A supermarket.</sub></td>
</tr></table>

## 24. Hair at 200 metres

*25 December*

Somebody asked for a draw distance slider. So I counted what a frame consists of. 94 percent of all triangles were people and cars, most of the people stood behind the camera, and each of them had a haircut of up to 3,000 triangles.

**Before:** 7.3 million triangles a frame in a busy street.

**Now:** 1.0 million. Cars, wheels, people, hair and benches have simpler versions for the distance, and nobody behind the camera gets drawn. There are three sliders for the rest.

One of these is the lowest level of detail, the other the highest. Good luck.

<table><tr>
<td width="50%"><img src="devlog/detail-1.jpg" alt="Parked cars in one level of detail."><br><sub>One of them.</sub></td>
<td width="50%"><img src="devlog/detail-2.jpg" alt="The same cars in the other level of detail."><br><sub>The other one.</sub></td>
</tr></table>

## 25. Cancelled appointments

*25 December*

The phone could already make up missions, but most came down to "drive there, shoot, drive back". Now it offers trades: contracts, wrecking, carrying, muscle.

**First version:** a pillar of light on the target. Very easy to find. The description of the jacket was pointless, because everything inside the pillar was pink.

**Now:** up close only a thin ring is left. Targets stroll about, and run when they see a gun. Behind doors there are things to break, papers to fetch and counters to put them on.

<table><tr>
<td width="50%"><img src="devlog/work-1.jpg" alt="A target in a blue jacket on a square."><br><sub>Blue jacket. Has an appointment, does not know it yet.</sub></td>
<td width="50%"><img src="devlog/work-2.jpg" alt="Printing presses in an office, seen from above."><br><sub>An office with three printing presses. Nobody asked questions so far.</sub></td>
</tr></table>

## 26. Falling over, properly

*25 December*

**First version:** 13 points held together by sticks. People fell, but like wet towels, and knees bent whichever way was convenient.

**Now:** a torso weighs more than a hand, joints have limits, and a light hit does not end in a fall. Whoever gets pushed reels, puts a foot where the balance is about to leave, and sometimes makes it. The others get up again, on all fours first. Getting knees to bend in one direction took longer than it should have.

There is a test site for all this on the title screen, with volunteers.

<table><tr>
<td width="50%"><img src="devlog/fall-1.jpg" alt="Two dozen people, one pavement. Every pose is computed, none was planned."><br><sub>Two dozen people, one pavement. Every pose is computed, none was planned.</sub></td>
<td width="50%"><img src="devlog/fall-2.jpg" alt="Getting up, in eight steps. From the front and from the back."><br><sub>Getting up, in eight steps. From the front and from the back.</sub></td>
</tr></table>

<table><tr>
<td width="100%"><img src="devlog/fall-3.jpg" alt="The test site. They wear yellow so you feel less bad about it."><br><sub>The test site. They wear yellow so you feel less bad about it.</sub></td>
</tr></table>

## 27. Ten places you drive past

*25 December*

A city is mostly things nobody looks at. So: construction sites, level crossings, multi-storey car parks, café terraces, taxi ranks, noise barriers, car washes, escalators, allotments, campsites and open-air pools.

**First version:** flat areas with the right name in the map data.

**Now:** you can climb the scaffolding, drive up the car park, and hide from the police between somebody's beans.

<table><tr>
<td width="100%"><img src="devlog/places.jpg" alt="Site and car park, crossing, terrace, noise barrier, taxi rank, car wash."><br><sub>Site and car park, crossing, terrace, noise barrier, taxi rank, car wash.</sub></td>
</tr></table>

## 28. A town that does not exist

*25 December*

Musterstadt is one square kilometre that has everything the generator can do, plus five missions that explain it. It is the only map here that was not drawn by volunteers, and it shows: everything is where you need it.

**First version:** a few big blocks, each one long facade.

**Now:** more streets, smaller plots, and houses that disagree with each other.

<table><tr>
<td width="100%"><img src="devlog/town.jpg" alt="Musterstadt. No download, no real residents, no complaints."><br><sub>Musterstadt. No download, no real residents, no complaints.</sub></td>
</tr></table>

## 29. Measuring instead of guessing

*25 December*

A benchmark with five views of Stuttgart, a profiler, and a button that looks for the best settings for your machine.

**First version:** measured while the shaders were still being made, so mostly it measured that.

**Now:** it warms up first. The pictures are from the machine that builds this, which has no graphics card. It suggested "Low". Fair.

<table><tr>
<td width="50%"><img src="devlog/bench-1.jpg" alt="202 milliseconds a frame. The suggestion is polite."><br><sub>202 milliseconds a frame. The suggestion is polite.</sub></td>
<td width="50%"><img src="devlog/bench-2.jpg" alt="Where the milliseconds went."><br><sub>Where the milliseconds went.</sub></td>
</tr></table>

## 30. Doors

*26 December*

**First version:** press a key, be inside.

**Now:** the door opens, you get in, it closes. If somebody is sitting there, you show them a gun, take them by the collar and put them on the street. Trains get the same courtesy, minus the collar. Stations and shops have a cut between outside and inside, like in the films.

<table><tr>
<td width="100%"><img src="devlog/doors-1.jpg" alt="A change of ownership in six pictures."><br><sub>A change of ownership in six pictures.</sub></td>
</tr></table>

<table><tr>
<td width="100%"><img src="devlog/doors-2.jpg" alt="The underground. This one stops for you."><br><sub>The underground. This one stops for you.</sub></td>
</tr></table>

## 31. Dents

*26 December*

**First version:** a car had health points and looked new until it exploded.

**Now:** the sheet metal gives way where it was hit. Bonnets come up, doors hang and then leave, bumpers drag, windscreens crack before they go. It stays that way until somebody pays for it.

<table><tr>
<td width="100%"><img src="devlog/dents-1.jpg" alt="One estate car, seen from all sides after a difficult morning."><br><sub>One estate car, seen from all sides after a difficult morning.</sub></td>
</tr></table>

## 32. Snow, again

*26 December*

Chapter 8 ended with ruts that were painted where cars usually drive. Nobody had been there.

**First attempt to do better:** doing it in screen space, as in many articles. It works until you look away, because a picture does not remember what is outside of it.

**Now:** a small map of trails, seen from above, travels with the player. Boots, tyres, falling people and explosions press into it, and it fades after a few minutes. The snow itself has drifts, crust and bare patches where the wind took it.

<table><tr>
<td width="50%"><img src="devlog/snow-2.jpg" alt="Drifts, crust, and the usual phone box."><br><sub>Drifts, crust, and the usual phone box.</sub></td>
<td width="50%"><img src="devlog/snow-3.jpg" alt="Left: a grenade. Right: where it was."><br><sub>Left: a grenade. Right: where it was.</sub></td>
</tr></table>

## 33. Explosions, again

*26 December*

**First version:** see chapter 9. It had been talked down so far that it looked like a barbecue.

**Now:** a flash, a ring of pressure, a fireball that rolls up and turns to smoke, debris on arcs of its own, and dust along the ground. In return the muzzle flashes got a lot dimmer. They used to light up the whole street, which is not what a pistol is for.

<table><tr>
<td width="100%"><img src="devlog/blast-3.jpg" alt="Two seconds, six pictures."><br><sub>Two seconds, six pictures.</sub></td>
</tr></table>

## 34. Churches

*26 December*

**First version:** the generator knew what a church is and built an office block with a pointy hat. In Stuttgart's Stiftskirche it built the two towers and forgot the church.

**Now:** nave, aisles, choir, buttresses, tracery, portals, clocks and bells. Where the map has only an outline, the generator works out where the front is. It is brick here because that is what the map says. Take it up with the mapper.

<table><tr>
<td width="50%"><img src="devlog/church-1.jpg" alt="Stiftskirche, before. Twenty storeys of open-plan office."><br><sub>Stiftskirche, before. Twenty storeys of open-plan office.</sub></td>
<td width="50%"><img src="devlog/church-2.jpg" alt="Stiftskirche, now. Same data."><br><sub>Stiftskirche, now. Same data.</sub></td>
</tr></table>

## 35. The end of the world

*26 December*

**First version:** beige. The city stopped at a straight line, and behind it was the colour of fog. Flying there was a philosophical experience.

**Now:** land. It takes over the height of the ground at the border, and the streets and rivers that arrive there go on. Where the city was dense there are suburbs, where it was not there are fields, woods and hills. At night there is light in the windows. None of it is real and you cannot go there. The game tells you so, once, and then you just stop.

<table><tr>
<td width="50%"><img src="devlog/edge-1.jpg" alt="Before: a hard edge, and then nothing."><br><sub>Before: a hard edge, and then nothing.</sub></td>
<td width="50%"><img src="devlog/edge-2.jpg" alt="Now, from the same spot."><br><sub>Now, from the same spot.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/edge-3.jpg" alt="At night somebody lives there."><br><sub>At night somebody lives there.</sub></td>
<td width="50%"><img src="devlog/edge-4.jpg" alt="The edge of Musterstadt, in the first snow."><br><sub>The edge of Musterstadt, in the first snow.</sub></td>
</tr></table>

## 36. Dressed for the weather

*26 December*

**First version:** everybody chose their clothes at random. T-shirts in a blizzard. Some wore a woollen hat with it, as a compromise.

**Now:** there is a temperature. It comes from the latitude, the date, the hour and the weather, and people dress for it: quilted jackets, coats, scarves, gloves and boots in the frost, shorts and short sleeves in July. Some feel the cold more than others. They decide before you see them, so nobody changes in the middle of the street. The player takes off the jacket at 24 degrees. The police roll up their sleeves. Father Christmas suffers in silence.

<table><tr>
<td width="33%"><img src="devlog/coats-1.jpg" alt="-8 °C."><br><sub>-8 °C.</sub></td>
<td width="33%"><img src="devlog/coats-2.jpg" alt="11 °C. Same people."><br><sub>11 °C. Same people.</sub></td>
<td width="33%"><img src="devlog/coats-3.jpg" alt="30 °C. Still the same people."><br><sub>30 °C. Still the same people.</sub></td>
</tr></table>

## 37. Impact

*26 December*

**First version:** you shot somebody, and a number went down. You got shot, and your number went down. Accounting.

**Now:** the clock stops for a blink when something lands. The controller shakes, a cross marks the hit, and a red arc shows where the other one came from. A big crash gets a moment of slow motion. When there is not much health left the world loses its colour and the sound goes dull. All of it can be switched off, by people who prefer accounting.

<table><tr>
<td width="100%"><img src="devlog/impact.jpg" alt="Nearly dead. The arc says it came from the left."><br><sub>Nearly dead. The arc says it came from the left.</sub></td>
</tr></table>

## 38. Something to look up at

*26 December*

**First version:** a colour. The camera was meant to look down, so nobody painted a ceiling. Then the camera learned to tilt, and there it was, the colour.

**Now:** clouds that follow the weather, stars, a sun with shafts, a moon with the right phase. From straight above none of it is drawn and none of it costs anything. The moon hangs lower than its own light would allow. Otherwise nobody would have seen it.

<table><tr>
<td width="50%"><img src="devlog/sky-1.jpg" alt="Without. Taken today, with the sky switched off."><br><sub>Without. Taken today, with the sky switched off.</sub></td>
<td width="50%"><img src="devlog/sky-2.jpg" alt="With. Same evening, same trees."><br><sub>With. Same evening, same trees.</sub></td>
</tr></table>

## 39. Habits

*26 December*

**First version:** people walked from A to B with empty hands, like people in a simulation.

**Now:** they phone, smoke, carry coffee and shopping, stop to talk, look into windows. Crash and they film it. Miss them by a metre and they jump, and then you get the fist. Cars got wipers for the rain, and elbows in the window for the summer. In the first version of the elbow the window was still up. The elbow did not mind. Somebody else did.

<table><tr>
<td width="50%"><img src="devlog/habits-1.jpg" alt="Shopping, phone calls, one headache."><br><sub>Shopping, phone calls, one headache.</sub></td>
<td width="50%"><img src="devlog/habits-2.jpg" alt="27 °C. Windows down, this time."><br><sub>27 °C. Windows down, this time.</sub></td>
</tr></table>

## 40. Interface, again

*26 December*

**First version:** weapons were on the keys 1 to 0, and hints said "press E" to people holding a controller.

**Now:** hold the button for the next weapon and there is a wheel, while time crawls. The hints show the button that is really in your hand, for Xbox, PlayStation, Nintendo and keyboard. The symbols are letters of a font the game draws for itself at the start. After a job there is an invoice. Loading shows a picture and a tip instead of a bar and silence.

<table><tr>
<td width="50%"><img src="devlog/wheel.jpg" alt="The wheel. The shotgun is the wrong choice here. There is no right one."><br><sub>The wheel. The shotgun is the wrong choice here. There is no right one.</sub></td>
<td width="50%"><img src="devlog/keys.jpg" alt="The test sheet for the buttons. Yes, it has an Ü."><br><sub>The test sheet for the buttons. Yes, it has an Ü.</sub></td>
</tr></table>

## 41. Christmas, municipal edition

*26 December*

**First version:** a switch that made it snow, put bulbs into the trees and sent two Santas in a hundred through the streets. Festive, in the way of a car park.

**Now:** garlands of fir across the streets and alleys, with bows and stars. Wrapped lamp posts, wreaths, lit shop fronts, candles on the café tables, ribbons in the parks. Most larger squares get one tree of ten metres, which is solid. The first version of it vanished whenever a square lay across the border of two tiles. The one after that left its collision behind when Christmas was over, so you could drive into the memory of a tree.

<table><tr>
<td width="100%"><img src="devlog/xmas-1.jpg" alt="A shopping street. The garlands hang from wall to wall, whatever the walls think."><br><sub>A shopping street. The garlands hang from wall to wall, whatever the walls think.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/xmas-2.jpg" alt="The tree. It has won against every car so far."><br><sub>The tree. It has won against every car so far.</sub></td>
<td width="50%"><img src="devlog/xmas-3.jpg" alt="Outdoor seating, in December. It's Stuttgart, they pay for the chair."><br><sub>Outdoor seating, in December. It's Stuttgart, they pay for the chair.</sub></td>
</tr></table>

## 42. Trees in winter

*26 December*

**First version:** it snowed, and the lime trees stood there in full leaf. The bark was one blurred picture, wrapped round the trunk until it met itself.

**Now:** only firs and pines stay green in winter, and they carry snow. The others are bare, down to the twigs. Every kind has its own bark: ridges, plates, the black marks of the birch. For a while the lower twigs came out black, and the outline shader was the suspect. It had an alibi. The shading of the twigs did it.

<table><tr>
<td width="50%"><img src="devlog/winter-1.jpg" alt="Before: 24 December, light jacket weather for trees."><br><sub>Before: 24 December, light jacket weather for trees.</sub></td>
<td width="50%"><img src="devlog/winter-2.jpg" alt="Now. Same trees, taken from the same spot."><br><sub>Now. Same trees, taken from the same spot.</sub></td>
</tr></table>

## 43. Reception

*26 December*

**First version:** roofs. Some air conditioners. Nobody could have phoned anybody, in a game that starts with a ringing phone.

**Now:** television aerials on the ridges, dishes, cell masts on the flat roofs, and here and there a red and white tower with a lamp on top. They are put up while the game runs, so old worlds get them as well. They keep away from the helicopters. The helicopters are flown by you, so that was necessary.

<table><tr>
<td width="100%"><img src="devlog/masts.jpg" alt="A radio tower. Reception in the subway is still bad."><br><sub>A radio tower. Reception in the subway is still bad.</sub></td>
</tr></table>

## 44. Corners

*26 December*

**First version:** a car went round a bend at 108 km/h with more than six times its own weight pulling sideways. Fighter pilots wear special trousers for that.

**Now:** tyres have only so much grip to give. At walking-street speed a car turns within 9 metres, at 75 km/h it needs 29, at 115 it needs 62. Brake in the bend and the rear comes round, a little at 43 km/h, by 37 degrees at 115. Steering against it helps. So does not braking in the bend, but nobody has ever listened to that. The police still drive by the old rules. They have a better union.

<table><tr>
<td width="100%"><img src="devlog/corner.jpg" alt="Full brakes, full lock. The rear has its own plans."><br><sub>Full brakes, full lock. The rear has its own plans.</sub></td>
</tr></table>

## 45. The tank, properly

*26 December*

**First version:** boxes. A large one, a smaller one on top, and a pipe. It worked because nobody stays to look at a tank.

**Now:** a modelled hull and turret, nine wheels a side, and tracks that move as far as the tank does. Camouflage, rust, mud, lamps. It drives, shoots and flattens exactly as before. The paint is for the people who are flattened.

<table><tr>
<td width="100%"><img src="devlog/tank.jpg" alt="Two of them. The one with the phone box did not see it either."><br><sub>Two of them. The one with the phone box did not see it either.</sub></td>
</tr></table>

## 46. One crossing is one crossing

*26 December*

**First version:** four of them. Where two streets with separate lanes meet, OpenStreetMap has four points, and the generator built a junction for each. They overlapped, cut into each other and left scraps of pavement in the middle.

**Now:** points that belong together become one junction. In four cities 1,211 junctions turned into 885, and lanes that led nowhere fell from 300 to 162. Ten still tie themselves into a knot at large interchanges. So do the real ones.

<table><tr>
<td width="50%"><img src="devlog/cross-1.jpg" alt="Before."><br><sub>Before.</sub></td>
<td width="50%"><img src="devlog/cross-2.jpg" alt="After. Same spot, one opinion."><br><sub>After. Same spot, one opinion.</sub></td>
</tr></table>

## 47. Pavements and circles

*26 December*

**First version:** streets, pavements and crossings were made one after the other and had never been introduced. Pavements ran across the road, zebra crossings ended on the grass, roundabouts had eight corners.

**Now:** a pass at the end goes over all of it. Pavements stop at the kerb, crossings reach the footpath, kerbs are lowered where you cross. Roundabouts are round, also those that nobody marked as one: a closed loop of one-way streets with nothing in the middle is a roundabout, whatever the map calls it. Karlsruhe has several, so Karlsruhe is now in the box.

<table><tr>
<td width="50%"><img src="devlog/ring-1.jpg" alt="Karlsruhe, before. A shape, certainly."><br><sub>Karlsruhe, before. A shape, certainly.</sub></td>
<td width="50%"><img src="devlog/ring-2.jpg" alt="After."><br><sub>After.</sub></td>
</tr></table>

<table><tr>
<td width="100%"><img src="devlog/ring-3.jpg" alt="The same ring in the game."><br><sub>The same ring in the game.</sub></td>
</tr></table>

## 48. What it sounds like in a tunnel

*26 December*

**First version:** a shot sounded the same in a tunnel, a kitchen and a car park.

**Now:** tunnels, stations, sewers and rooms have an echo of their own. Indoors the street stays outside, but audible. Under water everything goes dull. From two stars on there is music, and it takes the police more seriously than you do. Before the first start the game asks for language, brightness, size of text and controls, and then never again. All sounds are still synthetic. People with microphones have been informed.

<table><tr>
<td width="100%"><img src="devlog/first.jpg" alt="Brightness is set with three parked cars. Of course it is."><br><sub>Brightness is set with three parked cars. Of course it is.</sub></td>
</tr></table>

## 49. Police cars that arrive

*27 December*

**First version:** they stood or crept for more than half of the time. The route was planned for a point without width, so it squeezed between posts. When it gave up, the car drove straight at you, and at the house in between.

**Now:** a search for things as wide as a car. They slow down before the bend, not in the wall, and back up in time. Standing around fell from 55 to 25 % in Stuttgart, and about twice as many get there. It was a bug that everybody liked.

## 50. Eight reasons to celebrate

*27 December*

**First version:** Christmas. All year round, if you wanted.

**Now:** New Year's Eve, carnival, Easter, midsummer, autumn fair, Halloween, Thanksgiving and Christmas. By the calendar, or from a menu. With decoration, costumes, fireworks and something to do. The date of Easter comes from a formula by Gauss, who did not see this coming. Time got settings as well: a day takes as long as you like, or as long as a day.

<table><tr>
<td width="50%"><img src="devlog/feast-1.jpg" alt="Halloween. The one in front has been there since seven."><br><sub>Halloween. The one in front has been there since seven.</sub></td>
<td width="50%"><img src="devlog/feast-2.jpg" alt="Easter. The ears are voluntary."><br><sub>Easter. The ears are voluntary.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/feast-3.jpg" alt="Carnival. He is always there. He does not blink."><br><sub>Carnival. He is always there. He does not blink.</sub></td>
<td width="50%"><img src="devlog/feast-4.jpg" alt="Midsummer, with pole."><br><sub>Midsummer, with pole.</sub></td>
</tr></table>

## 51. Small print

*27 December*

**First version:** cars turned round their middle, like a forklift. Tyres screamed and left nothing behind. Feet stood beside the stairs. A failed mission was over, and a crash was a closed window and a feeling.

**Now:** cars follow their rear axle. Tyres leave rubber on the road. Shoes find the step. Cloud shadows cross the town. Outlines can be thin, thick or very sure of themselves. A failed mission offers another try from the last checkpoint. And after a crash the game writes a report, shows it to you and sends it nowhere. The menu also counts missions now. It had said 0 for days, to everybody, and nobody took it personally.

<table><tr>
<td width="100%"><img src="devlog/ink.jpg" alt="Outlines at 30, 100 and 200 %."><br><sub>Outlines at 30, 100 and 200 %.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/steps.jpg" alt="Feet, on steps. It took a while."><br><sub>Feet, on steps. It took a while.</sub></td>
<td width="50%"><img src="devlog/crash.jpg" alt="The report. It is about the game, not about you."><br><sub>The report. It is about the game, not about you.</sub></td>
</tr></table>

## 52. Other people

*27 December*

**First version:** you, and some thousand people who were not real.

**Now:** others can join through Steam. One city, one traffic, chat, squads, and four jobs that need several pairs of hands. The traffic is calculated once, and everybody else gets to watch it, on average 0.8 metres off. The tests play it with two whole games, a bad line and a Steam that is made of cardboard. It has not met the real one yet. So it sits behind developer mode until it has.

<table><tr>
<td width="100%"><img src="devlog/guests.jpg" alt="Three players, one phone box. The chat is about somebody's parking."><br><sub>Three players, one phone box. The chat is about somebody's parking.</sub></td>
</tr></table>

## 53. 2089

*27 December*

**First version:** today. Whatever today is.

**Now:** the same town, later. More storeys, light strips, screens, pipes, bridges between the towers, and cars that float as soon as somebody sits in them. The street plan is still the real one: nobody will have fixed that junction by then. It is an experiment and also lives behind developer mode. More eras may follow. Some of them had plague.

<table><tr>
<td width="50%"><img src="devlog/era-1.jpg" alt="Rain, neon, no extradition."><br><sub>Rain, neon, no extradition.</sub></td>
<td width="50%"><img src="devlog/era-2.jpg" alt="From above. The dead ends have survived."><br><sub>From above. The dead ends have survived.</sub></td>
</tr></table>

## 54. Horns, sirens, drinks

*27 December*

**First version:** you could hoot at people for a minute. They crossed the road in front of you, at peace with themselves.

**Now:** they hurry, look, and after the third time shake a fist. Cars make way for a siren, pull over, wait, and after nine seconds lose patience. And bars serve drinks. Four at most. You walk in curves, steer in curves and now and then lie down. Do not drive like that. Do not drive like that here either, it is really hard.

<table><tr>
<td width="100%"><img src="devlog/drunk.jpg" alt="Glass four. There is one player in this picture."><br><sub>Glass four. There is one player in this picture.</sub></td>
</tr></table>

## 55. A story with a map in it

*27 December*

**First version:** a main story of nineteen missions. People rang, you drove, somebody paid.

**Now:** sixty missions in six acts, about 640 spoken lines, two endings. The town runs on a live map. Whoever edits the map edits the town, and somebody does. You are a courier who has never asked a question, with a scanner that nobody remembered to lock. It changes lights, opens barriers and tells you things about strangers. People appear in person now, and talk while the camera looks at them. The script was read by a human before a line of it was built. That is more than most scripts get.

<table><tr>
<td width="100%"><img src="devlog/scan.jpg" alt="The scanner. Everybody has a number. You will wonder about yours."><br><sub>The scanner. Everybody has a number. You will wonder about yours.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/talk.jpg" alt="Emil, about a bolt. It matters."><br><sub>Emil, about a bolt. It matters.</sub></td>
<td width="50%"><img src="devlog/cast.jpg" alt="Some of the new faces. One of them is lying."><br><sub>Some of the new faces. One of them is lying.</sub></td>
</tr></table>

## 56. The second trailer

*28 December*

**First version:** the first one shows the city. In one version a taxi drove through the camera, in another the town ended in fog.

**Now:** the camera has its own lane, and there is land behind the town. The second trailer tells the story in 88 seconds, cut to the bar, with lines from the game. Nothing in it is painted. It was rendered on a computer without a graphics card, one picture at a time. That is not a complaint.

<table><tr>
<td width="100%"><img src="devlog/film.jpg" alt="All green, one street through the seasons, a former car, and everybody at once."><br><sub>All green, one street through the seasons, a former car, and everybody at once.</sub></td>
</tr></table>

## 57. Things that trembled

*28 December*

**First version:** moving cars shook. Not much, but once you saw it you saw nothing else. There were four causes, and each of them had been hiding behind the others. In the snow parked cars were white, and so were the windscreens of those that drove.

**Now:** they roll. Whoever drives has wiped the glass. Room doors no longer open into the cupboard. Pitched roofs reach over the wall, as roofs do, and in winter they carry a soft thick cushion with the tiles faintly showing through, some soot and a few places where it melts first. Somebody's heating is on.

<table><tr>
<td width="50%"><img src="devlog/eaves-1.jpg" alt="Snow, with an edge to it."><br><sub>Snow, with an edge to it.</sub></td>
<td width="50%"><img src="devlog/eaves-2.jpg" alt="Up there. The chimneys stay warm."><br><sub>Up there. The chimneys stay warm.</sub></td>
</tr></table>

## 58. Going up

*28 December*

**First version:** stairs, or a helicopter. Many tall buildings had neither, and their roofs were a rumour.

**Now:** service lifts on the outside, yellow hoists on building sites, and platforms on two ropes for people who clean windows. You can be one of them: six panes, 15 dollars each. The first cabins were so small that the outline shader filled them with ink. They have a lamp now.

<table><tr>
<td width="50%"><img src="devlog/lift-1.jpg" alt="The cabin. Press the button, regret nothing."><br><sub>The cabin. Press the button, regret nothing.</sub></td>
<td width="50%"><img src="devlog/lift-2.jpg" alt="The platform. Please do not look down, that is another department."><br><sub>The platform. Please do not look down, that is another department.</sub></td>
</tr></table>

## 59. Tyre tracks on grass

*28 December*

**First version:** you could cross a park with a tank, and the park said nothing.

**Now:** dry grass is pressed flat and gets up again. Wet grass, spinning wheels and heavy things make mud, with the pattern of the tyre in it, and the mud comes along onto the road. The first version was nearly black in the rain and invisible in the sun, which is also how one describes a good getaway.

<table><tr>
<td width="50%"><img src="devlog/grass-1.jpg" alt="Dry. A suggestion."><br><sub>Dry. A suggestion.</sub></td>
<td width="50%"><img src="devlog/grass-2.jpg" alt="Wet. A statement."><br><sub>Wet. A statement.</sub></td>
</tr></table>

## 60. 1.0.0

*28 December*

**First version:** 0.1.0, for Android, on the evening of the first day. Its menus did not react to touch. On a telephone.

**Now:** version 1.0.0, for Linux and Windows, for Android as a test build, and for macOS from an actual Mac. What is not finished hides behind developer mode, which is off. The builds for Linux and Windows have already been made a second time under the same number, for the lifts and the lawns. What is missing until it can be sold is written down in the [Steam guide](steam-release.md). The longest item is sound. The shortest is a button.

## 61. Pictures instead of questions

*29 December*

**First version:** the first start asked for a camera mode by name. Nobody has ever known what that means before playing.

**Now:** three pictures of the same car at the same moment: from above, tilted, turning with you. Then the controls, with your own keys drawn on the picture. Whoever has answered once is not asked again, but may change their mind in the options. That puts the game ahead of most forms.

<table><tr>
<td width="100%"><img src="devlog/choice.jpg" alt="One car, three opinions."><br><sub>One car, three opinions.</sub></td>
</tr></table>

## 62. A skull, a throat, some cloth

*29 December*

**First version:** people had faces painted on a shape. When they looked down, the chin went into the chest and stayed there.

**Now:** heads and hands are sculpted in Blender, by a script, without anybody opening Blender. Eyes sit in sockets, ears have a rim, hands have knuckles. The neck does half of a nod. Shirts and trousers were dropped over the body as cloth and the folds were kept. Wool, denim and fleece are woven thread by thread, which you will notice exactly once, in a cutscene, on somebody's sleeve. The scarves are gone. They were never scarves.

<table><tr>
<td width="50%"><img src="devlog/face-1.jpg" alt="The courier. The plaster has a story, but not a good one."><br><sub>The courier. The plaster has a story, but not a good one.</sub></td>
<td width="50%"><img src="devlog/face-2.jpg" alt="Head down, chin free."><br><sub>Head down, chin free.</sub></td>
</tr></table>

## 63. Haarmony

*29 December*

**First version:** the word HAIR over a door that did not open.

**Now:** up to sixteen hairdressers per city, with mirrors, basins and somebody already in the chair. Twelve cuts, eight colours, four beards. A new cut makes the police less sure about you, once per chase. A beard does not, it turns out. Shops without a name on the map get a pun, 40 in German and 32 in English, and none comes twice before all have been suffered. With real names switched on they keep their own. Those are not better.

<table><tr>
<td width="100%"><img src="devlog/hair.jpg" alt="Two shops, three regrets."><br><sub>Two shops, three regrets.</sub></td>
</tr></table>

## 64. A third less

*29 December*

**First version:** up to two and a half million triangles for a look down the street, shadows included. Many of them were hair, on heads the size of a pixel.

**Now:** every group of things was taken out of the picture once, to see what it costs. Then the expensive ones were thinned out by Blender, cut into blocks, or replaced by something simpler that nobody will walk up to. In the measured views from the street and over the roofs 37 to 41 % are gone. There are no pictures of this chapter, because the whole point is that you see nothing.

## 65. Beep

*29 December*

**First version:** parked cars accepted everything in silence.

**Now:** about half of them have an alarm. Drive into one, or open its door, and it hoots and flashes for ten seconds. It does not stop when you drive off with it. This makes a stolen car considerably less discreet than a bought one, which was the idea. As in real life, nobody comes.

<table><tr>
<td width="50%"><img src="devlog/alarm-1.jpg" alt="By day."><br><sub>By day.</sub></td>
<td width="50%"><img src="devlog/alarm-2.jpg" alt="By night. The taxi is innocent."><br><sub>By night. The taxi is innocent.</sub></td>
</tr></table>

## 66. Rain, by lamplight

*29 December*

**First version:** at night every raindrop shone by itself, brighter than the houses behind it.

**Now:** drops and flakes take the light that is there. In the dark they are dark. Under a lamp, in front of headlights or beside a siren they light up in that colour. The first attempt with the better renderer looked like a bead curtain. This is the second.

<table><tr>
<td width="50%"><img src="devlog/lit-1.jpg" alt="Rain, where a lamp says so."><br><sub>Rain, where a lamp says so.</sub></td>
<td width="50%"><img src="devlog/lit-2.jpg" alt="Snow under a street lamp. The rest of it is there too."><br><sub>Snow under a street lamp. The rest of it is there too.</sub></td>
</tr></table>

## 67. Closer to the cars

*29 December*

**First version:** cars were made to be seen from ten metres. From one metre, the headlamps had steps, the wheel arches had holes, and the door handles were drawn on.

**Now:** Blender puts the triangles where the sheet metal bends and takes them away where it does not. Lamps run round the corner in one piece, door gaps are gaps, handles stand out, and the wheels have brakes. The brakes are not connected to anything. The bodies cost about as many triangles as before. The wheels cost more, and were asked to explain themselves. With this, 1.0.0 for Linux and Windows is on its fourth build under the same number. It is a very thorough 1.0.0.

<table><tr>
<td width="50%"><img src="devlog/panel-1.jpg" alt="Before. Look at the lamp, then do not."><br><sub>Before. Look at the lamp, then do not.</sub></td>
<td width="50%"><img src="devlog/panel-2.jpg" alt="After. Same car, same kerb."><br><sub>After. Same car, same kerb.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/panel-3.jpg" alt="Before, from behind."><br><sub>Before, from behind.</sub></td>
<td width="50%"><img src="devlog/panel-4.jpg" alt="After."><br><sub>After.</sub></td>
</tr></table>

## 68. Something to hold

*29 December*

**First version:** the scanner was the thing everybody in the story talked about. One could not take it out of the pocket.

**Now:** one key puts it in the hand, with the map, missions, messages, contacts, a newspaper, cheats and settings for this city. One of these sets the season, which is more than most telephones do. The page for skills is empty and says so. Every message can be read again, so nobody has to remember what Mira said. She does.

There is also a graph of what pulls at what in this game: 22 mechanics, and how much each one is in the way of the others. The strengths are a judgement. Nobody has measured how much heat gets in the way of honest work.

<table><tr>
<td width="100%"><img src="devlog/hand-1.jpg" alt="Four of its pages. Version 1.1.0 is mostly this."><br><sub>Four of its pages. Version 1.1.0 is mostly this.</sub></td>
</tr></table>

<table><tr>
<td width="100%"><img src="devlog/hand-2.jpg" alt="What pulls at what. Red is trouble."><br><sub>What pulls at what. Red is trouble.</sub></td>
</tr></table>

## 69. Six opinions about a menu

*30 December*

**First version:** one menu, in the style of 1990, gritty, with a photograph clipped to it.

**Now:** six. The plan was to draft four new ones and pick one. All four were built, next to the old one, and the player picks. Then one was printed in negative and became the sixth. The thing on the scanner got a name as well: MercatorOS, after the first man to call a book of maps an atlas. It is at version 15.95, for the year the book came out.

Three of the themes use small letters. German writes its nouns with a capital, so there is now a list of nouns.

<table><tr>
<td width="33%"><img src="devlog/theme-1.jpg" alt="Street. How it was."><br><sub>Street. How it was.</sub></td>
<td width="33%"><img src="devlog/theme-2.jpg" alt="Map sheet. Approved: no."><br><sub>Map sheet. Approved: no.</sub></td>
<td width="33%"><img src="devlog/theme-3.jpg" alt="Noir. The same sheet, later that night."><br><sub>Noir. The same sheet, later that night.</sub></td>
</tr></table>

<table><tr>
<td width="33%"><img src="devlog/theme-4.jpg" alt="Meridian."><br><sub>Meridian.</sub></td>
<td width="33%"><img src="devlog/theme-5.jpg" alt="Sector."><br><sub>Sector.</sub></td>
<td width="33%"><img src="devlog/theme-6.jpg" alt="Telemetry."><br><sub>Telemetry.</sub></td>
</tr></table>

## 70. Blood Sky

*29 December*

**First version:** talks were short films with the models from the street. The models are good at being run over. Acting is another matter.

**Now:** the story is told on comic pages: every call at the start of a mission, every talk in person, every ending. Three drafts were made. The answer was the pictures of the first with the letters of the second. The pages are laid out while one plays, so they fit a telephone, a wide screen and German. Films and dialog boxes are still there for whoever prefers them.

<table><tr>
<td width="33%"><img src="devlog/deco-1.jpg" alt="Draft one, Blood Sky. The pictures stayed."><br><sub>Draft one, Blood Sky. The pictures stayed.</sub></td>
<td width="33%"><img src="devlog/deco-2.jpg" alt="Draft two, Two Inks. The boxes stayed."><br><sub>Draft two, Two Inks. The boxes stayed.</sub></td>
<td width="33%"><img src="devlog/deco-3.jpg" alt="Draft three. Cold, and left there."><br><sub>Draft three. Cold, and left there.</sub></td>
</tr></table>

## 71. One face, three attempts

*30 December*

**First version:** half of every face lay in shadow, and a red light drew the edge. It looked fine as long as nobody had to be recognised.

**Second version:** a cartoon, with ink lines and flat colours. The backgrounds were declared perfect. The people were declared too smooth.

**Now:** they are cut from straight lines. Men have jaws and shoulders. For some hours they also had necks that came out of the wrong place. Pictures run at 24 frames and people change their pose eight times a second, because things that glide look like a computer made them. A computer made them.

Every sequence comes out of the dark now, red first, and goes back into it.

<table><tr>
<td width="33%"><img src="devlog/mika-1.jpg" alt="Late in the evening."><br><sub>Late in the evening.</sub></td>
<td width="33%"><img src="devlog/mika-2.jpg" alt="The morning after."><br><sub>The morning after.</sub></td>
<td width="33%"><img src="devlog/mika-3.jpg" alt="Has seen things since."><br><sub>Has seen things since.</sub></td>
</tr></table>

<table><tr>
<td width="100%"><img src="devlog/page-1.jpg" alt="A page as it is played."><br><sub>A page as it is played.</sub></td>
</tr></table>

<table><tr>
<td width="100%"><img src="devlog/page-2.jpg" alt="Down into the dark, up again, and the way back."><br><sub>Down into the dark, up again, and the way back.</sub></td>
</tr></table>

## 72. Three ways to play

*30 December*

**First version:** a new world was a new world, with story, cheats and lessons for everybody.

**Now:** the game asks. There is the tutorial in its own small town, the story in a city of your choice, and a sandbox without a story. Whoever plays the story gets no cheats until it was finished once. The sandbox has them, as far as they were earned. Worlds from before were not asked and keep everything.

<table><tr>
<td width="100%"><img src="devlog/modes.jpg" alt="Three doors."><br><sub>Three doors.</sub></td>
</tr></table>

## 73. Edges one can trust

*30 December*

**First version:** pavements shone when they were dry. Handrails were decoration. The entrance to the underground blocked cars all the way up to the sky, which nobody had noticed, because nobody had come by at that height.

**Now:** dry stone is dull and has joints and grit. Handrails stop people on 99 of 100 flights. The hundredth is under observation. Footpaths come down from a bridge twice as soon, and fences of building sites stay off the road. An armoured van with a wall behind it no longer backs up for ever. Six of 180 used to.

## 74. Are you sure?

*30 December*

**First version:** the scanner was always right, and the story had an opinion about that.

**Now:** it says how sure it is. `Felony 61 %  ± 4`. The second number grows with everything that is done by hand, and at ± 40 the first one starts to jump. The eraser asks before it deletes a person, waits three seconds, and takes silence for a no. There is a decision about a man named Walter Blank, and a tape from 1998. The game never says that it keeps count. This page just did.

<table><tr>
<td width="100%"><img src="devlog/doubt.jpg" alt="The tape. It still plays."><br><sub>The tape. It still plays.</sub></td>
</tr></table>

## 75. The trailer, partly drawn

*30 December*

**First version:** ninety seconds about people, and the people were the weak part.

**Now:** seven of its 22 shots are comic pages. People are drawn, the city is played. The lines are the ones from the script, and a test compares them. On the way a crash turned up that needed two impatient requests for the same picture. It had been there for a day and had not met anybody.

## 76. The tram goes down

*30 December*

**First version:** in Stuttgart the tracks ended in the middle of the road. The map says "tunnel" there, and the generator took that as a reason to stop.

**Now:** they go down a ramp, under the city, and come up where the real ones do: 12.4 of 19 kilometres, ten portals. The ramps are of clean concrete, after a photograph of a real one, with a ribbed wall, a walkway and a railing. OpenStreetMap knows where a tunnel is but not how deep, so the depth is a guess. Where there is no room for a ramp, there is a buffer stop, which is at least an honest ending.

One can follow the trams on foot. They do not stop at the underground stations yet. They do not stop for pedestrians either.

<table><tr>
<td width="50%"><img src="devlog/rail-1.jpg" alt="Charlottenstraße before. The tracks lead on, for a while."><br><sub>Charlottenstraße before. The tracks lead on, for a while.</sub></td>
<td width="50%"><img src="devlog/rail-2.jpg" alt="The same spot after."><br><sub>The same spot after.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/rail-3.jpg" alt="Schloßstraße, going down."><br><sub>Schloßstraße, going down.</sub></td>
<td width="50%"><img src="devlog/rail-4.jpg" alt="Karlsruhe, on foot. Not recommended."><br><sub>Karlsruhe, on foot. Not recommended.</sub></td>
</tr></table>

## 77. Steps

*30 December*

**First version:** people walked by formula. It was a good formula, but at a run it took 276 steps a minute, which is a sewing machine.

**Now:** walking, running and waiting follow clips animated by hand, by Quaternius, CC0. 182 steps a minute, and a foot that stands stays where it stands. Whoever jumps at a run now leaps off one foot, lands on the other and keeps going. The formula is still in there, in the options, for comparison and for its feelings.

<table><tr>
<td width="50%"><img src="devlog/run-1.jpg" alt="Running by formula. Everyone holds an invisible telephone."><br><sub>Running by formula. Everyone holds an invisible telephone.</sub></td>
<td width="50%"><img src="devlog/run-2.jpg" alt="Running after a clip."><br><sub>Running after a clip.</sub></td>
</tr></table>

## 78. Two scans

*30 December*

**First version:** heads and hands were made of smooth solids. Mouths looked pinched. Fingers looked like something from a bakery.

**Now:** there is a scanned head and a scanned hand under everyone, both CC0, both bent until our eyes, hats and beards fit again. Same number of triangles. The hand has knuckles, folds and nails, on roughly 300 people who will mostly be seen from above.

<table><tr>
<td width="50%"><img src="devlog/hand-1.jpg" alt="The old hand."><br><sub>The old hand.</sub></td>
<td width="50%"><img src="devlog/hand-2.jpg" alt="The new one. It has worked for a living."><br><sub>The new one. It has worked for a living.</sub></td>
</tr></table>

## 79. Ink

*31 December*

**First version:** the story was told on drawn pages, and between them stood an ordinary 3D city, waiting.

**Now:** the city can be ink as well: black, two tones, bare paper, and one red. The strokes lie on the ground, the edges are redrawn eight times a second, and people keep each pose for a moment, as if somebody had to draw it. It began as a trial for films. The trial went well.

It also stole a variable name from the outlines, which vanished for four hours. There is a test for that now.

<table><tr>
<td width="50%"><img src="devlog/ink-1.jpg" alt="A talk by the river. The sky was grey that day."><br><sub>A talk by the river. The sky was grey that day.</sub></td>
<td width="50%"><img src="devlog/ink-2.jpg" alt="The same city as always."><br><sub>The same city as always.</sub></td>
</tr></table>

## 80. From film to page

*31 December*

**First version:** before a comic page came a slow fade to black. Menacing, but after the tenth time mostly dark.

**Now:** the city itself turns to ink, dark corners first, holds still and shrinks into the first panel. The panel stays alive: rain falls in it, cars pass. At the end it grows out of the page again and one plays on. No second camera is involved, only a hole in the paper.

<table><tr>
<td width="100%"><img src="devlog/page-1.jpg" alt="The same square within three seconds. Rosa has opinions about parcels."><br><sub>The same square within three seconds. Rosa has opinions about parcels.</sub></td>
</tr></table>

## 81. Dark deco

*31 December*

**First version:** the menu was a map sheet and the police were just cars.

**Now:** stepped corners, rays and a headline that looks expensive. Pages of the menu change with a stroke of ink. From three stars on, your face hangs on the walls ahead, with a reward that goes up. It is the face from the comic, no matter what the barber did to it. Explosions are drawn too, twelve pictures a second.

<table><tr>
<td width="50%"><img src="devlog/deco-1.jpg" alt="The menu. Approved: No."><br><sub>The menu. Approved: No.</sub></td>
<td width="50%"><img src="devlog/deco-2.jpg" alt="Fame."><br><sub>Fame.</sub></td>
</tr></table>

## 82. Six skulls

*31 December*

**First version:** everybody shared one skull. Hair, paint and glasses did the rest, and it worked until six of them stood in a row.

**Now:** there are six shapes, and everyone wears two of them, mixed. They are not six heads but six ways of bending the space around one, so hair, hats and headphones bend along. Costs no extra mesh. Nothing moves more than 15 mm, because people notice.

<table><tr>
<td width="100%"><img src="devlog/skulls.jpg" alt="Above, the plain head first, then the six. Below, the cast."><br><sub>Above, the plain head first, then the six. Below, the cast.</sub></td>
</tr></table>

## 83. Something to do

*31 December*

**First version:** people stood. In a bar they stood as well, only indoors.

**Now:** they talk with their hands, nod, disagree, fold their arms, lean on the counter, sit down properly and dance when nobody needs them. The player punches from the shoulder, rolls after a long drop and climbs over an edge one foot at a time. 25 clips, 110 kB. A fresh magazine goes in when it is quiet. It is for show and never delays a shot.

<table><tr>
<td width="50%"><img src="devlog/deeds-1.jpg" alt="Sitting down in front, a punch behind. Unrelated."><br><sub>Sitting down in front, a punch behind. Unrelated.</sub></td>
<td width="50%"><img src="devlog/deeds-2.jpg" alt="A bar, serving."><br><sub>A bar, serving.</sub></td>
</tr></table>

## 84. The paint box

*31 December*

**First version:** the ink look had opinions. Road and pavement were one colour, shadows were holes, and in the distance a straight line ran through the hatching, where strokes doubled their size.

**Now:** F6 opens a page with every threshold on it, half tones, five palettes and a spot colour, with the city visible beside it. Road and pavement are told apart. The line is gone: every other stroke now thins out before it has to leave.

<table><tr>
<td width="50%"><img src="devlog/knobs-1.jpg" alt="Before. Find the pavement."><br><sub>Before. Find the pavement.</sub></td>
<td width="50%"><img src="devlog/knobs-2.jpg" alt="After, in amber, for those who find red too honest."><br><sub>After, in amber, for those who find red too honest.</sub></td>
</tr></table>

## 85. Things to hold

*31 December*

**First version:** a rifle was six boxes. Police and gangs did not even have that. They pointed at you, and you were shot.

**Now:** there is a mesh for each of 31 things: weapons, tools, a megaphone, a coffee with a lid. The same one is in the hand, on the wall of the shop and in the wheel. All of it is 1.9 MB. No maker's name is on anything, so please stop looking.

<table><tr>
<td width="50%"><img src="devlog/props-1.jpg" alt="Four ways to start a conversation, and a megaphone."><br><sub>Four ways to start a conversation, and a megaphone.</sub></td>
<td width="50%"><img src="devlog/props-2.jpg" alt="The wall. The shop has customers with a system."><br><sub>The wall. The shop has customers with a system.</sub></td>
</tr></table>

## 86. Furniture

*31 December*

**First version:** sofas were boxes. One sat on them as one sits on a box.

**Now:** what one sinks into has a shape: 49 pieces, most of them after models from Poly Haven, painted with the wood and leather of the room they stand in. A bar gets one kind of chair, not a sample card. On the way it turned out that some flats had a living room with a table and nothing else, because a door had been in the way. The sofa moves along the wall now.

<table><tr>
<td width="50%"><img src="devlog/room-1.jpg" alt="The bar, as a comic."><br><sub>The bar, as a comic.</sub></td>
<td width="50%"><img src="devlog/room-2.jpg" alt="Somebody's living room. They are out."><br><sub>Somebody's living room. They are out.</sub></td>
</tr></table>

## 87. Only what moves

*31 December*

**First version:** ink was everything or nothing.

**Now:** there is a third way. Houses, streets and trees stay as they are, and only what moves is drawn: people, cars, loose things, explosions. Also benches and lamps, which do not move until you arrive.

Whatever can move leaves a mark in the stencil buffer, and one sheet inks the marked pixels. The first version made people black holes in a sunny street, because the simple renderer hands over a picture that is half developed and does not mention it. Films are still ink all over.

<table><tr>
<td width="50%"><img src="devlog/moves-1.jpg" alt="Noon. Everything with a black edge can be stolen."><br><sub>Noon. Everything with a black edge can be stolen.</sub></td>
<td width="50%"><img src="devlog/moves-3.jpg" alt="The same at night."><br><sub>The same at night.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/moves-2.jpg" alt="The furniture is real, the guests are not."><br><sub>The furniture is real, the guests are not.</sub></td>
<td width="50%"><img src="devlog/moves-4.jpg" alt="An explosion on an otherwise reasonable street."><br><sub>An explosion on an otherwise reasonable street.</sub></td>
</tr></table>

## 88. A hole in the roof

*31 December*

**First version:** whoever walked behind a house was gone. The house was fine.

**Now:** it opens around you, as the trees always did. At the edge of a roof the hole is as small as you are, and it grows the further you go in. Who prefers their buildings intact lets the camera move instead. The hole comes in sizes from 50 to 250 percent, because somebody will ask.

The test for this walked to a random house and expected the hole to grow. At a corner it does not, so the test failed about every second time and passed whenever anybody looked.

<table><tr>
<td width="50%"><img src="devlog/peek-1.jpg" alt="One step under the roof."><br><sub>One step under the roof.</sub></td>
<td width="50%"><img src="devlog/peek-2.jpg" alt="Several steps under the roof."><br><sub>Several steps under the roof.</sub></td>
</tr></table>

## 89. How hard would you like it

*31 December*

**First version:** difficulty was whatever we had left it at.

**Now:** easy, normal, hard, or three sliders: how much you take, how patient the police are, how much time a job gives. The world keeps statistics, and the city map shows every crime where it happened. It is meant as information. Some will see a list with gaps.

There is a filter for eyes that do not see red, green or blue, over picture, map and menus. Red against brown gets much easier, orange against brown a little harder. Nobody with such eyes has tried it yet. And a taxi can be called with the scanner, for ten dollars more than walking to one.

<table><tr>
<td width="50%"><img src="devlog/crimes.jpg" alt="A quiet week in Stuttgart. Made up for the picture."><br><sub>A quiet week in Stuttgart. Made up for the picture.</sub></td>
<td width="50%"><img src="devlog/stats.jpg" alt="The same week, in numbers."><br><sub>The same week, in numbers.</sub></td>
</tr></table>

## 90. Practice

*31 December*

**First version:** the scanner had a page for skills. It was empty and said so, and it stayed that way until 1.6.0.

**Now:** driving, walking, shooting and scanning, five levels each. There is nothing to choose and nothing to buy. One gets better at what one does, which in this city is a matter of character. The last level of driving is 90 kilometres away.

What can be bought is the rest: engine, tyres and armour for the car, a silencer, a large magazine and a sight for the gun. The upgrades stay with the car. If it burns, so do they.

<table><tr>
<td width="50%"><img src="devlog/skill-1.jpg" alt="Shooting: done. Scanning: what is scanning?"><br><sub>Shooting: done. Scanning: what is scanning?</sub></td>
<td width="50%"><img src="devlog/skill-2.jpg" alt="The same four guns, after a visit to the shop."><br><sub>The same four guns, after a visit to the shop.</sub></td>
</tr></table>

## 91. Five people with a grudge

*31 December*

**First version:** gang members were replaceable. One could tell, as they were replaced.

**Now:** knock down six of one gang and somebody takes it personally. There are five of them, one per faction, with a name and a face. They write first and come a few minutes later. Hurt enough, they run, and return with a bandage, a better gun and one more friend. After the second time you are even.

For those without enemies there is one fixed round through every city, the same for everybody, with medals. The times for gold are a calculation. Nobody has driven them, and the calculation does not know about trams.

<table><tr>
<td width="100%"><img src="devlog/rival-1.jpg" alt="Kite, Anvil, Apex, Lot and Moth. They have your number."><br><sub>Kite, Anvil, Apex, Lot and Moth. They have your number.</sub></td>
</tr></table>

<table><tr>
<td width="100%"><img src="devlog/rival-2.jpg" alt="In person, with company."><br><sub>In person, with company.</sub></td>
</tr></table>

## 92. 628 numbers

*31 December*

**First version:** the balance of the game lived in 30 scripts. To make a bus slower one had to know where the bus was.

**Now:** all the numbers are in data files, and an editor in the browser shows them with sliders, difficulties and charts. A game that is running takes them over within a second. The first chart showed that robbing the bank pays more than twice as much a minute as anything else, and driving a taxi the least. That was not changed. It is a simulation.

The same server has an editor for the story: missions, talks, comic pages, German beside English, and a list of what is wrong.

Also, the theme Noir has clean edges again. It had been given the corners of a grand hotel, and it is not that kind of game.

<table><tr>
<td width="50%"><img src="devlog/edit-1.jpg" alt="What pays, calculated. Taxis are at the bottom."><br><sub>What pays, calculated. Taxis are at the bottom.</sub></td>
<td width="50%"><img src="devlog/edit-2.jpg" alt="The prologue, from the other side of the desk."><br><sub>The prologue, from the other side of the desk.</sub></td>
</tr></table>

## 93. The way down is the way down

*31 December*

**First version:** where the stairs of the station in Stuttgart are, there were stairs, lying flat on the pavement like something dropped. The entrance one could use was beside them.

**Now:** they were the entrance all along. OpenStreetMap had said so, in a tag nobody here had read. The hole is where the stairs are, in their direction, in every city.

<table><tr>
<td width="50%"><img src="devlog/down-1.jpg" alt="Before. The stairs are the striped thing next to the stairs."><br><sub>Before. The stairs are the striped thing next to the stairs.</sub></td>
<td width="50%"><img src="devlog/down-2.jpg" alt="After."><br><sub>After.</sub></td>
</tr></table>

## 94. Reading the map

*31 December*

**First version:** the map says what a house is made of, which colour it has, how old it is and where the door is. The game said thank you and rolled dice.

**Now:** it reads. Timber framing where there is timber framing, copper on the roof if it is copper, twelve more shapes of roofs, doors where the doors are. Arcades one can walk through, with the shops behind them. Porticoes, for museums that take themselves seriously. Protected houses no longer have air conditioners and adverts.

How much changes depends on who lives there. In Tübingen somebody has described 1,125 of 2,581 houses. In Stuttgart it is 90 of 3,173. In Barcelona it is nobody, and the dice are still in use.

One city did not want to be built at all. Munich crashed the generator, which had written down where its stairs were and then moved them. That was an old mistake. It only needed a city with enough stairs.

<table><tr>
<td width="50%"><img src="devlog/house-1.jpg" alt="Tübingen, as we imagined it."><br><sub>Tübingen, as we imagined it.</sub></td>
<td width="50%"><img src="devlog/house-2.jpg" alt="Tübingen, as it was described to us."><br><sub>Tübingen, as it was described to us.</sub></td>
</tr></table>

<table><tr>
<td width="100%"><img src="devlog/house-5.jpg" alt="The same square from a roof."><br><sub>The same square from a roof.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/house-3.jpg" alt="Vienna, an arcade with customers."><br><sub>Vienna, an arcade with customers.</sub></td>
<td width="50%"><img src="devlog/house-4.jpg" alt="Musterstadt, the museum of relocated streets. It was given a portico before it was given a collection."><br><sub>Musterstadt, the museum of relocated streets. It was given a portico before it was given a collection.</sub></td>
</tr></table>

## 95. No place like it

*31 December*

**First version:** the game saved itself every thirty seconds, when the menu opened, when the window closed and whenever it felt like it. Nothing that happened could be lost, so nothing that happened mattered much.

**Now:** a story is saved at home. Not on a mission, not with a star, not from the menu. Whoever wants to keep the evening has to get it past the police first. That used to be the drive home. Now it is the last mission of the day.

For this to work, everybody needs a home. Those who gave an address live there. Everybody else gets the building closest to where the story begins, without a lease and without being asked. In Stuttgart that is three metres from the start, which the housing market there has never offered anyone before.

The menu says how many minutes would be lost. It does not say it kindly.

The tutorial and the sandbox still save themselves. Nobody in there has anything to lose.

<table><tr>
<td width="50%"><img src="devlog/home-1.jpg" alt="One star, no save. It would be waiting in the kitchen."><br><sub>One star, no save. It would be waiting in the kitchen.</sub></td>
<td width="50%"><img src="devlog/home-2.jpg" alt="47 minutes. The menu is only passing it on."><br><sub>47 minutes. The menu is only passing it on.</sub></td>
</tr></table>

## 96. Rain that was not there

*31 December*

**First version:** the rain looked good and cost a fortune. So we looked at where the money went.

It went to rain that did not exist. Half of the drops only show in the light of a lamp. The others hide, by moving out of the picture. They moved their heads and forgot their tails, which left each one stretched across the screen, 500 pixels long and perfectly invisible. In a storm that was five screens of nothing, painted with care, in every frame.

**Now:** they take their tails along. A storm takes a tenth of the time it did, on a computer without a graphics card, which is the only one that was asked. The rain looks the same. We checked, and that is the whole point of the two pictures.

<table><tr>
<td width="50%"><img src="devlog/sliver-1.jpg" alt="Before."><br><sub>Before.</sub></td>
<td width="50%"><img src="devlog/sliver-2.jpg" alt="After. You are not missing anything."><br><sub>After. You are not missing anything.</sub></td>
</tr></table>

## 97. Nothing, but cloudy

*1 January*

**First version:** the weather was either sunny or an event. It rained, and a minute later the sun was out and the street was dry, as in an advert for streets.

**Now:** it can also just be overcast. Overcast and dry, overcast and wet, overcast with old snow. Only the sun dries the road, so without one it stays wet, which will surprise nobody who has lived in Germany.

If it rains for long enough the puddles join hands and the whole road shines. The first attempt shone so much that it was a lake with lane markings. The asphalt has since been let back in. Trees got a black outline, but only while they have leaves. In winter they have suffered enough.

<table><tr>
<td width="50%"><img src="devlog/cloud-1.jpg" alt="Overcast. The default, in most of the world."><br><sub>Overcast. The default, in most of the world.</sub></td>
<td width="50%"><img src="devlog/cloud-2.jpg" alt="Overcast, wet. Nobody has seen the sun, and the road can tell."><br><sub>Overcast, wet. Nobody has seen the sun, and the road can tell.</sub></td>
</tr></table>

## 98. Show your teeth

*1 January*

**First version:** the ink look drew everything beautifully except faces. It took one look at them and left them out. A city of people with no features, shooting at each other without an opinion.

**Now:** they have faces, in pencil, as if the artist meant to come back later. The first ones were too thorough and looked like a police sketch of everybody. These are thinner.

Whoever shoots or punches bares their teeth. The player too. The teeth were turquoise for a while, for technical reasons, and nobody involved wants to talk about it. It also came out that the police had been shooting without moving a muscle. They have recoil now, and it seems to have surprised them.

<table><tr>
<td width="50%"><img src="devlog/teeth-1.jpg" alt="At rest."><br><sub>At rest.</sub></td>
<td width="50%"><img src="devlog/teeth-2.jpg" alt="At work."><br><sub>At work.</sub></td>
</tr></table>

## 99. The customer is holding a controller

*1 January*

**First version:** every shop asked what you wanted and numbered the answers, one to five. A controller has no numbers. It did work, with the shoulder buttons and Y, and the game kept this to itself. In a car it did not work at all, so the garage sold everybody the first thing on its list. Business was good.

**Now:** up, down, A. B leaves. The box says so, in the buttons of whatever you are holding. Meanwhile A does not make you jump in the bakery, and the D-pad does not zoom out to show you how alone you are in there.

If the question comes up while you are running, the button you are already pressing is not an answer. People have bought things that way.

<table><tr>
<td width="50%"><img src="devlog/ask-1.jpg" alt="With a keyboard."><br><sub>With a keyboard.</sub></td>
<td width="50%"><img src="devlog/ask-2.jpg" alt="With a controller. Same rolls."><br><sub>With a controller. Same rolls.</sub></td>
</tr></table>

## 100. A city painted black

*1 January*

**First version:** there was an era called 1926. It felt like a museum with traffic.

**Now:** there is Nocturne, which is what 1926 would have been with more money and less daylight. The same Stuttgart, painted black from the top down. Towers stand on the larger plots, with suns, fans and organ pipes on their heads. Twelve cars have bonnets that arrive well before the driver. Everybody owns a coat, and the men have shoulders to hang it on. Six in ten wear a hat, until they fall over.

Searchlights look for something in the sky. They have not found it. The police helicopter has been replaced by an airship, which is slower, longer and a great deal more disappointed in you. It can be shot down. It takes its time about that, too.

The first brightness was much too cheerful. It is now at ten per cent, at noon.

It is an experiment and hides behind developer mode. The light does not: every film in the game has it now, because it turned out that the city looks better when it has given up.

<table><tr>
<td width="50%"><img src="devlog/noct-1.jpg" alt="Noon."><br><sub>Noon.</sub></td>
<td width="50%"><img src="devlog/noct-2.jpg" alt="Somewhere in there is a pharmacy."><br><sub>Somewhere in there is a pharmacy.</sub></td>
</tr></table>

<table><tr>
<td width="50%"><img src="devlog/noct-3.jpg" alt="The draft. Everybody has an alibi and a tailor."><br><sub>The draft. Everybody has an alibi and a tailor.</sub></td>
<td width="50%"><img src="devlog/noct-4.jpg" alt="A taxi. Parking spaces were longer then."><br><sub>A taxi. Parking spaces were longer then.</sub></td>
</tr></table>

## 101. Your street, as scenery

*1 January*

**First version:** the comic pages showed a street. Somebody had drawn it, it was a good street, and it was in no particular city.

**Now:** there is a trial in which the pages use yours. The game finds a lonely spot near you, tidies it, turns on a light in the phone booth, takes a picture and paints it over until it looks as if it took a week. Cars, people and signs of the game are asked to leave for this. It knows nine places: a street, an alley, a bridge, a tunnel, a roof and a few more where nobody meets for good reasons.

It stays a trial, switched off, because the drawn ones are still better at being nowhere.

What did stay is that people seen from head to toe are now the real figures from the game, in the jacket and haircut they have today. Close-ups are drawn. Nobody should have to be in 3D at that distance.

The same week two strangers in the story trailer were both called Pavel, and one of them was a woman. Around them three people walked through a clothes shop, by way of its wall. All of them have been spoken to.

<table><tr>
<td width="50%"><img src="devlog/stage-1.jpg" alt="Drawn. It could be anywhere, and it is."><br><sub>Drawn. It could be anywhere, and it is.</sub></td>
<td width="50%"><img src="devlog/stage-2.jpg" alt="Yours, painted over. That lamp post exists."><br><sub>Yours, painted over. That lamp post exists.</sub></td>
</tr></table>

## 102. Towed

*1 January*

**First version:** you parked a lorry across four lanes, walked away, and it stood there until the end of time. The traffic behind it did, too.

**Now:** it is towed. Ten minutes, or two and a half if it blocks a lane. You get a note about a parking violation and no bill, which is how you can tell that this is a game.

What you want to keep goes into the garage. Your safe house has one, next to the door, with a shutter that opens when you drive up. Inside, the car is repaired for nothing and kept. The shutter does not open while the police are behind you. It has principles, or a camera.

The last car you used is now also remembered, with its dents.

One safe house in the north of Stuttgart stood in a courtyard without any way in. It had been very safe. Every place in the game now has to prove that one can walk from it to a street.

<table><tr>
<td width="50%"><img src="devlog/tow-1.jpg" alt="Coming home. The stairs are for people without a car."><br><sub>Coming home. The stairs are for people without a car.</sub></td>
<td width="50%"><img src="devlog/tow-2.jpg" alt="Home. A hole in the house shows the car. The neighbours see a wall."><br><sub>Home. A hole in the house shows the car. The neighbours see a wall.</sub></td>
</tr></table>

## 103. Commands

*1 January*

**First version:** the player could jump over a van from a standstill and climb the whole front of a house in office shoes. Nobody had asked for it, and everybody used it.

**Now:** a jump gets you over a car, or onto it. It then drives off with you, until it gets too fast and continues alone. Three metres is the most anybody climbs: walls, fences, sheds. Whole houses are for developers.

Developers also got a console. F7, a blinking line, 29 commands. `heat 5` if the evening is slow, `car bus` if it is raining, `tp mall` if you need shoes. It was written for testing. There is a list in the [README](../README.md#console), and we are sure it will only be used for testing.

<table><tr>
<td width="50%"><img src="devlog/con-1.jpg" alt="A van, please, and three stars. Not everything can be had."><br><sub>A van, please, and three stars. Not everything can be had.</sub></td>
</tr></table>

## 104. An alphabet of crime

*1 January*

**First version:** places on the map were circles with letters. G was a garage, W sold guns, H was your home, and S was a boat. There was a legend. Everybody loved the legend, in the sense that nobody could do without it.

**Now:** a burger is a burger. A cocktail glass is a bar, a striped pole is a barber. Food goes by its sign, so the pizzeria and the ice cream parlour no longer look like the same F.

There are fifty of them on one sheet, drawn for this game, all of them by a script that has never eaten a burger.

<table><tr>
<td width="50%"><img src="devlog/icons-1.jpg" alt="Before. S is for boat."><br><sub>Before. S is for boat.</sub></td>
<td width="50%"><img src="devlog/icons-2.jpg" alt="Now. The legend got longer, and nobody needs it."><br><sub>Now. The legend got longer, and nobody needs it.</sub></td>
</tr></table>

## 105. Stairs to a wall

*1 January*

**First version:** the underground in Stuttgart had 39 entrances. 16 of them led down a flight of stairs to a dark wall, and that was it. In Stuttgart one does not notice this at once. It could have been the construction site.

The reason was arithmetic. A staircase belonged to a station if its middle was near enough. Platforms are long, and the stairs are at their ends, which is the whole idea of a platform.

**Now:** the distance counts from the platform, and all 39 lead somewhere. A script walked down every one of them. Two had been blocked by a fence and by a rack for bicycles. Those have been moved, on the same day. We mention it in case anybody from the city council is reading.

## 106. Closed for stocktaking

*1 January*

**First version:** the question was whether the map knows what a shopping mall looks like from the inside. It does not. It knows where the wall is.

**Now:** the malls are made up. They stand behind the walls of the largest buildings in the city: glass doors, brass, a name over them that no investor was asked about. Inside are two floors, escalators, a fountain, a large globe and about twenty shops, with one jeweller, upstairs, as far from the doors as possible.

There are up to four doors, in different streets. In from one, out into another is the best thing about the building, and it is free. For everything else there is a procedure: the shutters come down after three seconds, three guards stop giving directions, and the police come in through the door nearest to their car and take the escalator. They keep to the right on it.

At night it is closed. There is glass in the doors, and you have seen what this game does with glass. Nobody rings an alarm until a guard looks at you, so the trick is not to be looked at. It is a good trick if you can do it.

The first clothes shops had put so many racks between the door and the till that nobody could pay. We checked with real shops and it is the same there.

<table><tr>
<td width="50%"><img src="devlog/mall-1.jpg" alt="An entrance. The building behind it is real and knows nothing."><br><sub>An entrance. The building behind it is real and knows nothing.</sub></td>
<td width="50%"><img src="devlog/mall-2.jpg" alt="The hall. The benches are for whoever was brought along."><br><sub>The hall. The benches are for whoever was brought along.</sub></td>
</tr></table>

## 107. Everybody has a shadow

*1 January*

**First version:** rooms had lamps, and the lamps lit everything evenly, the floor below the tables included. Four of them did throw real shadows. You had to know where to look, and we had to look it up.

**Now:** eight lamps around you do it properly. Walls, chairs, people. The other half of the work was taking light away: most of it had been painted on, and painted light shines under tables.

None of it is calculated beforehand. That would be usual, but the rooms do not exist until you open the door. As long as nobody moves, a shadow costs nothing. In this game that is never for long.

There is a switch for it, on the desktop. What it costs there has not been measured. We have a computer without a graphics card, and its opinion on graphics is always the same.

<table><tr>
<td width="50%"><img src="devlog/lamp-1.jpg" alt="Before. Light with no particular origin."><br><sub>Before. Light with no particular origin.</sub></td>
<td width="50%"><img src="devlog/lamp-2.jpg" alt="Now. Everybody looks a little guiltier."><br><sub>Now. Everybody looks a little guiltier.</sub></td>
</tr></table>

---

Map data in all pictures © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), ODbL. Back to the [README](../README.md).
