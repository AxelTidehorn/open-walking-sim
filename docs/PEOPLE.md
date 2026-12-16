# Procedural pedestrian preview

![Eight low-poly clothing silhouettes](npc-cuts.png)

![Five outfits in motion](npc-motion.gif)

Open `game/people/preview.tscn` in Godot 4 or run these commands from the repository root.

```sh
godot --headless --path game --import
godot --path game res://people/preview.tscn
```

| Key | Action |
| --- | --- |
| 1 / 2 / 3 | Stand, walk or run in place |
| 4 | Walk and run across the scene in lanes |
| Space | Pause or resume |
| Left / Right | Inspect one person at a time |
| A / D | Turn by 30 degrees |
| G | Return to the group |
| R | Generate the next 20 identities |

![Twenty walkers](npc-lineup.png)

Each identity seeds the proportions, colours, hair, facial hair and movement of one character. The eight cuts include a tee, sweater, jacket, button-down shirt, suit, coat and two dresses (a pleated wrap dress and a shorter high-neck knit). The two dresses use a narrower shoulder profile, reshaped arms and smaller shoes on the same skeleton. The generated sleeves, trouser legs and hems have their own volume. The coat and dresses blend both thigh transforms along the hem. A single skinned surface carries the original body and added geometry. The shader uses rest coordinates to keep details such as lapels, collars and hems attached to the fabric.

The supplied Meshy model provides the face, skeleton and Walking and Running clips. Four gait profiles vary posture, pace and arm movement. The idle pose adds breathing, weight shifts and head turns. The wardrobe and motion code depend on this specific bind pose and joint order.

This is a standalone visual prototype. All characters share the same underlying face and rig. The hems use bone weights, so limbs may intersect fabric during extreme strides. Street mode has no navigation or collision avoidance. The game crowd is unchanged.

Run `godot --headless --path game --script tests/test_people.gd` to check generation and motion.
