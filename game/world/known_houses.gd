# Well-known houses in the towns, a row each (#120, Experiment): what landmarks.gd (_house) builds on their outlines. Drawn after photographs on Wikimedia
# Commons; what no photograph shows is a guess and said so.
#
# worn: how neglected, 0-5 (else 2). at: a point in the house, on its map. out: which way its front faces. In the front's own measures, x to the right as one faces it and v out from it:
# parts: blocks with x and v [from, to] and what _block takes, and
#   floor: the point whose ground their floor lies level with (else the middle of their own front), trim, sash: frames and glazing bars
#   wins: windows [side, metres right of the side's middle, [y, width, height, arc]], doors: the same and a colour
#   panes: glass in a frame [side, from, to, y0, y1, pane width, frame], boxes: [class, colour, x0, x1, y0, y1, v0, v1]
#   over: how far out the windows sit, where a box lies on the wall; verge, eaves: white boards along the roof's edges; ridge = "x": along the front though the block is deeper
#   posts: [side, about how far apart, y0, y1, width, how far out, colour], from corner to corner; treads: steps to walk on [x0, x1, v0, v1, y]
#   mansard: [colour, rise, how far in, rise above that]
#   text: [words, side, metres right, y, height, colour]
# (a further number on a window, door, pane or text: how far out from the wall). shapes: blocks of any outline, ring (else the house's own; "round": a circle at floor), h, col, cls,
# glass: panes round it [first y, floor height, floors, height, pane width], where v > open
# arcs: a round gable [side, right, out, y, width, height, class, colour]; turrets: a round corner [x, v, radius, y0, y1, its cap's rise, the cap's colour]
# draw: the function in landmarks.gd that builds the whole house instead
# sides: 0 front, 1 left, 2 back, 3 right
extends RefCounted

const WHITE := Color("#e4e2dc")
const BUFF := Color(.68, .55, .41)
const DARK := Color("#2f3032")
const NIGHT := Color(.13, .14, .15, .5)
const SUN := Color("#c9a227")
const BOARDS := Color("#45413c")
const TILE := Color("#8a4434")
const RED := Color("#a04a34")
const SHEET := Color(.42, .46, .5, .5)  # alpha .5: sheet metal

