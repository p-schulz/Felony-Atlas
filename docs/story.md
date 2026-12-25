# Felony Atlas: the script

Written by `tools/story-doc.mjs` from `godot/story/story.json`, which the game plays. Edit the JSON, then run the tool again.

Someone is redrawing the city. Every map office, every land register, every street sign: a line moved here, a courtyard gone there, and the house on it changes hands. The syndicate behind it calls itself the Cartographers. Its master copy, the Atlas, shows who really owns what and who was paid to look away. Mika Falk, a courier who asked no questions for eleven years, delivers the wrong parcel.

Places are not fixed: `{at}` becomes a street or a distance from the booth in whatever city is loaded, `{car}` the colour and kind of the vehicle.

## Standing

Every faction has an opinion of Mika, from -10 to 10. Missions change it, and so do odd jobs: courier runs for the Couriers, car deliveries for Kessler, checkpoint runs for the Ring, +1 when done, -1 when failed. A failed story mission costs nothing. Some missions only come with enough standing, or with little enough. When standing is all that is missing, the phone offers the odd job that helps.

## Factions

- **The Couriers.** Rosa Lindt's dispatch office: bikes, vans and people who do not ask what is in the box. Small, loyal, always short of money. They know every address, which makes them dangerous to people who move addresses.
- **Kessler & Daughters.** A respectable garage with a second set of books. Steals to order, never from doctors. There are no daughters; Kessler thinks it sounds honest.
- **The Ring.** Street racers who treat the ring road as a stadium. Young, fast, bored. Dex runs it as long as nobody is faster.
- **The Cartographers.** Surveyors, notaries and people with guns, all in beige. They forge the map and let the law do the stealing. Led by Viktor Aurel.
- **The Night Shift.** A police squad that works from ten to six and is paid twice. Sells patrol plans, loses evidence, answers to Inspector Ilse Brandt.

## Characters

- <img src="../godot/assets/faces/self.png" width="72" align="middle" alt=""> **Mika Falk** (the player). Courier. Knows every short cut, owes three people money, answers the phone. Good at driving, worse at leaving things alone.
- <img src="../godot/assets/faces/dispatch.png" width="72" align="middle" alt=""> **Rosa Lindt** (The Couriers). Runs the dispatch office from a chair she has not left since 1998. Dry, fair, remembers everything. Taught Mika to drive.
- <img src="../godot/assets/faces/garage.png" width="72" align="middle" alt=""> **Otto Kessler** (Kessler & Daughters). Car thief with standards. Talks about vehicles as if they were relatives and about relatives not at all.
- <img src="../godot/assets/faces/runner.png" width="72" align="middle" alt=""> **Dexter 'Dex' Okoro** (The Ring). Fastest driver in the city by their own count. Wants a rival more than a friend. Gets one, then both.
- <img src="../godot/assets/faces/tipster.png" width="72" align="middle" alt=""> **Mira Aurel**. The voice that knows where the army parks its tank. Viktor's child and best draughtsperson. Drew the forged maps, stopped sleeping, started calling.
- <img src="../godot/assets/faces/ilse.png" width="72" align="middle" alt=""> **Ilse Brandt** (The Night Shift). Head of the Night Shift. Polite, tired, for sale. Believes the city is a contract and she is the small print.
- <img src="../godot/assets/faces/viktor.png" width="72" align="middle" alt=""> **Viktor Aurel, 'the Surveyor'** (The Cartographers). Former head of the land registry. Never raises his voice; moves a line on paper and a street loses its houses. Convinced that he is tidying up.

## Act 1: Small Print

### Wheels (lesson)

Rosa taught Mika to drive. She wants to see what is left of it.

From Rosa Lindt. Pays $50. No standing.

> **Rosa Lindt:** Falk. Before I give you anything breakable, I want to see you move. I taught you to drive. I remember the lamp post.  
> **Rosa Lindt:** First on foot, {at}. W, A, S and D to walk, Shift to run. It is always urgent, so run.  

1. **Go:** Walk to the light

   > **Rosa Lindt:** Good. The feet still work.  

2. **Do:** Get into a vehicle

   > **Rosa Lindt:** Now borrow something with wheels. Stand next to it and press E. The parked ones complain less.  

3. **Do:** Drive at 50

   > **Rosa Lindt:** Get it to fifty. On the road, Falk. The grey part.  

