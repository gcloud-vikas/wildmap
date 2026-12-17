# All the stories of Wildmap as data (see docs/story.md):
#   1. Main story — 8 chapters, ~70 missions
#   2. The Island Challenge — adventure league with choices and 4 endings
#   3. People stories — best friend, friends gang, relatives, partners
#   4. Random mini stories — made from templates at runtime
# Plus event outfits and trophies. Text tokens ({name}, {he}, {sibling}...)
# are filled by words.gd so every line fits a female or male character.
extends RefCounted


static func _m(id: String, title: String, giver: String, after: Array, day: int, msg: String, steps: Array, money := 0, rep := 0, extra := {}) -> Dictionary:
	var m := {"id": id, "title": title, "giver": giver, "after": after, "day": day, "msg": msg, "steps": steps,
		"reward": {"money": money, "rep": rep}, "kind": "main"}
	m.merge(extra, true)
	return m


static func all() -> Array:
	var out: Array = []
	out.append_array(main_story())
	out.append_array(challenge())
	out.append_array(people_stories())
	return out


# ================================================================ 1. MAIN STORY

static func main_story() -> Array:
	var L: Array = []
	# ---------------------------------------------------------- Chapter 1: Fresh off the ferry (city)
	L.append(_m("c1_1", "Welcome to Wildmap", "sam", [], 0, "Hey {name}! It's Sam, your cousin. Welcome to the island! Come find me at the café.", [
		["goto", "cafe", "Meet Sam at the café"],
		["talk", "sam", "There you are! Look at you, fresh off the ferry with one bag and $100. Typical."],
		["talk", "sam", "Don't worry, I'll show you how things work here. Rule one: eat. Rule two: never trust a Red Cobra."],
		["note", "ate", "Eat something — a food stall (orange F on the map) or the café"],
		["talk", "sam", "Better? Save my number. If you need anything, call me. The PHONE has a map."],
	], 50, 1))
	L.append(_m("c1_2", "Dress the Part", "sam", ["c1_3"], 0, "First pay day! But you can't drive people around in ferry clothes, {name}. Threads Clothing, by the park. I'll add $80.", [
		["money", 80],
		["goto", "clothes", "Go to Threads Clothing"],
		["talk", "sam", "Pick something that says 'I live here now'. Tap BUY at the counter inside."],
		["note", "bought_clothes", "Buy an outfit inside (BUY at the counter)"],
		["talk", "sam", "Much better. You almost look like a local."],
	], 0, 1))
	# The game starts with this one in hand (story.on_new_game, after the lunch scene).
	L.append(_m("c1_3", "First Shift", "sam", ["c1_1"], 0, "Need cash? Taxi company's always short of drivers. Take a cab, do a few fares (Jobs app).", [
		["car", "taxi", "spawn+10,4"],
		["getin", "Get in the taxi Sam left for you by the park"],
		["drive", "mall", "Drive your first fare to the Wildmap Mall"],
		["drive", "hospital", "Next fare: the hospital"],
		["drive", "police", "Last one: the police station"],
		["talk", "sam", "See? Easy money. The Jobs app has more whenever you need it."],
	], 150, 2))
	# Offered once you have the money (story.cost_of); buying it is part of the mission.
	L.append(_m("c1_4", "A Roof Over Your Head", "sam", ["c1_7"], 3, "You've saved enough for your own place! The City Loft by the garage is for sale. Let's go get your keys.", [
		["goto", "home", "Meet Sam at the City Loft (by the garage)"],
		["talk", "sam", "It's small, but it'll be all yours. Sleep there, keep your clothes, store food in the fridge."],
		["buy_home", "loft"],
	], 100, 1))
	L.append(_m("c1_5", "Meet Marco", "marco", ["c1_2"], 2, "Sam says you can drive. Come by the garage. Good money. — Marco", [
		["goto", "garage", "Go to Marco's garage"],
		["talk", "marco", "So you're the cousin. Sam says you're honest. I don't need honest. I need fast."],
		["car", "sedan", "garage+0,18"],
		["getin", "Take the sedan"],
		["drive", "fuel", "Fill it up at the fuel station on the highway and come back"],
		["deliver", "garage", "Bring the car back to the garage"],
		["talk", "marco", "Not a scratch. Okay, {name}. You're hired."],
	], 200, 2))
	L.append(_m("c1_6", "Island Tour", "sam", ["c1_5"], 2, "Day off! Let me show you the island. Grab any car and meet me at the north highway.", [
		["goto", "hw_n", "Meet Sam at the north highway"],
		["escort", "sam", "v:Pinewood", "Drive Sam to Pinewood in the forest"],
		["talk", "sam", "The north is forest and snow. South is beaches. West is desert. East is farms. And everywhere, secrets."],
		["escort", "sam", "v:Millbrook", "Drive to Millbrook — Grandma Meera lives there"],
		["talk", "meera", "Is that my {grandchild}?! Come here! You're too thin. Sam, are you feeding {him}?"],
		["know", "meera"],
		["bye", "sam"],
	], 120, 2))
	L.append(_m("c1_7", "Wrong Place", "sam", ["c1_6"], 3, "{name}, a guy in red is following me near the park. I'm scared.", [
		["goto", "park", "Get to Sam at the park"],
		["fight", "gang", 2, ["fist", "bat"], "park+12,0", "Deal with the thugs bothering Sam"],
		["talk", "sam", "Red Cobras. They think I owe them money because my café... I mean, the café I want to open... never mind."],
		["talk", "sam", "Thank you. Seriously."],
		["close", "sam", 10],
	], 150, 3))
	L.append(_m("c1_8", "Settling In", "sam", ["c1_4"], 3, "Take a breath. Have a meal, sleep in a real bed. Tomorrow Marco will call.", [
		["hour", 20.0, 6.0, "Relax until the evening"],
		["talk", "sam", "Welcome home, cuz. This island's going to change your life."],
		["memory", "Your first week on the island"],
	], 100, 2))
	# ---------------------------------------------------------- Chapter 2: Garage days
	L.append(_m("c2_1", "The Night Shift", "marco", ["c1_8"], 4, "Got a delivery. No questions. Night only.", [
		["hour", 21.0, 4.0, "Wait for nightfall"],
		["goto", "garage", "Go to the garage"],
		["car", "van", "garage+0,18"],
		["getin", "Take the van"],
		["deliver", "v:Port Marlin", "Deliver the van to Port Marlin (don't open the back)"],
		["talk", "marco", "Good. The less you know, the better you sleep."],
	], 300, 2))
	L.append(_m("c2_2", "Getaway", "marco", ["c2_1"], 4, "Friends of mine need a lift. Fast.", [
		["car", "sports", "garage+0,18"],
		["getin", "Get in the sports car"],
		["drive", "mall+0,-25", "Pick up Marco's friends behind the mall"],
		["talk", "", "Two of Marco's friends run out of an alley with bags and jump in the back. \"GO! GO! GO!\""],
		["wanted", 2],
		["escape", "Lose the police!"],
		["deliver", "garage", "Back to the garage"],
	], 400, 3))
	L.append(_m("c2_3", "Meet Dex", "marco", ["c2_2"], 5, "A punk called Dex is racing for pink slips tonight. Beat him and his car is ours.", [
		["hour", 20.0, 3.0, "Wait for the night race"],
		["goto", "hw_e", "Go to the east highway"],
		["talk", "dex", "So you're Marco's new driver. Cute. Try to keep up."],
		["race", "sports", ["hw_e+120,0", "v:Greenfield", "v:Oakfield", "hw_e+60,0"], "Beat Dex to the finish", 17.0],
		["talk", "dex", "Lucky. Next time I won't go easy."],
	], 500, 3))
	L.append(_m("c2_4", "Rare Find", "marco", ["c2_3"], 5, "There are rare cars hidden around the island. Collectors pay a fortune. Start looking.", [
		["talk", "marco", "Twenty rare cars, five super bikes, all over the island. Bring them to the garage and they're yours to keep."],
		["drive", "garage", "Bring any car to the garage to see the collection board"],
		["talk", "marco", "The Garage app on your phone shows what you've found. Happy hunting."],
	], 200, 1))
	L.append(_m("c2_5", "Parts Run", "marco", ["c2_4"], 6, "Need engine parts from the sawmill out at Timber Camp. Bike's faster.", [
		["car", "dirtbike", "garage+4,18"],
		["getin", "Take the dirt bike"],
		["goto", "v:Timber Camp", "Ride to Timber Camp"],
		["collect", "v:Timber Camp", 4, "Pick up the boxes of parts"],
		["drive", "garage", "Bring them back to the garage"],
	], 350, 2))
	L.append(_m("c2_6", "Dex's Revenge", "dex", ["c2_5"], 6, "Rematch. Desert road. Winner takes all.", [
		["goto", "v:Coyote Flats", "Meet Dex at Coyote Flats"],
		["race", "sports", ["v:Coyote Flats+60,0", "v:Prairie Rest", "hw_w"], "Beat Dex again", 18.0],
		["talk", "dex", "Fine. You're good. Maybe too good for Marco. Think about that."],
		["close", "dex", 10],
	], 500, 3))
	L.append(_m("c2_7", "Hot Wheels", "marco", ["c2_6"], 7, "Cops impounded one of my cars. Get it back.", [
		["goto", "police", "Go to the police station"],
		["car", "muscle", "police+8,10"],
		["getin", "Steal back Marco's muscle car"],
		["wanted", 3],
		["escape", "Lose the cops"],
		["deliver", "garage", "Get it to the garage"],
	], 600, 3))
	L.append(_m("c2_8", "Loyalty Test", "marco", ["c2_7"], 7, "Somebody's talking to the police. I need to know who.", [
		["follow", "sedan", "garage+0,30", "v:Harbor Point", "Tail the suspect's car without being seen"],
		["talk", "", "The car stops at Harbor Point. It's Marco's mechanic, meeting a woman with a badge."],
		["talk", "asha", "You. Marco's new driver. We should talk. Not now. I'll call you."],
		["know", "asha"],
	], 400, 2))
	L.append(_m("c2_9", "Garage Party", "marco", ["c2_8"], 8, "You earned a night off. Party at the garage!", [
		["hour", 20.0, 2.0, "Party starts at night"],
		["goto", "garage", "Go to the garage party"],
		["talk", "marco", "To {name}! Best driver on the island! Now dance, you're making it awkward."],
		["talk", "", "Tap MOVES on your phone to dance."],
		["memory", "Marco's garage party"],
	], 300, 3))
	# ---------------------------------------------------------- Chapter 3: Turf war
	L.append(_m("c3_1", "Red and Blue", "marco", ["c2_9"], 9, "The Cobras and the Wolves are at war, and they both want my drivers.", [
		["talk", "marco", "Red Cobras in the southwest, Blue Wolves in the northeast. Both want you. Both are dangerous."],
		["goto", "gang0", "Visit Red Cobras turf"],
		["talk", "viper", "Marco's driver. Work for me and you'll never be broke again."],
		["goto", "gang1", "Visit Blue Wolves turf"],
		["talk", "kara", "Viper's a snake. Work for me and you'll be family."],
	], 300, 2))
	L.append(_m("c3_2", "Cobra Job", "viper", ["c3_1"], 9, "A Wolves van is carrying our money. Take it.", [
		["chase", "van", "gang1", "hw_e", "Catch the Wolves van before it escapes"],
		["fight", "gang", 3, ["bat", "pistol"], "hw_e", "Fight off the guards"],
		["talk", "viper", "Nice. The Wolves will be angry. Good."],
		["flag", "helped_cobras"],
	], 600, 3))
	L.append(_m("c3_3", "Wolf Job", "kara", ["c3_1"], 9, "The Cobras torched one of our cars. Return the favour — take theirs.", [
		["car", "sports", "gang0+10,0"],
		["getin", "Steal the Cobras' sports car"],
		["wanted", 1],
		["deliver", "gang1", "Bring it to Wolves turf"],
		["flag", "helped_wolves"],
	], 600, 3))
	L.append(_m("c3_4", "Ambush", "sam", ["c3_2", "c3_3"], 10, "{name}, both gangs think you betrayed them. Get out of the city!", [
		["fight", "gang", 4, ["bat", "pistol", "smg"], "park", "Survive the ambush"],
		["escape", "Get away"],
		["drive", "v:Millbrook", "Hide at Grandma's in Millbrook"],
		["talk", "meera", "Trouble, is it? Sit. Eat. Nobody bothers me on my farm."],
	], 400, 2))
	L.append(_m("c3_5", "Who Talked?", "marco", ["c3_4"], 11, "Someone set you up. I think I know who.", [
		["talk", "marco", "Somebody told both gangs you were working for the other. Somebody who knew everything."],
		["follow", "sedan", "garage", "v:Glacier Bay", "Follow the mechanic"],
		["fight", "gang", 3, ["pistol", "bat"], "v:Glacier Bay", "He brought friends"],
		["talk", "", "The mechanic confesses: Viper AND Kara are paid by the same man. A man in a suit."],
	], 700, 3))
	L.append(_m("c3_6", "Choose a Side", "marco", ["c3_5"], 12, "Time to choose, {name}. Cobras, Wolves, or neither.", [
		["choice", "Who do you stand with?", [["The Red Cobras (Viper)", "side_cobras"], ["The Blue Wolves (Kara)", "side_wolves"], ["Neither — they're both puppets", "side_none"]]],
		["talk", "marco", "Whatever you chose, I'm with you. It's your story."],
	], 0, 3))
	L.append(_m("c3_7a", "Cobra Rising", "viper", ["c3_6"], 12, "You chose right. Help me take the Wolves' turf.", [
		["fight", "gang", 5, ["pistol", "smg", "bat"], "gang1", "Take Blue Wolves turf"],
		["talk", "viper", "The north-east is ours. You're a Cobra now, {name}."],
	], 1000, 5, {"need": ["side_cobras"]}))
	L.append(_m("c3_8a", "Viper's Gamble", "viper", ["c3_7a"], 13, "The man in the suit wants to meet. Drive me.", [
		["escort", "viper", "p:palace:front", "Drive Viper to the Government Palace"],
		["talk", "viper", "He didn't show. But his guards did."],
		["fight", "gang", 4, ["pistol", "rifle"], "p:palace:front", "Fight your way out"],
		["bye", "viper"],
	], 1200, 4, {"need": ["side_cobras"]}))
	L.append(_m("c3_9a", "Crown of Cobras", "viper", ["c3_8a"], 13, "The city is ours. Let's celebrate — then find that man.", [
		["goto", "gang0", "Celebrate on Cobras turf"],
		["talk", "viper", "To {name}! Now... the coast. Someone there knows the man in the suit."],
	], 800, 3, {"need": ["side_cobras"]}))
	L.append(_m("c3_7b", "Wolf Pack", "kara", ["c3_6"], 12, "Good choice. Help me push the Cobras out.", [
		["fight", "gang", 5, ["pistol", "smg", "bat"], "gang0", "Take Red Cobras turf"],
		["talk", "kara", "Welcome to the pack, {name}."],
	], 1000, 5, {"need": ["side_wolves"]}))
	L.append(_m("c3_8b", "Kara's Secret", "kara", ["c3_7b"], 13, "I've been taking money from the man in the suit. I want out. Help me.", [
		["escort", "kara", "v:Saltwater Cove", "Drive Kara to Saltwater Cove"],
		["fight", "gang", 4, ["pistol", "rifle"], "v:Saltwater Cove", "His men were waiting"],
		["bye", "kara"],
	], 1200, 4, {"need": ["side_wolves"]}))
	L.append(_m("c3_9b", "Pack Leader", "kara", ["c3_8b"], 13, "We're free of him. Now let's find him.", [
		["goto", "gang1", "Meet the pack"],
		["talk", "kara", "The coast, {name}. Someone there knows who he is."],
	], 800, 3, {"need": ["side_wolves"]}))
	L.append(_m("c3_7c", "No Masters", "marco", ["c3_6"], 12, "Neither gang. Then both will come for you. Be ready.", [
		["fight", "gang", 4, ["bat", "pistol"], "park", "Both gangs attack"],
		["talk", "marco", "You held them off. People are talking about you now."],
	], 900, 5, {"need": ["side_none"]}))
	L.append(_m("c3_8c", "Truce Talks", "marco", ["c3_7c"], 13, "Get Viper and Kara in one room. Show them they're both being used.", [
		["goto", "pub", "Meet both bosses at the pub"],
		["talk", "viper", "Why should I listen to you?"],
		["talk", "kara", "Because, Viper, the same man paid us both to kill each other."],
		["talk", "me", "Stop fighting each other. Help me find the man in the suit."],
		["flag", "truce"],
	], 1200, 6, {"need": ["side_none"]}))
	L.append(_m("c3_9c", "Peacemaker", "sam", ["c3_8c"], 13, "The fighting stopped. How did you do that?!", [
		["goto", "cafe", "Meet Sam"],
		["talk", "sam", "The whole city's talking. You're a hero, {name}. Now — that detective's been calling."],
	], 800, 5, {"need": ["side_none"]}))
	# ---------------------------------------------------------- Chapter 4: Coastline
	var c4_after := ["c3_9a", "c3_9b", "c3_9c"]
	L.append(_m("c4_1", "The Detective", "asha", [], 14, "It's Detective Asha. I know about Marco, the gangs, and the man in the suit. Meet me at Harbor Point.", [
		["goto", "v:Harbor Point", "Meet Asha at Harbor Point"],
		["talk", "asha", "Smugglers move goods through the south coast. The money goes to the man in the suit. I can't prove it. You can."],
		["talk", "asha", "Help me, and I'll keep Marco out of jail."],
	], 300, 2, {"any_after": c4_after}))
	L.append(_m("c4_2", "Uncle Dev", "asha", ["c4_1"], 14, "Your uncle Dev knows every boat on this coast. Talk to him.", [
		["goto", "v:Harbor Point+10,10", "Find Uncle Dev on the pier"],
		["talk", "dev", "{name}! My favourite {sibling}'s child! Smugglers? Night boats, no lights. Saltwater Cove side."],
		["know", "dev"],
		["close", "dev", 10],
	], 150, 1))
	L.append(_m("c4_3", "Night Boats", "asha", ["c4_2"], 15, "Watch the cove tonight. Photos, not heroics.", [
		["hour", 21.0, 4.0, "Wait for night"],
		["goto", "p:cove:front", "Sneak up to Smugglers' Cove"],
		["photo", "p:cove", "Photograph the smugglers' crates"],
		["escape", "Get out before they see you"],
	], 500, 3))
	L.append(_m("c4_4", "The Wreck", "dev", ["c4_3"], 15, "The smugglers sank a boat full of evidence near Shipwreck Beach.", [
		["goto", "p:wreck", "Go to Shipwreck Beach"],
		["collect", "p:wreck", 3, "Recover the evidence boxes around the wreck"],
		["talk", "asha", "This is it. Ledgers. Payments. Initials: M.V."],
	], 600, 3))
	L.append(_m("c4_5", "Pier Chase", "asha", ["c4_4"], 16, "A smuggler is running with the second ledger! Harbor Point!", [
		["chase", "sedan", "v:Harbor Point", "hw_s", "Catch the smuggler's car"],
		["fight", "gang", 2, ["pistol"], "hw_s", "Take him down"],
	], 700, 4))
	L.append(_m("c4_6", "Storm Night", "dev", ["c4_5"], 16, "Storm's coming and my boat's out there with my crew! Help!", [
		["goto", "beach:Harbor Point", "Get to the beach"],
		["swim", "sea:Harbor Point", "Swim out to the drifting crew"],
		["talk", "dev", "You're crazy. You're family. Same thing."],
		["close", "dev", 20],
		["memory", "Saved Uncle Dev's crew in the storm"],
	], 500, 5))
	L.append(_m("c4_7", "Lighthouse Ambush", "asha", ["c4_6"], 17, "The ledger names a meeting at the lighthouse. Could be a trap.", [
		["goto", "v:Lighthouse Point", "Go to the lighthouse"],
		["fight", "gang", 5, ["pistol", "smg", "rifle"], "v:Lighthouse Point", "It's a trap — fight!"],
		["talk", "asha", "They knew we'd come. Someone inside the police is helping M.V."],
	], 900, 4))
	L.append(_m("c4_8", "Cove Raid", "asha", ["c4_7"], 18, "No more waiting. We take the cove tonight.", [
		["goto", "p:cove:front", "Raid Smugglers' Cove"],
		["fight", "gang", 6, ["pistol", "smg", "shotgun"], "p:cove", "Clear the cove"],
		["talk", "asha", "The boss got away — west, toward the desert. But we have names now."],
	], 1200, 5))
	L.append(_m("c4_9", "Coast Clear", "asha", ["c4_8"], 18, "Drink? I owe you one.", [
		["goto", "pub", "Meet Asha at the pub"],
		["talk", "asha", "M.V. is Minister Varga. Government Palace. Untouchable — unless we follow the money all the way."],
		["know", "varga"],
	], 500, 3))
	# ---------------------------------------------------------- Chapter 5: Dust and gold
	L.append(_m("c5_1", "Desert Map", "asha", ["c4_9"], 19, "The cove boss fled to Echo Cave. Go carefully.", [
		["goto", "p:echocave", "Go to Echo Cave in the desert"],
		["collect", "p:echocave:stash", 1, "Search the back of the cave"],
		["talk", "", "An old map, marked with an X near the Old Silver Mine. And a note: 'Coyotes guard the gold.'"],
	], 600, 3))
	L.append(_m("c5_2", "Coyote Country", "asha", ["c5_1"], 19, "Coyote bandits run the west. Their leader is called Rattler.", [
		["goto", "v:Dune Rock", "Go to Dune Rock"],
		["talk", "rattler", "Strangers don't last long out here."],
		["fight", "bandit", 4, ["shotgun", "pistol", "bat"], "v:Dune Rock", "Show the Coyotes you're not scared"],
	], 800, 4))
	L.append(_m("c5_3", "Water Run", "rattler", ["c5_2"], 20, "Oasis Springs is dry. Bring water from Dune Rock and the Coyotes owe you.", [
		["car", "truck", "v:Dune Rock+15,0"],
		["getin", "Take the water truck"],
		["deliver", "v:Oasis Springs", "Deliver water to Oasis Springs"],
		["talk", "rattler", "Huh. You're alright."],
		["close", "rattler", 15],
	], 500, 5))
	L.append(_m("c5_4", "Dirt Track Chase", "rattler", ["c5_3"], 20, "Varga's men stole our bikes. Get them back.", [
		["car", "dirtbike", "v:Dune Rock+12,4"],
		["getin", "Get on the dirt bike"],
		["chase", "dirtbike", "v:Coyote Flats", "v:Prairie Rest", "Catch the thief on the dirt tracks"],
	], 700, 3))
	L.append(_m("c5_5", "The Silver Mine", "rattler", ["c5_4"], 21, "The X is the Old Silver Mine. Varga's men are already there.", [
		["goto", "p:mine:front", "Go to the Old Silver Mine"],
		["fight", "soldier", 5, ["rifle", "smg"], "p:mine", "Fight through the mine"],
		["goto", "p:mine:stash", "Reach the back of the mine", 4],
		["talk", "", "No gold. Crates marked NOVA. Prototype parts."],
	], 1200, 5))
	L.append(_m("c5_6", "Sandstorm", "asha", ["c5_5"], 22, "Get those crates to me before Varga's people do.", [
		["car", "truck", "p:mine:front+12,0"],
		["getin", "Take the truck with the crates"],
		["wanted", 2],
		["deliver", "police", "Drive the evidence to the police station"],
	], 900, 4))
	L.append(_m("c5_7", "Oasis Night", "rattler", ["c5_6"], 22, "Party at the oasis. You've earned it.", [
		["hour", 20.0, 2.0, "Wait for the evening"],
		["goto", "v:Oasis Springs", "Go to the oasis party"],
		["talk", "rattler", "Coyotes don't forget friends. If you need us, we ride."],
		["flag", "coyotes_friends"],
		["memory", "Party at Oasis Springs with the Coyotes"],
	], 300, 4))
	L.append(_m("c5_8", "Nova Clue", "asha", ["c5_7"], 23, "Nova Research Lab. Their prototype. Varga's money. Something big is happening.", [
		["talk", "asha", "The prototype parts came from Nova. A crashed plane in the forest was carrying more. Find it."],
	], 400, 2))
	# ---------------------------------------------------------- Chapter 6: Cold trail
	L.append(_m("c6_1", "Crash Site", "asha", ["c5_8"], 24, "The plane went down in the forest. Find the black box.", [
		["goto", "p:crash", "Go to the Plane Crash Site"],
		["collect", "p:crash", 1, "Find the black box"],
		["talk", "", "The black box recording: '...coordinates... Starview... Varga must never...' Then static."],
	], 800, 4))
	L.append(_m("c6_2", "The Hermit", "asha", ["c6_1"], 24, "Old Tom lives in the woods. He saw the crash.", [
		["goto", "p:hermit", "Find Old Tom's hideout"],
		["talk", "tom", "Saw it come down. Saw who came after. Men in white coats and men in uniforms."],
		["talk", "tom", "You want the truth? Starview Observatory. Up in the snow. Mind the cold."],
		["know", "tom"],
	], 400, 2))
	L.append(_m("c6_3", "Snow Gear", "sam", ["c6_2"], 25, "You're going up the mountain in THAT? Buy a jacket!", [
		["goto", "mall", "Get winter clothes at the mall"],
		["pay", 120, "Ski jacket"],
		["outfit", "ski"],
		["talk", "sam", "There, a ski jacket. Don't freeze."],
	], 0, 1))
	L.append(_m("c6_4", "Blizzard", "tom", ["c6_3"], 25, "Storm's coming up the mountain. Rest at a campsite before the climb.", [
		["goto", "p:camp2", "Reach the Snowline Campsite"],
		["talk", "", "The wind is howling. Sleep in the tent until it passes (tap SLEEP at the tent)."],
		["hour", 6.0, 10.0, "Wait out the blizzard"],
	], 400, 2))
	L.append(_m("c6_5", "Starview", "tom", ["c6_4"], 26, "Now the observatory. Watch for guards.", [
		["goto", "p:observatory", "Climb to Starview Observatory"],
		["fight", "soldier", 3, ["rifle"], "p:observatory", "Varga's guards are here"],
		["photo", "p:observatory", "Photograph the coordinates on the telescope screen"],
		["talk", "", "The coordinates point to Nova Research Lab. And a date: one week from now."],
	], 1100, 5))
	L.append(_m("c6_6", "Igloo Camp", "tom", ["c6_5"], 26, "A family at the Igloo Camp is snowed in. You're closest.", [
		["goto", "v:Igloo Camp", "Get to Igloo Camp"],
		["collect", "v:Igloo Camp", 4, "Dig out the supplies"],
		["talk", "", "The family is safe. The kids give you a hand-drawn medal."],
	], 400, 6))
	L.append(_m("c6_7", "Downhill", "asha", ["c6_6"], 27, "Come down fast, they're following you!", [
		["car", "dirtbike", "p:observatory+15,0"],
		["getin", "Get on the bike"],
		["chase", "sedan", "v:Frostpeak Lodge", "v:Pinewood", "Race the pursuers down to Pinewood"],
	], 900, 3))
	L.append(_m("c6_8", "Cold Truth", "asha", ["c6_7"], 27, "Meet me at the hospital. I got hurt.", [
		["goto", "hospital", "Visit Asha at the hospital"],
		["talk", "asha", "I'm fine. But someone in Nova is helping us. A scientist. Dr Lin. She'll contact you."],
		["know", "lin"],
	], 500, 2))
	# ---------------------------------------------------------- Chapter 7: Nova
	L.append(_m("c7_1", "Dr Lin", "lin", ["c6_8"], 28, "I can't talk on this phone. Meet me at the café. Come alone.", [
		["goto", "cafe", "Meet Dr Lin at the café"],
		["talk", "lin", "The prototype is a weather machine. Varga wants to sell it — and blame the island when it fails."],
		["talk", "lin", "I need you to get it out of the lab before he moves it to Fort Granite."],
	], 500, 2))
	L.append(_m("c7_2", "Lab Recon", "lin", ["c7_1"], 28, "Scout the lab. Photos of the guard posts.", [
		["goto", "p:lab:front", "Go to Nova Research Lab"],
		["photo", "p:lab:front", "Photograph the gate"],
		["escape", "Get out of there"],
	], 600, 3))
	L.append(_m("c7_3", "Inside Job", "lin", ["c7_2"], 29, "Tonight. I'll open the back gate.", [
		["hour", 22.0, 4.0, "Wait for night"],
		["goto", "p:lab:stash", "Sneak into the lab", 5],
		["collect", "p:lab", 3, "Grab the prototype pieces"],
		["wanted", 3],
		["escape", "Escape!"],
	], 1500, 5))
	L.append(_m("c7_4", "Double Agent", "asha", ["c7_3"], 30, "Lin's gone. Varga knew about the plan. Someone told him.", [
		["talk", "asha", "It was my partner at the station. The inside man. He's running to Fort Granite."],
		["chase", "police", "police", "hw_w", "Catch the double agent"],
		["talk", "", "He gives up: Lin is held at Fort Granite."],
	], 1200, 4))
	L.append(_m("c7_5", "Captain Raj", "asha", ["c7_4"], 30, "A pilot at Fort Granite hates Varga. Captain Raj. He might help.", [
		["goto", "p:base:front", "Go to Fort Granite's gate"],
		["talk", "raj", "Varga's turned this base into his private army. I'll get you in. You get Lin out."],
		["know", "raj"],
	], 400, 2))
	L.append(_m("c7_6", "Fort Granite", "raj", ["c7_5"], 31, "Go now. I'll keep the helicopter warm.", [
		["goto", "p:base", "Get into Fort Granite"],
		["fight", "soldier", 6, ["rifle", "smg"], "p:base", "Fight through the base"],
		["escort", "lin", "p:base+18,-14", "Get Dr Lin to the helicopter pad"],
	], 2000, 6))
	L.append(_m("c7_7", "Helicopter Escape", "raj", ["c7_6"], 31, "Fly!", [
		["car", "heli", "p:base+18,-14"],
		["getin", "Get in the helicopter"],
		["escort", "lin", "hospital", "Fly Dr Lin to the hospital"],
		["bye", "lin"],
	], 1200, 5))
	L.append(_m("c7_8", "Varga's Move", "asha", ["c7_7"], 32, "Varga is moving the machine to the palace. It's now or never.", [
		["talk", "asha", "He'll show it to buyers at the palace in two days. We need everyone."],
		["talk", "asha", "Marco, Sam, Dev, your friends... and whoever you made peace with."],
	], 500, 2))
	L.append(_m("c7_9", "Gathering", "sam", ["c7_8"], 32, "Everyone's at the café. They're here for you.", [
		["goto", "cafe", "Meet everyone at the café"],
		["talk", "marco", "Driver's ready."],
		["talk", "dev", "Boat's ready."],
		["talk", "sam", "And I make great sandwiches. Let's go, {name}."],
	], 500, 5))
	# ---------------------------------------------------------- Chapter 8: The Palace
	L.append(_m("c8_1", "Inside Help", "asha", ["c7_9"], 33, "Get a staff uniform from the palace laundry van.", [
		["chase", "van", "v:Prairie Rest", "p:palace", "Stop the palace laundry van"],
		["outfit", "staff"],
	], 800, 3))
	L.append(_m("c8_2", "Allies", "marco", ["c8_1"], 33, "Your old friends want in.", [
		["if", "side_cobras", "cob"],
		["if", "side_wolves", "wol"],
		["talk", "viper", "Cobras and Wolves, together for once. Don't get used to it."],
		["jump", "end"],
		["label", "cob"],
		["talk", "viper", "The Cobras ride with you, {name}."],
		["jump", "end"],
		["label", "wol"],
		["talk", "kara", "The pack's ready."],
		["label", "end"],
		["if", "coyotes_friends", "coy"],
		["jump", "fin"],
		["label", "coy"],
		["talk", "rattler", "And the Coyotes. We owe you."],
		["label", "fin"],
	], 500, 3))
	L.append(_m("c8_3", "Distraction", "dex", ["c8_2"], 34, "Heard you need a distraction. Racing's my thing.", [
		["race", "sports", ["hw_n", "p:palace:front"], "Race Dex past the palace to pull the guards away", 18.0],
		["talk", "dex", "Every cop on the island is chasing me now. You're welcome."],
	], 800, 4))
	L.append(_m("c8_4", "The Palace", "asha", ["c8_3"], 34, "Go. We're all with you.", [
		["goto", "p:palace:front", "Enter the Government Palace grounds"],
		["fight", "soldier", 6, ["rifle", "smg"], "p:palace", "Fight Varga's guards"],
		["photo", "p:palace:stash", "Photograph Varga's deal with the buyers"],
	], 2500, 6))
	L.append(_m("c8_5", "Varga Runs", "asha", ["c8_4"], 35, "He's running! Don't let him get to the airport!", [
		["chase", "sports", "p:palace", "hw_e", "Chase Minister Varga across the island"],
		["fight", "soldier", 3, ["pistol", "rifle"], "hw_e", "Take down his bodyguards"],
		["talk", "varga", "Do you know who I am?!"],
		["talk", "asha", "Minister Varga, you're under arrest."],
	], 3000, 8))
	L.append(_m("c8_6", "Headlines", "sam", ["c8_5"], 35, "You're on TV!! The whole island knows your name!", [
		["goto", "cafe", "Meet everyone at the café"],
		["talk", "sam", "Minister Varga arrested, the machine destroyed, the island saved. By MY cousin."],
		["talk", "marco", "And Marco's garage is now 100% legal. Mostly."],
		["memory", "You saved the island"],
	], 2000, 10))
	L.append(_m("c8_7", "A New Life", "sam", ["c8_6"], 36, "Now what? Open a business with me?", [
		["talk", "sam", "With your reward money we could run something. Your choice."],
		["choice", "What business will you own?", [["Marco's garage (car income)", "biz_garage"], ["Sam's café (food income)", "biz_cafe"], ["A club (party income)", "biz_club"]]],
		["pay", 2000, "Your share of the business"],
		["talk", "sam", "It's settled! You'll get a share every day. And this island? It's home now."],
		["outfit", "champion"],
		["trophy", "story_done"],
	], 5000, 10))
	return L