const AT := {
	"moheda": [
		{name = "Mataffären", at = Vector2(135, 145), draw = "_food_hall", lettered = true},
		{name = "Mataffärens västra del", at = Vector2(118, 142), draw = "_gone", into = Vector2(135, 145)},
		{name = "Mataffärens entré", at = Vector2(148.2, 140), draw = "_gone", into = Vector2(135, 145)},
		{name = "Mataffärens norra del", at = Vector2(127, 124), draw = "_gone", into = Vector2(135, 145)},
		{name = "Mataffärens norra del, öster", at = Vector2(139, 123.7), draw = "_gone", into = Vector2(135, 145)},
		{name = "Mataffärens lager", at = Vector2(131, 162), draw = "_gone", into = Vector2(135, 145)},
		{name = "Mataffärens lager, väster", at = Vector2(128, 166), draw = "_gone", into = Vector2(135, 145)},
		{name = "Mataffärens lager, öster", at = Vector2(137, 165), draw = "_gone", into = Vector2(135, 145)},
		{name = "Bilverkstaden vid bron", at = Vector2(-35, 357), draw = "_workshop", lettered = true, pumps = "#f07a1e"},
		{name = "Gamla stationshuset", at = Vector2(191.5, 127), draw = "_goods_house"},
	],
	"vrigstad": [
		# Gamla Bankgården on Storgatan: yellow boards, dark red windows. Guessed: the back and the west end
		{name = "Gamla Bankgården", worn = 3, at = Vector2(13, -116), out = Vector2(0, 1), parts = [
			{x = [-9.6, 9.6], v = [-11.6, 0], h = 6.1, col = Color("#dfc58a"), cls = "wood", foot = [.35, Color("#8d877c")], trim = Color("#d9d3c6"), sash = Color("#74403f"), verge = true, eaves = true,
				sides = [0, 2], step = 3.7, rows = [[.9, 1.15, 1.7, 0.0], [3.7, 1.15, 1.7, 0.0]], roof = [Color("#6b2f2b"), 3.4, .45], gable = true,
				wins = [[3, -3.4, [4.3, 1.4, 1.2, 0.0]], [3, -1.2, [7.0, .8, .9, 0.0]], [3, 1.4, [7.0, .8, .9, 0.0]]],
				boxes = [["plaster", Color("#9c9a95"), 8.9, 9.9, 3, 10.6, -6.6, -5.0], ["plaster", Color("#9c9a95"), 1.4, 2.4, 8, 10.4, -6.3, -5.3], ["plaster", Color("#9c9a95"), -6.6, -5.6, 8, 10.4, -6.3, -5.3]]},
			{x = [9.6, 14.3], v = [-11.7, 0], h = 3.1, col = Color("#dfc58a"), cls = "wood", foot = [.45, Color("#8d877c")], trim = Color("#d9d3c6"), sash = Color("#74403f"), verge = true, eaves = true, sides = [], ridge = "x",
				roof = [Color("#6b2f2b"), 3.1, .45], gable = true, wins = [[0, -1.3, [1.0, 1.4, 1.3, 0.0]], [3, -2.9, [1.1, 1.1, 1.3, 0.0]], [3, 2.9, [1.1, 1.1, 1.3, 0.0]], [3, 0, [3.4, 1.9, 1.0, 0.0]]],
				doors = [[0, .9, [.1, 1.3, 2.5, 0.0], Color("#6a2c2f")]]},
			{x = [-16.0, -9.6], v = [-11.5, 0], h = 2.9, col = Color("#dfc58a"), cls = "wood", foot = [.35, Color("#8d877c")], trim = Color("#d9d3c6"), sash = Color("#74403f"), verge = true, eaves = true, sides = [], ridge = "x",
				roof = [Color("#6b2f2b"), 3.0, .4], gable = true, wins = [[0, 1.2, [1.0, 1.4, 1.3, 0.0]], [1, -2.9, [1.1, 1.1, 1.3, 0.0]], [1, 2.9, [1.1, 1.1, 1.3, 0.0]]], doors = [[0, -1.3, [.1, 1.1, 2.2, 0.0], Color("#6a2c2f")]]}]},
		# the row on the south side of the square: white boards, the beige house, white brick. Guessed: the west half of the brick house
		{name = "Torget", worn = 3, at = Vector2(75, -24), out = Vector2(.1, -1), parts = [
			{x = [-28.0, -9.8], v = [-12.9, 0], h = 7.0, col = Color("#dedacb"), cls = "wood", foot = [.5, Color("#77756f")], trim = WHITE, sash = WHITE, verge = true, eaves = true, sides = [0, 2], step = 2.15, rows = [[4.6, 1.05, 1.5, 0.0]], roof = [TILE, 2.9, .5], gable = true,
				bands = [[3.7, 3.8, .04]], panes = [[0, -8.2, -6.6, 1.0, 2.6, 1.6, DARK], [0, -2.0, .2, 1.0, 2.6, 1.1, DARK], [0, 1.4, 3.0, 1.0, 2.6, 1.6, DARK], [0, 4.0, 5.6, 1.0, 2.6, 1.6, DARK]],
				doors = [[0, -4.6, [.4, 1.5, 2.3, 0.0], Color("#cfcabb")], [0, 8.2, [.4, 1.0, 2.2, 0.0], Color("#4a4440")]], boxes = [["brick", Color("#8c4a3c"), -20.3, -19.3, 8, 10.8, -7.0, -6.0]]},
			{x = [-9.8, -1.0], v = [-12.9, 0], floor = Vector2(-19, 0), h = 6.0, col = Color("#b0977a"), trim = Color("#c9b496"), sash = Color("#4a2f28"), eaves = true, sides = [0, 2], step = 2.6, rows = [[3.8, 1.3, 1.4, 0.0]], roof = [Color("#6e3a32"), 2.5, .4], gable = true, ridge = "x",
				panes = [[0, -3.7, -2.1, .9, 2.6, .8, DARK], [0, -.9, .7, .9, 2.6, .8, DARK], [0, 2.8, 4.0, .1, 2.5, 1.2, WHITE]], doors = [[0, 1.8, [.1, 1.1, 2.3, 0.0], Color("#6b4a36")]]},
			{x = [-1.0, 25.2], v = [-12.9, 0], h = 5.3, col = Color("#cfccc3"), cls = "brick", trim = WHITE, sash = WHITE, eaves = true, sides = [0, 2], step = 4.2, rows = [[3.2, 1.6, 1.3, 0.0]], roof = [Color("#35312e"), 3.0, .4], gable = true,
				panes = [[0, -12.4, -8.8, .5, 2.4, 1.8, Color("#7a5a3a")], [0, -4.0, 0.0, .5, 2.4, 2.0, Color("#7a5a3a")], [0, 4.0, 8.0, .5, 2.4, 2.0, Color("#7a5a3a")]],
				doors = [[0, -7.6, [.1, 1.0, 2.2, 0.0], Color("#7a5a3a")], [0, 1.4, [.1, 1.0, 2.2, 0.0], Color("#7a5a3a")]]}]},
		# the flower and sports shops at the crossing: red brick round a white front, a low wing with blue awnings. Guessed: the long wing behind
		{name = "Blommor", at = Vector2(125, -75), out = Vector2(-1, 0), parts = [
			{x = [-16.8, 8.0], v = [-11.5, 0], h = 5.7, col = Color("#874034"), cls = "brick", trim = WHITE, sash = WHITE, verge = true, eaves = true, sides = [2], step = 3.4, rows = [[3.3, 1.5, 1.2, 0.0]], roof = [Color("#4b4540"), 3.1, .4], gable = true,
				wins = [[0, -8.5, [3.4, 1.9, 1.2, 0.0]], [0, -5.2, [3.4, 1.9, 1.2, 0.0]], [0, -1.9, [3.4, 1.9, 1.2, 0.0]], [0, 2.1, [3.4, 1.9, 1.2, 0.0]], [0, 9.0, [3.3, 2.3, 1.5, 0.0]], [1, 0, [3.3, 1.5, 1.2, 0.0]], [3, 0, [3.3, 1.5, 1.2, 0.0]]],
				boxes = [["plaster", Color("#d9d8d2"), -14.4, .2, 0, 5.4, -.1, .05], ["solid", Color("#2b4a8a"), -9.5, .2, 2.65, 3.15, 0, .16], ["solid", Color("#d6cc9c"), -14.0, -10.0, 2.65, 3.15, 0, .16], ["solid", Color("#24407c"), 2.6, 6.8, .5, 2.6, 0, .08]],
				panes = [[0, -9.8, -5.0, .5, 2.5, 1.6, WHITE], [0, -3.8, 4.4, .5, 2.5, 2.0, WHITE]], doors = [[0, -4.4, [.1, 1.0, 2.2, 0.0], Color("#8a8f94")]]},
			{x = [8.0, 16.7], v = [-12.0, 0], floor = Vector2(-4, 0), h = 3.2, col = Color("#874034"), cls = "brick", trim = WHITE, sash = WHITE, sides = [], bands = [[3.0, 3.2, .3]],
				panes = [[0, -3.7, -.4, .6, 2.4, 1.6, WHITE], [0, .5, 3.8, .6, 2.4, 1.6, WHITE]], boxes = [["solid", Color("#24407c"), 8.5, 16.3, 2.3, 2.75, 0, .7]]},
			{x = [.2, 16.6], v = [-61.3, -12.0], floor = Vector2(-4, 0), h = 3.4, col = Color("#874034"), cls = "brick", trim = WHITE, sash = WHITE, sides = [1, 3], step = 5.5, rows = [[1.2, 1.6, 1.2, 0.0]], roof = [Color("#3f3a37"), 3.4, .5], gable = true},
			{x = [-16.8, .2], v = [-17.6, -11.5], floor = Vector2(-4, 0), h = 3.2, col = Color("#874034"), cls = "brick", trim = WHITE, sides = [], bands = [[3.0, 3.2, .1]]}]},
		# the food shop: cream plaster over the shop's sign band. Guessed: all but the front
		{name = "Livs", at = Vector2(140, -45), out = Vector2(-1, 0), parts = [
			{x = [-14.6, 14.6], v = [-13.0, 0], h = 5.9, col = Color("#d9cfa6"), trim = WHITE, sash = Color("#6a4a3a"), eaves = true, sides = [0, 1, 3], step = 3.6, rows = [[3.7, 1.4, 1.2, 0.0]], roof = [Color("#84503f"), 3.0, .5],
				boxes = [["solid", Color("#b3322c"), -14.0, 14.0, 2.75, 3.3, 0, .14], ["solid", Color("#2b4a8a"), -5.5, 3.0, 2.75, 3.3, 0, .18]], panes = [[0, -13.0, -1.6, .5, 2.5, 1.9, WHITE], [0, 1.6, 13.0, .5, 2.5, 1.9, WHITE]], doors = [[0, 0, [.1, 2.2, 2.4, 0.0], Color("#8a8f94")]]},
			{x = [-14.7, 14.7], v = [-38.8, -13.0], floor = Vector2(0, 0), h = 4.0, col = Color("#cdc4a0"), trim = WHITE, sides = [], bands = [[3.7, 4.0, .08]]},
			{x = [-.6, 9.5], v = [-45.9, -38.8], floor = Vector2(0, 0), h = 3.4, col = Color("#cdc4a0"), trim = WHITE, sides = []}]},
		# the kiosk by the bridge
		{name = "Gatukök", worn = 3, at = Vector2(68, -44), out = Vector2(.19, -.98), parts = [
			{x = [-3.9, 3.9], v = [-9.9, 0], h = 2.6, col = Color("#d8ca8c"), cls = "wood", trim = Color("#6a3a34"), sash = Color("#6a3a34"), eaves = true, sides = [2], step = 3, rows = [[1.0, 1.4, 1.0, 0.0]], roof = [Color(.62, .33, .3, .5), 1.1, 1.0],
				panes = [[0, -3.0, 3.0, 1.0, 2.2, 1.0, Color("#6a3a34")], [1, -4.0, -.6, 1.0, 2.2, 1.1, Color("#6a3a34")], [3, .6, 4.0, 1.0, 2.2, 1.1, Color("#6a3a34")]], doors = [[1, 2.4, [.1, .9, 2.0, 0.0], Color("#6a3a34")]]}]}],
	"mv08": [  # Lammhult
		# the furniture shop: white sheet metal over glass, its low part's glass set back under the front. Guessed: the wings behind
		{name = "Möbler", worn = 1, at = Vector2(-875, 980), out = Vector2(0, 1), parts = [
			{x = [-1.0, 22.8], v = [-10.2, -2.6], floor = Vector2(8, 0), h = 5.2, col = Color("#3a3c3e"), sides = [], panes = [[0, -11.8, 11.8, .1, 3.0, 2.4, DARK]], bands = [[5.0, 5.2, .02]],
				boxes = [["wood", Color("#dfe1df"), -1.0, 22.9, 3.0, 5.3, -2.7, 0.0], ["solid", Color("#8f9290"), -.9, 22.8, 2.9, 3.0, -2.6, -.05], ["solid", DARK, 4.9, 5.05, -3, 3.0, -.4, -.25], ["solid", DARK, 10.9, 11.05, -3, 3.0, -.4, -.25], ["solid", DARK, 16.9, 17.05, -3, 3.0, -.4, -.25], ["solid", DARK, 22.5, 22.65, -3, 3.0, -.4, -.25],
					["plaster", Color("#77756f"), -1.0, 22.8, -3, .1, -2.7, -.1]],
				text = [["MÖBLER", 0, 0.0, 3.5, 1.15, Color("#b5342b"), 2.7]]},
			{x = [-22.9, -1.0], v = [-10.2, 0], h = 6.9, col = Color("#dfe1df"), cls = "wood", trim = Color("#8f9290"), sash = DARK, sides = [], bands = [[6.75, 6.95, .06]], foot = [.3, Color("#77756f")],
				wins = [[0, -3.0, [4.1, 1.3, 1.6, 0.0]], [0, .2, [4.1, 1.3, 1.6, 0.0]], [0, 3.4, [4.1, 1.3, 1.6, 0.0]], [0, 6.6, [4.1, 1.3, 1.6, 0.0]]],
				boxes = [["plaster", Color("#8a7a66"), -22.8, -1.0, 0, 3.0, 0, .05], ["solid", Color("#8d9296"), -15.7, -14.2, 5.0, 5.75, 0, .7], ["solid", Color("#8d9296"), -12.5, -11.0, 5.0, 5.75, 0, .7], ["solid", Color("#8d9296"), -9.3, -7.8, 5.0, 5.75, 0, .7], ["solid", Color("#8d9296"), -6.1, -4.6, 5.0, 5.75, 0, .7]],
				panes = [[0, -10.4, -3.4, .4, 2.8, 1.7, DARK], [0, 3.0, 10.4, .4, 2.8, 1.8, DARK]], doors = [[0, 0, [.1, 2.0, 2.5, 0.0], Color("#7a5a3a")]]},
			{x = [-6.6, 2.6], v = [-21.8, -10.2], h = 6.0, col = Color("#cfd2d0"), cls = "wood", sides = []}], shapes = [{ring = [[-18.0, -29.9], [-15.6, -30.1], [-28.7, -117.8], [-49.9, -115.6], [-43.8, -72.4], [-40.4, -72.8], [-39.7, -67.4], [-33.3, -68.0], [-25.1, -16.7], [-23.3, -2.6], [-23.2, -10.2], [-14.8, -10.1]], h = 6.0, col = Color("#cfd2d0"), cls = "wood", floor = [-12, -5]}]},
		# the red house on the corner: boards over a brick ground floor, white strips between the bays
		{name = "Röda huset", worn = 3, at = Vector2(-842, 984), out = Vector2(0, 1), parts = [
			{x = [-9.5, 9.6], v = [-10.2, 0], h = 8.6, col = Color("#80291f"), cls = "wood", trim = WHITE, sash = WHITE, eaves = true, sides = [0, 1, 2, 3], step = 3.1, rows = [[3.7, 1.5, 1.35, 0.0], [6.4, 1.5, 1.35, 0.0]], roof = [SHEET, 1.5, .6],
				boxes = [["brick", Color("#6d463a"), -9.6, 9.7, -3, 3.1, -10.3, .1], ["solid", WHITE, -9.65, -9.35, 3.1, 8.6, -.1, .1], ["solid", WHITE, -3.1, -2.85, 3.1, 8.6, -.1, .08], ["solid", WHITE, 3.0, 3.25, 3.1, 8.6, -.1, .08], ["solid", WHITE, 9.4, 9.7, 3.1, 8.6, -.1, .1], ["solid", WHITE, -9.6, 9.7, 3.0, 3.15, -10.3, .12]],
				panes = [[0, -8.4, -5.2, .8, 2.5, 1.6, WHITE, .12], [0, -3.6, -.4, .8, 2.5, 1.6, WHITE, .12], [0, 2.4, 4.8, .8, 2.5, 1.2, WHITE, .12], [0, 6.0, 8.4, .8, 2.5, 1.2, WHITE, .12]], doors = [[0, 1.0, [.1, 1.1, 2.3, 0.0], Color("#5a4438"), .12]]},
			{x = [-.4, 9.6], v = [-19.3, -10.2], floor = Vector2(0, 0), h = 8.6, col = Color("#80291f"), cls = "wood", trim = WHITE, sash = WHITE, eaves = true, sides = [1, 3], step = 3.1, rows = [[3.7, 1.5, 1.35, 0.0], [6.4, 1.5, 1.35, 0.0]], roof = [SHEET, 1.5, .6],
				boxes = [["brick", Color("#6d463a"), -.5, 9.7, -3, 3.1, -19.4, -10.2]]}]},
		# the bank's house: its brick gable towards the square, balconies in a white strip. Guessed: the long sides
		{name = "Banken", at = Vector2(-755, 980), out = Vector2(0, 1), parts = [
			{x = [-6.8, 6.8], v = [-23.1, 0], h = 6.6, col = Color("#93503c"), cls = "brick", trim = WHITE, sash = WHITE, verge = true, eaves = true, sides = [1, 3], step = 3.6, rows = [[3.6, 1.5, 1.3, 0.0]], roof = [Color("#7c5038"), 4.6, .35], gable = true,
				boxes = [["plaster", WHITE, -1.4, 4.4, 0, 9.0, -.1, .06], ["solid", WHITE, -2.6, 4.4, 5.7, 6.6, .05, 1.3], ["solid", WHITE, -6.8, 6.8, 2.75, 3.1, 0, .9]],
				wins = [[0, 2.7, [3.5, 2.4, 1.7, 0.0], .07], [0, .1, [3.7, 1.2, 1.5, 0.0], .07], [0, -.1, [6.75, 1.3, 1.4, 0.0], .07], [0, 2.7, [6.65, 2.0, 1.7, 0.0], .07]], panes = [[0, -6.0, -1.8, .5, 2.6, 1.4, WHITE], [0, .6, 6.0, .5, 2.6, 1.4, WHITE, .07]], doors = [[0, -.6, [.1, 1.3, 2.3, 0.0], Color("#7d8388"), .07]]},
			{x = [-11.3, -6.8], v = [-10.7, -2.2], h = 3.2, col = WHITE, trim = Color("#8f9290"), sides = [], bands = [[3.0, 3.2, .12]], panes = [[0, -1.8, 1.8, .4, 2.5, 1.2, DARK]]}]},
		# the restaurant's house: two storeys of brick and one of pale sheet metal
		{name = "Tegelhuset", worn = 3, at = Vector2(-848, 1015), out = Vector2(.37, -.93), parts = [
			{x = [-13.8, 13.8], v = [-13.1, 0], h = 8.7, col = Color("#7d5546"), cls = "brick", trim = WHITE, sash = WHITE, eaves = true, step = 3.4, rows = [[.9, 1.7, 1.6, 0.0], [3.7, 1.5, 1.3, 0.0], [6.6, 1.4, 1.25, 0.0]], roof = [SHEET, 1.6, .6], over = .1,
				boxes = [["wood", Color("#a7b0b8"), -13.9, 13.9, 5.9, 8.7, -13.2, .1]], doors = [[0, 1.75, [.1, 1.2, 2.3, 0.0], Color("#4b3a30"), .12]]},
			{x = [-13.6, .5], v = [-20.0, -13.1], floor = Vector2(0, 0), h = 5.9, col = Color("#7d5546"), cls = "brick", trim = WHITE, sash = WHITE, sides = [1, 2, 3], step = 3.4, rows = [[.9, 1.5, 1.4, 0.0], [3.7, 1.5, 1.3, 0.0]], bands = [[5.7, 5.9, .15]]}]},
		# the low shop beside it: dark sheet metal, a glazed way in
		{name = "Butiken", worn = 1, at = Vector2(-803, 973), out = Vector2(-.17, .98), parts = [
			{x = [-9.9, 9.9], v = [-21.5, 0], h = 4.0, col = Color("#525c66"), cls = "wood", trim = Color("#d9dcdc"), sides = [], bands = [[3.85, 4.05, .1]], panes = [[0, -4.0, 5.5, .2, 2.9, 1.6, WHITE], [1, -8.0, -2.0, .4, 2.6, 1.5, WHITE]],
				boxes = [["solid", WHITE, -4.4, 6.0, 2.9, 3.15, 0, 2.0], ["solid", Color("#b3322c"), -9.95, -7.4, .2, 3.6, -.3, .08]]}]}],
	"vaxjo": [
		{name = "Väderkvarnen", at = Vector2(179, 466), draw = "_mill"},
		{name = "Katedralskolan", at = Vector2(890, -150), draw = "_aula"},
		# Smålandsposten on Norra Järnvägsgatan's corner, seen from the crossing to the north-west. Guessed: the yard and the east side
		{name = "Smålandsposten", worn = 3, at = Vector2(380, 250), out = Vector2(0, -1), parts = [
			{x = [-6.6, 19.3], v = [-13.5, 0], h = 10.0, col = Color("#a8894e"), cls = "brick", foot = [3.25, Color("#4b5150")], trim = Color("#5a5d5c"), sash = Color("#d9d8d2"), verge = true, eaves = true, sides = [0], step = 2.9, rows = [[4.3, 1.25, 1.6, 0.0], [7.5, 1.25, 1.6, 0.0]], roof = [Color("#43464a"), 4.6, .45], gable = true, ridge = "x",
				boxes = [["solid", Color("#c2b7ae"), 19.2, 19.36, 3.3, 13.0, -7.9, -5.6], ["plaster", Color("#4c5357"), 6, 7.2, 12, 14.8, -8, -6.8], ["plaster", Color("#4c5357"), -1, 1.4, 12, 14.4, -5.4, -4.4]],
				wins = [[3, 0, [4.2, 1.9, 1.9, 0.0], .06], [3, 0, [7.3, 1.9, 1.9, 0.0], .06], [3, 0, [10.4, 1.9, 1.9, 0.0], .06], [3, 4.9, [4.2, 1.5, 1.7, 0.0]]],
				panes = [[0, -12.0, -4.6, 1.4, 2.9, 1.2, DARK, .08], [0, -1.6, 2.6, 1.4, 2.9, 1.2, DARK, .08], [0, 5.0, 9.6, 1.4, 2.9, 1.2, DARK, .08], [3, -4.6, 6.2, 1.4, 2.9, 1.2, DARK, .08]], doors = [[0, -3.1, [.1, 1.6, 2.7, 0.0], Color("#2b2f30"), .08]],
				text = [["ORTSTIDNINGEN", 0, 7.4, 6.35, .62, Color("#1f3a5c")]]},
			{x = [3, 18.9], v = [-39.5, -13.5], floor = Vector2(18.5, -26), h = 6.3, col = Color("#c9a883"), trim = Color("#b59a7c"), sash = Color("#e2ded4"), sides = [3], step = 3.7, rows = [[4.1, 1.7, 1.3, 0.0]], roof = [Color(.24, .25, .27, .5), 2.4, .4], panes = [[3, -11.5, -8.8, .5, 2.6, 1.35, DARK], [3, -3.2, -.8, .5, 2.6, 1.2, DARK], [3, 2.4, 4.6, .8, 2.4, 1.1, DARK], [3, 6.4, 8.6, .8, 2.4, 1.1, DARK]],
				doors = [[3, -5.9, [.1, 1.6, 2.9, 0.0], Color("#8b9492"), .1]], text = [["ORTSTIDNINGEN", 3, -6, 3.35, .45, Color("#1f3a5c")]], boxes = [["solid", Color("#3f7fc0"), 18.9, 19.7, 5.2, 5.28, -36, -34.2], ["solid", Color("#3f7fc0"), 18.9, 19.7, 5.2, 5.28, -32.3, -30.5], ["solid", Color("#3f7fc0"), 18.9, 19.7, 2.4, 2.48, -36, -33.6], ["solid", Color("#3f7fc0"), 18.9, 19.7, 2.4, 2.48, -32, -29.6]]},
			{x = [-19.2, -6.6], v = [-12.5, 0], h = 9.8, col = Color("#d3c49a"), foot = [.8, Color("#8b867c")], trim = Color("#e0d8c2"), sash = Color("#e6e2d6"), eaves = true, sides = [0, 1, 2], step = 2.4, rows = [[1.5, 1.0, 1.8, 0.0], [4.6, 1.0, 1.7, 0.0], [7.4, 1.0, 1.4, 0.0]], bands = [[3.9, 4.05, .06], [9.5, 9.8, .3]], roof = [Color("#46484a"), 3.6, .4], gable = true, ridge = "x"},
			{x = [-20.5, 3], v = [-39.5, -13], floor = Vector2(-20.5, -26), h = 4.2, col = Color("#b9ab94"), trim = Color("#a59a86"), sides = [1, 2], step = 4.2, rows = [[1.3, 1.6, 1.3, 0.0]], roof = [Color(.3, .31, .33, .5), .4, .2]}]},
		# Karolinerhuset by the cathedral: red plaster between pale pilasters. Guessed: the back and the ends
		{name = "Karolinerhuset", worn = 4, at = Vector2(420, 286), out = Vector2(0, 1), parts = [
			{x = [-14.0, 14.0], v = [-12.2, 0], h = 7.7, col = Color("#a8452c"), foot = [.3, Color("#8d877c")], trim = Color("#ddd0b0"), sash = Color("#ddd0b0"), eaves = true, sides = [1, 2, 3], step = 3.75, rows = [[1.3, 1.15, 1.75, 0.0], [4.9, 1.15, 1.75, 0.0]], roof = [Color("#3d4147"), 3.6, .7],
				bands = [[7.25, 7.72, .3]], posts = [[0, 3.9, 0, 7.3, 1.1, .14, Color("#ddd0b0")], [1, 3.9, 0, 7.3, 1.1, .14, Color("#ddd0b0")], [2, 3.9, 0, 7.3, 1.1, .14, Color("#ddd0b0")], [3, 3.9, 0, 7.3, 1.1, .14, Color("#ddd0b0")]],
				wins = [[0, -11.25, [1.3, 1.15, 1.75, 0.0]], [0, -7.5, [1.3, 1.15, 1.75, 0.0]], [0, -3.75, [1.3, 1.15, 1.75, 0.0]], [0, 3.75, [1.3, 1.15, 1.75, 0.0]], [0, 7.5, [1.3, 1.15, 1.75, 0.0]], [0, 11.25, [1.3, 1.15, 1.75, 0.0]], [0, -11.25, [4.9, 1.15, 1.75, 0.0]], [0, -7.5, [4.9, 1.15, 1.75, 0.0]], [0, -3.75, [4.9, 1.15, 1.75, 0.0]], [0, 0.0, [4.9, 1.15, 1.75, 0.0]], [0, 3.75, [4.9, 1.15, 1.75, 0.0]], [0, 7.5, [4.9, 1.15, 1.75, 0.0]], [0, 11.25, [4.9, 1.15, 1.75, 0.0]]], doors = [[0, 0, [.1, 1.4, 3.0, 0.0], Color("#6f6a68")]],
				boxes = [["solid", Color("#3d4147"), -8.4, -6.6, 8.6, 9.7, -2.8, -0.7], ["solid", Color("#3d4147"), -0.9, 0.9, 8.6, 9.7, -2.8, -0.7], ["solid", Color("#3d4147"), 6.6, 8.4, 8.6, 9.7, -2.8, -0.7], ["brick", Color("#5a4a44"), -5.5, -4.5, 9, 12.2, -6.6, -5.6], ["brick", Color("#5a4a44"), 4.5, 5.5, 9, 12.2, -6.6, -5.6]],
				panes = [[0, -8.1, -6.9, 8.85, 9.45, 1.2, Color("#ddd0b0"), -.72], [0, -.6, .6, 8.85, 9.45, 1.2, Color("#ddd0b0"), -.72], [0, 6.9, 8.1, 8.85, 9.45, 1.2, Color("#ddd0b0"), -.72]]}]},
		# Utvandrarnas hus: narrow openings in dark brick, a storey of timber and glass under a wide roof. Guessed: the north and west sides
		{name = "Utvandrarnas hus", worn = 3, at = Vector2(206, 526), out = Vector2(1, 0), parts = [
			{x = [-13.6, 13.5], v = [-39.6, 0], h = 4.5, col = Color("#4b3d38"), cls = "brick", trim = Color("#2c2524"), sash = Color("#2c2524"), sides = [0, 1], step = 1.85, rows = [[.5, .4, 2.7, 0.0]], bands = [[4.5, 4.62, .06]],
				text = [["UTVANDRARNAS HUS", 0, 1.0, 3.6, .55, Color("#c99a35")], ["UTVANDRARNAS HUS", 1, 14.0, 3.6, .42, Color("#c99a35")]], doors = [[1, 17.6, [.1, 2.0, 2.5, 0.0], Color("#5c2f27"), .02]]},
			{x = [-13.1, 13.0], v = [-39.1, -.5], floor = Vector2(0, 0), h = 7.6, col = Color("#8a5836"), cls = "wood", trim = Color("#6a2f27"), sash = Color("#6a2f27"), sides = [0, 1, 2, 3], step = 5.1, rows = [[6.4, 4.8, 1.0, 0.0]],
				posts = [[0, 6.4, 4.6, 7.6, .3, .2, Color("#6a2f27")], [1, 5.5, 4.6, 7.6, .3, .2, Color("#6a2f27")], [2, 6.4, 4.6, 7.6, .3, .2, Color("#6a2f27")], [3, 5.5, 4.6, 7.6, .3, .2, Color("#6a2f27")]],
				boxes = [["solid", Color("#3b322f"), -14.4, 14.3, 7.6, 7.95, -40.4, 0.8], ["solid", Color("#6a2f27"), -14.45, 14.35, 7.5, 7.62, -40.45, 0.85], ["wood", Color("#6a4632"), -6, 6, 7.9, 9.0, -27, -14], ["solid", Color("#3b322f"), -6.8, 6.8, 9.0, 9.25, -27.8, -13.2]]},
			{x = [13.5, 21.4], v = [-39.6, -32.8], h = 5.6, col = Color("#4b3d38"), cls = "brick", trim = Color("#2c2524"), step = 1.85, rows = [[1.2, .4, 2.7, 0.0]], bands = [[5.6, 5.75, .06]]}]},
		# the concert hall: white frames with tall glass round the hall's own block. Guessed: the back
		{name = "Konserthuset", worn = 1, at = Vector2(-143, -1), out = Vector2(0, 1), parts = [
			{x = [3.2, 11.2], v = [-6, 1.6], h = 3.5, col = Color("#e6e6e2"), trim = Color("#e6e6e2"), sides = [], panes = [[0, -3.6, 3.6, .1, 2.6, 1.2, Color("#e6e6e2")]], text = [["VÄXJÖ KONSERTHUS", 0, 0, 2.8, .42, Color("#2c3034")]]}],
			shapes = [{h = 9.6, col = Color("#e6e6e2"), floor = [0, 0], glass = [[.3, 0, 1, 7.6, 1.5]], open = -30, inset = .45}, {ring = [[-13, -44], [13, -44], [15, -22], [8, -11], [0, -9], [-8, -11], [-15, -22]], h = 16.5, col = Color("#dededa"), floor = [0, 0]}]},
		# the old school beside it, and the glass between them
		{name = "Konferenshuset", worn = 3, at = Vector2(-95, -12), out = Vector2(0, 1), parts = [
			{x = [-14.8, 14.4], v = [-28.9, 0], h = 8.0, col = Color("#84402f"), cls = "brick", foot = [.9, Color("#8a857c")], trim = Color("#e2e0d8"), sash = Color("#e2e0d8"), sides = [0, 1, 2, 3], step = 2.7, rows = [[1.3, 1.7, 2.2, .6], [5.1, 1.5, 1.9, 0.0]], roof = [Color("#3a3d42"), 6.6, .4], bands = [[7.75, 8.0, .2]],
				boxes = [["solid", Color("#33363a"), -10.6, -8.6, 8.6, 10.9, -4.6, -0.6], ["solid", Color("#33363a"), -5.8, -3.8, 8.6, 10.9, -4.6, -0.6], ["solid", Color("#33363a"), -1, 1, 8.6, 10.9, -4.6, -0.6], ["solid", Color("#33363a"), 3.8, 5.8, 8.6, 10.9, -4.6, -0.6], ["solid", Color("#33363a"), 8.6, 10.6, 8.6, 10.9, -4.6, -0.6]], wins = [[0, -9.6, [9.1, 1.3, 1.4, 0.0], -0.58], [0, -4.8, [9.1, 1.3, 1.4, 0.0], -0.58], [0, 0, [9.1, 1.3, 1.4, 0.0], -0.58], [0, 4.8, [9.1, 1.3, 1.4, 0.0], -0.58], [0, 9.6, [9.1, 1.3, 1.4, 0.0], -0.58]]}]},
		{name = "Länken", worn = 1, at = Vector2(-118, -16), out = Vector2(0, 1), parts = [], shapes = [{h = 6.0, col = Color("#9aa0a2"), floor = [0, 0], glass = [[.2, 0, 1, 5.4, 1.1]], open = -99, inset = .1}]},
		{name = "Länken", worn = 1, at = Vector2(-167, -19), out = Vector2(0, 1), parts = [], shapes = [{h = 6.0, col = Color("#9aa0a2"), floor = [0, 0], glass = [[.2, 0, 1, 5.4, 1.1]], open = -99, inset = .1}]},
		# the governor's house on Stortorget, 1848. Guessed: the back
		{name = "Residenset", at = Vector2(249, 157), out = Vector2(0, 1), parts = [
			{x = [-27.6, 27.4], v = [-15.2, 0], h = 9.4, col = Color("#e2cf9c"), foot = [.7, Color("#9a958a")], trim = Color("#eceae2"), sash = Color("#5b6455"), sides = [0, 1, 2, 3], step = 3.4, rows = [[1.6, 1.25, 2.0, 0.0], [5.4, 1.3, 2.4, 0.0]], roof = [Color(.24, .26, .28, .5), 2.6, .5], bands = [[4.6, 4.85, .08], [8.6, 9.4, .2]]},
			{x = [-9.0, 9.0], v = [-15.4, .5], floor = Vector2(0, 0), h = 9.9, col = Color("#e2cf9c"), foot = [.7, Color("#9a958a")], trim = Color("#eceae2"), sash = Color("#5b6455"), sides = [0], step = 3.4, rows = [[5.4, 1.3, 2.4, 0.0]], bands = [[4.6, 4.85, .08], [8.9, 9.7, .3]],
				wins = [[0, -6.9, [1.6, 1.25, 2.0, 0.0]], [0, 6.9, [1.6, 1.25, 2.0, 0.0]]], doors = [[0, -3.4, [.9, 1.7, 3.4, 0.0], Color("#3a4034")], [0, 0, [.9, 1.7, 3.4, 0.0], Color("#3a4034")], [0, 3.4, [.9, 1.7, 3.4, 0.0], Color("#3a4034")]],
				boxes = [["plaster", Color("#dccb9d"), -8.7, 8.7, 9.7, 11.3, -6, 0.35], ["solid", Color("#eceae2"), -8.85, 8.85, 11.3, 11.45, -6.1, 0.5], ["plaster", Color("#d5cfc0"), -6, 6, 4.5, 5.0, 0.4, 3.2], ["solid", Color("#6f8a7c"), -6.15, 6.15, 5.0, 5.08, 0.4, 3.35], ["plaster", Color("#c9c2b2"), -6, 6, 5.9, 6.05, 3.0, 3.2], ["plaster", Color("#c9c2b2"), -6, -5.8, 5.9, 6.05, 0.5, 3.2], ["plaster", Color("#c9c2b2"), 5.8, 6, 5.9, 6.05, 0.5, 3.2], ["plaster", Color("#cfc3a6"), -5.7, -5.1000000000000005, 0.85, 4.5, 2.5, 3.1], ["plaster", Color("#cfc3a6"), -2.1999999999999997, -1.5999999999999999, 0.85, 4.5, 2.5, 3.1], ["plaster", Color("#cfc3a6"), 1.5999999999999999, 2.1999999999999997, 0.85, 4.5, 2.5, 3.1], ["plaster", Color("#cfc3a6"), 5.1000000000000005, 5.7, 0.85, 4.5, 2.5, 3.1], ["plaster", Color("#c9c2b2"), -5.99, -5.8100000000000005, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), -5.335, -5.155, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), -4.68, -4.5, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), -4.025, -3.8450000000000006, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), -3.37, -3.1900000000000004, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), -2.715, -2.535, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), -2.06, -1.8800000000000001, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), -1.4050000000000005, -1.2250000000000003, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), -0.7500000000000001, -0.5700000000000002, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), -0.09499999999999989, 0.0850000000000001, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), 0.5600000000000004, 0.7400000000000003, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), 1.2149999999999996, 1.3949999999999998, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), 1.8699999999999999, 2.05, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), 2.5250000000000004, 2.705, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), 3.1799999999999997, 3.3599999999999994, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), 3.835000000000001, 4.015000000000001, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), 4.49, 4.67, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), 5.145, 5.324999999999999, 5.08, 5.9, 3.02, 3.18], ["plaster", Color("#c9c2b2"), 5.800000000000001, 5.98, 5.08, 5.9, 3.02, 3.18]],
				treads = [[-6.2, 6.2, .4, 3.3, .85], [-6.2, 6.2, 3.3, 3.7, .6], [-6.2, 6.2, 3.7, 4.1, .35]],
				text = [["UPPFÖRDT UNDER OSCAR I:s REGERING", 0, 0, 10.65, .42, Color("#b08a3c"), -.12], ["MDCCCXLVIII", 0, 0, 9.95, .36, Color("#b08a3c"), -.12]]}]},
		# the bishop's house, Östrabo. Guessed: the ends and the garden side
		{name = "Östrabo", at = Vector2(843, 102), out = Vector2(-1, 0), parts = [
			{x = [-16.9, 16.9], v = [-15.4, 0], h = 7.6, col = Color("#d9ab4a"), cls = "wood", foot = [.6, Color("#8d877c")], trim = Color("#e6e4dc"), sash = Color("#e6e4dc"), eaves = true, sides = [0, 2], step = 3.0, rows = [[1.2, 1.25, 2.1, 0.0], [4.7, 1.25, 2.1, 0.0]], roof = [Color("#a5523a"), 4.6, .5], gable = true, bands = [[4.0, 4.15, .06]],
				posts = [[0, 33, 0, 7.4, .5, .12, Color("#e6e4dc")]], boxes = [["plaster", Color("#d8d5cc"), -9.6, -8.4, 10, 13.1, -8.3, -7.1], ["plaster", Color("#d8d5cc"), 8.4, 9.6, 10, 13.1, -8.3, -7.1]]},
			{x = [-5.7, 5.7], v = [-15.0, .5], floor = Vector2(0, 0), h = 7.7, col = Color("#d9ab4a"), cls = "wood", foot = [.6, Color("#8d877c")], trim = Color("#e6e4dc"), sash = Color("#e6e4dc"), verge = true, eaves = true, sides = [], roof = [Color("#a5523a"), 3.6, .3], gable = true, bands = [[7.3, 7.7, .12]],
				wins = [[0, -3.0, [4.7, 1.25, 2.1, 0.0]], [0, 0, [4.7, 1.1, 2.3, 0.0]], [0, 3.0, [4.7, 1.25, 2.1, 0.0]], [0, -3.0, [1.2, 1.25, 2.1, 0.0]], [0, 3.0, [1.2, 1.25, 2.1, 0.0]], [0, 0, [8.2, 3.2, 1.6, 1.5]]], doors = [[0, 0, [.6, 1.5, 2.6, 0.0], Color("#4a2a34")]],
				posts = [[0, 10.8, .6, 7.4, .55, .16, Color("#e6e4dc")]], boxes = [["solid", Color("#e6e4dc"), -5, 5, 3.8, 4.1, 0.4, 2.6], ["solid", Color("#e6e4dc"), -5, 5, 4.85, 4.95, 2.45, 2.6], ["solid", Color("#e6e4dc"), -4.77, -4.43, 0.5, 3.8, 2.1, 2.45], ["solid", Color("#e6e4dc"), -1.8699999999999999, -1.53, 0.5, 3.8, 2.1, 2.45], ["solid", Color("#e6e4dc"), 1.53, 1.8699999999999999, 0.5, 3.8, 2.1, 2.45], ["solid", Color("#e6e4dc"), 4.43, 4.77, 0.5, 3.8, 2.1, 2.45], ["solid", Color("#e6e4dc"), -4.95, -4.8500000000000005, 4.1, 4.85, 2.47, 2.58], ["solid", Color("#e6e4dc"), -4.25, -4.15, 4.1, 4.85, 2.47, 2.58], ["solid", Color("#e6e4dc"), -3.5500000000000003, -3.4500000000000006, 4.1, 4.85, 2.47, 2.58], ["solid", Color("#e6e4dc"), -2.8500000000000005, -2.750000000000001, 4.1, 4.85, 2.47, 2.58], ["solid", Color("#e6e4dc"), -2.1500000000000004, -2.0500000000000007, 4.1, 4.85, 2.47, 2.58], ["solid", Color("#e6e4dc"), -1.4500000000000004, -1.3500000000000003, 4.1, 4.85, 2.47, 2.58], ["solid", Color("#e6e4dc"), -0.7500000000000011, -0.650000000000001, 4.1, 4.85, 2.47, 2.58], ["solid", Color("#e6e4dc"), -0.05000000000000089, 0.049999999999999115, 4.1, 4.85, 2.47, 2.58], ["solid", Color("#e6e4dc"), 0.6499999999999992, 0.7499999999999993, 4.1, 4.85, 2.47, 2.58], ["solid", Color("#e6e4dc"), 1.3499999999999994, 1.4499999999999995, 4.1, 4.85, 2.47, 2.58], ["solid", Color("#e6e4dc"), 2.05, 2.1499999999999995, 4.1, 4.85, 2.47, 2.58], ["solid", Color("#e6e4dc"), 2.749999999999999, 2.8499999999999988, 4.1, 4.85, 2.47, 2.58], ["solid", Color("#e6e4dc"), 3.4499999999999984, 3.549999999999998, 4.1, 4.85, 2.47, 2.58], ["solid", Color("#e6e4dc"), 4.1499999999999995, 4.249999999999999, 4.1, 4.85, 2.47, 2.58], ["solid", Color("#e6e4dc"), 4.849999999999999, 4.949999999999998, 4.1, 4.85, 2.47, 2.58]],
				treads = [[-5, 5, .4, 2.7, .5], [-1.6, 1.6, 2.7, 3.1, .25]]},
			{x = [16.9, 21.2], v = [-11.8, -1.3], h = 4.0, col = Color("#d9ab4a"), cls = "wood", foot = [.6, Color("#8d877c")], trim = Color("#e6e4dc"), sides = [0, 3], step = 3.2, rows = [[1.2, 1.2, 1.9, 0.0]], roof = [Color("#a5523a"), 1.6, .3]},
			{x = [-20.3, -16.9], v = [-12.2, -2.4], h = 4.0, col = Color("#d9ab4a"), cls = "wood", foot = [.6, Color("#8d877c")], trim = Color("#e6e4dc"), sides = [0, 1], step = 3.2, rows = [[1.2, 1.2, 1.9, 0.0]], roof = [Color("#a5523a"), 1.6, .3]}]},
		{name = "Östrabos flygel", worn = 3, at = Vector2(807, 76), out = Vector2(0, 1), parts = [{x = [-9.2, 9.2], v = [-10.2, 0], h = 3.9, col = Color("#7f2a20"), cls = "wood", foot = [.4, Color("#8d877c")], trim = Color("#e6e4dc"), sash = Color("#e6e4dc"), verge = true, eaves = true, step = 2.9, rows = [[1.2, 1.15, 1.5, 0.0]], roof = [Color("#a5523a"), 3.6, .4], gable = true}]},
		{name = "Östrabos flygel", worn = 3, at = Vector2(815, 131), out = Vector2(0, -1), parts = [{x = [-8.9, 8.9], v = [-10.1, 0], h = 3.9, col = Color("#7f2a20"), cls = "wood", foot = [.4, Color("#8d877c")], trim = Color("#e6e4dc"), sash = Color("#e6e4dc"), verge = true, eaves = true, step = 2.9, rows = [[1.2, 1.15, 1.5, 0.0]], roof = [Color("#a5523a"), 3.6, .4], gable = true}]},
		{name = "Östrabos flygel", worn = 3, at = Vector2(788, 75), out = Vector2(0, 1), parts = [{x = [-6.8, 6.8], v = [-7.9, 0], h = 3.9, col = Color("#7f2a20"), cls = "wood", foot = [.4, Color("#8d877c")], trim = Color("#e6e4dc"), sash = Color("#e6e4dc"), verge = true, eaves = true, step = 2.9, rows = [[1.2, 1.15, 1.5, 0.0]], roof = [Color("#a5523a"), 3.6, .4], gable = true}]},
		{name = "Östrabos flygel", worn = 3, at = Vector2(796, 138), out = Vector2(0, -1), parts = [{x = [-5.7, 5.7], v = [-7.9, 0], h = 3.9, col = Color("#7f2a20"), cls = "wood", foot = [.4, Color("#8d877c")], trim = Color("#e6e4dc"), sash = Color("#e6e4dc"), verge = true, eaves = true, step = 2.9, rows = [[1.2, 1.15, 1.5, 0.0]], roof = [Color("#a5523a"), 3.6, .4], gable = true}]},
		# the city library: a stone box on white pillars over glass. Guessed: the round reading room
		{name = "Stadsbiblioteket", worn = 3, at = Vector2(-262, -8), out = Vector2(1, 0), parts = [
			{x = [-15.8, 15.8], v = [-34.5, -2.6], h = 3.6, col = Color("#3b4146"), trim = Color("#2f3236"), sides = [], panes = [[0, -15.8, 15.8, .1, 3.3, 1.9, Color("#2f3236")], [1, -15.9, 15.9, .1, 3.3, 1.9, Color("#2f3236")], [3, -15.9, 15.9, .1, 3.3, 1.9, Color("#2f3236")]],
				boxes = [["plaster", Color(.78, .69, .53, .5), -18.3, 18.3, 3.6, 9.4, -37.1, 0], ["solid", Color("#8f908c"), -18.35, 18.35, 9.4, 9.6, -37.15, .05], ["solid", Color("#e8e7e2"), -17.83, -17.17, -0.4, 3.6, -1.1300000000000001, -0.47000000000000003], ["solid", Color("#e8e7e2"), -10.83, -10.17, -0.4, 3.6, -1.1300000000000001, -0.47000000000000003], ["solid", Color("#e8e7e2"), -3.83, -3.17, -0.4, 3.6, -1.1300000000000001, -0.47000000000000003], ["solid", Color("#e8e7e2"), 3.17, 3.83, -0.4, 3.6, -1.1300000000000001, -0.47000000000000003], ["solid", Color("#e8e7e2"), 10.17, 10.83, -0.4, 3.6, -1.1300000000000001, -0.47000000000000003], ["solid", Color("#e8e7e2"), 17.17, 17.83, -0.4, 3.6, -1.1300000000000001, -0.47000000000000003], ["solid", Color("#e8e7e2"), -17.83, -17.17, -0.4, 3.6, -9.33, -8.67], ["solid", Color("#e8e7e2"), -17.83, -17.17, -0.4, 3.6, -17.33, -16.67], ["solid", Color("#e8e7e2"), -17.83, -17.17, -0.4, 3.6, -25.33, -24.67], ["solid", Color("#e8e7e2"), -17.83, -17.17, -0.4, 3.6, -33.33, -32.67], ["solid", Color("#e8e7e2"), 17.17, 17.83, -0.4, 3.6, -9.33, -8.67], ["solid", Color("#e8e7e2"), 17.17, 17.83, -0.4, 3.6, -17.33, -16.67], ["solid", Color("#e8e7e2"), 17.17, 17.83, -0.4, 3.6, -25.33, -24.67], ["solid", Color("#e8e7e2"), 17.17, 17.83, -0.4, 3.6, -33.33, -32.67]],
				text = [["BIBLIOTEK", 0, -11.0, 4.3, 1.25, Color("#c2a23a"), 2.75]]}],
			shapes = [{ring = "round", h = 7.5, col = Color(.78, .69, .53, .5), floor = [0, -55], glass = [[.4, 0, 1, 3.0, 1.4]], open = -99, inset = .3}]}],
	"jonkoping": [
		# Stora Hotellet, 1860. Guessed: how long the front is, the sides and the back
		{name = "Stora Hotellet", worn = 3, at = Vector2(170, -460), out = Vector2(-1, 0), parts = [
			{x = [-47.9, -13.0], v = [-16.0, 0], h = 14.8, col = Color("#a23f2b"), trim = Color("#dccf9f"), sash = Color("#dccf9f"), sides = [0, 1, 3], step = 4.9, rows = [[6.2, 1.3, 1.5, 0.0], [9.0, 1.5, 2.3, .2], [12.3, 1.2, 1.3, 0.0]], roof = [Color(.2, .21, .23, .5), 3.6, .6], bands = [[4.7, 5.0, .15], [14.0, 14.8, .4]],
				boxes = [["plaster", Color(.72, .67, .52, .5), -48.0, -12.9, -3, 4.7, -16.1, .12]], wins = [[0, -14.54, [.9, 1.7, 2.3, .85], .13], [0, -8.72, [.9, 1.7, 2.3, .85], .13], [0, -2.91, [.9, 1.7, 2.3, .85], .13], [0, 2.91, [.9, 1.7, 2.3, .85], .13], [0, 8.72, [.9, 1.7, 2.3, .85], .13], [0, 14.54, [.9, 1.7, 2.3, .85], .13]]},
			{x = [13.0, 47.9], v = [-16.0, 0], h = 14.8, col = Color("#a23f2b"), trim = Color("#dccf9f"), sash = Color("#dccf9f"), sides = [0, 1, 3], step = 4.9, rows = [[6.2, 1.3, 1.5, 0.0], [9.0, 1.5, 2.3, .2], [12.3, 1.2, 1.3, 0.0]], roof = [Color(.2, .21, .23, .5), 3.6, .6], bands = [[4.7, 5.0, .15], [14.0, 14.8, .4]],
				boxes = [["plaster", Color(.72, .67, .52, .5), 12.9, 48.0, -3, 4.7, -16.1, .12]], wins = [[0, -14.54, [.9, 1.7, 2.3, .85], .13], [0, -8.72, [.9, 1.7, 2.3, .85], .13], [0, -2.91, [.9, 1.7, 2.3, .85], .13], [0, 2.91, [.9, 1.7, 2.3, .85], .13], [0, 8.72, [.9, 1.7, 2.3, .85], .13], [0, 14.54, [.9, 1.7, 2.3, .85], .13]]},
			{x = [-13.0, 13.0], v = [-18.0, .8], h = 20.6, col = Color("#a23f2b"), trim = Color("#dccf9f"), sash = Color("#dccf9f"), sides = [0], step = 4.9, rows = [[6.2, 1.4, 1.6, 0.0], [9.1, 1.6, 3.4, .8]], roof = [Color(.2, .21, .23, .5), 1.6, .3], bands = [[4.7, 5.0, .15], [14.0, 15.0, .5], [19.6, 20.6, .5]],
				posts = [[0, 5.1, 5.0, 14.0, .8, .3, Color("#dccf9f")], [0, 2.55, 15.0, 19.6, .35, .15, Color("#dccf9f")]], boxes = [["plaster", Color(.72, .67, .52, .5), -13.1, 13.1, -3, 4.7, -18, .92], ["plaster", Color("#dccf9f"), -6, 6, 20.6, 22.2, -3, .6], ["solid", Color("#2a2a2c"), -2.6, 2.6, 3.5, 3.8, .8, 3.4]],
				wins = [[0, -11.47, [15.7, 1.5, 2.2, .75]], [0, -8.93, [15.7, 1.5, 2.2, .75]], [0, -6.38, [15.7, 1.5, 2.2, .75]], [0, -3.83, [15.7, 1.5, 2.2, .75]], [0, -1.28, [15.7, 1.5, 2.2, .75]], [0, 1.28, [15.7, 1.5, 2.2, .75]], [0, 3.82, [15.7, 1.5, 2.2, .75]], [0, 6.37, [15.7, 1.5, 2.2, .75]], [0, 8.92, [15.7, 1.5, 2.2, .75]], [0, 11.47, [15.7, 1.5, 2.2, .75]], [0, -10.4, [.9, 1.9, 2.4, .95], .13], [0, -5.2, [.9, 1.9, 2.4, .95], .13], [0, 5.2, [.9, 1.9, 2.4, .95], .13], [0, 10.4, [.9, 1.9, 2.4, .95], .13]], doors = [[0, 0, [.1, 2.6, 3.0, .9], Color("#4a2f22"), .13]]},
			{x = [-47.8, 47.5], v = [-42.8, -16.0], floor = Vector2(0, 0), h = 14.0, col = Color("#b9a98a"), trim = Color("#dccf9f"), sash = Color("#dccf9f"), sides = [1, 2, 3], step = 4.4, rows = [[1.0, 1.5, 2.2, 0.0], [6.0, 1.3, 1.6, 0.0], [9.2, 1.3, 1.8, 0.0]], bands = [[13.6, 14.0, .15]]}]},
		# Grand Hotel on Hovrättstorget, 1904. Guessed: the ground floor behind the trees, the sides and the back
		{name = "Grand Hotel", worn = 4, at = Vector2(600, -293), out = Vector2(-1, 0), parts = [
			{x = [-13.0, 12.4], v = [-38.2, 0], h = 15.2, col = BUFF, trim = Color("#7c614c"), sash = Color("#d6cdb8"), sides = [0, 1, 2, 3], step = 3.1, rows = [[.8, 1.8, 2.5, .5], [5.0, 1.2, 2.0, 0.0], [8.5, 1.2, 2.0, 0.0], [12.0, 1.2, 1.8, 0.0]], bands = [[4.1, 4.4, .12], [14.7, 15.2, .35]], mansard = [Color("#3f4347"), 4.2, 2.4]},
			{x = [3.0, 13.9], v = [-20, .6], floor = Vector2(8, 0), h = 17.0, col = BUFF, trim = Color("#7c614c"), sash = Color("#d6cdb8"), sides = [0], step = 2.4, rows = [[5.0, 1.2, 2.0, 0.0], [8.5, 1.2, 2.0, 0.0], [12.0, 1.2, 1.8, 0.0], [15.0, 1.0, 1.1, 0.0]], roof = [Color("#3f4347"), 2.6, .35], gable = true, verge = true, bands = [[4.1, 4.4, .12], [14.5, 14.8, .15], [16.7, 17.0, .3]], doors = [[0, -2.4, [.1, 2.0, 2.9, .5], Color("#3d2a20")]]},
			{x = [-13.0, -7.4], v = [-7, .7], floor = Vector2(-10, 0), h = 15.6, col = BUFF, trim = Color("#7c614c"), sash = Color("#d6cdb8"), sides = [0, 1], step = 1.8, rows = [[5.0, 1.0, 2.0, 0.0], [8.5, 1.0, 2.0, 0.0], [12.0, 1.0, 1.8, 0.0]], mansard = [Color("#3f4347"), 4.8, 1.5, .5], bands = [[4.1, 4.4, .12], [15.2, 15.6, .3]], text = [["STADSHOTELL", 0, 3.4, 7.25, .8, Color("#d9d2c0"), .2]],
				arcs = [[0, .3, .75, 15.6, 3.6, 1.9, "brick", BUFF]], wins = [[0, .3, [15.75, 1.5, 1.1, 1.0], .75], [0, -1.1, [.8, 1.5, 2.5, .5]], [0, 1.4, [.8, 1.5, 2.5, .5]]], turrets = [[-12.7, .2, 1.1, 4.4, 16.4, 3.2, Color("#5c7a6c")]]}]},
		# Jönköpings teater, the other end of the same house: its half of the front, the round corner to the street. Guessed: the long side and the back
		{name = "Jönköpings teater", worn = 4, at = Vector2(595, -271), out = Vector2(-1, 0), parts = [
			{x = [-8.7, 8.6], v = [-34.9, 0], h = 15.2, col = BUFF, trim = Color("#7c614c"), sash = Color("#d6cdb8"), sides = [0, 2, 3], step = 3.1, rows = [[5.0, 1.2, 2.0, 0.0], [8.5, 1.2, 2.0, 0.0], [12.0, 1.2, 1.8, 0.0]], bands = [[4.1, 4.4, .12], [14.7, 15.2, .35]], mansard = [Color("#3f4347"), 4.2, 2.4],
				doors = [[0, -4.4, [.1, 1.5, 2.9, .6], Color("#6b2420")], [0, -1.9, [.1, 1.5, 2.9, .6], Color("#6b2420")], [0, .6, [.1, 1.5, 2.9, .6], Color("#6b2420")], [3, 4, [.1, 1.3, 2.6, .5], Color("#6b2420")]], wins = [[3, -12, [1.0, 1.4, 2.2, .5]], [3, -7, [1.0, 1.4, 2.2, .5]], [3, 9, [1.0, 1.4, 2.2, .5]]]},
			{x = [2.8, 8.6], v = [-7, .7], floor = Vector2(5, 0), h = 15.6, col = BUFF, trim = Color("#7c614c"), sash = Color("#d6cdb8"), sides = [0, 3], step = 1.8, rows = [[5.0, 1.0, 2.0, 0.0], [8.5, 1.0, 2.0, 0.0], [12.0, 1.0, 1.8, 0.0]], mansard = [Color("#3f4347"), 5.2, 1.5, .5], bands = [[4.1, 4.4, .12], [15.2, 15.6, .3]], doors = [[0, -.6, [.1, 1.3, 2.9, .6], Color("#6b2420")]],
				boxes = [["solid", Color("#4d6256"), 3.2, 6.6, 7.9, 8.02, .7, 1.7], ["solid", Color("#4d6256"), 3.2, 6.6, 8.8, 8.9, 1.62, 1.7], ["solid", Color("#4d6256"), 3.4, 6.4, 11.4, 11.52, .7, 1.6], ["solid", Color("#4d6256"), 3.4, 6.4, 12.3, 12.4, 1.52, 1.6]],
				arcs = [[0, -.6, .75, 15.6, 3.8, 2.0, "brick", BUFF]], wins = [[0, -.6, [15.75, 1.5, 1.1, 1.0], .75]], turrets = [[8.2, .2, 1.35, -.3, 16.6, 4.6, Color("#4a4f52")]]}]},
		# Munksjötornet: sixteen floors of pale panels and glass, 65 m
		{name = "Munksjötornet", worn = 1, at = Vector2(-734, 1134), out = Vector2(1, 0), parts = [{x = [-4, 4], v = [-18, -10], floor = Vector2(0, -14), h = 65.0, col = Color("#8d9392"), sides = [], text = [["MUNKSJÖTORNET", 0, 0, 61.8, 1.5, Color("#3c4448"), 10.2]]}],
			shapes = [{h = 63.8, col = Color("#d3ddd8"), floor = [0, 0], glass = [[.6, 0, 1, 4.2, 1.6], [7.4, 3.7, 15, 1.7, 1.1]], open = -99, inset = 0}]},
		# Kurhuset by the match factory. Guessed: the back
		{name = "Kurhuset", worn = 2, at = Vector2(-716, -680), out = Vector2(-.93, -.38), parts = [
			{x = [-8.2, 8.2], v = [-10.4, 0], h = 8.3, col = Color("#d9d7d0"), cls = "wood", foot = [1.4, Color("#8d8478")], trim = Color("#aab2ba"), sash = Color("#d9d7d0"), verge = true, eaves = true, sides = [1, 2, 3], step = 3.0, rows = [[2.1, 1.25, 2.0, 0.0], [5.4, 1.25, 2.0, 0.0]], roof = [Color("#bf5a30"), 3.9, .5], gable = true, bands = [[4.7, 4.9, .07]],
				wins = [[0, -6.3, [2.1, 1.25, 2.0, 0.0]], [0, -3.4, [2.1, 1.25, 2.0, 0.0]], [0, 3.4, [2.1, 1.25, 2.0, 0.0]], [0, 6.3, [2.1, 1.25, 2.0, 0.0]], [0, -6.3, [5.4, 1.25, 2.0, 0.0]], [0, -3.4, [5.4, 1.25, 2.0, 0.0]], [0, 3.4, [5.4, 1.25, 2.0, 0.0]], [0, 6.3, [5.4, 1.25, 2.0, 0.0]], [1, -1.4, [8.8, .9, 1.2, 0.0]], [1, 1.4, [8.8, .9, 1.2, 0.0]], [3, 0, [8.8, .9, 1.2, 0.0]]],
				posts = [[0, 16, 1.4, 8.1, .35, .1, Color("#aab2ba")]], boxes = [["plaster", Color("#d8d5cc"), -3.4, -2.5, 9, 13, -5.4, -4.6], ["plaster", Color("#d8d5cc"), 2.4, 3.2, 9, 12.8, -4, -3.2]]},
			{x = [-1.8, 1.8], v = [-9, .3], floor = Vector2(0, 0), h = 10.4, col = Color("#d9d7d0"), cls = "wood", foot = [1.4, Color("#8d8478")], trim = Color("#aab2ba"), sash = Color("#d9d7d0"), verge = true, eaves = true, sides = [], roof = [Color("#bf5a30"), 1.3, .3], gable = true, bands = [[4.7, 4.9, .07]],
				wins = [[0, 0, [5.4, 1.6, 2.0, 0.0]], [0, 0, [8.6, 1.5, 1.5, 0.0]]], posts = [[0, 3.2, 1.4, 10.3, .35, .1, Color("#aab2ba")]], doors = [[0, 0, [1.4, 1.2, 3.0, 0.0], Color("#8f979d")]],
				treads = [[-1.1, 1.1, .3, 1.5, 1.4], [-1.1, 1.1, 1.5, 1.8, 1.12], [-1.1, 1.1, 1.8, 2.1, .84], [-1.1, 1.1, 2.1, 2.4, .56], [-1.1, 1.1, 2.4, 2.7, .28]]}]},
		# Idas skola: brick, a green glazed roof, a half-timbered gable. Guessed: the back
		{name = "Idas skola", worn = 4, at = Vector2(-775, 383), out = Vector2(1, 0), parts = [
			{x = [-11.3, 11.3], v = [-14.6, 0], h = 5.2, col = Color("#a2604a"), cls = "brick", foot = [.9, Color("#8a7a6a")], trim = Color("#8a7a6a"), sash = Color("#e8e6de"), sides = [1, 2, 3], step = 3.0, rows = [[1.5, 1.15, 2.3, 0.0]], bands = [[4.95, 5.2, .25]], mansard = [Color("#4d6b4b"), 2.6, 1.1, 2.6],
				wins = [[0, -9.4, [1.5, 1.15, 2.3, 0.0]], [0, -6.8, [1.5, 1.15, 2.3, 0.0]], [0, 6.8, [1.5, 1.15, 2.3, 0.0]], [0, 9.4, [1.5, 1.15, 2.3, 0.0]]],
				boxes = [["solid", Color("#d9bd74"), -10.6, -5.6, 4.3, 4.8, 0, 0.05], ["solid", Color("#d9bd74"), 5.6, 10.6, 4.3, 4.8, 0, 0.05], ["brick", Color("#8f4a38"), -6.1, -5.1, 8, 12.6, -7.8, -6.8], ["brick", Color("#8f4a38"), -2.1, -1.1, 8, 12.6, -7.8, -6.8], ["brick", Color("#8f4a38"), 3.1, 4.1, 8, 12.6, -7.8, -6.8]]},
			{x = [-4.9, 4.9], v = [-12.4, .5], floor = Vector2(0, 0), h = 7.0, col = Color("#d9bd74"), foot = [.9, Color("#8a7a6a")], trim = Color("#8a7a6a"), sash = Color("#e8e6de"), sides = [], roof = [Color("#4d6b4b"), 4.7, .3], gable = true, verge = true, posts = [[0, 2.4, 5.9, 7.0, .3, .06, Color("#8f4a38")]],
				boxes = [["brick", Color("#a2604a"), -4.95, 4.95, 0, 5.9, -12.4, 0.55], ["solid", Color("#8f4a38"), -4.6, 4.6, 6.9, 7.1, 0.45, 0.58], ["solid", Color("#8f4a38"), -3, -2.75, 7.1, 8.9, 0.45, 0.57], ["solid", Color("#8f4a38"), 2.75, 3, 7.1, 8.9, 0.45, 0.57], ["solid", Color("#8f4a38"), -2.6, 2.6, 9.3, 9.5, 0.45, 0.57], ["plaster", Color("#8a7a6a"), -1.7, 1.7, 0.9, 4.5, 0.5, 0.9], ["plaster", Color("#d9bd74"), -1.1, 1.1, 11.2, 13.0, 0.1, 0.6], ["plaster", Color("#8a7a6a"), -1.3, 1.3, 13.0, 13.2, 0, 0.7]],
				wins = [[0, -3.4, [1.5, 1.15, 2.3, 0.0], .05], [0, 3.4, [1.5, 1.15, 2.3, 0.0], .05], [0, -1.4, [4.9, 1.1, 1.8, 0.0], .06], [0, 1.4, [4.9, 1.1, 1.8, 0.0], .06], [0, -1.4, [7.4, 1.0, 1.6, 0.0]], [0, 0, [7.4, 1.0, 1.6, 0.0]], [0, 1.4, [7.4, 1.0, 1.6, 0.0]]],
				doors = [[0, 0, [.5, 1.3, 3.0, 0.0], Color("#8a5a48"), .42]], treads = [[-1.7, 1.7, .5, 1.5, .4]]}]}],
	"vj05": [
		# Hok's water power station: red brick, round-headed windows, the lower ones boarded up, a rusty roof. Guessed: the far hall and its other sides
		{name = "Hoks kraftverk", worn = 5, at = Vector2(142, -676), out = Vector2(.3, -.95), parts = [
			{x = [-3.4, 7.6], v = [-13, 0], h = 7.2, col = Color("#9a4a34"), cls = "brick", foot = [.45, Color("#837a70")], trim = Color("#8a402d"), sash = Color("#cfcbc0"), sides = [0, 3], step = 2.7, rows = [[4.3, 1.35, 1.9, 1.0]], roof = [Color(.33, .19, .16, .5), 5.6, .15], gable = true,
				wins = [[0, -1.2, [8.6, 1.1, 2.6, 1.0]], [0, 1.2, [8.6, 1.1, 2.6, 1.0]]], doors = [[0, -4.0, [1.0, 1.4, 1.8, 0.0], BOARDS], [0, -1.35, [1.0, 1.4, 1.8, 0.0], BOARDS], [0, 1.35, [1.0, 1.4, 1.8, 0.0], BOARDS], [0, 4.0, [1.0, 1.4, 1.8, 0.0], BOARDS],
					[3, -4.6, [1.0, 1.7, 1.8, 0.0], BOARDS], [3, -1.4, [.1, 2.1, 3.4, 0.0], Color("#8f1f2c")], [3, 1.8, [1.0, 1.4, 1.8, 0.0], BOARDS], [3, 4.4, [1.0, 1.4, 1.8, 0.0], BOARDS]],
				bands = [[6.55, 6.7, .1], [6.95, 7.2, .18]]},
			{x = [-7.6, -3.4], v = [-11.8, -.5], h = 4.2, col = Color("#9a4a34"), cls = "brick", foot = [.45, Color("#837a70")], trim = Color("#8a402d"), sash = Color("#8a402d"), sides = [1], step = 2.6, rows = [[.9, .9, 2.2, 0.0]], roof = [Color(.33, .19, .16, .5), .5, .2], doors = [[0, .4, [.1, 1.1, 2.3, 0.0], Color("#27483a")]]},
			{x = [-5.1, 21.1], v = [-26.7, -13], h = 7.8, col = Color("#93452f"), cls = "brick", foot = [.45, Color("#837a70")], trim = Color("#8a402d"), sash = Color("#cfcbc0"), sides = [1, 2, 3], step = 3.4, rows = [[4.3, 1.35, 1.9, 1.0], [1.0, 1.4, 1.8, 0.0]], roof = [Color(.33, .19, .16, .5), 6.0, .3], gable = true, bands = [[7.55, 7.8, .16]],
				wins = [[0, 3.0, [4.3, 1.35, 1.9, 1.0]], [0, 6.4, [4.3, 1.35, 1.9, 1.0]], [0, 9.8, [4.3, 1.35, 1.9, 1.0]], [0, 3.0, [1.0, 1.4, 1.8, 0.0]], [0, 9.8, [1.0, 1.4, 1.8, 0.0]]], doors = [[0, 6.4, [.1, 1.8, 2.8, 0.0], Color("#8f1f2c")]]},
			{x = [21.1, 24.7], v = [-26.6, -19.2], h = 3.6, col = Color("#93452f"), cls = "brick", trim = Color("#8a402d"), sash = Color("#cfcbc0"), sides = [3], rows = [[1.0, 1.1, 1.6, 0.0]], roof = [Color(.33, .19, .16, .5), .5, .2]}]}],
	"vx07": [
		{name = "ICON", at = Vector2(735, 740), draw = "_icon"},
		{name = "Vida Arena", at = Vector2(600, 790), draw = "_vida"},
		{name = "Skärmtaket vid Vida Arena", at = Vector2(659.5, 800), draw = "_gone", into = Vector2(600, 790)},
		{name = "Skärmtaket vid Telekonsult Arena", at = Vector2(735.4, 505), draw = "_gone", into = Vector2(680, 510)},
		{name = "Skärmtaket vid Fortnox Arena", at = Vector2(768.6, 474.0), draw = "_gone", into = Vector2(800, 480)},
		{name = "Telekonsult Arena", at = Vector2(680, 510), draw = "_telekonsult"},
		{name = "Tipshallen", at = Vector2(715, 620), draw = "_tipshall"},
		{name = "Fortnox Arena", at = Vector2(800, 480), draw = "_fortnox_arena"},
		{name = "Fortnox", at = Vector2(958, 836), draw = "_fortnox"},
		{name = "Visma Arena", at = Vector2(850, 745), draw = "_stadium"},
		# Pär Lagerkvistskolan, Räppe: black lying boards and yellow frames. Guessed: that this is the side to the road, and all but the front
		{name = "Pär Lagerkvistskolan", worn = 2, at = Vector2(-1040, 1100), out = Vector2(-.5, -.85), parts = [
			{x = [-14, -4], v = [-13, 1.4], floor = Vector2(-9, 1.4), h = 13.0, col = NIGHT, cls = "wood", sides = [], roof = [Color(.6, .62, .63, .5), .5, .12], panes = [[0, -4.6, 4.6, 4.5, 7.3, 1.8, SUN], [1, 3.0, 7.0, 4.5, 7.3, 1.8, SUN], [0, -3.6, -1.9, .9, 2.4, 1.7, SUN]], doors = [[0, 1.6, [.1, 2.0, 2.5, 0.0], Color("#6b4526")]],
				boxes = [["wood", NIGHT, -14, -4, 2.9, 4.3, 1.4, 3.2], ["solid", Color("#8f9494"), -13.6, -13.35, -.3, 2.9, 2.8, 3.05], ["solid", Color("#8f9494"), -4.6, -4.35, -.3, 2.9, 2.8, 3.05]], text = [["PÄR LAGERKVISTSKOLAN", 0, 0, 3.35, .5, WHITE, 1.88]]},
			{x = [-40.9, -14], v = [-13, .4], h = 7.8, col = Color("#a7a9a6"), cls = "wood", sides = [], roof = [Color(.6, .62, .63, .5), .4, .12], panes = [[0, -12.5, -8, 4.6, 6.6, 1.5, SUN], [0, -4, .5, 4.6, 6.6, 1.5, SUN], [0, 5, 11, 4.6, 6.6, 1.5, SUN], [1, -5, 5, 4.6, 6.6, 1.6, SUN]], boxes = [["wood", NIGHT, -34, -14, -.3, 4.0, .4, 2.6], ["solid", Color("#c4c7c6"), -34.1, -13.9, 4.0, 4.15, .4, 2.75]]},
			{x = [-33, -15], v = [.4, 2.65], h = .9, col = Color(.62, .64, .65, .5), cls = "roof", sides = [], panes = [[0, -8, 8, 1.0, 3.3, 2.2, SUN]]},
			{x = [-4, 6], v = [-13, .3], h = 7.8, col = Color("#a39a4c"), cls = "solid", sides = [], roof = [Color(.6, .62, .63, .5), .4, .12], panes = [[0, -3.8, 3.8, .9, 2.7, 1.5, Color("#46606a")], [0, -3.8, 3.8, 4.6, 6.4, 1.5, Color("#46606a")]]},
			{x = [6, 29], v = [-13, 1.2], h = 8.8, col = NIGHT, cls = "wood", foot = [.8, Color("#9a9d9d")], sides = [], roof = [Color(.6, .62, .63, .5), .4, .12],
				panes = [[0, -9.5, -8.4, 1.2, 2.9, 1.1, SUN], [0, -7.9, -7.2, 1.2, 2.5, .7, SUN], [0, -5, -3.4, 1.2, 2.5, .8, SUN], [0, -1, .6, 1.2, 2.9, .8, SUN], [0, 3.5, 5.8, 1.2, 2.5, .8, SUN], [0, 8.6, 10.4, 1.2, 2.5, .9, SUN],
					[0, -9.5, -8.4, 4.9, 6.9, 1.1, SUN], [0, -7.9, -7.2, 4.3, 6.2, .7, SUN], [0, -5.5, -3.0, 4.9, 6.2, .8, SUN], [0, -1.4, 2.0, 4.9, 6.2, .8, SUN], [0, 3.5, 5.8, 4.9, 6.9, .8, SUN], [0, 7.4, 8.1, 4.3, 6.2, .7, SUN], [0, 8.6, 10.4, 4.9, 6.2, .9, SUN]]},
			{x = [29, 40.9], v = [-15, .5], h = 10.6, col = Color(.6, .63, .65, .5), cls = "roof", sides = [], roof = [Color(.6, .62, .63, .5), .3, .1], panes = [[0, -4, -1.5, 1.2, 2.7, 1.2, Color("#7d868a")], [0, 1, 4, 5.0, 6.6, 1.5, Color("#7d868a")], [3, -5, 5, 5.0, 6.6, 1.5, Color("#7d868a")]]}],
			shapes = [{h = 7.4, col = Color("#5a5d5c"), floor = [0, -6], glass = [[.9, 3.6, 2, 1.7, 1.5]], open = -300, inset = 1.0}]}],
	"kalmar": [
		{name = "Kalmar slott", at = Vector2(-236, 498), draw = "_castle"},
		{name = "Norra postejen", at = Vector2(-246, 397), draw = "_bastion"},
		{name = "Västra postejen", at = Vector2(-311, 552), draw = "_bastion"},
		{name = "Södra postejen", at = Vector2(-202, 582), draw = "_bastion"},
		{name = "Östra postejen", at = Vector2(-134, 469), draw = "_bastion"},
		{name = "Kalmar domkyrka", at = Vector2(392, -223), draw = "_baroque"},
	],
	"varnamo": [
		# The station of 1899, after a photograph over the tracks: brown brick with pale arches and bands, a tower at either end and low wings. Guessed: the heights and the side to the town
		{name = "Värnamo stationshus", worn = 3, at = Vector2(-277.4, -150.0), out = Vector2(-1, 0), parts = [
			{x = [-11.95, .55], v = [-11.3, -.4], h = 7.6, col = Color("#8c5646"), cls = "brick", trim = Color("#e2d9c2"), sash = Color("#e6e3da"), foot = [.5, Color("#8d877c")], sides = [0, 2], step = 2.0, rows = [[.95, 1.15, 2.1, 1.0], [4.9, 1.05, 1.9, 1.0]], bands = [[3.75, 3.95, .03], [6.95, 7.2, .03], [7.4, 7.6, .15]], roof = [RED, 2.5, .4], over = .02,
				boxes = [["wood", Color("#c9c6ba"), -11.0, -3.6, 3.0, 3.15, -.4, 1.2], ["solid", Color("#a8aaa6"), -2.6, .5, 0, 2.5, -.4, 1.9], ["brick", Color("#8c5646"), -1.9, -1.1, 9, 11.0, -6.2, -5.4]], text = [["VÄRNAMO", 0, 1.0, 4.15, .32, Color("#26282a"), .16]]},
			{x = [-17.75, -11.95], v = [-11.3, 0], h = 9.0, col = Color("#8c5646"), cls = "brick", trim = Color("#e2d9c2"), sash = Color("#e6e3da"), foot = [.5, Color("#8d877c")], sides = [], bands = [[3.75, 3.95, .03], [7.9, 8.25, .03], [8.8, 9.0, .18]], roof = [RED, 2.1, .4],
				wins = [[0, -1.15, [5.0, .8, 1.9, 1.0]], [0, 0, [5.0, .8, 1.9, 1.0]], [0, 1.15, [5.0, .8, 1.9, 1.0]], [2, -1.15, [5.0, .8, 1.9, 1.0]], [2, 0, [5.0, .8, 1.9, 1.0]], [2, 1.15, [5.0, .8, 1.9, 1.0]], [0, 0.1, [.95, 1.15, 2.1, 1.0]], [0, 1.9, [.95, 1.15, 2.1, 1.0]], [2, -1.6, [.95, 1.15, 2.1, 1.0]], [2, 1.6, [.95, 1.15, 2.1, 1.0]]], doors = [[0, -1.7, [.1, 1.4, 2.9, 1.0], Color("#4a5a4a")]]},
			{x = [0.55, 6.35], v = [-11.3, 0], h = 9.0, col = Color("#8c5646"), cls = "brick", trim = Color("#e2d9c2"), sash = Color("#e6e3da"), foot = [.5, Color("#8d877c")], sides = [], bands = [[3.75, 3.95, .03], [7.9, 8.25, .03], [8.8, 9.0, .18]], roof = [RED, 2.1, .4],
				wins = [[0, -1.15, [5.0, .8, 1.9, 1.0]], [0, 0, [5.0, .8, 1.9, 1.0]], [0, 1.15, [5.0, .8, 1.9, 1.0]], [2, -1.15, [5.0, .8, 1.9, 1.0]], [2, 0, [5.0, .8, 1.9, 1.0]], [2, 1.15, [5.0, .8, 1.9, 1.0]], [0, -1.9, [.95, 1.15, 2.1, 1.0]], [0, -0.1, [.95, 1.15, 2.1, 1.0]], [0, 1.7, [.95, 1.15, 2.1, 1.0]], [2, -1.6, [.95, 1.15, 2.1, 1.0]], [2, 1.6, [.95, 1.15, 2.1, 1.0]]]},
			{x = [-23.95, -17.75], v = [-10.1, -.5], h = 4.3, col = Color("#8c5646"), cls = "brick", trim = Color("#e2d9c2"), sash = Color("#e6e3da"), foot = [.5, Color("#8d877c")], sides = [0, 1, 2], step = 2.0, rows = [[.95, 1.15, 2.1, 1.0]], bands = [[2.35, 2.5, .03], [4.1, 4.3, .12]], roof = [Color(.24, .26, .27, .5), .7, .25]},
			{x = [6.35, 12.55], v = [-10.1, -.5], h = 4.3, col = Color("#8c5646"), cls = "brick", trim = Color("#e2d9c2"), sash = Color("#e6e3da"), foot = [.5, Color("#8d877c")], sides = [0, 2, 3], step = 2.0, rows = [[.95, 1.15, 2.1, 1.0]], bands = [[2.35, 2.5, .03], [4.1, 4.3, .12]], roof = [Color(.24, .26, .27, .5), .7, .25]}]},
	],
	"vn03": [  # Alvesta
		# Alvesta station (1909, Folke Zettervall), after a photograph from the level crossing: red brick below, cream render above, large arches in brick, a gable over the hall. Guessed: the heights, the long south wing and the side to the town
		{name = "Alvesta järnvägsstation", worn = 2, at = Vector2(344.1, 964.6), out = Vector2(.886, .463), parts = [
			{x = [9.1, 20.7], v = [-8.7, 0], h = 9.2, col = Color("#e4d9bc"), cls = "plaster", trim = Color("#b0603f"), sash = WHITE, over = .07, foot = [.6, Color("#9a8a7c")], sides = [0, 2, 3], step = 3.6, rows = [[1.2, 1.3, 2.0, 0.0], [5.2, 2.5, 3.0, 1.0]], bands = [[4.3, 4.5, .1], [8.95, 9.2, .3]], roof = [RED, 3.9, .6],
				boxes = [["brick", Color("#a85a42"), 9.05, 20.75, -.3, 4.3, -8.75, 0.05], ["plaster", Color("#4a584c"), 12.6, 16.2, .6, 3.5, 0, 1.3], ["brick", Color("#a24a36"), 14.4, 15.6, 11, 14.4, -5.0, -3.8]], text = [["ALVESTA", 3, 0, 4.75, .42, Color("#26282a"), .12]]},
			{x = [-2.0, 9.1], v = [-16.4, .3], h = 9.2, col = Color("#e4d9bc"), cls = "plaster", trim = Color("#b0603f"), sash = WHITE, over = .07, foot = [.6, Color("#9a8a7c")], sides = [], bands = [[4.3, 4.5, .1]], roof = [RED, 6.2, .7], gable = true, verge = true, ridge = "v",
				wins = [[0, -2.4, [4.7, 2.7, 5.2, 1.0], .07], [0, 2.4, [4.7, 2.7, 5.2, 1.0], .07], [0, -3.6, [1.2, 1.3, 2.0, 0.0], .07], [0, 3.6, [1.2, 1.3, 2.0, 0.0], .07], [2, -2.4, [4.7, 2.7, 5.2, 1.0], .07], [2, 2.4, [4.7, 2.7, 5.2, 1.0], .07]], doors = [[0, 0, [.1, 1.8, 2.9, 1.0], Color("#4a3a30"), .07], [2, 0, [.1, 1.8, 2.9, 1.0], Color("#4a3a30"), .07]],
				boxes = [["brick", Color("#a85a42"), -2.05, 9.15, -.3, 4.3, -16.45, 0.35]], text = [["ALVESTA", 0, 0, 10.6, .55, Color("#4a4038"), .1]]},
			{x = [-32.7, -2.0], v = [-16.4, 0], h = 8.4, col = Color("#e4d9bc"), cls = "plaster", trim = Color("#b0603f"), sash = WHITE, over = .07, foot = [.6, Color("#9a8a7c")], sides = [0, 1, 2], step = 3.4, rows = [[1.2, 1.3, 2.0, 0.0], [5.0, 1.9, 2.3, 1.0]], bands = [[4.3, 4.5, .1], [8.2, 8.4, .25]], roof = [RED, 3.6, .6],
				boxes = [["brick", Color("#a85a42"), -32.75, -1.95, -.3, 4.3, -16.45, 0.05], ["plaster", Color("#e4d9bc"), -26, -24, 8.6, 10.2, -5, -1.8], ["plaster", Color("#e4d9bc"), -18, -16, 8.6, 10.2, -5, -1.8], ["plaster", Color("#e4d9bc"), -10, -8, 8.6, 10.2, -5, -1.8]]}]},
	],
	"vn16": [
		# Vandalorum (2011 and 2017, after Renzo Piano's sketch), after one photograph: red boarded halls like the drying barns of the place, blue-grey sheet roofs with a raised light along the ridge, and low glazed links. Guessed: the heights, and which part of the outline is which
		{name = "Vandalorum", worn = 1, at = Vector2(1192.4, -436.6), out = Vector2(0, 1), parts = [
			{x = [-44.65, -5.55], v = [-78.6, -65.7], h = 5.2, col = Color("#7c2a22"), cls = "wood", trim = Color("#6f8591"), sash = Color("#3a4248"), sides = [], ridge = "x", roof = [Color(.33, .43, .5, .5), 6.4, .35], gable = true, verge = true, eaves = true, boxes = [["wood", Color("#7c2a22"), -38.65, -8.55, 11.0, 12.6, -73.6, -72.0], ["roof", Color(.33, .43, .5, .5), -39.05, -8.15, 12.6, 12.75, -74.0, -70.8]]},
			{x = [-56.45, -21.25], v = [-57.0, -44.0], h = 5.2, col = Color("#7c2a22"), cls = "wood", trim = Color("#6f8591"), sash = Color("#3a4248"), sides = [], ridge = "x", roof = [Color(.33, .43, .5, .5), 6.4, .35], gable = true, verge = true, eaves = true, boxes = [["wood", Color("#7c2a22"), -50.45, -24.25, 11.0, 12.6, -51.9, -50.3], ["roof", Color(.33, .43, .5, .5), -50.85, -23.85, 12.6, 12.75, -52.3, -49.1]]},
			{x = [-66.05, -26.05], v = [-36.4, -23.1], h = 5.2, col = Color("#7c2a22"), cls = "wood", trim = Color("#6f8591"), sash = Color("#3a4248"), sides = [], ridge = "x", roof = [Color(.33, .43, .5, .5), 6.4, .35], gable = true, verge = true, eaves = true, boxes = [["wood", Color("#7c2a22"), -60.05, -29.05, 11.0, 12.6, -31.1, -29.6], ["roof", Color(.33, .43, .5, .5), -60.449999999999996, -28.650000000000002, 12.6, 12.75, -31.6, -28.4]]},
			{x = [-42.45, -8.05], v = [-16.0, 0], h = 5.2, col = Color("#7c2a22"), cls = "wood", trim = Color("#6f8591"), sash = Color("#3a4248"), sides = [], ridge = "x", roof = [Color(.33, .43, .5, .5), 6.4, .35], gable = true, verge = true, eaves = true, boxes = [["wood", Color("#7c2a22"), -36.45, -11.05, 11.0, 12.6, -9.4, -7.8], ["roof", Color(.33, .43, .5, .5), -36.85, -10.65, 12.6, 12.75, -9.8, -6.6]]},
			{x = [-35.65, -29.65], v = [-65.7, -57.0], h = 3.5, col = Color("#7c2a22"), cls = "wood", trim = Color("#6f8591"), sash = Color("#3a4248"), sides = [], roof = [Color(.3, .34, .36, .5), .3, .3], panes = [[1, -3.8, 3.8, .2, 3.1, 1.9, DARK], [3, -3.8, 3.8, .2, 3.1, 1.9, DARK]]},
			{x = [-41.45, -36.55], v = [-44.0, -36.4], h = 3.5, col = Color("#7c2a22"), cls = "wood", trim = Color("#6f8591"), sash = Color("#3a4248"), sides = [], roof = [Color(.3, .34, .36, .5), .3, .3], panes = [[1, -3.3, 3.3, .2, 3.1, 1.9, DARK], [3, -3.3, 3.3, .2, 3.1, 1.9, DARK]]},
			{x = [-61.05, -8.05], v = [-23.1, -12.4], h = 3.5, col = Color("#7c2a22"), cls = "wood", trim = Color("#6f8591"), sash = Color("#3a4248"), sides = [], roof = [Color(.3, .34, .36, .5), .3, .3], panes = [[0, -24, -10, .2, 3.1, 2.0, DARK], [3, -4.6, 4.6, .2, 3.1, 2.0, DARK]]},
			{x = [-8.05, 17.15], v = [-17.7, 0], h = 3.5, col = Color("#7c2a22"), cls = "wood", trim = Color("#6f8591"), sash = Color("#3a4248"), sides = [], roof = [Color(.3, .34, .36, .5), .3, .3], panes = [[0, -11.5, 11.5, .2, 3.1, 2.0, DARK], [2, -11.5, 11.5, .2, 3.1, 2.0, DARK]]}]},
	],
	"ve09": [
		# Vaggeryd's station, after a photograph from the platform: yellow brick with red corners and bands, two gabled ends and a low middle under grey sheet. Guessed: the heights, the side to the town like the one to the tracks, and which end the green door is at
		{name = "Vaggeryds station", worn = 2, at = Vector2(-387, -103), out = Vector2(-.67, -.742), parts = [
			{x = [-11.35, -5.3], v = [-9.85, 0], h = 6.3, col = Color("#b39163"), cls = "brick", trim = Color("#7a4034"), sash = Color("#2c4038"), sides = [], bands = [[3.1, 3.25, .05], [4.55, 4.7, .05], [5.8, 5.95, .05]], roof = [Color(.5, .53, .54, .5), 2.5, .45], ridge = "v", gable = true, verge = true, eaves = true, 
				wins = [[0, 0, [1.1, 1.0, 2.3, 0.0], .04], [0, 0, [4.9, .9, 1.8, 0.0], .04], [2, 0, [1.1, 1.0, 2.3, 0.0], .04], [2, 0, [4.9, .9, 1.8, 0.0], .04]], boxes = [["brick", Color("#7a4034"), -11.4, -10.85, 0, 6.3, -9.9, -9.4], ["brick", Color("#7a4034"), -11.4, -10.85, 0, 6.3, -0.45, 0.05], ["brick", Color("#7a4034"), -5.8, -5.25, 0, 6.3, -9.9, -9.4], ["brick", Color("#7a4034"), -5.8, -5.25, 0, 6.3, -0.45, 0.05]]},
			{x = [4.6, 11.35], v = [-9.85, 0], h = 6.3, col = Color("#b39163"), cls = "brick", trim = Color("#7a4034"), sash = Color("#2c4038"), sides = [], bands = [[3.1, 3.25, .05], [4.55, 4.7, .05], [5.8, 5.95, .05]], roof = [Color(.5, .53, .54, .5), 2.5, .45], ridge = "v", gable = true, verge = true, eaves = true, doors = [[3, 0, [.05, 2.0, 2.9, 0.0], Color("#1f5a3c"), .05]], text = [["VAGGERYD", 0, 0, 3.97, .38, Color("#e8e6dc"), .09]], 
				wins = [[0, 0, [1.1, 1.0, 2.3, 0.0], .04], [0, 0, [4.9, .9, 1.8, 0.0], .04], [2, 0, [1.1, 1.0, 2.3, 0.0], .04], [2, 0, [4.9, .9, 1.8, 0.0], .04]], boxes = [["brick", Color("#7a4034"), 4.55, 5.1, 0, 6.3, -9.9, -9.4], ["brick", Color("#7a4034"), 4.55, 5.1, 0, 6.3, -0.45, 0.05], ["brick", Color("#7a4034"), 10.85, 11.4, 0, 6.3, -9.9, -9.4], ["brick", Color("#7a4034"), 10.85, 11.4, 0, 6.3, -0.45, 0.05], ["solid", Color("#22252a"), 6.5, 9.45, 3.7, 4.47, -.02, .06]]},
			{x = [-5.3, 4.6], v = [-9.85, 0], h = 3.6, col = Color("#b39163"), cls = "brick", trim = Color("#7a4034"), sash = Color("#2c4038"), sides = [], bands = [[3.1, 3.25, .05]], roof = [Color(.5, .53, .54, .5), 2.9, .4], eaves = true,
				wins = [[0, -3.9, [1.1, 1.0, 1.9, 0.0], .04], [0, -2.1, [1.1, 1.0, 1.9, 0.0], .04], [0, 3.6, [1.1, 1.0, 1.9, 0.0], .04], [2, -3.0, [1.1, 1.0, 1.9, 0.0], .04], [2, 3.0, [1.1, 1.0, 1.9, 0.0], .04]], doors = [[0, .6, [.1, 1.0, 2.5, 0.0], Color("#2c4038"), .05], [2, 0, [.1, 1.2, 2.5, 0.0], Color("#2c4038"), .05]]}]},
	],
}
