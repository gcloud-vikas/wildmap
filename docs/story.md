# Wildmap — Story Bible

Everything story-related agreed with Vikas (December 2026). Stories are told in text and
subtitles through the in-game phone (calls, messages, contacts); no voice acting. Nothing in
the world is ever locked — stories add missions, people and rewards on top of free play.

Playing as a woman or a man: every story is the same for both. Story texts use your name and
the right words for your character (she/he, brother/sister, son/daughter, Mr/Ms), people react
to you accordingly, and partners follow your "Interested in" choice.
Built: character creator has Body (Male/Female) and "Interested in" (Auto = opposite of your
body / Men / Women / Everyone) — `avatar.interested_in()`, `avatar.can_date(female)`; story lines
are written with tokens and filled by `scripts/words.gd` ({name} {he} {him} {his} {sibling}
{child} {grandchild} {title} {guy} {partner}).

Money in missions: anything a mission buys (home, ski jacket, jewellery, ring, wedding outfit, business share, Sam's café 2,000 vix) is paid by you; such missions are only offered once you can afford them (the giver texts how much to save), and "Mission complete" shows Earned and Spent.
Waiting: a "wait for evening/night" step parks the mission (Missions app shows it with ⏳); you can play others meanwhile; it resumes by itself when its time comes and you're free. Only one mission is played at a time.

Pacing: chapters unlock after some in-game days and enough reputation, so normal life happens
in between. Mission calls arrive at real times of day; some missions are night-only.

---

## 1. Main story (~70 missions, 8 chapters, ~40 hours)

| # | Chapter | Where | Missions | Outline |
|---|---------|-------|----------|---------|
| 1 | Fresh off the ferry | City | 8 | You arrive with 100 vix and a phone. The opening film (mainland, Sam's call, ferry) runs on: Sam meets you at the pier, drives you into town, you eat together in the park and he hands you the taxi keys, so the game starts with your first job (c1_3 First Shift) in hand and c1_1 done. Then clothes from your first pay (c1_2), Marco's driving work (c1_5), the island tour (c1_6), Sam in trouble (c1_7), and once you've saved 1,200 vix your own City Loft, bought in the mission (c1_4), then Settling In (c1_8). |
| 2 | Garage days | City | 9 | Marco's crew: deliveries, getaway driving, night street races against rival racer Dex; the rare-car hunt begins. |
| 3 | Turf war | City | 10 | Red Cobras vs Blue Wolves both pull you in; a betrayal; you choose Cobras, Wolves or neither — each choice has its own last 3 missions. |
| 4 | Coastline | South coast, ports | 9 | Detective Asha recruits you against smugglers: Smugglers' Cove, Harbor Point, shipwreck dive, pier chase, lighthouse ambush. |
| 5 | Dust and gold | Desert, dry west | 8 | A treasure map from Echo Cave, the Coyote bandits, shootout in the Old Silver Mine, dirt-track chases. |
| 6 | Cold trail | Snowy north | 8 | A crashed plane's black box, surviving a blizzard at a campsite, coordinates found at Starview Observatory. |
| 7 | Nova | Lab, military base | 9 | Break into Nova Research Lab, take back the stolen prototype, helicopter escape from Fort Granite, a double agent. |
| 8 | The Palace | Finale, whole island | 7 | Unite your gang, Asha, Marco and your friends; expose the corrupt official at the Government Palace; island-wide chase. |

**Epilogue:** you own a business (garage, café or club) that pays income; island events keep
coming; the world never ends.

**Side chains of the main story:** partner, friends gang, Sam's café dream, rare car collector
(20 cars + 5 bikes), the hermit's legend (hidden places), racing league, farm life,
volunteering (firefighting, hospital), gang truce.

---

## 2. Parallel story — "The Island Challenge" (alternate endings)

A famous adventure league comes to the island. You enter and compete against a rival team
across every region. Playable alongside the main story, in any order.

**Events (one per region):**
1. **Mountain trek** — group climb to Starview peak with your team; someone gets hurt: push on or turn back.
2. **Swim race** — Sunny Bay out to the lighthouse.
3. **Desert rally** — dirt tracks and dunes around Dune Rock.
4. **Forest orienteering** — find checkpoints round the Temple Ruins using only the map.
5. **Snow survival race** — reach Frostpeak, resting and eating at campsites.
6. **Mudpit championship** — dirt-bike races at the offroad park.
7. **Helicopter photo hunt** — fly to hidden places and photograph them.
8. **Island triathlon** (finale) — swim, bike and run round the island.

**Choices (~5):** help the rival when they crash or take the lead; team or solo; keep, share
or return the hidden treasure; and others along the way.

**Endings:**
- **Legend** — win clean; the island celebrates you.
- **Fortune** — rich but alone; your team leaves.
- **Guardian** — the treasure goes to the villages; you're the island's hero.
- **Disgraced** — caught cheating; win your name back.

**Trophies app (~30 achievements)**, each with a reward (cash, vehicle or outfit) — e.g. reach
every peak, swim round a bay, visit all 22 special places, finish a race without a scratch.

**Event outfits** (kept in your wardrobe): trekking gear with backpack and boots, swimwear and
wetsuit, racing suit and helmet, ski jacket and goggles, explorer hat, rally suit, marathon
kit, champion jacket (for winning the league).

---

## 3. Random mini stories

Short 1–3 step stories the life director starts at random times and places anywhere on the
map. Built from templates filled with random people, places, vehicles and rewards, so each
plays differently; some have a choice with two outcomes; repeatable with variations.

- Lost dog in the forest — find it and walk it home.
- Stranded hiker on a mountain — reach them and bring them down.
- Broken-down tourist bus — drive the passengers to town.
- Runaway horse at a farm.
- Fisherman's boat adrift.
- Wedding party needs a driver.
- Film crew needs a stunt driver.
- Street musician's stolen guitar — get it back.
- Mystery letter → a buried box somewhere on the island.
- An old man's last wish to see the lighthouse.
- Kid's kite stuck on a roof.
- Food stall rush hour — help out.
- Snowed-in family at the igloo camp.
- Water delivery to a desert village.
- Ghost lights at the Temple Ruins (night only).
- Rival street racer's challenge.
- Lost wallet — find the owner.
- Beach cleanup.
- Birthday surprise for a friend.
- Festival fireworks setup.

---

## 4. People stories (4–8 missions each, unlocked by meeting and closeness)

**Best friend**
- Road trip round the island.
- Helping him start over after losing his job.
- The big fight, and making up.
- Standing by him at his wedding.

**Friends gang (3–4 friends)**
- Nights at the pub; cinema marathon.
- Beach party.
- Camping trip with a ghost story at the campsite.
- A prank that goes wrong.
- Group mountain trek.

**Relatives**
- **Cousin Sam** — her café dream; buying her first car.
- **Uncle Dev** — fisherman at Harbor Point; the storm-night rescue at sea.
- **Grandma in Millbrook** — the farm harvest; her old photo album → a trip to the places in the photos.
- **Little sister visiting** — her school project, fair day, keeping her safe.

**Partners — girlfriends or boyfriends (several possible, NPC or real players)**
- First meeting → dates (café, cinema, beach sunset, mountain view, dancing).
- Meeting her friends and family.
- A jealous ex or a misunderstanding to sort out.
- Anniversary surprise → moving in together.
- Each has her own personality, favourite places and arc.
- Romance on screen stays at holding hands, hugs, slow dance and kissing.
- **Who you can date:** partners follow your character and your choice — a male character gets
  girlfriends, a female character gets boyfriends by default; the profile has
  "Interested in: Men / Women / Everyone" to change it. Same stories either way.

**Extra relationship features**
- Closeness meter (hearts) with mood; each partner has likes and dislikes (places, food, gifts,
  music) and remembers what you did together.
- Chat on the phone with reply choices; she/he calls or messages at random times; missed calls matter.
- Gifts from the mall (flowers, chocolates, jewellery, perfume, a teddy); the right gift for the person.
- Dress for the date: your partner notices your outfit; matching couple outfits.
- Date spots with small activities: café, cinema, beach sunset walk, picnic in the park,
  stargazing at Starview Observatory, slow dance (tap to the beat), fair rides, food court,
  boat trip from the pier, mountain viewpoint.
- Selfies and photos with the phone camera, saved in a Photos/Memories app.
- Rides along: sits beside you in the car, behind you on the bike, in the helicopter.
- Cheers for you at races and the Island Challenge; can back you up in fights.
- Birthdays and anniversaries on the phone calendar — remember them, or else.
- Jealousy if you're seen out with someone else; arguments, breaking up, making up.
- Moving in: decorates the home with you; adopt a pet together (dog or cat).
- Weekend trips to the villages, the snow lodge or the coast.
- Family dinner with her/his parents.
- Proposal and a wedding ceremony (story missions).

**Romantic moments (on screen, non-sexual)**
- Holding hands while walking, arm in arm, piggyback ride, spinning her/him round.
- Hugs: quick hug, long hug, back hug; forehead kiss, cheek kiss, kiss.
- Cuddling on the sofa watching TV, head on the shoulder, sharing a blanket at the campfire.
- Slow dance and fun dance together; sharing an umbrella in the rain; sharing food.
- Couple poses for selfies (heart hands, back-to-back, cheek to cheek).
- Watching the sunset or stars together; a picnic; carving names on a tree at the ruins.
- Bedtime once you live together: goodnight hug or kiss, the screen fades, morning starts with
  breakfast together in the kitchen; a "good morning" message when you're apart.
- Nothing beyond kissing on screen.

**Profile and contacts:** set up on New game (name, country, avatar). Your in-game number is
the country's real calling code plus 10 generated digits (e.g. +91 98765 43210) — in-game only,
never real contacts. Friends and partners join Contacts automatically; you can share your
number; real players swap numbers over Wi-Fi/Bluetooth with multiplayer.


## Rohan & Meena's baby (friends' story, you become godparent) — updated 2026-12-16
Not straight after the wedding: newlywed life first, then the news, and the bump grows over the missions.
| Mission | Day | What happens | Meena's bump |
|---|---|---|---|
| bf_5 Best Man | 15 | Rohan and Meena's wedding at Lighthouse Point | — |
| rb_0 Newlyweds | 20 | Housewarming; their first dance at home, a kiss | — |
| rb_1 Big News | 32 | At the pub: "we're having a baby", you're asked to be godparent | none yet |
| rb_2 First Scan | 36 | Hospital scan, heartbeat | small (stage 1) |
| rb_2b The Bump | 44 | Sunny Bay beach walk, first bump photo, a kiss | showing (stage 2) |
| rb_3 Maternity Shopping | 49 | Threads Clothing | showing |
| rb_3b Baby Shower | 55 | Party at home: couples dancing (Priya & Kabir, a guest couple, Rohan & Meena), kisses | big (stage 3) |
| rb_4 The Nursery | 59 | Build the crib | big |
| rb_5 Cravings | 63 | Pickles and ice cream | big |
| rb_6 It's Time! | 68 | Rush to hospital, birth (under a sheet) | — |
| rb_7–rb_10 | 70–78 | Nappy lesson, first bath (bubbles), night feed, naming day: you're godparent | — |

Bump stages: story flags meena_bump1/2/3 → people.gd gives Meena look "pregnant": 1..3. Humanoid draws a bump that
grows with the stage ("pregnant": true still means the full bump).

## Couples around the island (scenery) — 2026-12-16
Not only the player kisses: couples are out in the park, on beaches and in villages (8am–11pm). They stroll hand in hand,
kiss (a kiss, a cuddle, a kiss...), hug, or slow-dance (beaches, and everywhere in the evening). Mostly a man and a woman,
sometimes two women or two men. They leave when there's trouble. Code: landmarks._update_couples.