4. **Go:** Drive to the light

   > **Rosa Lindt:** Come {at}. The arrow knows the way, and Space is the handbrake. It is for corners. Also for regrets.  

5. **Do:** Get out

   > **Rosa Lindt:** There. Out you get, E again. Leave it where it stands. Nobody leaves a car where it belongs.  


Done:

> **Rosa Lindt:** You drive the way my husband did. He is fine now. Mostly.  

Failed:

> **Rosa Lindt:** That was walking and driving, Falk. We will call it a rehearsal.  

### Where Things Are (lesson)

The city map, a marker, and the garage that changes the colour of cars.

From Rosa Lindt. After: "Wheels". Pays $60. No standing.

> **Rosa Lindt:** Everybody gets lost once. The second time I dock your pay.  
> **Rosa Lindt:** Open the city map with M and put a marker on something. A letter, a street, I do not mind. Then close it.  

1. **Do:** Set a marker on the city map

   > **Rosa Lindt:** The letters are places. G repairs, W sells weapons, H is a bed. A bed is where the hospital would otherwise be.  

2. **Do:** Follow the line to the marker

   > **Rosa Lindt:** The pink line goes there along real streets. Follow it. Too far? Set another one closer. I will not tell anyone.  

3. **Go:** Drive to the garage

   > **Rosa Lindt:** Now the garage, {at}. Come on wheels and stop in the ring.  


Done:

> **Rosa Lindt:** Remember this place. New paint, new plates. The police look for a red car, and you sit in a blue one.  
> **Rosa Lindt:** Kessler does not ask questions. He charges for not asking them.  

Failed:

> **Rosa Lindt:** It is a map. North is up. It has been up for a while.  

### Under the Square (lesson, only in the tutorial town)

Three stations, one line, and the way to the other end of town without a car.

From Rosa Lindt. After: "Where Things Are". Pays $80. No standing.

> **Rosa Lindt:** Musterstadt has an underground. One line, three stations. The council calls that a network.  
> **Rosa Lindt:** The stairs are on the square, {at}. Walk down. Nobody checks tickets, that is why there is no money for a second line.  

1. **Go:** Go to the stairs on the square
2. **Do:** Go down to the platform

   > **Rosa Lindt:** Down you go. The police lose interest in people below ground. Remember that for later, for no reason.  

3. **Do:** Get on a train: E

   > **Rosa Lindt:** Wait for the train and press E when it stands. It stops for nine seconds. That is generous.  

4. **Go:** Get off at Industriepark and come up

   > **Rosa Lindt:** Take it to Industriepark, the last one in the east, and come up to daylight. If you end up in the park, you went the wrong way. Everybody does once.  


Done:

> **Rosa Lindt:** That was public transport. It works better in this town than in any other, because this town is made up.  

Failed:

> **Rosa Lindt:** Three stations, Falk. You had a chance of one in two.  

### Once Around (lesson, only in the tutorial town)

The motorway around the town: on, once around at a speed nobody asked for, and off again at the right exit.

From Rosa Lindt. After: "Under the Square". Pays $150. No standing.

> **Rosa Lindt:** Now the A 999. It goes round the town and nowhere else. Somebody was very proud of it.  
> **Rosa Lindt:** You need a car for this. A fast one, or one you do not like.  

1. **Do:** Get into a vehicle
2. **Go:** Take the slip road onto the A 999

   > **Rosa Lindt:** Out east past the factories, then the slip road {at}. Keep right. It is Germany, they notice.  

3. **Do:** Drive at 110

   > **Rosa Lindt:** There is no traffic light for three kilometres. Show me a hundred and ten.  

4. **Go:** Follow the motorway
5. **Go:** Follow the motorway
6. **Go:** Leave at exit 1, Musterstadt-Ost

   > **Rosa Lindt:** Exit one, Ost, where you came from. The blue boards announce it three times, for the slow ones.  


Done:

> **Rosa Lindt:** You left at the right exit. Half of my drivers are still going round.  

Failed:

> **Rosa Lindt:** It is a circle, Falk. One cannot get lost in a circle.  

### Honest Work (lesson)

A taxi, one passenger, one fare. It is legal, except for the taxi.

From Rosa Lindt. After: "Where Things Are". Pays $80. No standing.

> **Rosa Lindt:** This one is honest work. Try not to look so surprised.  
> **Rosa Lindt:** A taxi stands {at}. It is mine in every way except on paper.  

