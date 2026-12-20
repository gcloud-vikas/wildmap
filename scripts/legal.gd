# Terms of Use and Privacy Policy, shown in the game. Before the first game
# the player must agree (asked again whenever POLICY_VERSION goes up). Also
# readable any time from About. Keep in step with docs/release/*.md.
extends RefCounted

const POLICY_VERSION := 2   # 2: nearby rooms (Bluetooth / Wi-Fi Direct)
const PATH := "user://legal.cfg"

const TERMS := [
	"By playing Wildmap you agree to these terms.",
	"1. Who can play. Wildmap is for players aged 13 and over. It has fighting, guns and crime-themed missions (in a cartoon style) and romance (kisses, hugs, dancing). If you're under the age needed to agree to terms where you live, a parent or guardian must agree for you.",
	"2. It's a game. Everything in Wildmap is fiction: people, places, phone numbers and events are made up. Don't copy anything from the game in real life. Drive safely and never take risks on real roads or near real water.",
	"3. Your licence. VI6 Games gives you a personal, free licence to play Wildmap on your devices. You may not sell the game, its code or its content, or pass it off as your own.",
	"4. Playing together. Local multiplayer only connects phones on the same Wi-Fi or hotspot, or phones close by over Bluetooth / Wi-Fi Direct. Be kind in chat. You're responsible for what you type and who you invite. Don't share personal details with people you don't know.",
	"5. Your saves. Saves live on your phone. Keep backup codes safe; lost saves can't be recovered.",
	"6. No warranty. The game is provided as it is. We work to keep it stable, but can't promise it is free of bugs or runs on every device. As far as the law allows, VI6 Games isn't liable for any loss from using the game.",
	"7. Changes. We may update the game and these terms. If the terms change, the game asks you to agree again.",
]

const PRIVACY := [
	"Wildmap collects nothing. No ads, no analytics, no accounts, no purchases, nothing sent to any server.",
	"Saved games, your in-game profile (a made-up name, country and in-game phone number), photos from the in-game camera and crash logs stay in the game's private storage on your phone. Uninstalling deletes them.",
	"Play together sends game data only directly between phones on the same Wi-Fi or hotspot, or close by over Bluetooth / Wi-Fi Direct (Google Play services Nearby Connections), never over the internet.",
	"The \"Nearby devices\" permission is only used to find and connect to friends' phones. On Android 12 and older, Android calls this a location permission; Wildmap never reads or stores your location.",
	"Voices use your phone's own text-to-speech, on the phone.",
	"Crash reports are only shared if you copy one and send it yourself. Backup codes go wherever you paste them.",
	"Wildmap is not meant for children under 13 and knowingly collects no information from anyone.",
]


static func accepted() -> bool:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return false
	return int(cf.get_value("legal", "version", 0)) >= POLICY_VERSION


static func accept() -> void:
	var cf := ConfigFile.new()
	cf.load(PATH)
	cf.set_value("legal", "version", POLICY_VERSION)
	cf.set_value("legal", "accepted_at", Time.get_datetime_string_from_system())
	cf.save(PATH)


# Shows a document a page at a time in the dialog, then calls back().
static func show_doc(main, title: String, paras: Array, back: Callable, page := 0) -> void:
	var per := 3
	var pages: int = int(ceil(paras.size() / float(per)))
	var text := "\n\n".join(paras.slice(page * per, page * per + per))
	var rows: Array = []
	if page + 1 < pages:
		rows.append({"label": "Next page (%d / %d)" % [page + 1, pages], "call": func(): show_doc(main, title, paras, back, page + 1)})
	if page > 0:
		rows.append({"label": "Previous page", "call": func(): show_doc(main, title, paras, back, page - 1)})
	rows.append({"label": "Back", "call": back})
	main.dialog.big_title = false
	main.dialog.transparent = false
	main.dialog.open(title, rows, text)
