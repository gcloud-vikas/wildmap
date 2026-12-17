# Story text that fits your character. Write story lines with tokens and
# they come out right for a woman or a man:
#   {name} {he} {him} {his} {He} {His} {sibling} {child} {grandchild}
#   {title} (Ms/Mr) {guy} (girl/guy) {partner} (girlfriend/boyfriend, for
#   the player's partner as seen by others) {Bro} (friends greeting you:
#   Bro / Hey you) {Brothers} (Brothers / Best friends)
extends RefCounted


static func fill(text: String, name: String, female: bool, partner_female := true) -> String:
	var t := {
		"{name}": name,
		"{he}": "she" if female else "he",
		"{him}": "her" if female else "him",
		"{his}": "her" if female else "his",
		"{He}": "She" if female else "He",
		"{His}": "Her" if female else "His",
		"{sibling}": "sister" if female else "brother",
		"{child}": "daughter" if female else "son",
		"{grandchild}": "granddaughter" if female else "grandson",
		"{title}": "Ms" if female else "Mr",
		"{guy}": "girl" if female else "guy",
		"{partner}": "girlfriend" if partner_female else "boyfriend",
		"{Bro}": "Hey you" if female else "Bro",
		"{Brothers}": "Best friends" if female else "Brothers",
	}
	var out := text
	for k in t:
		out = out.replace(k, t[k])
	return out
