# Felony Atlas: the script

Written by `tools/story-doc.mjs` from `godot/story/story.json`, which the game plays. Edit the JSON, then run the tool again.

The city runs on the Atlas, a live map by a firm called Datum. It controls the lights, the barriers and the ambulances, and it knows what everybody will probably do wrong next. When it deletes a street, no help comes there any more, and then the bulldozers do. Mika Falk, a courier who asked no questions for eleven years, has a delivery scanner that hangs on the Atlas, and somebody forgot to lock it. Halfway through, Mika finds out what the scanner was really for.

Places are not fixed: `{at}` becomes a street or a distance from the booth in whatever city is loaded, `{car}` the colour and kind of the vehicle.

## Standing

Every faction has an opinion of Mika, from -10 to 10. Missions change it, and so do odd jobs: courier runs for the Couriers, car deliveries for Kessler, checkpoint runs for the Ring, +1 when done, -1 when failed. A failed story mission costs nothing. Some missions only come with enough standing, or with little enough. When standing is all that is missing, the phone offers the odd job that helps.

## Factions

- **The Couriers.** Rosa Lindt's dispatch office: bikes, vans and people who do not ask what is in the box. Small, loyal, always short of money. They know every address, which makes them dangerous to people who move addresses.
- **Kessler & Daughters.** A respectable garage with a second set of books. Steals to order, never from doctors. There are no daughters; Kessler thinks it sounds honest.
- **The Ring.** Street racers who treat the ring road as a stadium. Young, fast, bored. Dex runs it as long as nobody is faster.
- **The Cartographers.** Surveyors, notaries and people with guns, all in beige. They look after the Atlas for Datum: what it deletes, they clear. Led by Viktor Aurel, and after him by whoever pays.
- **The Night Shift.** A police squad that works from ten to six and is paid twice. Sells patrol plans, loses evidence, answers to Inspector Ilse Brandt.

## Characters

- <img src="../godot/assets/faces/self.png" width="72" align="middle" alt=""> **Mika Falk** (the player). Courier. Knows every short cut, owes three people money, answers the phone. Good at driving, worse at leaving things alone.
- <img src="../godot/assets/faces/dispatch.png" width="72" align="middle" alt=""> **Rosa Lindt** (The Couriers). Runs the dispatch office from a chair she has not left since 1998. Dry, fair, remembers everything. Taught Mika to drive. Is waiting for a call.
- <img src="../godot/assets/faces/garage.png" width="72" align="middle" alt=""> **Otto Kessler** (Kessler & Daughters). Car thief with standards. Talks about vehicles as if they were relatives and about relatives not at all.
- <img src="../godot/assets/faces/runner.png" width="72" align="middle" alt=""> **Dexter 'Dex' Okoro** (The Ring). Fastest driver in the city by his own count. Wants a rival more than a friend. Gets one, then both.
- <img src="../godot/assets/faces/tipster.png" width="72" align="middle" alt=""> **Mira Aurel**. A voice on the scanner that turns lights green. Viktor's child. Wrote the function that deletes streets, and the question whether you are sure. Stopped sleeping, started calling.
- <img src="../godot/assets/faces/mira.png" width="72" align="middle" alt=""> **Mira Aurel**. The same voice, once it has a name.
- <img src="../godot/assets/faces/ilse.png" width="72" align="middle" alt=""> **Ilse Brandt** (The Night Shift). Head of the Night Shift. Polite, tired, for sale. Believes the city is a contract and she is the small print.
- <img src="../godot/assets/faces/viktor.png" width="72" align="middle" alt=""> **Viktor Aurel, 'the Surveyor'** (The Cartographers). Drew the Atlas and has its machines in his cellars. Never raises his voice. Convinced that he is tidying up.
- <img src="../godot/assets/faces/ama.png" width="72" align="middle" alt=""> **Ama Okoro** (Kessler & Daughters). Dex's younger sister, nineteen. Officially studies law. Kessler's apprentice, and better than Kessler, who is the only one not to say so.
- <img src="../godot/assets/faces/yasmin.png" width="72" align="middle" alt=""> **Yasmin Kaya**. Runs a pirate station on medium wave, for which the Atlas has no ears. Reads out the names of streets that have disappeared. Six years on the air, afraid of the day everybody listens.
- <img src="../godot/assets/faces/bo.png" width="72" align="middle" alt=""> **Bo Sommer**. Demolition expert, deaf in one ear, fond of staircases. Gives his explosives names and is sorry every time.
- <img src="../godot/assets/faces/harms.png" width="72" align="middle" alt=""> **Nele Harms**. The prosecutor who does not take money. Eleven years of cases that did not exist, all of them in order.
- <img src="../godot/assets/faces/pfeil.png" width="72" align="middle" alt=""> **Dr Quirin Pfeil** (The Cartographers). Certifies that a record is a record. Never that it is true. Has begun to count.
- <img src="../godot/assets/faces/krall.png" width="72" align="middle" alt=""> **Anton Krall** (The Cartographers). Bailiff, later something worse. Polite, punctual, announces everything in writing. Believes that a thing that has been entered has happened.
- <img src="../godot/assets/faces/thal.png" width="72" align="middle" alt=""> **Helene Thal** (The Cartographers). Owner of Datum and candidate for mayor. 'A city without mistakes.' Friendly to everyone, because everyone can be calculated. Ordered the Atlas and what it is measured from.
- <img src="../godot/assets/faces/emil.png" width="72" align="middle" alt=""> **Emil Lindt**. Surveyor. Found out in 1998 that the zero point of the city had been moved by forty centimetres, and has lived below it since. Husband of Rosa Lindt, who thinks he is late.
- <img src="../godot/assets/faces/edda.png" width="72" align="middle" alt=""> **Edda Novak**. Lived in one street for forty-one years, until Mika asked whether she would be in tomorrow as well.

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

Rosa has a box for a notary. Mika scans it, as always. It is the last normal job.

From Rosa Lindt. Pays $200. The Couriers +1.

> **Rosa Lindt:** Falk. You are alive. Good, I have work.  
> **Rosa Lindt:** A box, from a data centre. It is waiting {at}. Do not shake it, it is thinking.  

1. **Go:** Pick up the box

   > **Mika Falk:** Scanned. It beeps. Eleven years, and I have never asked what the beep is for.  

2. **Go:** Take the box to the notary (against the clock)

   > **Rosa Lindt:** Notary's office, {at}. They close early. They always close early.  


Done:

> **Rosa Lindt:** Signed for. The notary asked for your name. I gave them a different one.  

Failed:

> **Rosa Lindt:** A box, Falk. It has corners. One can hold on to them.  

### Inventory

Kessler tests Mika with a theft to order. In the glove box lies a folder: Aurel Surveying, layer 7.

From Otto Kessler. After: "First Fare". Pays $350. Kessler & Daughters +1. Also: bat.

> **Otto Kessler:** Rosa says you can drive. Rosa says a lot of things. Show me.  
> **Otto Kessler:** There is a {car} {at}. The owner has insurance and no feelings.  

1. **Steal:** Get the {car}

   > **Mika Falk:** A folder in the glove box. 'Aurel Surveying, layer 7.' A map has seven layers?  

2. **Deliver:** Bring the car to Kessler

   > **Otto Kessler:** My people wait {at}. Brake before the door, not with it.  


Done:

> **Otto Kessler:** Folders? I read number plates, not folders. Take the bat from the wall. The last owner has no more use for it.  

Failed:

> **Otto Kessler:** That was a car. Now it is a story about a car.  

### Three Lights

Dex wants to see whether the courier everybody talks about is quick. Halfway through, every light in the city turns green.

From Dexter 'Dex' Okoro. After: "First Fare". Pays $400. The Ring +1.

> **Dexter 'Dex' Okoro:** So you are the one Rosa brags about. You drive like you deliver soup?  
> **Dexter 'Dex' Okoro:** Four lights. Find something with wheels. First one is {at}. Clock runs.  

1. **Go:** Light 1 of 4 (against the clock)
2. **Go:** Light 2 of 4 (against the clock, the lights turn green ahead)

   > **Mira Aurel:** You are standing at a red light. That is touching. Try now.  

3. **Go:** Light 3 of 4 (against the clock, the lights turn green ahead)

   > **Mika Falk:** Who is that? On my scanner?  

4. **Go:** Light 4 of 4 (against the clock, the lights turn green ahead)

   > **Dexter 'Dex' Okoro:** All right. All right. Last one.  


Done:

> **Dexter 'Dex' Okoro:** All greens. In a row. In this town. Whom do you know?  
> **Mika Falk:** I deliver parcels.  

Failed:

> **Dexter 'Dex' Okoro:** I had time to park, eat and learn a language.  

### Return to Sender

The notary wants to return the box, with friends. Inside is a piece of the Atlas, the city's live map. Rosa's street is not on it.

From Rosa Lindt. After: "First Fare", "Inventory". Pays $600. The Couriers +2, The Cartographers -2. Also: smg.

> **Rosa Lindt:** Remember the box? The notary wants to give it back. In person. To you.  
> **Rosa Lindt:** I do not like it. The place is {at}. Take something heavier than manners.  

1. **Go:** Meet the notary

   > **Mika Falk:** Three people in beige coats. That is not a notary. That is a choir.  

2. **Fight:** Deal with the surveyors (3 opponents)
3. **Hack:** Read the box: survey view (C), then E

   > **Mira Aurel:** Hold your scanner over it. Not to beep. To look.  


   > **Mika Falk:** Houses are lines. People are names. And in the west a street is missing. In reality the lights are on there.  

4. **Go:** Bring the box to Rosa (heat 1)

   > **Mika Falk:** Rosa. What is your address?  
   > **Rosa Lindt:** You have been picking up parcels here for eleven years. {at}.  
   > **Mika Falk:** There is a park here now.  


Done:

> **Rosa Lindt:** Then I am sitting in a park. Bring me a rug.  
> **Rosa Lindt:** First the map forgets a street. Then the ambulance does. Then come the bulldozers. Find out who.  

Failed:

> **Rosa Lindt:** Come home. We try again. Nobody shoots at my people for free.  

### Final Notice

A polite man collects a debt Mika had forgotten. He never raises his voice and leaves a receipt.

From Anton Krall. After: "First Fare". Pays $250. Standing depends on the decision.

> **Anton Krall:** Good day. Krall, enforcement. You owe a Mr. Pohl eighty for a bicycle. In 2016.  
> **Anton Krall:** I do not shout. I send letters. This is the last one. I am {at}.  

1. **Meet:** See Mr. Krall

   > **Anton Krall:** Mika Falk. You are on time. People who owe money are never on time.  
   > **Mika Falk:** You sent eleven letters for eighty. The stamps cost more.  
   > **Anton Krall:** It is not about the eighty. It is about the record. A thing that has been entered has happened.  
   > **Anton Krall:** You may work it off. A gentleman refuses to open his door. I would like it opened.  

2. **Smash:** Break the barricade

   > **Anton Krall:** Three crates, {at}. He calls it a barricade. I call it unregistered storage.  


   > **Mika Falk:** There was a family photo in the last one. Nobody told me about a family.  


Done:

> **Anton Krall:** Thank you. Here is your receipt. Keep it. One day somebody will ask.  
> **Mika Falk:** It has a stamp on it. The stamp has a stamp on it.  

Failed:

> **Anton Krall:** The deadline is extended by one day. I am not a monster.  

### The Apprentice

Kessler has taken on an apprentice. Ama Okoro is nineteen, faster with a spanner than he is, and Dex must not know.