1. **Steal:** Take the taxi
2. **Do:** Start a shift and deliver one fare

   > **Rosa Lindt:** Sit in it and press Caps Lock. Someone will want to go somewhere. Stop next to them, wait, bring them there, be paid.  
   > **Rosa Lindt:** It works in an ambulance, a police car and a fire engine too. If you have one. Do not tell me if you have one.  


Done:

> **Rosa Lindt:** See? Money, and nobody bled. Write down the date.  

Failed:

> **Rosa Lindt:** A taxi, Falk. People who failed at everything else can do this.  

### Difficult Customers (lesson)

Two people collect a toll nobody voted for. Mika explains.

From Rosa Lindt. After: "Honest Work". Pays $100. No standing.

> **Rosa Lindt:** Two people stand {at} and collect a toll for the pavement. Nobody voted for that.  
> **Rosa Lindt:** the middle mouse button changes what you hold, the left mouse button uses it. Explain it to them.  

1. **Fight:** Clear the pavement (2 opponents)

   > **Rosa Lindt:** That was short. Green glowing things on the ground are first aid. Orange ones are the opposite.  


Done:

> **Rosa Lindt:** The pavement is free again. For now. Everything here is for now.  

Failed:

> **Rosa Lindt:** There were two of them. With bats. I will tell people it was five.  

### Quayside (lesson, only in the tutorial town)

Goods at the harbour that must not exist any more, people who disagree, and a boat for the way home.

From Rosa Lindt. After: "Difficult Customers". Pays $200. No standing.

> **Rosa Lindt:** At the harbour stand some crates {at}. They are full of road signs for roads that never existed. I want them gone.  
> **Rosa Lindt:** Two gentlemen watch them. Stand still and use your fists, then your feet. Come running and you only push them, which is rude and does nothing.  

1. **Smash:** Break the crates (2 guards)

   > **Rosa Lindt:** Good. Firewood does not testify.  

2. **Do:** Take a boat on the lake

   > **Rosa Lindt:** Now leave over the water. There are boats at the shore, E as always. Do not fall in. You swim like a filing cabinet.  

3. **Go:** Cross the lake to the west

Done:

> **Rosa Lindt:** The harbour master saw nothing. He is very good at it.  

Failed:

> **Rosa Lindt:** Four crates. They do not even move.  

### Dishonest Work (lesson)

A shop, a till, and how to make the police lose interest.

From Rosa Lindt. After: "Difficult Customers". Pays $150. No standing.

> **Rosa Lindt:** I did not call you about this. We are talking about the weather.  
> **Rosa Lindt:** There is a shop {at}. Hold a gun, press E at the door and ask for the till. The longer you stay, the more you get. The more you get, the more come.  

1. **Do:** Rob the shop

   > **Rosa Lindt:** Leave. Now would be good.  

2. **Escape:** Lose the police (heat 1)

   > **Rosa Lindt:** The shields at the top right say how much they care. Get out of their sight and stay there. Back yards, roofs, the underground.  
   > **Rosa Lindt:** New paint helps. So does a new jacket. Shooting at them does not, I have seen people try.  


Done:

> **Rosa Lindt:** They went home. They have families, or shifts that end.  
> **Rosa Lindt:** That was all I can teach you by telephone. The next call is real work. It is a tube. Do not bend it.  

Failed:

> **Rosa Lindt:** We were talking about the weather, Falk. It got worse.  

### Fine Gold (lesson, only in the tutorial town)

Goldschmiedgasse has more jewellers than customers. A showcase is glass, and glass is a matter of opinion.

From Rosa Lindt. After: "Dishonest Work". Pays $400. No standing.

> **Rosa Lindt:** Goldschmiedgasse, {at}. Three jewellers side by side. Competition is healthy.  
> **Rosa Lindt:** Go in and break the showcases. A bat does it, a shot does it louder. What is inside goes into your pockets.  

1. **Do:** Empty three showcases

   > **Rosa Lindt:** I hear the alarm through the telephone. Out.  

2. **Escape:** Lose the police (heat 2)

   > **Rosa Lindt:** The stairs on the square are a minute away. I mention it only because it is a nice station.  

3. **Do:** Sell it to a trader

   > **Rosa Lindt:** Now somebody has to want it. Traders take gold and ask no questions, but every one pays something else. Watch the price.  


Done:

> **Rosa Lindt:** You smell of money. It suits you less than I thought.  