# ================================================================ 2. THE ISLAND CHALLENGE

static func challenge() -> Array:
	var L: Array = []
	var ex := {"kind": "challenge"}
	L.append(_m("ic_0", "The Island Challenge", "maya", [], 3, "Hi! I'm Maya, host of the Island Challenge — eight events, every corner of the island. Sign up at the park!", [
		["goto", "park", "Sign up at the park"],
		["talk", "maya", "Welcome, {name}! Eight events. Mountains, sea, desert, snow, mud. Your rival: Zane. Three-time champion."],
		["talk", "zane", "Don't take it personally when I win."],
		["know", "zane"],
		["outfit", "trek"],
	], 200, 2, ex))
	L.append(_m("ic_1", "Event 1: Mountain Trek", "maya", ["ic_0"], 4, "Event 1: a group trek to the top of Radio Tower Hill. Teams of two!", [
		["goto", "p:radio:front", "Meet your trek partner at the foot of Radio Tower Hill"],
		["escort", "tara", "p:radio", "Trek to the summit with Tara (stay together)"],
		["talk", "tara", "Ow! My ankle... I can walk, but slowly."],
		["choice", "Tara's hurt. What do you do?", [["Help her to the top together", "ic_team"], ["Go ahead alone to win", "ic_solo"]]],
		["if", "ic_team", "team"],
		["bye", "tara"],
		["talk", "maya", "Fastest time! But you left your partner behind..."],
		["jump", "end"],
		["label", "team"],
		["talk", "maya", "Not the fastest, but you finished together. The crowd loves you."],
		["label", "end"],
		["trophy", "trek_done"],
	], 400, 3, ex))
	L.append(_m("ic_2", "Event 2: Swim Race", "maya", ["ic_1"], 6, "Event 2: swim race at Sunny Bay!", [
		["goto", "beach:Sunny Bay", "Go to the beach at Sunny Bay"],
		["outfit", "swim"],
		["race", "swim", ["sea:Sunny Bay", "beach:Sunny Bay+40,0", "beach:Sunny Bay"], "Swim the course before Zane", 2.6],
		["talk", "zane", "Lucky current. Enjoy it."],
	], 500, 3, ex))
	L.append(_m("ic_3", "Event 3: Desert Rally", "maya", ["ic_2"], 8, "Event 3: the desert rally around Dune Rock!", [
		["goto", "v:Dune Rock", "Go to Dune Rock"],
		["outfit", "rally"],
		["car", "dirtbike", "v:Dune Rock+10,0"],
		["getin", "Get on your rally bike"],
		["race", "dirtbike", ["v:Dune Rock+80,40", "p:echocave", "v:Oasis Springs", "v:Dune Rock"], "Win the desert rally", 15.0],
	], 700, 3, ex))
	L.append(_m("ic_4", "Event 4: Orienteering", "maya", ["ic_3"], 10, "Event 4: find the checkpoints around the Temple Ruins. Map only!", [
		["goto", "p:ruins:front", "Go to the Temple Ruins"],
		["collect", "p:ruins", 5, "Find all 5 checkpoint flags"],
		["talk", "zane", "Psst. I know where the last flag is. Split the win?"],
		["choice", "Zane offers to cheat together.", [["No way. Win it fair.", "ic_fair"], ["Deal.", "ic_cheat"]]],
	], 600, 2, ex))
	L.append(_m("ic_5", "Event 5: Snow Survival", "maya", ["ic_4"], 12, "Event 5: survival race to Frostpeak Lodge. Rest at the campsite!", [
		["outfit", "ski"],
		["goto", "p:camp2", "Reach the Snowline Campsite"],
		["hour", 6.0, 12.0, "Rest until morning"],
		["race", "run", ["v:Frostpeak Lodge"], "Run to Frostpeak Lodge before Zane", 4.5],
	], 700, 3, ex))
	L.append(_m("ic_6", "Event 6: Mudpit Championship", "maya", ["ic_5"], 14, "Event 6: dirt bikes at the Mudpit Offroad Park!", [
		["goto", "p:mudpit", "Go to the Mudpit Offroad Park"],
		["car", "dirtbike", "p:mudpit+-30,18"],
		["getin", "Get on a dirt bike"],
		["race", "dirtbike", ["p:mudpit+35,0", "p:mudpit+0,20", "p:mudpit+-35,0", "p:mudpit+0,-20", "p:mudpit+35,0"], "Win the mudpit race", 12.0],
		["talk", "zane", "Ugh. Mud everywhere."],
	], 800, 3, ex))
	L.append(_m("ic_7", "Event 7: Photo Hunt", "maya", ["ic_6"], 16, "Event 7: helicopter photo hunt! Take a heli from the hospital roof.", [
		["photo", "p:wreck", "Photograph Shipwreck Beach from above (or land nearby)"],
		["photo", "p:lab:front", "Photograph Nova Research Lab"],
		["photo", "p:observatory", "Photograph Starview Observatory"],
		["talk", "maya", "Amazing shots! And... you found something at the wreck? A chest?"],
		["choice", "You found a hidden treasure chest at the wreck. What do you do with it?", [["Keep it all", "ic_keep"], ["Share it with your team", "ic_share"], ["Give it to the villages", "ic_give"]]],
	], 700, 3, ex))
	L.append(_m("ic_8", "Finale: Island Triathlon", "maya", ["ic_7"], 18, "The finale: swim, bike, run around the island!", [
		["outfit", "marathon"],
		["goto", "beach:Harbor Point", "Start at Harbor Point beach"],
		["race", "swim", ["sea:Harbor Point", "beach:Harbor Point+40,0"], "Swim leg", 2.7],
		["car", "bike", "beach:Harbor Point+45,6"],
		["getin", "Get on the bike"],
		["race", "bike", ["v:Sunny Bay", "v:Lighthouse Point"], "Bike leg", 19.0],
		["race", "run", ["v:Lighthouse Point+0,-60", "v:Lighthouse Point+30,-120"], "Run leg to the finish!", 5.0],
	], 1500, 5, ex))
	# Four endings, decided by your choices.
	L.append(_m("ic_end_disgraced", "Ending: Disgraced", "maya", ["ic_8"], 18, "We need to talk about the orienteering event...", [
		["talk", "maya", "Zane confessed you two cheated. Your title is gone, {name}."],
		["talk", "zane", "Sorry. Couldn't live with it. Maybe win it back next season?"],
		["memory", "Island Challenge: disgraced (cheated)"],
		["trophy", "ending_disgraced"],
	], 0, -5, {"kind": "challenge", "need": ["ic_cheat"]}))
	L.append(_m("ic_end_fortune", "Ending: Fortune", "maya", ["ic_8"], 18, "You won — and you're rich!", [
		["talk", "maya", "Champion of the Island Challenge! And the treasure... all yours."],
		["talk", "tara", "Congratulations. We'll see you around, I guess."],
		["memory", "Island Challenge: champion, rich but alone"],
		["trophy", "ending_fortune"],
	], 20000, 2, {"kind": "challenge", "need": ["!ic_cheat", "ic_keep"]}))
	L.append(_m("ic_end_guardian", "Ending: Guardian", "maya", ["ic_8"], 18, "The villages are throwing you a party!", [
		["talk", "maya", "Champion! And you gave the treasure to the villages. Pinewood got a school, Oasis Springs a well."],
		["talk", "meera", "My {grandchild}, the hero of the island!"],
		["memory", "Island Challenge: Guardian of the island"],
		["outfit", "champion"],
		["trophy", "ending_guardian"],
	], 3000, 25, {"kind": "challenge", "need": ["!ic_cheat", "ic_give"]}))
	L.append(_m("ic_end_legend", "Ending: Legend", "maya", ["ic_8"], 18, "Ceremony at the park!", [
		["goto", "park", "Go to the ceremony at the park"],
		["talk", "maya", "Champion of the Island Challenge — and you shared it with your team. A legend!"],
		["talk", "zane", "Okay. You're better. Rematch next year?"],
		["memory", "Island Challenge: Legend"],
		["outfit", "champion"],
		["trophy", "ending_legend"],
	], 8000, 15, {"kind": "challenge", "need": ["!ic_cheat", "ic_share"]}))
	return L


