# Wildmap — scenes ("videos") plan

Short in-game scenes acted out by the real characters in their real outfits:
moving camera, black bars, captions, voices, tap to skip. Engine: `scripts/cutscene.gd`
(`main.people.scene(kind, who, lines, done, extra_cast)`; story step `["scene", kind, who, lines]`).

Content rule (agreed with Vikas, 2026-12-15): romance stays non-explicit.
- Bath / shower together: foam (bath) or frosted glass + steam (shower) covers everything below the
  shoulders, and both wear swimwear underneath. Washing hair, splashing, laughing, a kiss, fade.
- Love: under the blanket, lights down, cuddle and a kiss, fade to black, morning. Bodies stay still;
  nothing that shows or suggests sex on screen.

## Added 2026-12-17 (for 0.14.3)
| Scene | Where it plays |
|---|---|
| arrival (+1 line) | Opening, after the ferry: Sam waves you in at the pier (no longer replayed by c1_1) |
| pickup_drive | Opening: Sam drives you into town (set "car") |
| park_lunch | Opening: samosas in the park; Sam gives you the taxi keys -> game starts with c1_3 |
| toilet | Any toilet visit (homes, shops, public WCs): set "restroom", cubicle door, flush, hands washed |
| yoga_class | Yoga Studio in Wildmap Life: set "yoga", tree and warrior poses |
| cinema_show | A movie at Starlight Cinema: set "cinema" (stepped seats, big screen), strangers in the hall, {movie} title |
| home_tv | Watching TV at home: set "sofa", feet up with snacks |
| movie_marathon | (changed) now set "cinema" with Priya, Kabir, Tara and two strangers |
| ph_arcade, ph_trampoline, ph_ballpit, ph_golf | VI Games Playhouse: each game you pay for plays its own scene (set "playhouse": arcade, trampolines, ball pit, mini golf). Beat "bounce" added. |

## Done (0.11.0)
| Scene | Where it plays |
|---|---|
| cook | Cook together at home; "dinner at home" invite |
| tv | Watch TV together; "TV night" invite |
| cinema | Movie-date invite (mall cinema) |
| dinner_date | Dinner-out invite (café) |
| parents | Meet-the-parents invite (village house), with mum and dad |
| night | Goodnight at home; sleepover invite; sleeping at home with a partner |
| dress | "Dress me up" (partner picks your outfit); shopping invite |

## Built in 0.12.0 (plus every candidate below)
| Scene | Where |
|---|---|
| washroom | Every home gets a bathroom: walk-in shower (frosted glass door), bathtub, sink, mirror |
| shower (alone) | Washroom: refresh energy |
| bath (alone) | Washroom: bubble bath, restore energy |
| shower_together | Washroom with partner; partner invite "Shower's free... join me?" |
| bath_together | Washroom with partner; "Bubble bath tonight?" invite |
| love | Bedroom with partner: blanket, lights down, kiss, fade, morning (see rule above) |
| gift | Every gift: hold out the wrapped box, they unwrap it, react (favourite = big smile), hug. Talk menu + birthdays + anniversary |

## Candidates — main story
| Mission | Scene idea |
|---|---|
| c1_1 Welcome to Wildmap | Ferry arriving, Sam waving on the pier |
| c1_4 A Roof Over Your Head | Getting the keys, first look round the flat |
| c1_8 Settling In | First night: noodles on the floor, city lights |
| c2_3 Meet Dex | Dex under a car, rolls out, sizes you up |
| c2_9 Garage Party | Music, dancing, Marco's toast |
| c3_6 Choose a Side | Both gang bosses, the handshake you choose |
| c3_9a/b/c Crown / Pack Leader / Peacemaker | Your chapter-3 ending, crowd cheering |
| c4_2 Uncle Dev | Dev at the docks, old photo of your family |
| c4_6 Storm Night | Boat in the storm, lightning |
| c5_7 Oasis Night | Campfire under the stars in the desert |
| c6_2 The Hermit | Cabin, the hermit's story by the fire |
| c6_5 Starview | Observatory, looking through the telescope |
| c7_6 Fort Granite | Briefing at the table with Captain Raj |
| c8_4 The Palace | The big walk-in before the finale |
| c8_6 Headlines | TV news report about what you did |
| c8_7 A New Life | Ending: sunset with your people |

## Candidates — Island Challenge
| Mission | Scene idea |
|---|---|
| ic_0 The Island Challenge | Opening ceremony, rivals lined up |
| ic_1 … ic_8 events | Start line before each event; podium after a win |
| ic_end_* (4 endings) | Each ending: Legend (trophy, crowd), Fortune (cash), Guardian (giving the prize away), Disgraced (booed off) |