Failed:

> **Rosa Lindt:** It is glass, Falk. My grandmother could have done it. She has, once.  

### The Whole Picture (lesson, only in the tutorial town)

A helicopter, borrowed, and the town from above. It ends where it begins: with a telephone.

From Rosa Lindt. After: "Fine Gold". Pays $300. No standing.

> **Rosa Lindt:** Last one. I want you to see the town from above once, so that you know what you are going to ruin.  
> **Rosa Lindt:** On a flat roof stands a helicopter. The map shows it. Take the stairs, not the lift, there is no lift.  

1. **Do:** Take off in a helicopter
2. **Do:** Climb to 45 metres

   > **Rosa Lindt:** Higher. Space goes up. Everything goes down by itself.  

3. **Do:** Land and get out

   > **Rosa Lindt:** See? A square, a park, a lake, a ring around it. Whoever drew that had an afternoon. Now put it down somewhere flat. Preferably on the ground.  


Done:

> **Rosa Lindt:** That was Musterstadt. The real cities are bigger, uglier, and nobody planned them for you.  
> **Rosa Lindt:** Pick one from the menu when you are ready. I am everywhere. That is what telephones are for.  

Failed:

> **Rosa Lindt:** Birds do it, Falk. Birds have a brain like a pea.  

### First Fare

Rosa has a parcel for a notary. Mika delivers it. It is the last normal job.

From Rosa Lindt. Pays $200. The Couriers +1.

> **Rosa Lindt:** Falk. You are alive. Good, I have work.  
> **Rosa Lindt:** A tube, cardboard, about a metre. It is waiting {at}. Do not bend it.  

1. **Go:** Pick up the tube

   > **Mika Falk:** Light. Paper. Someone wrote 'Sheet 14' on it.  

2. **Go:** Take the tube to the notary (against the clock)

   > **Rosa Lindt:** Notary's office, {at}. They close early. They always close early.  


Done:

> **Rosa Lindt:** Signed for. The notary asked for your name. I gave them a different one.  

Failed:

> **Rosa Lindt:** A tube, Falk. It does not even have moving parts.  

### Inventory

Kessler tests Mika with a theft to order. The papers in the glove box carry the name Aurel.

From Otto Kessler. After: "First Fare". Pays $350. Kessler & Daughters +1. Also: bat.

> **Otto Kessler:** Rosa says you can drive. Rosa says a lot of things. Show me.  
> **Otto Kessler:** There is a {car} {at}. The owner has insurance and no feelings.  

1. **Steal:** Get the {car}

   > **Mika Falk:** Papers in the glove box. 'Aurel Surveying'. Beige folder. Even the folder is beige.  

2. **Deliver:** Bring the car to Kessler

   > **Otto Kessler:** My people wait {at}. Brake before the door, not with it.  


Done:

> **Otto Kessler:** Clean. Take the bat from the wall. The last owner has no more use for it.  

Failed:

> **Otto Kessler:** That was a car. Now it is a story about a car.  

### Three Lights

Dex wants to see whether the courier everybody talks about is quick. Four markers, one clock each.

From Dexter 'Dex' Okoro. After: "First Fare". Pays $400. The Ring +1.

> **Dexter 'Dex' Okoro:** So you are the one Rosa brags about. You drive like you deliver soup?  
> **Dexter 'Dex' Okoro:** Four lights. Find something with wheels. First one is {at}. Clock runs.  

1. **Go:** Light 1 of 4 (against the clock)
2. **Go:** Light 2 of 4 (against the clock)

   > **Dexter 'Dex' Okoro:** One. My grandmother says hello.  

3. **Go:** Light 3 of 4 (against the clock)
4. **Go:** Light 4 of 4 (against the clock)

   > **Dexter 'Dex' Okoro:** All right. All right. Last one.  


Done:

> **Dexter 'Dex' Okoro:** Huh. I was going to be rude. Call me when you need someone nearly as fast as me.  

Failed:

> **Dexter 'Dex' Okoro:** I had time to park, eat and learn a language.  

### Return to Sender

The tube comes back. Whoever returns it brings friends. Inside is a map of the quarter on which Rosa's street does not exist.

From Rosa Lindt. After: "First Fare", "Inventory". Pays $600. The Couriers +2, The Cartographers -2. Also: smg.

