# The places you can start in: one map in data/ each. The origin is the map's centre (tools/build_world.py has the same numbers);
# the sun, the compass and the clock follow it. Status: Experiment; the world model stays a hypothesis, so this is just a table.
# people: roughly how many live there (from memory, not checked against SCB): how well the streets are kept (generator.gd _neglect).
class_name Areas
extends RefCounted

const ORDER := ["moheda", "vrigstad", "jokkmokk", "salka"]
const ALL := {
	moheda = {name = "Moheda", region = "smaland", sub = "Småland · småstad", lat = 57.00436, lon = 14.57281, people = 2000, haze = 1.0, fjall = false},
	vrigstad = {name = "Vrigstad", region = "smaland", sub = "Småland · by", lat = 57.35462, lon = 14.47413, people = 1500, haze = 1.0, fjall = false},
	jokkmokk = {name = "Jokkmokk", region = "norrbotten_inland", sub = "Norrbotten · småstad", lat = 66.60585, lon = 19.83793, people = 2700, haze = 1.0, fjall = false},
	bracke = {name = "Bräcke", sub = "Jämtland · småort", lat = 62.7515, lon = 15.4200, people = 1400, haze = 1.0, fjall = false},  # held out: built only to test the generator on data it was never tuned on; not in ORDER (the menu)
	salka = {name = "Sälka", sub = "Kungsleden · fjället", lat = 67.9462, lon = 18.2820, haze = 12.0, fjall = true, tiles = [[0, 0], [0, -1]]},  # tiles: data/salka.json, then salka_0_-1.json (2.4 km north, towards Tjäktjapasset)
}