## Candidates — people stories
| Mission | Scene idea |
|---|---|
| bf_1 Old Friend | Rohan runs up, big bear hug |
| bf_2 Road Trip | Both in the car singing to the radio |
| bf_4 The Big Fight | Argument, then making up |
| bf_5 Best Man | Wedding speech |
| fg_2 Movie Marathon | Friends on the sofa with popcorn |
| fg_3 Beach Party | Bonfire, dancing |
| fg_4 Ghost Story | Torch under the chin, everyone screams |
| fg_6 Peak Bagging | Group photo on the summit |
| sam_2 Sam's First Car | Handing over the keys |
| meera_1 Harvest | Grandma in the field, sharing lunch |
| meera_2 The Photo Album | Turning pages together |
| anya_2 School Project | Building the volcano, it erupts |
| anya_3 Fair Day | Ferris wheel, candy floss |
| dev_1 Gone Fishing | Both on the pier, the big catch |

## Candidates — partner arcs (each partner)
| Mission | Scene idea |
|---|---|
| p1 Meet the Family | (use the parents scene at the café) |
| p2 The Ex | Standing up to the ex, partner holds your hand |
| p3 Anniversary | Candlelit dinner, gift exchange |
| p4 The Proposal | Down on one knee at the lighthouse at sunset, ring box |
| p5 The Wedding | Aisle, vows, kiss, confetti |
| moving in | Carrying boxes in, first night in |
| pet | Bringing the dog home |

## Candidates — random mini stories
Lost Dog (reunion), Stranded Hiker (rescue at the top), Runaway Horse (calming it), Wedding Driver
(couple in the back), Boat Adrift (towing it in), Kite on the Roof (kid's face), Stolen Guitar (thief
caught, busker plays), Mystery Letter (opening it), Last Wish (old man at the viewpoint), Rush Hour.

## Candidates — everyday life
Buying a home (keys), hospital wake-up (doctor at the bed), birthday party (cake), fishing (big catch),
beach party arrival, business opening, new car delivery, getting arrested (cell), level-up/rep moments.

## Choice outcome scenes (2026-12-18)
Played at the end of the mission instead of the plain end scene, by the choice you made (scenes_data.CHOICE_SCENES).

| Mission | Choice -> scene |
|---|---|
| c3_6 Choose a Side | Cobras -> side_cobras (Viper's handshake), Wolves -> side_wolves (Kara's), Neither -> side_none (you walk away) |
| ic_1 Mountain Trek | Help Tara -> trek_team (arrive together, crowd cheers), Alone -> trek_solo (you win; Tara alone down the trail) |
| ic_4 Orienteering | Fair -> orient_fair, Cheat -> orient_cheat (Maya's phone catches the deal) |
| ic_7 Photo Hunt | Keep -> chest_keep, Share -> chest_share, Give -> chest_give (village lanterns) |
| c8_7 A New Life | garage / café / club -> biz_garage / biz_cafe / biz_club (ribbon cutting, opening night) |
| bf_3 Lost Job | Marco hires him -> rohan_garage, food stall -> rohan_stall |
| bf_4 The Big Fight | Sorry -> make_up, "Had a lot going on" -> rohan_walks (he leaves the pub) |
| sam_1 Sam's Dream | Pay -> sam_cafe_paid, Deliveries -> sam_cafe_work |
| _p1 Meet the Family | Truth -> parents_cafe, Lie -> parents_cafe with the "ports" lines |
| _p2 The Ex | Calm -> ex_calm (walk away hand in hand), Stand up -> ex_fight |
| _p4 The Proposal | Propose -> proposal, Just the stars -> stargazing |

## Mission moment scenes (2026-12-18)
hired c1_5, grandma_hug c1_6, park_rescue c1_7, dex_loses c2_6, asha_meet c2_8, cobra_payday c3_2, farm_hideout c3_4, confession c3_5, cobra_rising c3_7a, wolf_pack c3_7b, no_masters c3_7c, truce c3_8c, night_boats c4_3, ledgers c4_4, lighthouse_ambush c4_7, cove_raid c4_8, varga_reveal c4_9, kids_medal c6_6, asha_hospital c6_8, inside_man c7_4, lin_safe c7_7, gathering c7_9, allies c8_2, varga_arrest c8_5, meet_gang fg_1, prank fg_5, anya_hug anya_1.

Checks: tests/scene_audit.gd (camera, facing, overlaps for every scene) and tests/scene_flow_dump.gd (missions with their scenes and lines).

## Riverside Rumble (fg_7, 2026-12-18)
river_rivals (set riverbank: gang on the grass, three rivals walk up), shot_down (BANG, you fall, Priya kneels, Rohan and Kabir chase the shooter), surgery (hospital: doctor and nurse, bullet out; "patient"), recovery (bandaged, friends and the doctor; three days later discharged).

## Spa (2026-12-18)
spa_massage (Serene Spa, Wildmap Life: face down on the table, bare back, towel round the hips; therapist works shoulders then legs), spa_shoulders (sitting, head and shoulder massage).