> **Rosa Lindt:** Remember the tube? The notary wants to give it back. In person. To you.  
> **Rosa Lindt:** I do not like it. The place is {at}. Take something heavier than manners.  

1. **Go:** Meet the notary

   > **Mika Falk:** Three people in beige coats. That is not a notary. That is a choir.  

2. **Fight:** Deal with the surveyors (3 opponents)
3. **Go:** Pick up the tube

   > **Mika Falk:** Sheet 14. A map of our quarter. Rosa's street is missing. Not renamed. Missing.  

4. **Go:** Bring the map to Rosa (heat 1)

   > **Rosa Lindt:** Bring it here. {at}. And Falk: use the back streets.  


Done:

> **Rosa Lindt:** According to this I have been sitting in a park since March.  
> **Rosa Lindt:** They forge the map first. Then the register follows. Then the bulldozers. Find out who.  

Failed:

> **Rosa Lindt:** Come home. We try again. Nobody shoots at my people for free.  

## Act 2: The Cartographers

### Total Loss

The Cartographers' measuring vehicle goes round every quarter that later disappears. Kessler wants it to stop.

From Otto Kessler. After: "Return to Sender". Pays $700. Kessler & Daughters +1, The Cartographers -1. Also: molotov.

> **Otto Kessler:** The beige people have a {car} full of instruments. Where it parks, houses vanish. It is parked {at}.  
> **Otto Kessler:** Normally I would steal it. This one I want burned. I am surprised too.  

1. **Destroy:** Destroy the survey vehicle (2 guards)
2. **Escape:** Lose the police (heat 2)

   > **Police scanner:** All units, vehicle fire. Suspect leaving the scene. The vehicle belonged to someone important.  


Done:

> **Otto Kessler:** Forty thousand in instruments. I lit a candle. Smaller one.  

Failed:

> **Otto Kessler:** How does one fail to break a car? People do it every day by accident.  

### Ringleader

One of the Ring drives for the Cartographers. Dex wants the car off the road, with their own rules about fairness suspended.

From Dexter 'Dex' Okoro. After: "Three Lights", "Return to Sender". Standing: The Ring at 1 or more. Pays $800. The Ring +2.

> **Dexter 'Dex' Okoro:** Somebody in my crew drives maps around for the beige people. Behind my back. In my colours.  
> **Dexter 'Dex' Okoro:** They just set off {at}. Run them down. The car, I mean. Mostly the car.  

1. **Chase:** Stop the traitor's car

Done:

> **Dexter 'Dex' Okoro:** That was the second-best driver in the city. So I moved up to... no, still first.  
> **Dexter 'Dex' Okoro:** They had a delivery list. Every address on it is a house that is not on the map any more.  

Failed:

> **Dexter 'Dex' Okoro:** They got away. In a car I tuned. I am proud and furious.  

### Legend

The voice on the line gets a name: Mira Aurel, who drew the forgeries. They tell Mika about the Atlas. They were followed.

From Mira Aurel. After: "Total Loss". Pays $500. The Couriers +1.

> **Mira Aurel:** You burned the van. Good. I drew what was in it.  
> **Mira Aurel:** Come alone, {at}. I will explain the symbols. A map without a legend is only decoration.  

1. **Go:** Meet the voice

   > **Mira Aurel:** My name is Mira. Aurel, yes. Viktor is my father. I forged forty sheets for him.  
   > **Mira Aurel:** There is one true copy. The Atlas. Every theft, every bribe, every name. He keeps it close.  
   > **Mira Aurel:** And I was followed. I am so sorry.  

2. **Hold out:** Hold out until Mira is away (5 opponents, 45 s)

Done:

> **Mira Aurel:** I am out. The Atlas is in three parts, in three houses that do not exist. I will find them.  

Failed:

> **Mira Aurel:** I got away. You nearly did. Again, when you can stand.  

### Night Shift

Inspector Brandt offers Mika protection for one small theft. Taking the deal or refusing it decides who stands where later.

From Ilse Brandt. After: "Legend". Pays $600. Standing depends on the decision.

> **Ilse Brandt:** Good evening, Mika Falk. Inspector Brandt. Do not hang up, I pay for this line.  
> **Ilse Brandt:** I know what you did to the van. I can forget it. I am good at forgetting; it is a second income.  