# ================================================================ 3. PEOPLE STORIES

static func people_stories() -> Array:
	var L: Array = []
	var ex := {"kind": "people"}
	# Best friend: Rohan
	L.append(_m("bf_1", "Old Friend", "rohan", ["c1_3"], 2, "{Bro}! It's Rohan. Heard you moved here! Pub, now!", [
		["goto", "pub", "Meet Rohan at the pub"],
		["talk", "rohan", "Look at you, island life! I've been here two years. Let me show you the good spots."],
		["know", "rohan"],
		["close", "rohan", 20],
	], 100, 1, ex))
	L.append(_m("bf_2", "Road Trip", "rohan", ["bf_1"], 5, "Road trip! Whole island, one day. You drive.", [
		["escort", "rohan", "v:Oasis Springs", "Drive Rohan to Oasis Springs"],
		["escort", "rohan", "v:Frostpeak Lodge", "Then up to Frostpeak Lodge"],
		["escort", "rohan", "v:Sunny Bay", "And down to Sunny Bay for sunset"],
		["moment", "rohan", "high_five"],
		["memory", "Road trip round the island with Rohan"],
		["bye", "rohan"],
	], 300, 3, ex))
	L.append(_m("bf_3", "Lost Job", "rohan", ["bf_2"], 8, "I got fired. Can we talk?", [
		["goto", "park", "Meet Rohan at the park"],
		["talk", "rohan", "Fired. No warning. What do I do now?"],
		["choice", "How do you help?", [["Ask Marco to hire him", "rohan_garage"], ["Help him start his own food stall", "rohan_stall"]]],
		["talk", "rohan", "You're the best, you know that?"],
		["close", "rohan", 15],
	], 0, 3, ex))
	L.append(_m("bf_4", "The Big Fight", "rohan", ["bf_3"], 11, "You've been ignoring me. Real friends show up.", [
		["goto", "pub", "Find Rohan at the pub"],
		["talk", "rohan", "You're always busy with gangs, detectives, races. Where were you when I needed you?"],
		["choice", "What do you say?", [["You're right. I'm sorry.", "rohan_sorry"], ["I've had a lot going on!", "rohan_proud"]]],
		["if", "rohan_sorry", "ok"],
		["talk", "rohan", "...Whatever. Call me when you remember who your friends are."],
		["close", "rohan", -10],
		["jump", "end"],
		["label", "ok"],
		["talk", "rohan", "Okay. Okay. Come here."],
		["moment", "rohan", "hug"],
		["label", "end"],
	], 0, 1, ex))
	L.append(_m("bf_5", "Rohan's Wedding", "rohan", ["bf_4"], 15, "Big news: I'm getting married! And you're my best friend. Be there?", [
		["outfit", "wedding"],
		["goto", "v:Lighthouse Point", "Go to Rohan's wedding at the lighthouse"],
		["talk", "rohan", "I wouldn't be here without you. To my best friend!"],
		["moment", "rohan", "hug"],
		["memory", "Stood by Rohan at his wedding"],
		["bye", "rohan"],
	], 500, 5, ex))
	# Rohan and Meena's baby: you're the godparent. Not straight after the
	# wedding: newlywed life first, then the news, then the bump grows over the
	# missions (flags meena_bump1..3: small, showing, big).
	var home := "v:Lighthouse Point"
	L.append(_m("rb_0", "Newlyweds", "meena", ["bf_5"], 20, "Housewarming at our place! Come see what married life looks like (mostly boxes).", [
		["goto", home, "Go to Rohan and Meena's housewarming at Lighthouse Point"],
		["know", "meena"],
		["scene", "rb_newlyweds", "rohan", []],
		["close", "rohan", 4], ["close", "meena", 6],
		["memory", "Rohan and Meena's first dance in their new home"],
	], 0, 1, ex))
	L.append(_m("rb_1", "Big News", "rohan", ["rb_0"], 32, "Pub tonight? Meena and I have something to tell you!", [
		["goto", "pub", "Meet Rohan and Meena at the pub"],
		["know", "meena"],
		["scene", "baby_news", "rohan", []],
		["flag", "meena_pregnant"],
		["close", "rohan", 5], ["close", "meena", 10],
		["memory", "Rohan and Meena are having a baby - and asked me to be godparent"],
	], 0, 1, ex))
	L.append(_m("rb_2", "First Scan", "meena", ["rb_1"], 36, "Our first scan is today! Rohan's nervous. Come hold his hand?", [
		["goto", "hospital", "Meet Rohan and Meena at the hospital"],
		["flag", "meena_bump1"],
		["scene", "baby_scan", "meena", []],
		["memory", "Heard the baby's heartbeat at the first scan"],
	], 0, 1, ex))
	L.append(_m("rb_2b", "The Bump", "meena", ["rb_2"], 44, "It's official, I have a BUMP! Beach walk? Rohan wants a photo every week.", [
		["flag", "meena_bump2"],
		["goto", "beach:Sunny Bay", "Meet Rohan and Meena at Sunny Bay"],
		["scene", "rb_bump", "meena", []],
		["close", "meena", 5],
		["memory", "Took the first bump photo of Meena at Sunny Bay"],
	], 0, 1, ex))
	L.append(_m("rb_3", "Maternity Shopping", "meena", ["rb_2b"], 49, "Nothing fits any more! Shopping trip? Rohan says everything looks 'fine'.", [
		["goto", "clothes", "Meet Meena at Threads Clothing"],
		["scene", "baby_shop", "meena", []],
		["close", "meena", 5],
		["memory", "Helped Meena pick maternity clothes"],
	], 0, 1, ex))
	L.append(_m("rb_3b", "Baby Shower", "rohan", ["rb_3"], 55, "Baby shower this afternoon! Music, cake, too many tiny socks. Don't be late!", [
		["flag", "meena_bump3"],
		["goto", home, "Go to the baby shower at Lighthouse Point"],
		["scene", "rb_shower", "meena", []],
		["close", "rohan", 4], ["close", "meena", 6],
		["memory", "Danced at Meena's baby shower"],
	], 0, 2, ex))
	L.append(_m("rb_4", "The Nursery", "rohan", ["rb_3b"], 59, "Crib arrived. Two hundred screws. Help!", [
		["goto", home, "Go to Rohan and Meena's at Lighthouse Point"],
		["scene", "baby_nursery", "rohan", []],
		["close", "rohan", 5],
		["memory", "Built the nursery crib with Rohan"],
	], 50, 1, ex))
	L.append(_m("rb_5", "Cravings", "meena", ["rb_4"], 63, "Rohan's at work and I NEED pickles and ice cream. Please?", [
		["pay", 12, "Pickles and ice cream"],
		["goto", home, "Take snacks to Meena at Lighthouse Point"],
		["scene", "baby_care", "meena", []],
		["close", "meena", 6],
		["memory", "Pickles and ice cream for Meena"],
	], 0, 1, ex))
	L.append(_m("rb_6", "It's Time!", "rohan", ["rb_5"], 68, "IT'S TIME! My car won't start! Get Meena to the hospital, I'll meet you there!", [
		["escort", "meena", "hospital", "Rush Meena to the hospital"],
		["scene", "baby_birth", "meena", []],
		["flag", "baby_born"],
		["close", "rohan", 10], ["close", "meena", 10],
		["memory", "Baby Asha was born - and I drove Meena to the hospital"],
	], 200, 3, ex))
	L.append(_m("rb_7", "Nappy School", "meena", ["rb_6"], 70, "Lesson one for the godparent: nappies. Come over!", [
		["goto", home, "Go to Lighthouse Point"],
		["scene", "baby_nappy", "meena", []],
		["memory", "Nappy lesson with baby Asha"],
	], 0, 1, ex))
	L.append(_m("rb_8", "Bath Time", "meena", ["rb_7"], 72, "Asha's first proper bath! Bring a towel, it gets splashy.", [
		["goto", home, "Go to Lighthouse Point"],
		["scene", "baby_bath", "meena", []],
		["memory", "Asha's first bath - everyone got wet"],
	], 0, 1, ex))
	L.append(_m("rb_9", "Night Shift", "rohan", ["rb_8"], 74, "We haven't slept in days. Keep me awake while Meena feeds her?", [
		["hour", 20.0, 2.0, "Wait for the evening"],
		["goto", home, "Go to Lighthouse Point"],
		["scene", "baby_feed", "rohan", []],
		["close", "rohan", 5],
		["memory", "A night shift with Rohan, new dad"],
	], 0, 1, ex))
	L.append(_m("rb_10", "Godparent", "rohan", ["rb_9"], 78, "Naming day at the lighthouse, sunset. You're holding her!", [
		["goto", home, "Go to the lighthouse at sunset"],
		["scene", "godparent", "rohan", []],
		["close", "rohan", 10], ["close", "meena", 10],
		["memory", "Became Asha's godparent"],
	], 300, 3, ex))
	# Friends gang: Priya, Kabir, Tara
	L.append(_m("fg_1", "The Gang", "rohan", ["bf_1"], 3, "Meet my friends! Beach tonight.", [
		["goto", "beach:Sunny Bay", "Go to the beach at Sunny Bay"],
		["talk", "priya", "So YOU'RE the famous {name}. Rohan never shuts up about you."],
		["talk", "kabir", "Welcome to the crew. Rule one: Kabir always wins at cards."],
		["talk", "tara", "Rule two: Kabir always cheats at cards."],
		["know", "priya"],
		["know", "kabir"],
		["know", "tara"],
	], 100, 2, ex))
	L.append(_m("fg_2", "Movie Marathon", "priya", ["fg_1"], 5, "Movie marathon at the mall! Starlight Cinema!", [
		["goto", "mall", "Meet the gang at the Wildmap Mall"],
		["talk", "priya", "Three movies. Snacks are on Kabir."],
		["talk", "kabir", "Since when?!"],
		["memory", "Movie marathon with the gang"],
		["close", "priya", 10],
	], 100, 2, ex))
	L.append(_m("fg_3", "Beach Party", "tara", ["fg_2"], 7, "Beach party, Sunny Bay, tonight. Bring your moves.", [
		["hour", 19.0, 2.0, "Wait for the evening"],
		["goto", "beach:Sunny Bay", "Go to the beach party"],
		["talk", "tara", "Dance-off! Use your MOVES."],
		["memory", "Beach party at Sunny Bay"],
		["close", "tara", 10],
	], 150, 3, ex))
	L.append(_m("fg_4", "Ghost Story", "kabir", ["fg_3"], 9, "Camping trip! Pine Hollow Campsite. Bring marshmallows.", [
		["goto", "p:camp1", "Go to Pine Hollow Campsite"],
		["talk", "kabir", "...and the ghost still walks the Temple Ruins at night, looking for her lost locket..."],
		["talk", "priya", "Kabir, stop! Wait — what was that noise?!"],
		["talk", "tara", "It's Rohan with the marshmallows. Calm down."],
		["memory", "Ghost stories at the campsite"],
		["close", "kabir", 10],
	], 100, 2, ex))
	L.append(_m("fg_5", "Prank Gone Wrong", "kabir", ["fg_4"], 11, "Help me prank Rohan. What could go wrong?", [
		["collect", "park", 3, "Grab the balloons Kabir hid in the park"],
		["talk", "kabir", "Oops. Those were water balloons. And that was a police officer."],
		["wanted", 1],
		["escape", "Run!"],
		["talk", "kabir", "Best day ever."],
	], 100, 1, ex))
	L.append(_m("fg_6", "Peak Bagging", "tara", ["fg_5"], 13, "Group trek! Radio Tower Hill summit, all of us.", [
		["escort", "tara", "p:radio", "Trek to the summit with Tara"],
		["photo", "p:radio", "Take a group photo at the top"],
		["memory", "Group trek to the top of Radio Tower Hill"],
		["bye", "tara"],
	], 200, 3, ex))
	# Relatives
	L.append(_m("sam_1", "Sam's Dream", "sam", ["c1_8"], 6, "Can I tell you a secret? I want to open my own café.", [
		["goto", "cafe", "Meet Sam at the café"],
		["talk", "sam", "I've been saving for years. I just need $2,000 more for the equipment."],
		["choice", "Help Sam?", [["Give Sam $2,000", "sam_paid", 2000], ["Help Sam earn it with deliveries", "sam_work"]]],
		["if", "sam_paid", "paid"],
		["car", "van", "cafe+8,0"],
		["getin", "Take the delivery van"],
		["deliver", "v:Greenfield", "Deliver the catering order to Greenfield"],
		["jump", "end"],
		["label", "paid"],
		["label", "end"],
		["talk", "sam", "SAM'S CAFÉ is happening!! You're the best cousin in the world."],
		["close", "sam", 20],
	], 0, 4, ex))
	L.append(_m("sam_2", "Sam's First Car", "sam", ["sam_1"], 10, "I passed my driving test! Help me pick a car?", [
		["escort", "sam", "garage", "Take Sam to Marco's garage"],
		["talk", "marco", "For family? Special price."],
		["talk", "sam", "It's tiny and it's mine and I love it."],
		["memory", "Helped Sam buy her first car"],
		["bye", "sam"],
	], 200, 2, ex))
	L.append(_m("meera_1", "Harvest", "meera", ["c1_6"], 4, "Harvest time! Your grandma needs strong hands.", [
		["goto", "v:Millbrook", "Go to Grandma's farm in Millbrook"],
		["collect", "v:Millbrook", 6, "Gather the hay bales"],
		["talk", "meera", "Good {child} of my {child}! Now eat. You're thin."],
		["close", "meera", 15],
	], 200, 3, ex))
	L.append(_m("meera_2", "The Photo Album", "meera", ["meera_1"], 9, "I found my old photo album. These places... I'd love to see them again.", [
		["goto", "v:Millbrook", "Visit Grandma"],
		["talk", "meera", "This is me at the lighthouse, 1975. And here, the old mine. And the observatory, on my honeymoon!"],
		["photo", "v:Lighthouse Point", "Photograph the lighthouse for Grandma"],
		["photo", "p:mine:front", "Photograph the old mine"],
		["photo", "p:observatory", "Photograph the observatory"],
		["goto", "v:Millbrook", "Show Grandma the new photos"],
		["talk", "meera", "Oh... it's all still there. Thank you, my dear."],
		["memory", "Grandma's photo album trip"],
		["close", "meera", 20],
	], 500, 5, ex))
	L.append(_m("anya_1", "Little Sister", "sam", ["c2_4"], 7, "Surprise! Your little sister Anya is visiting! Pick her up at Harbor Point.", [
		["goto", "v:Harbor Point", "Pick up Anya at Harbor Point"],
		["talk", "anya", "{name}!!! I missed you! Is it true you drive fast cars now?"],
		["know", "anya"],
		["escort", "anya", "home", "Take Anya home (drive carefully!)"],
		["close", "anya", 15],
	], 100, 2, ex))
	L.append(_m("anya_2", "School Project", "anya", ["anya_1"], 8, "I need photos of the island for my school project!", [
		["escort", "anya", "v:Pinewood", "Take Anya to the forest"],
		["photo", "v:Pinewood", "Photograph the forest"],
		["escort", "anya", "beach:Sunny Bay", "And the beach"],
		["photo", "beach:Sunny Bay", "Photograph the beach"],
		["talk", "anya", "I'm going to get an A+!"],
		["bye", "anya"],
	], 100, 2, ex))
	L.append(_m("anya_3", "Fair Day", "anya", ["anya_2"], 10, "Can we go to the mall? Please please please?", [
		["escort", "anya", "mall", "Take Anya to the mall"],
		["fight", "gang", 2, ["fist"], "mall+0,15", "Two thugs are bothering Anya — protect her"],
		["talk", "anya", "You're the coolest {sibling} ever."],
		["memory", "Kept Anya safe at the mall"],
		["bye", "anya"],
	], 150, 3, ex))
	L.append(_m("dev_1", "Gone Fishing", "dev", ["c4_2"], 16, "Fancy a day on the pier? Fish don't catch themselves.", [
		["goto", "v:Harbor Point+10,10", "Meet Uncle Dev on the pier"],
		["talk", "dev", "Patience, {name}. Watch the line. Tap FISH at the end of any pier."],
		["memory", "Fishing with Uncle Dev"],
		["close", "dev", 10],
	], 100, 2, ex))
	# Partner arcs, for whoever you date.
	for id in ["riya", "zoe", "nisha", "elena", "aarav", "leo", "daniel", "vikram", "sofia", "jade", "luna", "kai", "marcus", "adrian"]:
		L.append_array(_partner_arc(id))
	# The one trip off the island: a family party on the mainland, by plane.
	L.append(_m("flight_home", "Family Calling", "sam", ["c2_9"], 10, "{name}! Auntie's turning 60 on the mainland this weekend and she wants us BOTH there. I got you a plane ticket. Meet me at the airport!", [
		["goto", "airport", "Go to Wildmap Airport and check in"],
		["scene", "airport_depart", "", []],
		["scene", "plane_flight", "", []],
		["scene", "mainland_visit", "", []],
		["days", 2],
		["scene", "plane_flight", "", [[-1, "Sunday evening. The flight back."], [-1, "Below the wing, the island glows green and gold."], [0, "Home."]]],
		["flag", "flight_done"],
		["memory", "Flew to the mainland for Auntie's 60th, then came home"],
	], 300, 2, {"kind": "people"}))
	return L


