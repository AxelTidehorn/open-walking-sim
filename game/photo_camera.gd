# The camera's fixed specifications: lenses, focus points and the exposure triangle's stops.
# Shared by the exposure logic in main.gd and the viewfinder; no state.
class_name PhotoCamera
extends RefCounted

# photo mode lenses. ca: colour fringe (px) · vig: vignetting · dist: barrel (+) / pincushion (-) · flare: sun ghosts · glow: soft halo wide open
# swirl: bokeh stretched round the centre (cat's eyes) · bubble: bright-rimmed bokeh · soft: blurred corners · fringe: purple edges on contrast
# veil: haze toward the sun · tint: the glass's own colour
const CAM_LENSES := [
	{name = "24 mm f/2.8", f = 24.0, n0 = 2.8, ca = .3, vig = .3, dist = .05, flare = .25},
	{name = "50 mm f/1.8", f = 50.0, n0 = 1.8, ca = .2, vig = .3, dist = 0.0, flare = .2},
	{name = "135 mm f/2.8", f = 135.0, n0 = 2.8, ca = .3, vig = .2, dist = -.02, flare = .2},
	{name = "35 mm f/2.8 gulnad", f = 35.0, n0 = 2.8, ca = 1.8, vig = .65, dist = .07, flare = 1.0, glow = .7, soft = .8, fringe = .8, veil = .35, tint = [1.06, 1.0, .82]},
	{name = "58 mm f/2 virvel", f = 58.0, n0 = 2.0, ca = 1.0, vig = .6, dist = .02, flare = 1.2, glow = .9, swirl = .75, veil = .35},
	{name = "100 mm f/2.8 bubbla", f = 100.0, n0 = 2.8, ca = .8, vig = .45, dist = .0, flare = .7, glow = 1.0, bubble = 1.0, fringe = .5},
]
const AF_POINTS := [  # selectable focus points in the frame (uv)
	Vector2(.2, .35), Vector2(.35, .35), Vector2(.5, .35), Vector2(.65, .35), Vector2(.8, .35),
	Vector2(.2, .5), Vector2(.35, .5), Vector2(.5, .5), Vector2(.65, .5), Vector2(.8, .5),
	Vector2(.2, .65), Vector2(.35, .65), Vector2(.5, .65), Vector2(.65, .65), Vector2(.8, .65)]
const APERTURES := [1.4, 1.8, 2.0, 2.8, 4.0, 5.6, 8.0, 11.0, 16.0, 22.0]
const SHUTTERS := [1 / 4000.0, 1 / 2000.0, 1 / 1000.0, 1 / 500.0, 1 / 250.0, 1 / 125.0, 1 / 60.0, 1 / 30.0, 1 / 15.0, 1 / 8.0, 1 / 4.0, 1 / 2.0, 1.0, 2.0, 4.0]
const ISOS := [100, 200, 400, 800, 1600, 3200]