1. **Decide:** Brandt offers a deal

   **"Take the deal"** (The Night Shift +2, The Couriers -1)

   > **Ilse Brandt:** Sensible. A {car} stands {at}. In the boot is evidence I would rather not have. Bring me the car.  

   1. **Steal:** Get the evidence car
   2. **Deliver:** Bring the car to Brandt

   > **Ilse Brandt:** Thank you. You were never here. Neither was the car.  
   > **Rosa Lindt:** I heard. I am not angry. I am writing it down.  

   **"Hang up"** (The Night Shift -2, The Couriers +1)

   > **Ilse Brandt:** A pity. Then I remember everything. All units: courier, orange jacket.  

   1. **Escape:** Shake off the Night Shift (heat 3)

   > **Rosa Lindt:** You told a corrupt inspector to go away. On a recorded line. I had it framed.  

Failed:

> **Ilse Brandt:** Take your time. I have your file and all night.  

### House Call

The Cartographers come to clear Rosa's street, which on paper is already a park.

From Rosa Lindt. After: "Night Shift". Standing: The Couriers at 4 or more. Pays $900. The Couriers +2, The Cartographers -2. Also: shotgun, vest.

> **Rosa Lindt:** Falk. Five gentlemen with a plan are measuring my office. {at}. They brought paint.  
> **Rosa Lindt:** I am not leaving this chair. So hurry.  

1. **Go:** Get to Rosa's office (against the clock)

   > **Mika Falk:** They marked the door with an X. That is not even the right symbol.  

2. **Fight:** Clear Rosa's street (5 opponents)

Done:

> **Rosa Lindt:** They left their paint. I am doing the kitchen.  
> **Rosa Lindt:** Under the counter is my shotgun. I called it Gerhard. You keep it now.  

Failed:

> **Rosa Lindt:** I am fine. The office is not. Come back with a better plan than theirs.  

### Heavy Goods

To open houses that do not exist, one needs weight. Kessler wants a lorry, and the police want it back.

From Otto Kessler. After: "House Call". Standing: Kessler & Daughters at 2 or more. Pays $1000. Kessler & Daughters +2. Also: rifle.

> **Otto Kessler:** The houses with the Atlas have good doors. I know a key. It weighs nine tonnes.  
> **Otto Kessler:** A {car}, {at}. It will be missed at once. Drive accordingly.  

1. **Steal:** Get the {car}
2. **Deliver:** Get it to Kessler (heat 2)

   > **Police scanner:** All units, heavy vehicle stolen. It should not be hard to spot.  
   > **Otto Kessler:** To me, {at}. With the police behind you or, better, without.  


Done:

> **Otto Kessler:** Beautiful. A brute. I will reinforce the front.  
> **Otto Kessler:** In the cab was a rifle. Kids leave their toys everywhere.  

Failed:

> **Otto Kessler:** Nine tonnes, Falk. You lost nine tonnes.  

### Overtime (optional)

Only while Brandt considers Mika useful. A former colleague is about to testify; Brandt wants the car stopped. It pays well and Rosa hears about it.

From Ilse Brandt. After: "Night Shift". Standing: The Night Shift at 2 or more. Pays $1500. The Night Shift +1, The Couriers -1. Also: rifle.

> **Ilse Brandt:** You were discreet. That is rare, so I will use it up.  
> **Ilse Brandt:** A colleague has found a conscience and a car. Both are leaving {at}. Stop the car.  

1. **Chase:** Stop the witness's car
2. **Escape:** Lose the honest half of the police (heat 2)

   > **Ilse Brandt:** The day shift has noticed. I cannot call them off. Different payroll.  


Done:

> **Ilse Brandt:** The witness walked away and has reconsidered. Everyone did well tonight. Some better than others.  
> **Rosa Lindt:** I know who paid for that, Falk. I keep a list. You are on both sides of it.  

Failed:

> **Ilse Brandt:** Disappointing. I had already filled in the report.  

## Act 3: True North

### Contour Lines

Two of the three parts of the Atlas, two guarded houses that are missing from every map. The third part is with Viktor.

From Mira Aurel. After: "Heavy Goods", "Ringleader". Pays $1200. The Cartographers -2. Also: grenade, medkit.

> **Mira Aurel:** I found them. My father hides things where he has erased them. It is almost funny.  
> **Mira Aurel:** First house: {at}. On every map it is a pond.  

1. **Fight:** Take the first house (4 opponents)
2. **Go:** Pick up part one of the Atlas

   > **Mika Falk:** Names, sums, dates. Brandt has her own page. Two, in fact.  