From Otto Kessler. After: "Inventory". Pays $350. Kessler & Daughters +1.

> **Otto Kessler:** I have an apprentice now. She is better than I was. I have told her she is slow.  
> **Otto Kessler:** Take her out. She opens cars from the outside, with a laptop. In my day one needed a coat hanger. She waits {at}.  

1. **Meet:** Meet the apprentice

   > **Ama Okoro:** You are Falk. Kessler says you brake too late and complain too early.  
   > **Mika Falk:** Kessler says a lot. You are Okoro? As in Dex?  
   > **Ama Okoro:** Dex is my brother. Dex thinks I study law. Dex pays for the books.  
   > **Mika Falk:** And where are the books?  
   > **Ama Okoro:** Under the lift. It wobbled.  

2. **Steal:** Get the {car}

   > **Ama Okoro:** The {car}, {at}. I have already unlocked it from here. It said hello.  

3. **Drive:** Take Ama for a drive

   > **Ama Okoro:** Kessler never talks about family. I asked once. He showed me a gearbox.  
   > **Ama Okoro:** The sign says 'and Daughters'. There are no daughters. I dust it anyway.  
   > **Ama Okoro:** You hear that? Third gear. It is asking for help.  
   > **Mika Falk:** You hear a gearbox crying and you want to be a lawyer?  

4. **Deliver:** Bring it to the garage

   > **Ama Okoro:** I walk from here. If Dex asks, I was in the library.  


Done:

> **Otto Kessler:** Well? Is she any good? Do not tell her.  

Failed:

> **Otto Kessler:** You lost my apprentice's first car. She is keeping a list. It has your name on it.  

### Dead Air

A pirate station reads out street names at night: the ones that are missing. Yasmin Kaya wants her tape back.

From Yasmin Kaya. After: "Return to Sender". Pays $400. The Couriers +1.

> **Yasmin Kaya:** You are listening to nobody, because I am off the air. Kaya, night programme. I read out streets that are gone.  
> **Yasmin Kaya:** On medium wave. The Atlas has no ears for that. Now somebody has my tapes. They are {at}.  

1. **Fetch from inside:** Get the tapes (3 guards)

   > **Mika Falk:** Forty tapes. Every label a street. Somebody has already ticked half of them.  

2. **Meet:** Bring the tapes to Yasmin

   > **Yasmin Kaya:** You are the courier. I pictured somebody taller. Radio does that.  
   > **Mika Falk:** You read street names to an empty city at three in the morning. Why?  
   > **Yasmin Kaya:** My grandmother's street went first. She still lived in it.  
   > **Yasmin Kaya:** A name that is said aloud is harder to delete. That is my whole theory.  


Done:

> **Yasmin Kaya:** Tonight, for all who cannot sleep: Lindengasse. Still there. Whatever the map says.  

Failed:

> **Yasmin Kaya:** Dead air. The worst sound there is. Try again.  

## Act 2: The Cartographers

### Total Loss

Datum's survey car films every street that later disappears. Kessler wants it burned.

From Otto Kessler. After: "Return to Sender", "Final Notice", "The Apprentice". Pays $700. Kessler & Daughters +1, The Cartographers -1. Also: molotov.

> **Otto Kessler:** The beige people have a {car} full of cameras. It films a street, and two weeks later the street is gone. It is parked {at}.  
> **Otto Kessler:** Normally I would steal it. This one I want burned. I am surprised too.  

1. **Destroy:** Destroy the survey vehicle (2 guards)
2. **Escape:** Lose the police (heat 2)

   > **Police scanner:** All units, vehicle fire. Suspect leaving the scene. The vehicle belonged to someone important.  


Done:

> **Otto Kessler:** Forty thousand in lenses. I lit a candle. A small one.  
> **Mika Falk:** Where did they get a car like that?  
> **Otto Kessler:** No idea. Drive on.  

Failed:

> **Otto Kessler:** How does one fail to break a car? People do it every day by accident.  

### Ringleader

One of the Ring drives sensors around for Datum. Dex wants the car off the road, with their own rules about fairness suspended.

From Dexter 'Dex' Okoro. After: "Three Lights", "Return to Sender". Standing: The Ring at 1 or more. Pays $800. The Ring +2.

> **Dexter 'Dex' Okoro:** Somebody in my crew drives sensors around for the beige people. Behind my back. In my colours.  
> **Dexter 'Dex' Okoro:** They just set off {at}. Run them down. The car, I mean. Mostly the car.  

1. **Chase:** Stop the traitor's car (the lights turn green ahead)

   > **Mira Aurel:** Green for you. Red for them. I cannot help it, I like tidy traffic.  


Done:

> **Dexter 'Dex' Okoro:** That was the second-best driver in the city. So I moved up to... no, still first.  
> **Dexter 'Dex' Okoro:** The sensors count who is at home. Every night. Why would anybody want to know who is at home?  

Failed:

> **Dexter 'Dex' Okoro:** They got away. In a car I tuned. I am proud and furious.  

### Legend

The voice on the scanner gets a name: Mira Aurel, who wrote the function that deletes streets.

From Mira Aurel. After: "Total Loss". Pays $500. The Couriers +1.

> **Mira Aurel:** You burned the van. Good. It was running my software.  
> **Mira Aurel:** I am {at}, where two cameras do not quite meet. It is one step wide. Come alone.  

1. **Meet:** Meet the voice

   > **Mira Aurel:** Stand closer. Thirty centimetres to the left and we exist.  
   > **Mika Falk:** You did the lights.  
   > **Mira Aurel:** I did more than the lights. Mira Aurel. Viktor is my father. He drew the Atlas, I wrote what makes it obey.  
   > **Mira Aurel:** There is a function called 'tidy'. You give it a street and it asks: are you sure? I wrote that question. I thought that was the ethical part.  
   > **Mika Falk:** Who clicks yes?  
   > **Mira Aurel:** At first people did. Then it was quicker without.  
   > **Mira Aurel:** And now somebody has seen us. I am so sorry.  

2. **Hold out:** Hold out until Mira is away (5 opponents, 45 s)

Done:

> **Mira Aurel:** I am out. I have opened your scanner a little. Cameras and engines. Be polite to them.  

Failed:

> **Mira Aurel:** I got away. You nearly did. Again, when you can stand.  

### Fragile

Bo Sommer takes buildings down for a living and is sorry every time. Kessler sends Mika to fetch his van. One does not bump into things with it.

From Otto Kessler. After: "Total Loss". Pays $700. Kessler & Daughters +1. Also: grenade.

> **Otto Kessler:** I know a man for doors that do not open. He is gentle. He cries at openings.  
> **Otto Kessler:** His name is Bo Sommer. He is {at}. Speak up, he hears with one ear.  

1. **Meet:** Meet Bo Sommer

   > **Bo Sommer:** See that house? 1911. Lovely staircase. I am to blow it up on Thursday.  
   > **Mika Falk:** And will you?  
   > **Bo Sommer:** I looked it up in the Atlas. It does not exist. How do I blow up something that does not exist?  
   > **Bo Sommer:** There is no name on the order. I asked who wrote it. Nobody did. The system did.  
   > **Bo Sommer:** Fetch my van before they do. It is full. Drive like there is a cake in it.  

2. **Steal:** Get Bo's {car} (2 guards)
3. **Deliver:** Bring it to Kessler, gently (against the clock)

   > **Bo Sommer:** To the garage, {at}. Four hundred kilos. It does not like corners. Or music.  


Done:

> **Bo Sommer:** All there. Thank you. I will keep it for something that deserves it.  
> **Otto Kessler:** He has named the sticks, Falk. All of them.  

Failed:

> **Bo Sommer:** That was loud. Even I heard that.  

### On the Air

Yasmin reads the list of deleted streets out loud, live. The Cartographers try to find the plug.

From Yasmin Kaya. After: "Dead Air", "Legend". Pays $800. The Couriers +1, The Cartographers -1.

> **Yasmin Kaya:** Mira gave me the list. Forty streets that have been tidied away. Tonight I read all of it. Live.  
> **Yasmin Kaya:** They will come for the aerial. It is {at}. I need somebody rude at the door.  

1. **Go:** Get to the transmitter
2. **Hold out:** Keep her on the air (7 opponents, 75 s)

   > **Yasmin Kaya:** Good evening, you awake ones. This will take a while. Number one.  

3. **Hack:** Switch off the jamming sets

   > **Yasmin Kaya:** I hear a whistle. That is not me. Somebody is jamming us, {at}.  


Done:

> **Yasmin Kaya:** Number forty. That was all. If you heard your street: it is still yours. Now a song.  
> **Rosa Lindt:** The switchboard is glowing, Falk. Eleven people asked for their own address.  

Failed:

> **Yasmin Kaya:** They pulled the plug at number nine. I start again from the top.  

### Misprint

A break-in without a shot, if one likes: through the cameras. Mika fetches the log of the function that deletes streets.

From Mira Aurel. After: "Legend". Pays $850. The Cartographers -2.

> **Mira Aurel:** You have eyes now. Look at a camera and take it. From there you see the next one. One can walk through a city like that without getting up.  
> **Mira Aurel:** They keep a log of everything that was tidied away. The boxes are {at}. Three guards. They need not notice.  

1. **Hack:** Open the control boxes (3 guards)
2. **Fetch from inside:** Get the log (2 guards)

   > **Mira Aurel:** The door is open. The log is inside, {at}.  


   > **Mika Falk:** Street, date, 'are you sure', yes. Four thousand lines. The last thousand have no name behind the yes.  

3. **Meet:** Show Mira the log

   > **Mira Aurel:** That is my indentation. He never even changed the comments.  
   > **Mika Falk:** You wrote this. Did you never look out of the window?  
   > **Mira Aurel:** He told me it was for potholes. I was twenty. He was my father, and it was such a nice problem.  
   > **Mira Aurel:** Then I walked down a street I had deleted. A child was drawing on the pavement. The child had drawn the street.  


Done:

> **Mira Aurel:** Keep the printout. Somebody in this town should have something true.  

Failed:

> **Mira Aurel:** They changed the password to 'password2'. We can try again.  

### Night Shift

Inspector Brandt sells the police the places where they do not look. Taking her deal or refusing it decides who stands where later.

From Ilse Brandt. After: "Legend", "Misprint". Pays $600. Standing depends on the decision.

> **Ilse Brandt:** Good evening, Mika Falk. Inspector Brandt. Do not hang up, I pay for this line.  
> **Ilse Brandt:** I sell the police places where they do not look. The map has holes anyway. I only charge rent.  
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

Done:



Failed:

> **Ilse Brandt:** Take your time. I have your file and all night.  

### House Call

According to the Atlas Rosa's street has been vacant for fourteen days. Five men with paint want to start. No patrol can find the address.

From Rosa Lindt. After: "Night Shift". Standing: The Couriers at 6 or more. Pays $900. The Couriers +2, The Cartographers -2. Also: shotgun, vest.

> **Rosa Lindt:** Falk. Five gentlemen with paint are standing in my yard, {at}. The Atlas says that nobody lives here.  
> **Rosa Lindt:** I rang the police. They cannot find the street. I am not leaving this chair. So hurry.  

1. **Go:** Get to Rosa's office (against the clock)

   > **Mika Falk:** They sprayed a cross on the door. The house has been marked as done.  

2. **Fight:** Clear Rosa's street (5 opponents)

Done:

> **Rosa Lindt:** They left their paint. I am doing the kitchen.  
> **Rosa Lindt:** Under the counter is my shotgun. I called it Gerhard. You keep it now.  
> **Mira Aurel:** I have opened barriers and street lamps for you. It is surprising how much hangs on one cable.  

Failed:

> **Rosa Lindt:** I am fine. The office is not. Come back with a better plan than theirs.  

### Office Hours

The notary from the first job signs whatever is put on the desk. Mika follows him from the office to his bad conscience.

From Rosa Lindt. After: "House Call". Pays $900. The Couriers +1.

> **Rosa Lindt:** The notary, Falk. Pfeil. Everything ends on that desk and comes back legal.  
> **Rosa Lindt:** He just drove off {at}. See where a man like that goes when he should be working.  

1. **Follow:** Follow the notary (55 s)

   > **Rosa Lindt:** Not too close. You have the kind of face people remember in a mirror.  

2. **Meet:** Talk to the notary

   > **Dr Quirin Pfeil:** I have a permit to stand here. I have a permit for everything.  
   > **Mika Falk:** You signed Rosa's street away. She was sitting in it.  
   > **Dr Quirin Pfeil:** I certify that a record is a record. I never certify that it is true. It says so. At the bottom. In light grey.  
   > **Mika Falk:** Who pays you?  
   > **Dr Quirin Pfeil:** Not Aurel. Aurel gets paid as well. There is somebody above the map. There is always somebody above the map.  

3. **Hold out:** Get the notary out alive (5 opponents, 45 s)

   > **Dr Quirin Pfeil:** Oh dear. Beige. I would like it noted that I said nothing.  


Done:

> **Rosa Lindt:** Above the map. I do not like that sentence, Falk. I have heard it before.  
> **Mika Falk:** When?  
> **Rosa Lindt:** 1998. Drive carefully.  

Failed:

> **Rosa Lindt:** He went home and locked the door. Twice, and had it certified. Again tomorrow. Or now.  

### Heavy Goods

To open houses that are on no map, one needs weight. Kessler wants a lorry, and the police want it back.

From Otto Kessler. After: "House Call", "Office Hours", "Fragile". Standing: Kessler & Daughters at 2 or more. Pays $1000. Kessler & Daughters +2. Also: rifle.

> **Otto Kessler:** Mira's father keeps his machines in houses that are on no map. Good doors. I know a key. It weighs nine tonnes.  
> **Otto Kessler:** A {car}, {at}. It will be missed at once. Drive accordingly.  

1. **Steal:** Get the {car}
2. **Deliver:** Get it to Kessler (heat 2)

   > **Police scanner:** All units, heavy vehicle stolen. It should not be hard to spot.  
   > **Mira Aurel:** They follow the map, and you have the map. Lights, barriers, lamps. Take everything.  
   > **Otto Kessler:** To me, {at}. With the police behind you or, better, without.  


Done:

> **Otto Kessler:** Beautiful. A brute. I will reinforce the front.  
> **Otto Kessler:** In the cab was a rifle. Kids leave their toys everywhere.  

Failed:

> **Otto Kessler:** Nine tonnes, Falk. You lost nine tonnes.  

### Family Car

Somebody new beats every time on the Ring. Dex wants to know who. Mika knows already.

From Dexter 'Dex' Okoro. After: "Ringleader", "The Apprentice". Pays $850. The Ring +1, Kessler & Daughters +1.

> **Dexter 'Dex' Okoro:** There is a new car on the Ring. Beats my time by a second. MY time. Nobody knows who drives.  
> **Dexter 'Dex' Okoro:** It just went past {at}. Stay on it, find out where it sleeps.  

1. **Follow:** Follow the new car (50 s)
2. **Meet:** See who gets out

   > **Ama Okoro:** You could have just called.  
   > **Mika Falk:** You beat Dex. By a second.  
   > **Ama Okoro:** One point four. He rounds down when it hurts.  
   > **Ama Okoro:** If he hears it from you, he gets angry. If he hears it from me, he gets proud, and then he gets angry.  

3. **Drive:** Drive Ama to Dex

   > **Ama Okoro:** He raised me, you know. He was sixteen. He burned noodles.  
   > **Mika Falk:** How does one burn noodles?  
   > **Ama Okoro:** Full throttle. Like everything.  

4. **Meet:** Face Dex

   > **Dexter 'Dex' Okoro:** No. No. The library has a RACE CAR?  
   > **Ama Okoro:** I can explain. In legal terms.  
   > **Dexter 'Dex' Okoro:** One second. My own sister. In a car I would have painted better.  
   > **Dexter 'Dex' Okoro:** Show me the line through the third bend. And you are grounded.  


Done:

> **Dexter 'Dex' Okoro:** One second. Do not tell anybody. Tell everybody. I do not know yet.  

Failed:

> **Dexter 'Dex' Okoro:** Lost it? In my city? You drive like the library.  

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

The Atlas runs in three places. Two of them stand in houses that Viktor deleted so that nobody comes looking. One finds them by the gaps.

From Mira Aurel. After: "Heavy Goods", "Ringleader", "On the Air", "Family Car". Pays $1200. The Cartographers -2. Also: grenade, medkit.

> **Mira Aurel:** The Atlas runs in three places. My father puts the machines where he has deleted the houses. It is almost funny.  
> **Mira Aurel:** Your scanner will not find them. That is how you find them. Look for the gap. The first one is {at}.  

1. **Fight:** Take the first house (4 opponents)
2. **Hack:** Copy part one of the Atlas

   > **Mika Falk:** Streets, water, power. And Brandt has her own folder. Two, in fact.  

3. **Fight:** Take the second house (5 opponents)

   > **Mira Aurel:** Second gap: {at}. Officially a tram stop.  

4. **Hack:** Copy part two of the Atlas

   > **Mira Aurel:** The third part is with him. It has always been with him.  


Done:

> **Mira Aurel:** Two thirds of the truth. That is more than this city usually gets.  

Failed:

> **Mira Aurel:** They will move it if we wait. Please. Once more.  

### Paid in Full

Only after taking Brandt's deal. She has read what the Atlas knows about her and cancels the friendship.

From Ilse Brandt. After: "Contour Lines", took the deal with Brandt. Pays $1300. The Night Shift -4, The Couriers +2.

> **Ilse Brandt:** You have two parts of a map that knows more about me than my sister. We had an understanding.  
> **Ilse Brandt:** Wait there. My people bring you a receipt.  

1. **Hold out:** Survive Brandt's receipt (6 opponents, 50 s)
2. **Chase:** Stop Brandt's car

   > **Ilse Brandt:** Incompetence. All right. I am leaving, {at}. You will not find me on any map.  
   > **Mika Falk:** I have the map.  


Done:

> **Rosa Lindt:** The Night Shift is under investigation. By the day shift. They look so happy.  

Failed:

> **Ilse Brandt:** Consider the account still open.  

### Internal Affairs

Only after refusing Brandt. Her folder goes to the one honest prosecutor, across a city full of her colleagues.

From Rosa Lindt. After: "Contour Lines", hung up on Brandt. Pays $1300. The Night Shift -4, The Couriers +2.

> **Rosa Lindt:** Brandt's folder. There is one prosecutor who does not take money. I checked. Twice.  
> **Rosa Lindt:** The meeting is {at}. Every patrol on the night roster will try to prevent it.  

1. **Go:** Bring Brandt's folder to the prosecutor (heat 3)

   > **Ilse Brandt:** All units. Orange jacket. I want the bag, the courier is optional.  
   > **Mira Aurel:** Delete the street behind you. They believe the map more than their eyes.  

2. **Escape:** Disappear (heat 2)

   > **Rosa Lindt:** Delivered. Now vanish until someone reads it.  


Done:

> **Ilse Brandt:** They are at my door. Polite people. I trained some of them. Well played, Falk.  

Failed:

> **Rosa Lindt:** I have copies. Of course I have copies. Again.  

### A House That Is Not There

Viktor's people are looking for Mira. The safest place in town is a house Mira has deleted personally.

From Mira Aurel. After: "Contour Lines". Pays $1200. The Couriers +1.

> **Mira Aurel:** They were at my door. They wiped their feet. That is how I knew they were his.  
> **Mira Aurel:** I am {at}, among people. That is the safest. Please bring something with doors.  

1. **Find in the crowd:** Find Mira in the crowd
2. **Meet:** Talk to Mira

   > **Mira Aurel:** You found me among six people. The Atlas needed four days.  
   > **Mika Falk:** Where to?  
   > **Mira Aurel:** To a house that I deleted myself. Nobody has found it since. Not even the post.  

3. **Drive:** Bring Mira to the house (heat 1)

   > **Mira Aurel:** When I was small he measured my height on the door frame. To the tenth of a millimetre.  
   > **Mira Aurel:** He was never cruel. He just preferred the drawing.  
   > **Mika Falk:** My father could not read a map. We were lost all summer. It was fine.  
   > **Mira Aurel:** I think that is the kindest thing anyone has said about being lost.  

4. **Escape:** Lead them away from the house (heat 1)

   > **Mira Aurel:** I am in. Go on, make some noise somewhere else.  


Done:

> **Mira Aurel:** There is a door frame here. Somebody has measured a child on it. I am leaving it as it is.  
> **Mira Aurel:** You have the eraser now. In survey view, the map key: the street is gone from the police map. It will ask whether you are sure. Please think about it. I did not.  

Failed:

> **Mira Aurel:** I am all right. I am back at the stop. We know each other by now, the stop and I.  

### Chain of Evidence

The one honest prosecutor has a name, an office without windows and a case without a witness. Mika knows a notary.

From Nele Harms. After: "Paid in Full" or "Internal Affairs", "Office Hours". Pays $1400. The Couriers +1, The Night Shift -1.

> **Nele Harms:** Falk? Nele Harms, public prosecution. I am the one who does not take money. It is a small club.  
> **Nele Harms:** I have Brandt. For everything above Brandt I need somebody who signed. He is hiding {at}.  

1. **Meet:** Find the notary

   > **Dr Quirin Pfeil:** I have moved. I have notified nobody. How did you find me?  
   > **Mika Falk:** You put your name on the bell.  
   > **Dr Quirin Pfeil:** It is required.  
   > **Mika Falk:** Harms wants your signature. A true one. Get in.  

2. **Drive:** Bring the notary to the prosecutor (heat 2)

   > **Dr Quirin Pfeil:** Is the seat belt voluntary? In this vehicle?  
   > **Dr Quirin Pfeil:** I had a dream once. I certified the sea. It was so calm.  
   > **Dr Quirin Pfeil:** Two hundred and twelve. That is how many I certified as 'no longer resident'. I counted, in the wardrobe.  
   > **Mika Falk:** Two hundred and twelve. That number keeps turning up.  

3. **Meet:** Hand him over

   > **Nele Harms:** Mr. Pfeil. You look like a man who wants to talk.  
   > **Dr Quirin Pfeil:** I look like a man who was driven by Falk.  
   > **Nele Harms:** Eleven years I have been told that there is no case. Now I have a police inspector and a notary. I bought a second folder.  


Done:

> **Nele Harms:** He is talking. He cannot stop. He is certifying every sentence.  

Failed:

> **Nele Harms:** I need him alive, Falk. The dead are very poor witnesses. Precise, but poor.  

### Everybody Owes a Favour

The last part of the Atlas runs in the old archive. Nobody gets in there alone, so Mika collects what is owed.

From Rosa Lindt. After: "Paid in Full" or "Internal Affairs", "A House That Is Not There", "Chain of Evidence". Pays $1300. The Couriers +1. Also: vest, rifle.

