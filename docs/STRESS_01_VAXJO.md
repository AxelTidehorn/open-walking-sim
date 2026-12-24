# Stress test 01 — central Växjö (2026-12-24)

A measurement on the owner's request, not a new place: D-011's pause holds, and no Växjö data or menu entry is in the repository. Build 33's generator, unchanged; the data step got one line per size. Centre 56.8777, 14.8091.

## Numbers

Generator alone, headless, in the cloud container (4 cores, the generator uses one; other jobs ran beside it, so read the times as rough).

| | Moheda 2.6 km | Växjö 2.6 km | Växjö 4 km | Växjö 8 km |
|---|---|---|---|---|
| Buildings drawn | 1,642 | 5,149 | 8,873 | 21,501 (in the data) |
| Roads and paths | 171 | 2,055 | 3,686 | 8,691 (in the data) |
| Lakes, km² | 0.06 | 0.8 | 6.0 | 8.7 |
| Data file | 1.5 MB | 2.2 MB | 4.8 MB | 16 MB |
| Generation | 47-52 s | 152 s | 509 s | stopped at 22 min, not done |
| Peak memory, generator | 1.0 GB | not measured | 2.5 GB | 3.8 GB when stopped |

The whole game in the 2.6 km square, against Moheda: 2,861 draws (1,699), 4.46 M primitives (2.02 M), 523 MB video memory (257). Peak process memory 4.4 GB, with the software renderer's own share in it. It starts, runs and can be walked. Its frame rate on a real GPU is not measured.

## What gives way first

1. **Generation time**, long before the frame. A whole place is made in one go before one can walk.
2. **Lakes.** From 2.6 to 4 km the area grows 2.4 times, but `roads: areas` 34 times (2.3 to 78 s) and `roads: water colour` 25 times (1.4 to 34 s): the lakes' surface is cut on the ground's 5 m grid even far from the shore. The ground's shaping grows 6 times (13 to 73 s); that the lakes cause that too is assumed, not checked.
3. **Roads.** (Build 34: 69 -> 38 s in the 2.6 km square, the whole generation 177 -> 134 s, both versions run at the same time; the world unchanged. 4 km not measured again.) The largest phase in the city: 56 s in the 2.6 km square, 161 s at 4 km, faster growth than the number of roads (2.9 against 1.8 times). Cause not found.
4. **The data step's road widths.** One request to Trafikverket per 25 m of road is fine for a village, not for a city; the step was left out here, so the roads have their class's width.
   OpenStreetMap's API also stops at 50,000 nodes per call: the 8 km square had to be fetched in 16 pieces.

## What it looks like

A large village, not a city: lawn between the houses in the middle of town. The generator has no paved squares or courtyards, no closed blocks and no ground-floor shops in a row. The map's two squares are dropped by the data step. 97 % of the mapped buildings have no storey count, so heights are guessed. This is the shelved urban work (#128), not a fault in the rules for small places.

## Conclusions

- A place of Moheda's size can hold three times the houses today, at three times the loading time.
- Cheap and useful for today's places with lakes: a coarse surface away from the shore.
- A city needs generation in tiles round the walker. That is an explicit architecture decision for the owner (CLAUDE.md), not taken here.