3. **Fight:** Take the second house (5 opponents)

   > **Mira Aurel:** Second house: {at}. Officially a tram stop.  

4. **Go:** Pick up part two of the Atlas

   > **Mira Aurel:** The third part is with him. It has always been with him.  


Done:

> **Mira Aurel:** Two thirds of the truth. That is more than this city usually gets.  

Failed:

> **Mira Aurel:** They will move it if we wait. Please. Once more.  

### Paid in Full

Only after taking Brandt's deal. She has read that she is in the Atlas and cancels the friendship. Mika catches her car.

From Ilse Brandt. After: "Contour Lines", took the deal with Brandt. Pays $1300. The Night Shift -4, The Couriers +2.

> **Ilse Brandt:** You have two parts of a book with my name in it. We had an understanding.  
> **Ilse Brandt:** Wait there. My people bring you a receipt.  

1. **Hold out:** Survive Brandt's receipt (6 opponents, 50 s)
2. **Chase:** Stop Brandt's car

   > **Ilse Brandt:** Incompetence. All right. I am leaving, {at}. You will not find me on any map.  


Done:

> **Rosa Lindt:** The Night Shift is under investigation. By the day shift. They look so happy.  

Failed:

> **Ilse Brandt:** Consider the account still open.  

### Internal Affairs

Only after refusing Brandt. Her pages of the Atlas go to the one honest prosecutor, across a city full of her colleagues.

From Rosa Lindt. After: "Contour Lines", hung up on Brandt. Pays $1300. The Night Shift -4, The Couriers +2.

> **Rosa Lindt:** Brandt's pages. There is one prosecutor who does not take money. I checked. Twice.  
> **Rosa Lindt:** The meeting is {at}. Every patrol on the night roster will try to prevent it.  

1. **Go:** Bring Brandt's pages to the prosecutor (heat 3)

   > **Ilse Brandt:** All units. Orange jacket. I want the bag, the courier is optional.  

2. **Escape:** Disappear (heat 2)

   > **Rosa Lindt:** Delivered. Now vanish until someone reads it.  


Done:

> **Ilse Brandt:** They are at my door. Polite people. I trained some of them. Well played, Falk.  

Failed:

> **Rosa Lindt:** I have copies. Of course I have copies. Again.  

### The Long Lap (optional)

Optional. Dex's race through the whole city, with police. Whoever wins gets the Ring's good will and what lies in Dex's boot.

From Dexter 'Dex' Okoro. After: "Ringleader", "Legend". Standing: The Ring at 4 or more. Pays $1500. The Ring +3. Also: rocket.

> **Dexter 'Dex' Okoro:** The Long Lap. Once a year. Six lights, whole city, and I called the police myself so it gets interesting.  
> **Dexter 'Dex' Okoro:** First light {at}. Try to make me work.  

1. **Go:** Light 1 of 6 (against the clock)
2. **Go:** Light 2 of 6 (against the clock, heat 2)
3. **Go:** Light 3 of 6 (against the clock)
4. **Go:** Light 4 of 6 (against the clock)

   > **Dexter 'Dex' Okoro:** I can see your lights. That is not a compliment, you are behind me. Probably.  

5. **Go:** Light 5 of 6 (against the clock)
6. **Go:** Light 6 of 6 (against the clock)

Done:

> **Dexter 'Dex' Okoro:** You won. I am going to say that once.  
> **Dexter 'Dex' Okoro:** In my boot is a rocket launcher. Do not ask. It came with the boot.  

Failed:

> **Dexter 'Dex' Okoro:** Next year. Or in ten minutes, I have nothing on.  

### Night Mail (optional)

Only for someone Rosa trusts without reservation. Three letters to people the Cartographers have erased, telling them that they still exist.

From Rosa Lindt. After: "House Call". Standing: The Couriers at 6 or more. Pays $1200. The Couriers +1. Also: vest, smg.

> **Rosa Lindt:** This is not on the books, Falk. I would not ask anybody else. I would not even ask you, last month.  
> **Rosa Lindt:** Three letters. Three people who are not on the map any more. The first is {at}.  

1. **Go:** First letter (against the clock)
2. **Go:** Second letter (against the clock)

   > **Rosa Lindt:** Next one {at}. She will offer you soup. No time for soup.  

3. **Go:** Third letter

   > **Mika Falk:** Beige coats at the door. They read other people's mail as well.  