> **Rosa Lindt:** The archive, Falk. Thick walls, thin people. You will not do this one alone.  
> **Rosa Lindt:** I made a list of who owes us. It is long. Start with Dex, {at}.  

1. **Meet:** Ask Dex

   > **Dexter 'Dex' Okoro:** Bridges? You want me to block all the BRIDGES?  
   > **Ama Okoro:** He has already drawn it. In felt pen. Since Tuesday.  
   > **Dexter 'Dex' Okoro:** I wanted to be asked.  

2. **Meet:** Ask Bo

   > **Rosa Lindt:** Good. Next: the sad man with the sticks, {at}.  


   > **Bo Sommer:** The archive? 1893. Sandstone. No. I could not.  
   > **Mika Falk:** Only the back door, Bo.  
   > **Bo Sommer:** The back door is from 1974. Aluminium. Oh, I would love to.  

3. **Destroy:** Burn their guard van (3 guards)

   > **Otto Kessler:** My favour is advice. They keep their guns in a {car}, {at}. No van, no guns.  

4. **Escape:** Lose the police (heat 2)

Done:

> **Rosa Lindt:** That is everyone. I have never seen so many people owe one courier.  
> **Rosa Lindt:** Come back alive. I am not going to look for a new one. I would have to get up.  

Failed:

> **Rosa Lindt:** They are patient people, those who owe. We do it again.  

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

Only for someone Rosa trusts without reservation. Three letters, on paper, to people whom the Atlas has deleted.

From Rosa Lindt. After: "House Call". Standing: The Couriers at 6 or more. Pays $1200. The Couriers +1. Also: vest, smg.

> **Rosa Lindt:** This is not on the books, Falk. I would not ask anybody else. I would not even ask you, last month.  
> **Rosa Lindt:** Three letters, on paper. Three people without an address. Their telephones say they are dead. The first is {at}.  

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

> **Otto Kessler:** It has no chip, no aerial, nothing. No map knows where it is. That is why I sleep now.  
> **Otto Kessler:** Take the flamethrower. It was for the roof. The roof is gone.  

Failed:

> **Otto Kessler:** I lost it twice now. Leave me alone for a minute.  

### Correction (optional)

Only once the Cartographers hate Mika enough. Viktor calls in person: the map has an error, and it is standing in a phone booth.

From Viktor Aurel. After: "House Call". Standing: The Cartographers at -5 or less. Pays $1100. The Cartographers -1, The Couriers +1. Also: grenade.

> **Viktor Aurel:** Good day. I am looking at the city. There is a mistake on it. It is wearing orange.  
> **Viktor Aurel:** Please remain where you are. My colleagues will correct it.  

1. **Hold out:** Refuse to be corrected (7 opponents, 60 s)

Done:

> **Viktor Aurel:** I see. The error persists.  
> **Mika Falk:** The error would like its coins back.  

Failed:

> **Viktor Aurel:** A small smudge remains. We will try again with a better eraser.  

### True North

The archive, the last part, the last layer. Everybody in the city has a number for what they will probably do wrong. Mika's is zero.

From Mira Aurel. After: "Everybody Owes a Favour". Pays $3000. The Cartographers -5.

> **Mira Aurel:** He is packing. He is in the archive, {at}. With everyone he has left.  
> **Rosa Lindt:** Whatever you take from there, Falk, bring yourself.  

1. **Fight:** Storm the archive (7 opponents)

   > **Viktor Aurel:** Mika Falk. You are not on my list. How untidy.  

2. **Chase:** Stop Viktor's car

   > **Viktor Aurel:** I only corrected errors. The city was full of them. People, mostly.  
   > **Dexter 'Dex' Okoro:** He passed me {at}. Beige car. The Ring blocks the bridges. He is yours.  

3. **Meet:** Open the last layer

   > **Viktor Aurel:** I only drew it. It was meant for potholes.  
   > **Mika Falk:** Every person has a number. What is that?  
   > **Mira Aurel:** What you will probably do wrong. They call it the felony layer. Whoever is over eighty gets no loan, no flat and no ambulance under twenty minutes.  
   > **Mira Aurel:** And then they do it. And the Atlas was right.  
   > **Mika Falk:** Who decides the number?  
   > **Mira Aurel:** Nobody. It learns. Somebody complains, bad mark. Nobody complains, full marks. It was never told what a person is. Only what a quiet one looks like.  
   > **Mika Falk:** Rosa: 61. Kessler: 88. Dex: 79, he will be insulted. Mika Falk ... zero.  
   > **Mira Aurel:** Yes. I wanted to ask you about that.  

4. **Decide:** The Atlas is complete

   **"Publish it"** (The Couriers +3, Kessler & Daughters -1)

   > **Mira Aurel:** Then at six in the morning every telephone shows its owner their own number. And who wrote the program. Good.  

   1. **Go:** Bring the Atlas to Yasmin's transmitter (heat 2)

   > **Rosa Lindt:** The whole street is standing outside in pyjamas, comparing numbers. Mine is higher than the priest's.  
   > **Rosa Lindt:** My street is back. They spelled it wrong. I am leaving it.  

   **"Keep it"** (The Couriers -3, Kessler & Daughters +2, The Ring +1)

   > **Mira Aurel:** I see. Then there is a new Surveyor.  

   1. **Go:** Hide the Atlas (heat 2)

   > **Otto Kessler:** Whoever owns the map owns the city. I say 'you' to you from now on. Formally.  
   > **Mika Falk:** A whole city in one jacket pocket. It is warm.  

Done:



Failed:

> **Mira Aurel:** He has not left yet. He is still correcting the inventory. There is time.  

## Act 4: Datum

### Two Hundred and Twelve

Why is Mika's number zero? Because every other number was calibrated against it. Eleven years of deliveries taught the system who opens the door, who lives alone and who will not complain.

From Edda Novak. After: "True North". Pays $0. The Couriers -2.

> **Edda Novak:** Is that Mika Falk? The one from the parcels? Edda Novak. You were at my door every Thursday. You were very polite.  
> **Edda Novak:** I have a question about your little machine. I am {at}. It is not far. It used to be.  

1. **Meet:** Visit Edda Novak

   > **Edda Novak:** There you are. You have not changed. You always asked: 'Are you in tomorrow as well?'  
   > **Mika Falk:** So that I do not ring for nothing.  
   > **Edda Novak:** That is nice. And then you beeped.  
   > **Edda Novak:** They told me at the office. The machine knows who is in when, who lives alone and who will not complain. I asked how a machine knows that. From deliveries, they said.  
   > **Mika Falk:** I only scanned parcels.  
   > **Edda Novak:** I never complained, you know. I was brought up like that. They told me that was the reason.  
   > **Edda Novak:** Eleven years. They need somebody whom people open the door to, you know. Nobody opens to a machine.  
   > **Edda Novak:** I died in March, by the way. My pension stopped. Do I look all right?  
   > **Mika Falk:** How many are there? People I beeped at, and who are gone.  
   > **Mika Falk:** The scanner knows. It has always known. Two hundred and twelve.  

2. **Go:** Go to a telephone. Not the booth.

   > **Mika Falk:** Rosa handed out the scanners. One for everybody. For free.  


   > **Mika Falk:** Who paid for the scanners, Rosa?  
   > **Rosa Lindt:** ...  
   > **Rosa Lindt:** Datum. They also paid the rent. On time. And I stopped asking. In that order.  
   > **Mika Falk:** You knew.  
   > **Rosa Lindt:** I knew that I did not want to know. At my age that is the same thing.  


Done:

> **Mika Falk:** I quit.  
> **Rosa Lindt:** I will leave the line open. I always do.  

Failed:

> **Edda Novak:** You were in a hurry last time as well. I will be here.  

### The Sponsor

Mika needs work, and Dex has a sponsor: a real team, a real contract and a very friendly lady named Helene Thal.

From Dexter 'Dex' Okoro. After: "Two Hundred and Twelve". Pays $1500. The Ring +1.

> **Dexter 'Dex' Okoro:** Heard you quit. Good timing. I have a SPONSOR. White car. Contract. Fruit in the lounge.  
> **Dexter 'Dex' Okoro:** She wants to see two people drive. One is me. Three lights, first one {at}.  

1. **Go:** Light 1 of 3 (against the clock)
2. **Go:** Light 2 of 3 (against the clock)
3. **Go:** Light 3 of 3 (against the clock)
4. **Meet:** Meet the sponsor

   > **Helene Thal:** Mika Falk. I am a great admirer. Your number is zero. No complaint, no question, not one wrong address. We calibrated everybody else against you.  
   > **Helene Thal:** Eleven years, and you never once asked. Do you know what a system learns from that? That there was no question.  
   > **Mika Falk:** That was not in the newspaper.  
   > **Helene Thal:** Helene Thal. Datum. We make the map. I am running for mayor. 'A city without mistakes.'  
   > **Dexter 'Dex' Okoro:** She has FRUIT, Falk.  
   > **Helene Thal:** People who cause mistakes are rarely bad. They are only in the wrong place. I move them.  


Done:

> **Mika Falk:** That white car has more sensors than my scanner. It is not a race car. It is a pupil.  
> **Mika Falk:** And for the record, Mrs. Thal: no.  
> **Helene Thal:** Noted.  
> **Dexter 'Dex' Okoro:** You see ghosts. I see a white car.  

Failed:

> **Dexter 'Dex' Okoro:** In front of the sponsor. In front of the FRUIT.  

### Deleted

Mika said no in public and is tidied away. Doors do not open, the scanner goes dark. For the rest of the act there are only street signs and people.

From Anton Krall. After: "The Sponsor". Pays $1400. The Cartographers -1. Also: smg.

> **Anton Krall:** Good day. Krall, on a public telephone. I have to inform you that you do not exist.  
> **Anton Krall:** You have the right to object within fourteen minutes. The form requires an account. You have none. There is a paper copy {at}.  

1. **Go:** Get the form

   > **Mika Falk:** The scanner is dark. A cash register just said: 'Customer not found.'  


   > **Mika Falk:** It really exists. In triplicate. Field nine: 'Reason for continued existence.'  

2. **Hold out:** Object (8 opponents, 70 s)

   > **Anton Krall:** Your objection has been received. It is being processed.  

3. **Destroy:** Destroy Krall's file car (2 guards)

   > **Mika Falk:** Their files are in the {car} {at}. Mine too, I suppose.  


Done:

> **Anton Krall:** Your file is damaged by fire. This delays the procedure. You will hear from me.  
> **Mika Falk:** The big screen greets everybody by name. When I walk past, it shows the weather.  
> **Mika Falk:** But the cameras look straight through me. That may be worth something.  

Failed:

> **Anton Krall:** Objection dismissed. You may appeal.  

### Visiting Hours

Viktor Aurel calls from the prison hospital. The Atlas has a layer zero: who ordered it. He is bored enough to say where.

From Viktor Aurel. After: "Deleted". Pays $1600. The Cartographers -1.

> **Viktor Aurel:** Mika Falk. I have eight minutes and a nurse. You will have noticed that the Atlas begins with layer one.  
> **Viktor Aurel:** Nothing begins at one. Layer zero says who ordered it. I printed it once, for my own safety. It is {at}.  

1. **Fetch from inside:** Get layer zero (4 guards)

   > **Mika Falk:** One line. 'By order of: Datum Holding. H. T.' H. T. has fruit in the lounge.  