static func _partner_arc(id: String) -> Array:
	var ex := {"kind": "people", "partner": true}
	var L: Array = []
	L.append(_m(id + "_p1", "Meet the Family", id, [], 0, "My parents want to meet you. Dinner at the café? Dress nice!", [
		["goto", "cafe", "Go to dinner at the café"],
		["talk", id, "Mum, Dad, this is {name}. Be nice."],
		["choice", "Her/his parents ask what you do.", [["Tell the truth", "fam_truth"], ["Say you're a businessperson", "fam_lie"]]],
		["talk", id, "They liked you! Well... mostly."],
		["close", id, 10],
		["memory", "Met the family"],
	], 0, 2, ex.merged({"close": 75})))
	L.append(_m(id + "_p2", "The Ex", id, [id + "_p1"], 0, "My ex is in town and won't leave me alone. Can you come?", [
		["goto", "mall", "Meet at the mall"],
		["talk", id, "That's them. Just... be cool."],
		["choice", "The ex starts trouble.", [["Stay calm and walk away together", "ex_calm"], ["Stand up to them", "ex_fight"]]],
		["if", "ex_calm", "calm"],
		["fight", "gang", 1, ["fist"], "mall+0,10", "The ex swings first"],
		["label", "calm"],
		["talk", id, "Thank you for being there."],
		["moment", id, "hug"],
		["close", id, 10],
	], 0, 1, ex.merged({"close": 80})))
	L.append(_m(id + "_p3", "Anniversary", id, [id + "_p2"], 0, "Do you know what day it is soon? 😏", [
		["goto", "mall", "Buy a gift at the mall"],
		["pay", 150, "Jewellery"],
		["gift", "jewellery", 1],
		["hour", 18.0, 23.0, "Wait for the evening"],
		["escort", id, "beach:Sunny Bay", "Take them to the beach at sunset"],
		["moment", id, "kiss"],
		["memory", "Anniversary on the beach"],
		["close", id, 15],
	], 0, 2, ex.merged({"close": 85})))
	L.append(_m(id + "_p4", "The Proposal", id, [id + "_p3"], 0, "Can we go somewhere special tonight?", [
		["goto", "mall", "Pick up a ring at the mall first"],
		["pay", 500, "Engagement ring"],
		["hour", 20.0, 4.0, "Wait for night"],
		["escort", id, "p:observatory", "Take them stargazing at Starview Observatory"],
		["choice", "Under the stars...", [["Propose", "proposed"], ["Just enjoy the stars", "not_yet"]]],
		["if", "not_yet", "stars"],
		["talk", id, "YES! A thousand times yes!"],
		["moment", id, "kiss"],
		["memory", "Engaged under the stars"],
		["jump", "end"],
		["label", "stars"],
		["moment", id, "hug"],
		["label", "end"],
	], 0, 3, ex.merged({"close": 92})))
	L.append(_m(id + "_p5", "The Wedding", id, [id + "_p4"], 0, "Everything's ready. Lighthouse Point, tomorrow!", [
		["pay", 300, "Wedding outfit"],
		["outfit", "wedding"],
		["goto", "v:Lighthouse Point", "Go to your wedding at the lighthouse"],
		["talk", "sam", "Don't cry. Don't cry. I'm crying."],
		["moment", id, "kiss"],
		["moment", id, "slow_dance"],
		["memory", "Your wedding at Lighthouse Point"],
		["trophy", "married"],
	], 1000, 10, ex.merged({"close": 95, "need": ["proposed"]})))
	return L