4. **Fight:** Clear the doorstep (4 opponents)

Done:

> **Rosa Lindt:** All three wrote back. One of them is moving in upstairs. I have a tenant, Falk.  

Failed:

> **Rosa Lindt:** Letters are patient. I am slightly less so.  

### Family Discount (optional)

Only for Kessler's best people. The one car Kessler ever regretted selling is back in the city.

From Otto Kessler. After: "Heavy Goods". Standing: Kessler & Daughters at 5 or more. Pays $1600. Kessler & Daughters +1. Also: flame.

> **Otto Kessler:** I tell this to family. I have no family, so I tell you.  
> **Otto Kessler:** In 1991 I sold a car. A {car}. It is back. It stands {at}, and I have not slept.  

1. **Steal:** Get Kessler's {car}

   > **Mika Falk:** In the ashtray: a photo of Kessler. With hair.  

2. **Deliver:** Bring the car home (against the clock, heat 2)

   > **Otto Kessler:** Home is {at}. Not a scratch. This time I mean it as a person.  


Done:

> **Otto Kessler:** I will paint 'and Daughters' on the door again. Under it your name, small.  
> **Otto Kessler:** Take the flamethrower. It was for the roof. The roof is gone.  

Failed:

> **Otto Kessler:** I lost it twice now. Leave me alone for a minute.  

### Correction (optional)

Only once the Cartographers hate Mika enough. Viktor calls in person: the map has an error, and it is standing in a phone booth.

From Viktor Aurel. After: "House Call". Standing: The Cartographers at -5 or less. Pays $1100. The Cartographers -1, The Couriers +1. Also: grenade.

> **Viktor Aurel:** Good day. I am looking at a plan of the city. There is a mistake on it. It is wearing orange.  
> **Viktor Aurel:** Please remain where you are. My colleagues will correct it.  

1. **Hold out:** Refuse to be corrected (7 opponents, 60 s)

Done:

> **Viktor Aurel:** I see. The error persists.  
> **Mika Falk:** The error would like its coins back.  

Failed:

> **Viktor Aurel:** A small smudge remains. We will try again with a better eraser.  

### True North

Viktor Aurel leaves the city with the last part. Everyone Mika has helped owes a favour. At the end somebody has to decide what happens to the Atlas.

From Mira Aurel. After: "Paid in Full" or "Internal Affairs". Pays $3000. The Cartographers -5.

> **Mira Aurel:** He is packing. He is at the registry's old archive, {at}. With everyone he has left.  
> **Rosa Lindt:** Whatever you take from there, Falk, bring yourself.  

1. **Fight:** Storm the archive (7 opponents)

   > **Viktor Aurel:** Mika Falk. You are not on my list. How untidy.  

2. **Chase:** Stop Viktor's car

   > **Viktor Aurel:** I only corrected errors. The city was full of them. People, mostly.  
   > **Dexter 'Dex' Okoro:** He passed me {at}. Beige car. The Ring blocks the bridges. He is yours.  

3. **Go:** Pick up the last part of the Atlas

   > **Mika Falk:** Complete. Every house, every name. Mine too, on page 212. Somebody spelled it right.  

4. **Decide:** The Atlas is complete

   **"Publish it"** (The Couriers +3, Kessler & Daughters -1)

   > **Mira Aurel:** Then everyone gets their street back. And everyone reads my name. Good.  

   1. **Go:** Bring the Atlas to Rosa's printer (heat 2)

   > **Rosa Lindt:** Forty thousand copies. Our couriers put one in every letter box. Even the ones that are not on the map.  
   > **Rosa Lindt:** My street is back. They spelled it wrong. I am leaving it.  

   **"Keep it"** (The Couriers -3, Kessler & Daughters +2, The Ring +1)

   > **Mira Aurel:** I see. Then there is a new Surveyor.  

   1. **Go:** Hide the Atlas (heat 2)

   > **Otto Kessler:** Whoever owns the map owns the city. I say 'you' to you from now on. Formally.  
   > **Mika Falk:** Page one. The booth is not marked. Better draw it in.  

Failed:

> **Mira Aurel:** He has not left yet. He is still correcting the inventory. There is time.  

## Endings

- **Published.** The city gets its streets back; Mira's name is in print; Rosa's street is misspelled for good.
- **Kept.** More money, colder voices on the phone. Mika is the new Surveyor.