2. **Hand in:** Visit Viktor in the hospital

   > **Viktor Aurel:** Visiting hours end shortly. Bring nothing. They would only measure it.  


   > **Viktor Aurel:** I drew what was ordered. You scanned what was drawn. We were both very good at our work.  
   > **Mika Falk:** I am nothing like you.  
   > **Viktor Aurel:** No. You were on time.  


Done:

> **Viktor Aurel:** You think zero means nothing. A zero is a place where things go.  
> **Viktor Aurel:** Every time a street was gone and you drove round it and said nothing, the map wrote: no error here. The error was still there. It only needed another address.  
> **Mika Falk:** Whose?  
> **Viktor Aurel:** You have the list. I believe it has two hundred and twelve entries.  
> **Viktor Aurel:** One more thing. Every map has a point from which it is measured. The zero point. Somebody moved ours. Forty centimetres, in 1998.  
> **Viktor Aurel:** Ask the man who found out. He lives below. Tell him that I was sorry for a while.  

Failed:

> **Viktor Aurel:** The nurse says my time is up. Mine, not yours. Call again.  

### Below Zero

Mira has found the man who lives below. His name is Emil Lindt. His widow has been sitting at a telephone since 1998.

From Mira Aurel. After: "Visiting Hours". Pays $1700. The Couriers +1.

> **Mira Aurel:** There is an entry for a man who does not exist. No birth, no death. Somebody deleted him very lovingly.  
> **Mira Aurel:** The scanner will not tell you that it does not know. I hid the plus-minus. In the first version. Marketing found that it unsettled people. I am putting it back.  
> **Mira Aurel:** He comes up at night to check the church clock. {at}. No scanner will show him. He has a hammer and no reason to trust us.  

1. **Meet:** Find the man from below (no arrow)

   > **Emil Lindt:** Eleven seconds slow. That clock. I have been telling it since 1998.  
   > **Mika Falk:** Viktor Aurel says he was sorry for a while.  
   > **Emil Lindt:** Viktor. We carried the same tripod for nine years. Then I found the bolt. The zero bolt. Forty centimetres from where it should be.  
   > **Mika Falk:** Forty centimetres. For that they killed you?  
   > **Emil Lindt:** Move the zero, and every fence in this city stands on somebody else's land. Then the machine can prove anybody wrong. It only has to choose.  
   > **Emil Lindt:** Viktor crossed me off, so that nobody would come looking. It was the last honest line he drew.  
   > **Mika Falk:** What is your name?  
   > **Emil Lindt:** Lindt. Emil Lindt. I had a wife. She will have remarried.  
   > **Emil Lindt:** I rang once. At six, as agreed. Somebody picked up and said nothing. That is also an answer.  

2. **Hold out:** Cover Emil's retreat (6 opponents, 50 s)

   > **Emil Lindt:** You were followed. Everybody is always followed. That is why I live downstairs.  


Done:

> **Mika Falk:** She did not remarry. She has not even got up.  
> **Emil Lindt:** Do not tell her. Not yet. If they know that I live, they know where to press. Promise.  

Failed:

> **Emil Lindt:** Too many boots up here. I will come up again. The clock will still be slow.  

### Fixed Points

To prove that the zero was moved one needs three points that never moved. Emil wrote them down. The book is with people who do not read.

From Emil Lindt. After: "Below Zero". Pays $1600. The Cartographers -1.

> **Emil Lindt:** Three points make a truth. Two make a line, one makes an opinion. No arrows, no little machine. The first is {at}. Read the street signs.  

1. **Go:** First fixed point (no arrow)

   > **Mika Falk:** A brass pin in the kerb. I must have stepped on it a thousand times.  

2. **Go:** Second fixed point (no arrow)

   > **Emil Lindt:** Good. The second, {at}. Mind the beige gentleman. He has been counting dogs there since Monday.  

3. **Hit:** Get rid of {who}
4. **Go:** Third fixed point (no arrow)

   > **Emil Lindt:** And the third, {at}. That one I set myself. The mortar has my thumb in it.  


   > **Mika Falk:** Found it. It is a small thumb.  

5. **Fetch from inside:** Get Emil's field book (3 guards)

   > **Emil Lindt:** Now the field book. They keep it {at}, under a coffee machine. It is the right height.  


Done:

> **Emil Lindt:** Forty centimetres and two millimetres. The two were my mistake. I have thought about them for a long time.  

Failed:

> **Emil Lindt:** You wobbled. We measure again.  

### Letters to the Editor

Only if the Atlas was published. Everybody has read their own number, and who the zero is. Yasmin offers Mika a microphone.

From Yasmin Kaya. After: "Two Hundred and Twelve", published the Atlas. Pays $1500. The Couriers +1.

> **Yasmin Kaya:** Everybody in this city has a number, and everybody knows who is the zero. You are famous. It is not the good kind.  
> **Yasmin Kaya:** Some of them are {at} and have your address. Take the bat. Leave the gun, they are only angry.  

1. **Go:** Face the readers

   > **Mika Falk:** 'Are you in tomorrow as well?' They want to know whether I slept well. Fair question.  

2. **Meet:** Meet Yasmin at the microphone

   > **Yasmin Kaya:** Thal was on the big station this morning. She says the Atlas proves that the city needs a firm hand. Hers.  
   > **Mika Falk:** The Atlas was ordered by her.  
   > **Yasmin Kaya:** Then say so. Into this. With your name.  
   > **Mika Falk:** My name is Mika Falk. I rang two hundred and twelve doors. I never asked. I am asking now.  

3. **Hold out:** Hold out until the end of the song (6 opponents, 50 s)

   > **Yasmin Kaya:** That was live. And somebody was listening. Two vans' worth of somebody.  


Done:

> **Yasmin Kaya:** Three hundred calls. Most of them rude. Nineteen offered a sofa.  

Failed:

> **Yasmin Kaya:** The microphone is patient. The neighbours are less so.  

### The Highest Bidder

Only if Mika kept the Atlas. Helene Thal would like to have it and has a figure in mind. It is a kind figure.

From Helene Thal. After: "Two Hundred and Twelve", kept the Atlas. Pays $1500. The Couriers +1.

> **Helene Thal:** Mika. May I say Mika? I hear you have a copy of my map. I am attached to it.  
> **Helene Thal:** Let us meet {at}. No lawyers. They only write things down.  

1. **Meet:** Meet Helene Thal

   > **Helene Thal:** You could have published it. You kept it. So we understand each other.  
   > **Mika Falk:** You ordered it. Your initials are on layer zero.  
   > **Helene Thal:** Somebody had to. A city that nobody corrects simply grows. Like mould.  
   > **Anton Krall:** The offer is valid for sixty seconds. I have it here in writing.  
   > **Mika Falk:** And after sixty seconds?  
   > **Anton Krall:** That is on the back.  

2. **Hold out:** Decline the offer (7 opponents, 60 s)

Done:

> **Helene Thal:** A pity. I liked the way you never asked anything.  
> **Mika Falk:** It has been pointed out to me.  

Failed:

> **Helene Thal:** The offer stands. I am a patient woman with impatient staff.  

### Ground Truth

Datum has started to drill. Bo has read the plans for the new quarter and for the first time in his life wants to blow something up out of anger.

From Bo Sommer. After: "Visiting Hours", "Fragile". Pays $1700. Kessler & Daughters +1, The Cartographers -1. Also: grenade.

> **Bo Sommer:** I have seen what the Atlas wants next. Sixteen houses. It calls them a 'gap'. There are people in the gap, Falk.  
> **Bo Sommer:** I am shaking. I think this is what being angry is. Come {at}.  

1. **Meet:** Calm Bo down

   > **Bo Sommer:** I have never hated a machine. They have a drill that is called 'Progress'. It is written on it.  
   > **Mika Falk:** What do you need?  
   > **Bo Sommer:** You are to break the machines. I do the fuel. And somebody has to hold my good ear shut.  

2. **Smash:** Wreck the drilling site (4 guards)
3. **Smash:** Blow up the fuel (3 guards)

   > **Bo Sommer:** The barrels are {at}. Shoot from far away. Further. Even further.  

4. **Escape:** Disappear (heat 2)

   > **Mira Aurel:** It is searching for you. Not you, your zero. It has nothing to lean on, so it leans on everybody.  


Done:

> **Bo Sommer:** I did not cry. I do not know what that means. Is that bad?  
> **Otto Kessler:** He asked me for a beer. Bo. A beer. What did you do to him?  

Failed:

> **Bo Sommer:** 'Progress' is still drilling. I can hear it. On the deaf side.  

### Campaign Trail

Helene Thal has no appointments after eleven, and yet her car leaves. Yasmin needs a picture of whom she meets.

From Yasmin Kaya. After: thal_known, "Visiting Hours". Pays $1700. The Couriers +1.

> **Yasmin Kaya:** Thal kisses babies until ten and is in bed by eleven. Says her diary. Her car says something else.  
> **Yasmin Kaya:** It has just left {at}. Follow it. I want a picture. On film. Digital ones of her always come out empty.  

1. **Follow:** Follow Thal's car (70 s)
2. **Do:** Take a picture

   > **Mika Falk:** Thal. Krall. And a man from the election office with an open briefcase. Hold still, please.  

3. **Fight:** Keep the camera (4 opponents)

   > **Anton Krall:** Photography is subject to approval on this site.  

4. **Meet:** Bring Yasmin the picture

   > **Yasmin Kaya:** Oh, that is good. The briefcase even has a label on it. Who labels a bribe?  
   > **Mika Falk:** Krall does.  
   > **Yasmin Kaya:** I print it on Sunday. She wins on Sunday, according to the polls. Let us see who is faster.  


Done:

> **Mira Aurel:** I have built you a new scanner. It is not on the Atlas. Neither are you. Everything works again, and nobody sees who it is.  
> **Yasmin Kaya:** Go home, Falk. Do you have one? I forgot to ask.  

Failed:

> **Yasmin Kaya:** Blurred. All of it. Including you.  

### Forty-One Years (optional)

Optional. Edda Novak would like to have her wardrobe back. It pays badly. It is the most important delivery in eleven years.

From Edda Novak. After: "Two Hundred and Twelve". Pays $200. The Couriers +2.

> **Edda Novak:** I do not want to be a bother. I am dead, so they have collected my wardrobe. My husband built it. It is not even a good wardrobe.  
> **Edda Novak:** It is in a {car}, {at}. I saw it from the bus.  

1. **Steal:** Get the van with the wardrobe (2 guards)
2. **Deliver:** Bring it to Edda

   > **Edda Novak:** Slowly round the corners, please. The left door has never closed.  

3. **Meet:** Deliver in person

   > **Mika Falk:** Sign here, please.  
   > **Edda Novak:** What does it say?  
   > **Mika Falk:** 'One wardrobe. Returned.' I read it this time.  
   > **Edda Novak:** Then have a nice day, Mika Falk.  


Done:

> **Mika Falk:** Two hundred and eleven to go.  

Failed:

> **Edda Novak:** It does not matter. It has waited this long. It is a patient wardrobe.  

## Act 5: Dead Reckoning

### One Phone Call

Ilse Brandt has one call from custody and uses it on Mika. She will testify against Thal if somebody gets her out before Krall gets in.

From Ilse Brandt. After: "Campaign Trail". Pays $1500. Standing depends on the decision.

> **Ilse Brandt:** Falk. I have one telephone call. I could have rung a lawyer. My sister. The florist.  
> **Ilse Brandt:** Krall has my cell number. The wrong kind. I know what Thal paid, on which day, in which envelope. Get me out, and I say it aloud.  