# ================================================================ 4. RANDOM MINI STORIES

const MINI := [
	["lost_dog", "Lost Dog", "Our dog ran off into the forest near {v}! Please help!", "forest"],
	["hiker", "Stranded Hiker", "My friend is stuck on the hill near {v} and can't get down!", "any"],
	["bus", "Broken-down Bus", "Our tour bus broke down near {v}. Can you drive us to town?", "any"],
	["horse", "Runaway Horse", "Our horse bolted from the farm at {v}!", "farm"],
	["wedding_driver", "Wedding Driver", "Our wedding driver didn't show up! We're at {v}!", "any"],
	["boat", "Boat Adrift", "My boat drifted out from {v}! My fishing gear!", "coast"],
	["kite", "Kite on the Roof", "My kite is stuck on a roof in {v}...", "any"],
	["guitar", "Stolen Guitar", "Someone stole my guitar while I was busking at {v}!", "any"],
	["letter", "Mystery Letter", "A letter with no name: 'Something is buried near {v}.'", "any"],
	["lighthouse", "Last Wish", "My grandfather wants to see the lighthouse one last time. We're at {v}.", "any"],
	["stall", "Rush Hour", "The food stall at {v} is swamped! Help me deliver orders?", "any"],
	["stakeout", "Stakeout", "Someone's been stealing from the shops in {v}. Tail their car - quietly.", "any"],
	["hot_car", "Hot Wheels", "Long story, but this car is 'borrowed' and the cops are on it. Get it to {v}!", "any"],
	["igloo", "Snowed In", "We're snowed in at {v}! Supplies are buried!", "snow"],
	["water", "Water Run", "The village of {v} is out of water. Can you bring some?", "desert"],
	["ghost", "Ghost Lights", "Strange lights at the Temple Ruins every night... Investigate?", "ruins"],
	["racer", "Street Racer", "Think you're fast? Race me from {v}.", "any"],
	["wallet", "Lost Wallet", "I lost my wallet somewhere in {v}!", "any"],
	["cleanup", "Beach Cleanup", "The beach at {v} is a mess. Help clean up?", "coast"],
	["birthday", "Birthday Surprise", "It's my friend's birthday! Help me collect the party stuff in {v}?", "any"],
	["stunt", "Stunt Driver", "Film crew at {v} needs a stunt driver. Interested?", "any"],
	["fireworks", "Festival Fireworks", "Help set up the festival fireworks at {v}!", "any"],
]


