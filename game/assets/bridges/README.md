# Bridges

`munksjobron.glb`: Munksjöbron in Jönköping, the owner's model, unchanged from `art/smaland/bridges/Munksjobron.glb` on the branch `art/asens-by` (its README has the sources and what is guessed).
`world/generator.gd` `_modelled_bridge` takes the deck, paving, railings, pylons and stays from it in the game's own colours, set on the deck's ends. Its roadway, water and quays are left out: the game draws the road, the lake and the banks.

`abron.glb`: the stone bridge over Lagan in Värnamo (Åbron, Storgatan), the owner's model, unchanged from `art/smaland/bridges/Lagan.glb` on the same branch.
`world/generator.gd` `_stone_bridge` draws it out to the street's width and to the arches' distance on a photograph (Wikimedia Commons), and repeats two arches in the east. Left out: its roadway, paving, water and banks.