1. **Decide:** Brandt wants to testify

   **"Get her out"** (The Night Shift +2, The Couriers -1)

   > **Ilse Brandt:** I did not expect that. I had already written something bitter. The transport leaves {at}.  

   1. **Chase:** Stop the prison transport
   2. **Meet:** Get Brandt

      > **Ilse Brandt:** You drive exactly as it says in your file.  
      > **Mika Falk:** Why me?  
      > **Ilse Brandt:** You are the only person in this city who could have shot me and wrote down my number plate instead.  

   3. **Drive:** Bring Brandt to safety (heat 3)

      > **Ilse Brandt:** I was good once. Three weeks, in 1996. I found a stolen pram.  
      > **Ilse Brandt:** Then somebody put an envelope into my desk, and nothing happened. That is the frightening part, Falk. Nothing happened.  


   > **Ilse Brandt:** I owe you. That is new for me. Usually I know the amount.  

   **"Leave her there"** (The Night Shift -2, The Couriers +1)

   > **Ilse Brandt:** I see. Then write it down at least. The envelopes are {at}, behind the second panel. I had hoped to fetch them myself.  

   1. **Fetch from inside:** Get Brandt's envelopes (4 guards)
   2. **Escape:** Disappear (heat 2)

   > **Mika Falk:** Two days later the paper said that Inspector Brandt had fallen down the stairs. The cells are on the ground floor.  

Done:



Failed:

> **Ilse Brandt:** The officer lets me dial again. She is new. She still feels sorry for people.  

### The Audit

Harms has been taken off her own case. Her files go to the shredder at six. It is five.

From Nele Harms. After: "Chain of Evidence", "Campaign Trail". Pays $1500. The Couriers +1.

> **Nele Harms:** I have been promoted, Falk. To the archive for lost bicycles. From today.  
> **Nele Harms:** The Atlas has reclassified my files as 'waste, urgent'. They are {at} and will be shredded at six. I may not touch them. You are nobody.  

1. **Fetch from inside:** Save the files (against the clock, 3 guards)

   > **Mika Falk:** Two folders. On the second one she wrote 'At last'.  

2. **Go:** Copy shop (heat 2)

   > **Nele Harms:** Make copies, {at}. Three. No, five. Do not use the lid, it squeaks.  

3. **Meet:** Give Harms the files

   > **Nele Harms:** Nobody saw this. I am looking at bicycles.  
   > **Mika Falk:** What is still missing?  
   > **Nele Harms:** A thing. Judges like things. Everything I have is paper, and paper is what they are good at.  
   > **Mika Falk:** How about a bolt?  


Done:

> **Nele Harms:** By the way: I found your bicycle. 2016. It was never stolen, Mr. Pohl had only parked it badly.  

Failed:

> **Nele Harms:** It is six o'clock, and I hear a very hungry machine. But they are slow. Hurry.  

### Red Line

The sponsor's car taught the patrol cars to drive like Dex. Now they do. No ambulance finds the street, so Mika drives to the hospital.

From Dexter 'Dex' Okoro. After: "The Sponsor", "Ground Truth", "Campaign Trail". Pays $1500. The Ring +2.

> **Dexter 'Dex' Okoro:** I looked into the boot. Of the white car. There is a computer in it, Falk. It learns how I drive. For the patrol cars.  
> **Dexter 'Dex' Okoro:** They drive like me now. All of them. I am getting away from ME, {at}. Come.  

1. **Fight:** Get Dex out (5 opponents)
2. **Meet:** Get to Dex

   > **Dexter 'Dex' Okoro:** Hey. The library. I hit a wall. It was a good wall.  
   > **Mika Falk:** You are bleeding on the contract.  
   > **Dexter 'Dex' Okoro:** Good. Then it is not valid. Is that legal? Ask Ama.  

3. **Drive:** Get Dex to the hospital (against the clock)

   > **Ama Okoro:** The ambulance says that the street does not exist. Drive, Falk. DRIVE.  


   > **Dexter 'Dex' Okoro:** You are driving slowly.  
   > **Mika Falk:** I am doing a hundred.  
   > **Dexter 'Dex' Okoro:** That is what I am saying.  
   > **Dexter 'Dex' Okoro:** Falk. If I fall asleep, tell her it was one point four. I knew it all along.  


Done:

> **Ama Okoro:** He is breathing. He asked the doctor how fast the ambulance goes.  
> **Ama Okoro:** Both legs, Falk. BOTH.  

Failed:

> **Dexter 'Dex' Okoro:** Not in a hospital car park, Falk. That is no place for me. Faster.  

### Eviction

Krall comes to the garage with a paper and twelve people. Kessler reads the paper. Then he locks the door from the inside.

From Otto Kessler. After: "Red Line". Pays $1700. Kessler & Daughters +2. Also: shotgun, vest.

> **Otto Kessler:** Falk. A man is standing in my yard and reads something out to me. He has a nice voice.  
> **Otto Kessler:** I sold them the beige cars, you know. All of them. It was good money. Come {at}. Bring the girl nowhere near.  

1. **Go:** Get to the garage (against the clock)

   > **Anton Krall:** Mr. Kessler, you have fourteen seconds to object.  

2. **Hold out:** Hold the garage (10 opponents, 90 s)

   > **Otto Kessler:** Not the green one! They may shoot at anything, but not at the green one!  

3. **Meet:** Find Kessler

   > **Otto Kessler:** Is she here?  
   > **Mika Falk:** On her way. You are hit.  
   > **Otto Kessler:** It is only the bodywork. Listen. Under the bench is a box. The sign is in it. Painted it in 1989.  
   > **Otto Kessler:** 'Kessler and Daughters.' My wife and I thought: it will be two at least. Then it was none, and I hung it up all the same.  
   > **Otto Kessler:** Now it is right. Took thirty-five years. Tell her she is slow.  


Done:

> **Ama Okoro:** He is in the bed next to Dex. They are arguing about gearboxes. The doctor says that is good.  
> **Ama Okoro:** I am opening tomorrow at seven. Same as always. And tonight you and I go looking for somebody.  

Failed:

> **Otto Kessler:** Still standing. I am, the gate is not. Come round the back.  

### And Daughters

Ama wants to burn every car with Krall's stamp on it. Mika drives along, first to help and then to stop her.

From Ama Okoro. After: "Eviction". Pays $1700. Kessler & Daughters +2. Also: molotov.

> **Ama Okoro:** Garage Kessler and Daughters. Ama speaking. We have a special offer today on burning.  
> **Ama Okoro:** I am {at}. Bring nothing you want to keep.  

1. **Meet:** Pick up Ama

   > **Ama Okoro:** He sold them those cars. I found the invoices. I maintained them, Falk. I changed the OIL.  
   > **Mika Falk:** Welcome to the club. We meet on page 212.  
   > **Ama Okoro:** Two are parked tonight. After that there is Krall.  

2. **Destroy:** Burn the first one (2 guards)
3. **Destroy:** Burn the second one (3 guards)

   > **Ama Okoro:** Next. The {car}, {at}. I put new brakes on it in May. They were really good brakes.  

4. **Meet:** Find Ama before she finds Krall

   > **Mika Falk:** She is not answering. Her phone rings {at}.  


   > **Ama Okoro:** He is up there. Third floor. I can see his lamp. He is stamping something.  
   > **Mika Falk:** If you go up there you will be on time for the rest of your life. Like him.  
   > **Ama Okoro:** That is a stupid sentence.  
   > **Mika Falk:** I had no time to prepare one.  
   > **Ama Okoro:** ... Drive me to the garage. We open at seven.  

5. **Drive:** Bring Ama home

   > **Ama Okoro:** Rosa rang. She asked whether you have eaten.  
   > **Ama Okoro:** I said I do not know. She was quiet for a while and then she said: 'Falk never eats.'  


Done:

> **Ama Okoro:** I am hanging the sign up. It is crooked. It stays crooked.  

Failed:

> **Ama Okoro:** I have more molotovs. And no classes tomorrow.  

### The Open Line

Rosa asks Mika to come back, in her way. She says why she never leaves the chair. Mika knows something she does not.

From Rosa Lindt. After: "And Daughters", "Fixed Points". Pays $1000. The Couriers +3.

> **Rosa Lindt:** Falk. I am not calling to apologise. I am calling because there is work, and it is an apology.  
> **Rosa Lindt:** I found the slips. Two hundred and twelve names, and where they really live now. The first envelope is {at}. This time I know what is in it.  

1. **Go:** Fetch the envelope

   > **Mika Falk:** Money. Eleven years of Datum's rent, in small notes. She never spent it.  

2. **Go:** First address

   > **Rosa Lindt:** Give them that, {at}. And say it is from me. No. Say it is theirs.  


   > **Mika Falk:** Why do you never get up from that chair, Rosa?  
   > **Rosa Lindt:** In 1998 my husband went to work with a tripod. He said: I will ring at six.  
   > **Rosa Lindt:** It is a silly thing. But if I get up and it rings, then I was not there.  

3. **Decide:** Emil asked Mika to keep quiet

   **"Tell her that Emil is alive"** (The Couriers +2)

   > **Rosa Lindt:** ...  
   > **Rosa Lindt:** What time is it?  
   > **Mika Falk:** Ten to six.  
   > **Rosa Lindt:** Then hang up, Falk. The line has to be free.  

   1. **Go:** Second address

   > **Rosa Lindt:** It rang at six. He said the clock was slow. I said some things. I will not repeat them, this is a business line.  

   **"Keep the promise"** (The Couriers +1)

   > **Mika Falk:** He would ring if he could, Rosa.  
   > **Rosa Lindt:** That is a kind sentence. You say that as if you had it on a delivery slip.  

   1. **Go:** Second address

   > **Rosa Lindt:** You are hiding something, Falk. You hide things the way you park. I am waiting. I have practice.  

Done:



Failed:

> **Rosa Lindt:** Two hundred and twelve, Falk. Nobody said it would go quickly.  

### A Cake for the Minister

The zero bolt is in the cellar of the Datum tower. Bo has a plan, a borrowed uniform and four hundred kilos with names.

From Bo Sommer. After: "The Open Line", "The Audit". Pays $2000. Kessler & Daughters +1. Also: rocket.

> **Bo Sommer:** I have looked at the tower. It is ugly. I am so happy.  
> **Bo Sommer:** Three things. A heavy lorry, their radio, and their lights out. The lorry first: a {car}, {at}.  

1. **Steal:** Get the {car} (2 guards)
2. **Deliver:** Bring it to Ama (heat 1)

   > **Ama Okoro:** Kessler and Daughters, {at}. I weld the front. I have watched him do it. He was slow.  

3. **Fetch from inside:** Get one of their radios (3 guards)
4. **Hack:** Put the lights out (3 guards)

   > **Bo Sommer:** The switch boxes are {at}. Mira says: do not blow them up, ask them. I find that strange, but fair.  


Done:

> **Bo Sommer:** Everything is ready. Tonight they all go in: Heinrich, Gisela, the twins.  

Failed:

> **Bo Sommer:** No cake yet. We bake again.  

### The Zero Bolt

The cellar of the Datum tower. In a glass case lies a brass bolt the size of a fist. It is the one point of the Atlas that nobody can edit remotely.

From Emil Lindt. After: "A Cake for the Minister". Pays $4000. The Cartographers -3, The Couriers +1. Also: rifle.

> **Emil Lindt:** It is in the cellar. She has put it in a glass case. With a lamp. Like a saint.  
> **Emil Lindt:** I come along. I put it into the ground, I will take it out as well. {at}.  