static func mini_story(rng: RandomNumberGenerator, story, force_key := "", force_v := {}) -> Variant:
	var t = story.main.terrain
	var pick: Array = MINI[rng.randi() % MINI.size()]
	if force_key != "":
		for mp in MINI:
			if mp[0] == force_key:
				pick = mp
	var key: String = pick[0]
	var want: String = pick[3]
	var vs: Array = []
	for v in t.villages:
		var b: String = v.biome
		if want == "any" or want == b or (want == "coast" and v.kind == "port") or (want == "ruins"):
			vs.append(v)
	if vs.is_empty():
		vs = t.villages
	# Prefer somewhere not too far away.
	var pp: Vector3 = story.main.player.global_position
	vs.sort_custom(func(a, b): return Vector2(a.pos.x - pp.x, a.pos.y - pp.z).length() < Vector2(b.pos.x - pp.x, b.pos.y - pp.z).length())
	var v: Dictionary = vs[rng.randi() % mini(3, vs.size())] if force_v.is_empty() else force_v
	var va: String = "v:" + v.name
	var other: Dictionary = t.villages[rng.randi() % t.villages.size()]
	var oa: String = "v:" + other.name
	var giver: String = ["priya", "kabir", "tara", "rohan", "sam", "dev"][rng.randi() % 6]
	var msg: String = String(pick[2]).replace("{v}", v.name)
	var steps: Array = []
	var money := rng.randi_range(150, 600)
	match key:
		"lost_dog":
			steps = [["goto", va, "Go to %s" % v.name], ["collect", va + "+40,30", 1, "Find the dog"], ["goto", va, "Walk the dog home"]]
		"hiker":
			steps = [["goto", va + "+60,-60", "Reach the hiker"], ["talk", "", "\"Thank goodness! My leg's bad.\""], ["goto", va, "Help them down to %s" % v.name]]
		"bus":
			steps = [["goto", va, "Go to the bus at %s" % v.name], ["car", "bus", va + "+12,0"], ["getin", "Drive the bus"], ["deliver", "park", "Drive the tourists to the city"]]
		"horse":
			steps = [["goto", va, "Go to %s" % v.name], ["collect", va + "+80,-40", 1, "Catch the horse"], ["goto", va, "Lead it home"]]
		"stakeout":
			steps = [["car", "sedan", va + "+14,0"], ["getin", "Get in the car"],
				["follow", "van", va + "+40,0", oa, "Tail the van without being seen (not too close, not too far)"],
				["talk", "", "\"Got them. The police can take it from here.\""]]
		"hot_car":
			steps = [["car", "sports", "park+20,0"], ["getin", "Get in the 'borrowed' car"], ["wanted", 2],
				["roadblock", va], ["drive", va, "Get the car to %s" % v.name], ["escape", "Lose the police"]]
		"wedding_driver":
			steps = [["car", "convertible", va + "+10,0"], ["getin", "Get in the wedding car"], ["drive", "v:Lighthouse Point", "Drive the couple to Lighthouse Point"]]
		"boat":
			steps = [["goto", "beach:" + v.name, "Get to the beach"], ["swim", "sea:" + v.name, "Swim out to the boat"], ["collect", "beach:" + v.name, 2, "Bring the gear ashore"]]
		"kite":
			steps = [["goto", va, "Go to %s" % v.name], ["collect", va + "+8,8", 1, "Climb up and grab the kite"]]
		"guitar":
			steps = [["goto", va, "Go to %s" % v.name], ["fight", "gang", 2, ["fist", "bat"], va + "+20,0", "Get the guitar back from the thieves"]]
		"letter":
			steps = [["goto", va, "Go to %s" % v.name], ["collect", va + "+50,50", 1, "Dig up the buried box"], ["choice", "Inside: old coins and a note: 'For whoever needs it most.'", [["Keep it", "mini_keep"], ["Give it to the village", "mini_give"]]]]
		"lighthouse":
			steps = [["goto", va, "Pick up the old man at %s" % v.name], ["goto", "v:Lighthouse Point", "Drive him to the lighthouse"], ["talk", "", "\"Fifty years... it hasn't changed. Thank you.\""]]
		"stall":
			steps = [["goto", va, "Go to the food stall at %s" % v.name], ["collect", va, 4, "Deliver orders around the village"]]
		"igloo":
			steps = [["goto", va, "Go to %s" % v.name], ["collect", va, 4, "Dig out the supplies"]]
		"water":
			steps = [["car", "truck", va + "+15,0"], ["getin", "Take the water truck"], ["deliver", oa, "Bring water to %s" % other.name]]
		"ghost":
			steps = [["hour", 21.0, 4.0, "Wait for night"], ["goto", "p:ruins", "Go to the Temple Ruins"], ["collect", "p:ruins", 3, "Follow the lights"], ["talk", "", "It's just fireflies... and a lost locket. Kabir's ghost story was true?!"]]
		"racer":
			steps = [["car", "sports", va + "+10,0"], ["getin", "Get in the car"], ["race", "sports", [oa], "Beat the street racer to %s" % other.name, 16.0]]
		"wallet":
			steps = [["collect", va, 1, "Find the wallet in %s" % v.name], ["goto", va, "Return it"]]
		"cleanup":
			steps = [["goto", "beach:" + v.name, "Go to the beach"], ["collect", "beach:" + v.name, 6, "Pick up the litter"]]
		"birthday":
			steps = [["collect", va, 3, "Collect the party stuff"], ["goto", "pub", "Bring it to the pub"]]
		"stunt":
			steps = [["car", "muscle", va + "+10,0"], ["getin", "Get in the stunt car"], ["drive", oa, "Drive fast to %s for the chase scene" % other.name], ["wanted", 1], ["escape", "Lose the 'police' (they're actors... right?)"]]
		"fireworks":
			steps = [["hour", 19.0, 23.0, "Wait for the evening"], ["collect", va, 4, "Set up the fireworks"], ["talk", "", "BOOM! The sky lights up over %s." % v.name]]
	return {"id": "mini_%s_%d" % [key, rng.randi()], "title": pick[1], "giver": giver, "msg": msg, "steps": steps,
		"kind": "mini", "reward": {"money": money, "rep": 2}, "repeat": false}


