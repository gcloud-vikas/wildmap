# Your profile: name, country and an in-game phone number (country calling
# code + 10 digits). In-game only; never touches the real phone's contacts.
extends Node

const COUNTRIES := [
	["India", "+91"], ["United States", "+1"], ["United Kingdom", "+44"], ["Canada", "+1"],
	["Australia", "+61"], ["United Arab Emirates", "+971"], ["Singapore", "+65"], ["Malaysia", "+60"],
	["Sri Lanka", "+94"], ["Nepal", "+977"], ["Bangladesh", "+880"], ["Pakistan", "+92"],
	["Saudi Arabia", "+966"], ["Qatar", "+974"], ["Germany", "+49"], ["France", "+33"],
	["Spain", "+34"], ["Italy", "+39"], ["Netherlands", "+31"], ["Japan", "+81"],
	["South Korea", "+82"], ["Philippines", "+63"], ["Indonesia", "+62"], ["Brazil", "+55"],
	["Mexico", "+52"], ["South Africa", "+27"], ["Nigeria", "+234"], ["Kenya", "+254"],
	["New Zealand", "+64"], ["Ireland", "+353"],
]

var main
var player_name := "Alex"
var country := 0
var digits := ""           # 10 digits


func _ready() -> void:
	if digits == "":
		digits = new_digits()


static func new_digits() -> String:
	var r := RandomNumberGenerator.new()
	r.randomize()
	var d := str(r.randi_range(6, 9))
	for i in 9:
		d += str(r.randi_range(0, 9))
	return d


func code() -> String:
	return COUNTRIES[country][1]


func number() -> String:
	return format(code(), digits)


static func format(cc: String, d: String) -> String:
	return "%s %s %s" % [cc, d.substr(0, 5), d.substr(5, 5)]


# A number for someone on the island (same country code as you).
func local_number(seed_text: String) -> String:
	var h := absi(seed_text.hash())
	var d := str(6 + h % 4)
	for i in 9:
		h = absi((h * 1103515245 + 12345) % 2147483647)
		d += str(h % 10)
	return format(code(), d)


func to_save() -> Dictionary:
	return {"name": player_name, "country": country, "digits": digits}


func from_save(d) -> void:
	if d is Dictionary:
		player_name = String(d.get("name", player_name))
		country = clampi(int(d.get("country", 0)), 0, COUNTRIES.size() - 1)
		digits = String(d.get("digits", digits))
	if digits.length() != 10:
		digits = new_digits()


func reset() -> void:
	player_name = "Alex"
	country = 0
	digits = new_digits()


# New game: name and country, then the character creator.
func open_setup(done: Callable) -> void:
	var rows := [
		{"label": "Name", "value": player_name, "call": func():
			main.text_input.ask("Your name", player_name, func(t: String):
				if t != "":
					player_name = t.substr(0, 18)
				open_setup(done))},
		{"label": "Country", "sub": "Sets your phone's country code", "value": "%s %s" % [COUNTRIES[country][0], code()], "call": func():
			country = (country + 1) % COUNTRIES.size()
			open_setup(done)},
		{"label": "Previous country", "call": func():
			country = (country - 1 + COUNTRIES.size()) % COUNTRIES.size()
			open_setup(done)},
		{"label": "Your phone number", "value": number(), "sub": "Tap for a new one", "call": func():
			digits = new_digits()
			open_setup(done)},
		{"label": "Next: your look", "color": Color("2e7d32"), "call": func():
			main.dialog.close()
			done.call()},
	]
	main.dialog.big_title = false
	main.dialog.transparent = false
	main.dialog.left = false
	main.dialog.open("Your profile", rows, "Friends you make on the island can call and message you on this number.\nIt's only inside the game.")