1. **Meet:** Meet Emil and Bo

   > **Bo Sommer:** I have put Heinrich on the left and Gisela on the right. They never got on.  
   > **Emil Lindt:** You have twenty seconds after the bang. Then everyone will be awake.  
   > **Mika Falk:** And if it is not down there?  
   > **Emil Lindt:** Then we were wrong by more than forty centimetres.  

2. **Hack:** Open the entrance (3 guards)

   > **Mira Aurel:** You do not exist, so the building does not mind you. The three men in front of it do.  

3. **Fight:** Clear the entrance (4 opponents)

   > **Bo Sommer:** Good night, Heinrich.  

4. **Break in:** Open the glass case (40 s)

   > **Emil Lindt:** Down here. The lock is Swiss. Give me a moment, I am only angry, not stupid.  


   > **Mika Falk:** It is warm. A whole city hangs on it, and it fits into a jacket pocket.  

5. **Escape:** Get away with the bolt (heat 3)

Done:

> **Emil Lindt:** I have missed it. That is ridiculous. It is a bolt.  
> **Mika Falk:** There is a small tape in the glass case. It has a label: 'Private call. 18:00. Forty seconds. Not delivered.'  
> **Emil Lindt:** What have you got there?  
> **Mika Falk:** A late parcel.  
> **Anton Krall:** This is Krall. You are in possession of an item. I shall collect it in person.  

Failed:

> **Emil Lindt:** Too early or too late. We measure again and then we go in again.  

### Served in Person

Krall comes for the bolt himself. In the end he receives a letter, by hand, and it is valid.

From Anton Krall. After: "The Zero Bolt". Pays $2500. The Cartographers -3. Also: vest.

> **Anton Krall:** Good evening. This is my last letter to you. I have become fond of our correspondence.  
> **Anton Krall:** I am {at}. Come alone. I have not come alone.  

1. **Fight:** Get past Krall's people (8 opponents)
2. **Chase:** Stop Krall's car

   > **Anton Krall:** This was not agreed. I am leaving in an orderly manner.  

3. **Meet:** Deliver something to Mr. Krall

   > **Anton Krall:** I appear to be bleeding on form nine.  
   > **Mika Falk:** I have a letter for you. From Edda Novak. In person, by hand. Otherwise it does not count.  
   > **Anton Krall:** ... 'I object.' That is all. Two words.  
   > **Mika Falk:** She had fourteen days. She needed a little longer.  
   > **Anton Krall:** It is in the proper form. I have never had one that was in the proper form.  
   > **Mika Falk:** Sign here, please.  


Done:

> **Mika Falk:** He signed. Then he sat down next to his briefcase and waited for the police. He was very early.  

Failed:

> **Anton Krall:** Unable to deliver. A second attempt will be made.  

### Rubber Stamp (optional)

Optional. Notary Pfeil is under witness protection and cannot sleep, because somebody else is using his stamp.

From Dr Quirin Pfeil. After: "Chain of Evidence", "Deleted". Pays $1200. The Couriers +1. Also: medkit.

> **Dr Quirin Pfeil:** Falk? I am not here. I am a gardener called Klaus. Somebody is using my stamp. I can feel it.  
> **Dr Quirin Pfeil:** It is {at}. It is round. Please, before somebody gets married with it.  

1. **Fetch from inside:** Get the stamp (3 guards)
2. **Smash:** Destroy the copies

   > **Dr Quirin Pfeil:** They have made copies, {at}. COPIES. Of a stamp. That is like copying a mother.  

3. **Meet:** Give the gardener his stamp

   > **Dr Quirin Pfeil:** You may stamp once. As a thank-you. Nobody has ever been allowed to.  
   > **Mika Falk:** On what?  
   > **Dr Quirin Pfeil:** Anything. It will then be true. That is the beauty of it.  


Done:

> **Mika Falk:** I stamped the bat. It is now a certified copy of a bat.  

Failed:

> **Dr Quirin Pfeil:** Another marriage. In MY name. Please hurry.  

## Act 6: Zero Point

### A City Without Mistakes

Three days to the election. Every telephone shows Thal's version. So the photograph goes out on paper, and somebody has to deliver it. Mika can do that.

From Yasmin Kaya. After: "Served in Person", "One Phone Call". Pays $2000. The Couriers +1.

> **Yasmin Kaya:** Every telephone shows Thal with a baby. So I printed the photo. On paper. Twenty thousand. Somebody bought them all. At the printer's. For PULP.  
> **Yasmin Kaya:** They are on a {car}, {at}. It is not stealing if it is your own face.  

1. **Steal:** Get the newspapers (3 guards)
2. **Go:** First kiosk (against the clock)

   > **Yasmin Kaya:** First kiosk, {at}. Throw them out of the window, they are used to it.  

3. **Go:** Second kiosk (against the clock)
4. **Go:** Third kiosk (against the clock, heat 2)

   > **Police scanner:** All units, newspapers are being distributed illegally. Repeat: newspapers.  

5. **Escape:** Lose the police (heat 2)

Done:

> **Yasmin Kaya:** Sold out. At eight in the morning. I have to sit down. I am sitting. I have to stand up.  
> **Helene Thal:** A photograph, Mika. People forget photographs. They do not forget who repaired their street.  

Failed:

> **Yasmin Kaya:** Pulp, Falk. My life's work. Egg cartons.  

### Scale One to One

Viktor Aurel is to be transferred, and he will not arrive. Mira wants him to testify. The two have not spoken for a year.

From Mira Aurel. After: "Served in Person". Pays $2500. The Couriers +1, The Cartographers -2.

> **Mira Aurel:** They are moving my father tonight. The Atlas has planned a route with a gap in it. I know what gaps are for.  
> **Mira Aurel:** The escort is {at}. I am coming too. I have to say something to him, and it does not work by post.  

1. **Fight:** Stop the people in the gap (7 opponents)
2. **Meet:** Get to Viktor

   > **Viktor Aurel:** Mira. You have cut your hair. Four centimetres.  
   > **Mira Aurel:** That was a year ago, Papa.  
   > **Viktor Aurel:** I was told that it would be a tidier city. I believed that for a long time. It was such a good drawing.  
   > **Mira Aurel:** There were people in it.  
   > **Viktor Aurel:** At one to ten thousand one does not see them.  
   > **Mira Aurel:** Then testify at one to one.  

3. **Drive:** Bring Viktor to Harms (heat 2)

   > **Viktor Aurel:** You brake too late.  
   > **Mika Falk:** Everyone says that.  
   > **Viktor Aurel:** Is Emil alive?  
   > **Mika Falk:** He says your clock is slow.  
   > **Viktor Aurel:** ... Yes. That is him.  
   > **Viktor Aurel:** He rang once. I picked up. I meant to say something. Then it had been so long that it would have been strange.  
   > **Mira Aurel:** How long?  
   > **Viktor Aurel:** Forty seconds.  

4. **Meet:** Hand Viktor over

   > **Nele Harms:** Viktor Aurel. I have a chair, a glass of water and four hundred questions.  
   > **Viktor Aurel:** Begin with the first. I should like to do it in the right order.  


Done:

> **Mira Aurel:** He measured me on the door frame of the interview room. I let him.  

Failed:

> **Mira Aurel:** The gap is closing. Please, once more. I have not said it yet.  

### Full Tank

The patrol cars drive like Dex. So the Ring needs somebody who drives as no computer has learned yet: badly, on purpose.

From Ama Okoro. After: "A City Without Mistakes". Pays $2200. The Ring +2, Kessler & Daughters +1.

> **Ama Okoro:** The patrols drive like Dex now. Dex says you must drive as no machine can learn it: badly, on purpose. And the Ring only follows somebody who has beaten it. He would do it himself, but the chair has no fifth gear.  
> **Ama Okoro:** I have built you something. I mean, I have looked at your car crossly. First light, {at}.  

1. **Go:** Light 1 of 5 (against the clock)
2. **Go:** Light 2 of 5 (against the clock)

   > **Dexter 'Dex' Okoro:** I can see you on Ama's telephone. You are very small. And very slow.  

3. **Go:** Light 3 of 5 (against the clock)
4. **Go:** Light 4 of 5 (against the clock, heat 2)

   > **Dexter 'Dex' Okoro:** I called the police. For old times' sake.  

5. **Go:** Light 5 of 5 (against the clock)
6. **Meet:** Collect your winnings

   > **Dexter 'Dex' Okoro:** Fourteen cars. They are yours on Sunday. What do we do with them?  
   > **Mika Falk:** We stand still. On every crossing around the town hall.  
   > **Dexter 'Dex' Okoro:** Stand STILL?  
   > **Ama Okoro:** I will hold his hand.  


Done:

> **Dexter 'Dex' Okoro:** I have never parked for a good cause before. I feel sick.  

Failed:

> **Dexter 'Dex' Okoro:** I was faster than that to the physiotherapist.  

### The Last Shift

Only if Brandt was freed. What is left of the Night Shift works for Thal. Ilse Brandt goes on duty once more.

From Ilse Brandt. After: "Scale One to One", got Brandt out. Pays $2500. The Night Shift +3, The Couriers +1.

> **Ilse Brandt:** Good evening, Falk. It is ten. I am going on duty.  
> **Ilse Brandt:** My former colleagues are {at} and are to arrest Harms. I trained them. I know how they think, and it does not take long.  

1. **Meet:** Report to Inspector Brandt

   > **Ilse Brandt:** You are wearing orange. To a night operation.  
   > **Mika Falk:** You are wearing a uniform.  
   > **Ilse Brandt:** I ironed it. I do not know why I am telling you this.  
   > **Ilse Brandt:** If it goes wrong: the pram, 1996. That is what I would like to have in the report.  

2. **Fight:** Relieve the Night Shift (7 opponents)
3. **Hold out:** Hold the street with Brandt (8 opponents, 70 s)

   > **Ilse Brandt:** More are coming. Go to Harms. That is an order. I have not given an honest one for a long time.  


   > **Ilse Brandt:** Brandt to all units. I am at the crossing. Nobody comes past here. End of shift.  

4. **Go:** Get to Harms (against the clock)

Done:

> **Nele Harms:** She held out for eleven minutes. Alone. They found her sitting.  
> **Mika Falk:** Put the pram in the report.  

Failed:

> **Ilse Brandt:** Late for duty, Falk. I will have to note that.  

### The Day Shift

Only if Brandt stayed in her cell. Nobody is left to stop the Night Shift, except the colleagues who have looked away for twenty years.

From Nele Harms. After: "Scale One to One", left Brandt there. Pays $2500. The Night Shift -3, The Couriers +1.

> **Nele Harms:** They are going to arrest me tonight. I have packed a bag. There are eleven honest officers in this city. I have a list. It fitted on a stamp.  
> **Nele Harms:** Take Brandt's envelopes to them. The first one is {at}. She is afraid. Bring it anyway.  

1. **Go:** First honest officer (heat 2)

   > **Mika Falk:** She read it standing up. Then she took her cap off, looked at it and put it on again. Straighter.  

2. **Go:** Second honest officer

   > **Nele Harms:** The second, {at}. He has been directing traffic for nine years, because he once asked a question.  

3. **Fight:** Stop the Night Shift (8 opponents)

   > **Nele Harms:** They are here. {at}. Eleven officers against the rest. I have ordered coffee.  


Done:

> **Police scanner:** All units. This is the day shift. We are taking over.  
> **Nele Harms:** Brandt would have laughed. I think I would have liked to hear it.  

Failed:

> **Nele Harms:** I am in a cell. It has a window. That is more than my office has. We try again.  

### The Last Programme

The evening before the election. Every loudspeaker in the city belongs to Thal. Yasmin wants it for ten minutes.

From Yasmin Kaya. After: "Full Tank", "The Last Shift" or "The Day Shift". Pays $2800. The Couriers +2. Also: vest, medkit, rocket.

> **Yasmin Kaya:** Thal speaks tomorrow at noon from every lamp post. She has had loudspeakers put up. Everywhere. How practical.  
> **Yasmin Kaya:** The control boxes are {at}. I need a cable, ten minutes, and somebody who does not mind dying a little.  

1. **Hack:** Take over the loudspeakers (4 guards)
2. **Meet:** Fetch Yasmin

   > **Yasmin Kaya:** I have been talking at night to people who cannot sleep for six years. Tomorrow everybody is awake. I am scared stiff.  
   > **Mika Falk:** What will you read?  
   > **Yasmin Kaya:** The two hundred and twelve. By name. If you say yes.  
   > **Mika Falk:** Start with Edda Novak.  
   > **Yasmin Kaya:** One of them I cannot find. Walter Blank. No birth, no school, no dentist. Only parcels. Every second Tuesday, for nine years.  
   > **Rosa Lindt:** ...  
   > **Rosa Lindt:** A street with a customer is not vacant. So I gave it a customer. He held for nine years. He ordered a great many socks.  
   > **Yasmin Kaya:** If Thal hears that one of them is invented, all of them are.  

3. **Decide:** Is Walter Blank read out as well?

   **"Read all 212"** ()

   > **Yasmin Kaya:** All of them, then. If anybody asks, he was out.  




   **"Read 211"** ()

   > **Rosa Lindt:** That is correct. He would have understood. He was very reasonable.  



4. **Hold out:** Give her ten minutes (10 opponents, 90 s)

   > **Yasmin Kaya:** Testing. One, two. Good evening, everybody. Really everybody.  


Done:

> **Rosa Lindt:** The whole street is standing at the window, Falk. They are answering. When their name comes they say 'here'.  
> **Rosa Lindt:** *(if: read all 212)* At Walter Blank there was a pause. Then half a street said 'here'.  

Failed:

> **Yasmin Kaya:** Feedback. Only feedback. The whole city held its ears. Once more.  

### Zero Point

Election Sunday. Everyone is on their corner. Mika has a brass bolt in the jacket pocket and a last delivery: in person, by hand.

From Rosa Lindt. After: "The Last Programme". Pays $8000. The Cartographers -5.

> **Rosa Lindt:** Attention, all bikes, all vans. This is Rosa. Today we have one delivery.  
> **Mira Aurel:** You have the whole Atlas, for one day. Every light, every barrier, every lamp. The battery does not count today.  
> **Rosa Lindt:** Recipient: Helene Thal. Sender: the city. Falk drives. Emil waits {at}. Yes, Falk. I know.  

1. **Meet:** Bring Emil the bolt

   > **Emil Lindt:** Here is the hole. Forty centimetres to the left of the lie. Give it to me.  
   > **Mira Aurel:** I have drawn the sheet for it. The first true one of my life.  
   > **Emil Lindt:** It fits. Listen. Can you hear that?  
   > **Mika Falk:** I do not hear anything.  
   > **Emil Lindt:** Exactly. It is right.  

2. **Hold out:** Protect the zero point (9 opponents, 75 s)

   > **Nele Harms:** The judge will be here in a minute. Nobody touches this bolt. Nobody BREATHES on this bolt.  

3. **Fight:** Storm the election party (8 opponents)

   > **Helene Thal:** Good people of this city, there has been a small mistake.  

4. **Chase:** Stop Thal's car

   > **Dexter 'Dex' Okoro:** She is coming through {at}! Fourteen cars are parked in the way. PARKED, Falk. It is beautiful.  
   > **Otto Kessler:** I am watching from the bed. If you scratch the white one, never mind.  

5. **Meet:** Deliver in person

   > **Helene Thal:** Mika. On time. As always.  
   > **Mika Falk:** Helene Thal? I have something for you. By hand.  
   > **Helene Thal:** Do you know what happens if you switch it off? They will quarrel about every fence. For years.  
   > **Mika Falk:** Yes. With each other. That is called neighbours.  
   > **Helene Thal:** *(if: read all 212)* One of your two hundred and twelve was made up.  
   > **Mika Falk:** *(if: read all 212)* So is your number for him. Thirty-four per cent.  
   > **Helene Thal:** You are holding the whole city in your hand. You could do it better than I did. Everybody thinks that. That is why it works.  
   > **Mika Falk:** The scanner shows one sentence. Mira wrote it a long time ago. 'Are you sure?'  

6. **Decide:** Are you sure?

   > **Mika Falk:** *(friction above 10)* It never used to have a second sentence.  
   > **Mira Aurel:** *(friction above 10)* I did not write that one.  


Under the question:

   > *(friction up to 5)* Variance 0. Nominal. Switching off is logged as an outage. Keeping it on is logged as usual.  
   > *(friction above 5, friction up to 10)* Variance +N. Drift. Your zero held because others carried the error. This cannot be handed back.  
   > *(friction above 10)* Variance +N. 212 receipts not on file. Reference point displaced 0.40 m. There is no neutral answer.  


   **"Switch off the Atlas"** (The Couriers +3, The Ring +1, Kessler & Daughters +1)

   > **Mika Falk:** Yes. And this is a summons, Mrs. Thal. Sign here, please.  
   > **Mira Aurel:** *(friction above 5)* The lights blink yellow. Two drivers are looking at each other. One is waving the other through. It works.  
   > **Mira Aurel:** *(friction up to 5)* The lights blink yellow. Nobody is waving. One of them is leaning on the horn.  
   > **Mira Aurel:** *(friction up to 5)* They are waiting for somebody to tell them.  
   > **Mika Falk:** *(friction up to 5)* So am I.  

   1. **Go:** Bring Harms the receipt

   > **Nele Harms:** Received. In person. By hand. I am going to frame it, and then I am going to sleep for a week.  
   > **Yasmin Kaya:** It is midnight. The streets of this city, in alphabetical order. All of them. This will take a while.  

   **"Keep it running"** (The Couriers -6, The Ring -3, Kessler & Daughters -2, The Cartographers +9)

   > **Helene Thal:** You see? It obeys you. It obeys everyone.  

   1. **Go:** Go up to the office

   > **Mira Aurel:** You did not even think about it. It asked you, and you did not think.  
   > **Rosa Lindt:** I am leaving the line open. But not for you.  

Done:



Failed:

> **Rosa Lindt:** Delivery failed. Recipient still at large. We try again. That is what we do.  

### Ten to Six

Epilogue, if the Atlas was switched off. No arrows any more. Rosa Lindt gets up.

From Rosa Lindt. After: "Zero Point", switched the Atlas off. Pays $212. The Couriers +3.

> **Rosa Lindt:** Falk. Are you busy? I have a delivery. It is not heavy. It only has not moved for a while.  
> **Rosa Lindt:** I am downstairs. {at}. On the pavement. It is very bright here.  

1. **Meet:** Meet Rosa

   > **Mika Falk:** You are standing.  
   > **Rosa Lindt:** I noticed. It is overrated.  
   > **Mika Falk:** Who is on the telephone?  
   > **Rosa Lindt:** Edda Novak. She has been waiting forty-one years for somebody to ring. She is very strict.  
   > **Rosa Lindt:** Drive me to him, Falk. And do not say anything nice. I have put on make-up.  

2. **Drive:** Drive Rosa to Emil (no arrow)

   > **Rosa Lindt:** Everything is smaller. No. Everything is just as far as you always said. I never believed you.  
   > **Rosa Lindt:** *(friction above 10)* Somebody has painted a zebra crossing. By hand. It is crooked.  
   > **Mika Falk:** *(friction above 10)* People use it.  
   > **Mika Falk:** I have one more thing. It is late.  
   > **Rosa Lindt:** How late?  
   > **Mika Falk:** 1998.  
   > **Tape:** (Hiss. A clock.) Rosa? It is six. I will be a little later. Do not wait with the dinner.  
   > **Rosa Lindt:** ...  
   > **Rosa Lindt:** *(unless: told Rosa that Emil is alive)* It rang.  
   > **Rosa Lindt:** *(if: told Rosa that Emil is alive)* I called him a liar for that. On Thursday.  
   > **Mika Falk:** Yes.  
   > **Rosa Lindt:** Then I was there.  
   > **Rosa Lindt:** That lamp post. Is that the one?  
   > **Mika Falk:** That is the one.  
   > **Rosa Lindt:** It looks well.  

3. **Meet:** Deliver Rosa

   > **Emil Lindt:** You are eleven seconds late.  
   > **Rosa Lindt:** You are twenty-six years late, Emil Lindt.  
   > **Emil Lindt:** I can explain that.  
   > **Rosa Lindt:** I have time. I have taken the day off. My first.  


Done:

> **Mika Falk:** I had to sign for it. 'Received in good condition.' I read it first.  
> **Telephone:** Somewhere in the city a telephone rings.  

Failed:

> **Rosa Lindt:** I have waited for twenty-six years. I will manage another quarter of an hour.  

### First Day

Epilogue, if the Atlas keeps running. The office is large, the fruit is fresh, and Mr. Krall is on time.

From Anton Krall. After: "Zero Point", kept it running. Pays $10000. The Cartographers +1.

> **Anton Krall:** Good morning. Krall, released. I report for duty. It is nice to have somebody with your sense of punctuality.  
> **Anton Krall:** There is a small matter {at}. A lady with a wardrobe.  

1. **Meet:** See to the small matter

   > **Edda Novak:** Oh. It is you. Are you going to beep?  
   > **Mika Falk:** There is a number over her head. It is a high number.  
   > **Edda Novak:** You can still go, you know. I would say that nobody rang.  
   > **Mika Falk:** Have a nice day, Mrs. Novak.  
   > **Mika Falk:** *(friction up to 5)* It beeps.  
   > **Edda Novak:** *(friction above 5)* Is it broken?  
   > **Mika Falk:** *(friction above 5)* The scanner says: 'Mika Falk. Felony 71 %.'  
   > **Mika Falk:** *(friction above 5)* No. It has started to ask.  
   > **Mika Falk:** *(friction above 5)* It beeps. This time at me.  

2. **Go:** Go back to the office

   > **Anton Krall:** Well done. One of two hundred and thirteen.  

3. **Decide:** There is a tape in the drawer

   **"Press play"** ()




   > **Tape:** (Hiss. A clock.) Rosa? It is six. I will be a little later. Do not wait with the dinner.  
   > **Mika Falk:** There is nobody in the room.  
   > **Mika Falk:** There is a telephone on the desk. It does not ring.  

   **"Close the drawer"** ()






Done:

> **Mika Falk:** There is a telephone on the desk. It does not ring.  

Failed:

> **Anton Krall:** The lady was not at home. I shall note the time.  

## Endings

Halfway, in "True North", the Atlas is published or kept; that decides one mission of act 4 and how people talk to Mika. The end is decided in "Zero Point". How it is told also depends on friction, a number nobody shows: refusals, hesitations at the eraser and everything delivered on paper, less a third of the streets erased (`Story.friction`):

- **Switched off.** The lights blink yellow, the arrow is gone, and so is the survey view. Epilogue: "Ten to Six".
- **Left running.** The scanner keeps everything it can do, and Mika keeps the scanner. Epilogue: "First Day".