# ================================================================ OUTFITS & TROPHIES

# Avatar index sets (see avatar.gd); "f" is used for female characters if given.
const OUTFITS := {
	"trek": {"name": "Trekking gear", "look": {"top": 3, "shirt": 7, "bottom": 3, "pants": 3, "shoe": 1, "shoes": 2, "hat": 1, "hatc": 6, "backpack": 1}},
	"swim": {"name": "Swimwear", "look": {"top": 9, "shirt": 8, "bottom": 5, "pants": 1, "shoe": 2, "hat": 0, "backpack": 0}},
	"wetsuit": {"name": "Wetsuit", "look": {"top": 10, "bottom": 0, "shoe": 2, "hat": 0}},
	"rally": {"name": "Rally suit", "look": {"top": 3, "shirt": 1, "bottom": 0, "pants": 2, "shoe": 1, "hat": 5, "hatc": 0}},
	"ski": {"name": "Ski jacket", "look": {"top": 11, "shirt": 1, "bottom": 0, "pants": 2, "shoe": 1, "hat": 2, "hatc": 2, "glasses": 1, "scarf": 1, "gloves": 1}},
	"explorer": {"name": "Explorer outfit", "look": {"top": 1, "shirt": 10, "bottom": 1, "pants": 5, "shoe": 1, "hat": 3, "hatc": 4, "backpack": 1}},
	"marathon": {"name": "Marathon kit", "look": {"top": 6, "shirt": 3, "bottom": 1, "pants": 6, "shoe": 0, "shoes": 1, "hat": 1, "hatc": 1}},
	"champion": {"name": "Champion jacket", "look": {"top": 3, "shirt": 3, "bottom": 0, "pants": 6, "shoe": 0, "necklace": 1}},
	"wedding": {"name": "Wedding outfit", "look": {"top": 4, "shirt": 6, "pants": 6, "bottom": 0, "shoe": 4, "hat": 0}, "f": {"top": 8, "shirt": 1, "bottom": 2, "shoe": 3, "necklace": 1, "earrings": 1, "hat": 0}},
	"staff": {"name": "Palace staff uniform", "look": {"top": 4, "shirt": 5, "pants": 6, "bottom": 0, "shoe": 4, "hat": 0}},
}

# id: [name, how, reward $, outfit]
const TROPHIES := {
	"first_mission": ["First Steps", "Finish your first mission", 100, ""],
	"ten_missions": ["Getting Busy", "Finish 10 missions", 500, ""],
	"fifty_missions": ["Island Legend", "Finish 50 missions", 5000, ""],
	"story_done": ["The End?", "Finish the main story", 5000, ""],
	"places_5": ["Explorer", "Discover 5 special places", 300, "explorer"],
	"places_all": ["Cartographer", "Discover every special place", 3000, ""],
	"peaks": ["Peak Bagger", "Reach the observatory and Radio Tower Hill", 500, ""],
	"race_1": ["Speed Demon", "Win a race", 300, "rally"],
	"race_10": ["Unstoppable", "Win 10 races", 2000, ""],
	"swim_1": ["Making Waves", "Win a swim race", 300, "wetsuit"],
	"photos_10": ["Shutterbug", "Take 10 photos", 300, ""],
	"cars_5": ["Collector", "Collect 5 rare vehicles", 1000, ""],
	"cars_all": ["Complete Collection", "Collect all 25 rare vehicles", 20000, ""],
	"home_1": ["Homeowner", "Buy a home", 300, ""],
	"homes_3": ["Property Mogul", "Own 3 homes", 3000, ""],
	"luxury": ["Living Large", "Upgrade a home to Luxury", 2000, ""],
	"partner": ["In Love", "Start a relationship", 500, ""],
	"living": ["Moving In", "Move in with your partner", 1000, ""],
	"married": ["Happily Ever After", "Get married", 3000, ""],
	"friends_5": ["Popular", "Have 5 close friends", 800, ""],
	"dates_10": ["Romantic", "Go on 10 dates", 1000, ""],
	"rich": ["Rich", "Have $100,000", 0, ""],
	"rep_100": ["Respected", "Reach 100 reputation", 1000, ""],
	"jobs_25": ["Hard Worker", "Do 25 jobs", 1000, ""],
	"trek_done": ["Summit", "Finish the mountain trek", 300, ""],
	"ending_legend": ["Legend", "Island Challenge: Legend ending", 2000, ""],
	"ending_guardian": ["Guardian", "Island Challenge: Guardian ending", 2000, ""],
	"ending_fortune": ["Fortune", "Island Challenge: Fortune ending", 2000, ""],
	"ending_disgraced": ["Disgraced", "Island Challenge: Disgraced ending", 0, ""],
	"mini_10": ["Good Samaritan", "Help with 10 random stories", 1000, ""],
}


static func trophy_met(id: String, s) -> bool:
	var main = s.main
	var st: Dictionary = s.stats
	match id:
		"first_mission":
			return int(st.get("missions", 0)) >= 1
		"ten_missions":
			return int(st.get("missions", 0)) >= 10
		"fifty_missions":
			return int(st.get("missions", 0)) >= 50
		"places_5":
			return main.places.count_found() >= 5
		"places_all":
			return main.places.count_found() >= main.places.count_total()
		"peaks":
			return main.places.found.has("observatory") and main.places.found.has("radio")
		"race_1":
			return int(st.get("races_won", 0)) >= 1
		"race_10":
			return int(st.get("races_won", 0)) >= 10
		"swim_1":
			return int(st.get("swims_won", 0)) >= 1
		"photos_10":
			return int(st.get("photos", 0)) >= 10
		"cars_5":
			return main.collection.found.size() >= 5
		"cars_all":
			return main.collection.found.size() >= 25
		"home_1":
			return main.life.owned_homes().size() >= 1
		"homes_3":
			return main.life.owned_homes().size() >= 3
		"luxury":
			return main.life.furniture.values().has(3)
		"partner":
			return main.people.partner_id() != ""
		"living":
			var pid: String = main.people.partner_id()
			return pid != "" and main.people.rel[pid].living
		"friends_5":
			var n := 0
			for k in main.people.rel:
				if main.people.rel[k].close >= 40:
					n += 1
			return n >= 5
		"dates_10":
			return int(st.get("dates", 0)) >= 10
		"rich":
			return main.money >= 100000
		"rep_100":
			return main.life.reputation >= 100
		"jobs_25":
			return main.jobs.done_count >= 25
		"mini_10":
			return int(st.get("minis", 0)) >= 10
	return false
