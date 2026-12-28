# A shop, museum and ice arena in Småland

![Mathörnan, IKEA Museum and Husqvarna Garden with detail and reverse views](preview.jpg)

These are independent exterior studies, built from photographs. GLB units are metres, Y up. The entrance elevation faces +Z. The centre of each main block at grade is the local origin. Hide the Kerbside, Parking, Forecourts or Poplars nodes to adapt the ground. No game registration, collision or interiors.

## Mathornan.glb • Mariannelund

[2016 street view](https://commons.wikimedia.org/wiki/File:Mariannelund_Eksj%C3%B6_2016-07-28_image01.jpg) shows pale yellow vertical siding, brown brick, a roof sign, a row of red poster frames, the single display window, a yellow post box, a projecting red canopy and parallel parking markings. [Night view from the entrance](https://commons.wikimedia.org/wiki/File:Ica_Mariannelund.jpg) confirms the step, right-hand ramp, railing and supporting post. The two photographs show different Sunday hours. The sign follows the daylight photograph and is historical scenery. The poster inserts are abstract. The model assumes a 22 × 12 m block. Depth, unseen walls and street width are estimates.

## IkeaMuseum.glb • Älmhult

[Entrance in August 2016](https://commons.wikimedia.org/wiki/File:IKEA-Museum-August-2016.jpg) shows the dark lettering, white V supports, horizontal slit windows, black benches and the open-sided canopy. [Long elevation and parking](https://commons.wikimedia.org/wiki/File:IKEA_Museum,_Älmhult_(2).jpg) establishes the outside stair, recessed ground floor, gallery, light poles, planter boxes and T-shaped bay marks. This combines details from different dates. The estimated 75 m frontage, canopy depth, planter spacing and sixteen-bay sample are compositional approximations. The rest of the site is omitted.

## HusqvarnaGarden.glb • Jönköping

[West end](https://commons.wikimedia.org/wiki/File:Husqvarna_Garden_west_side.jpg) and [entrance detail](https://commons.wikimedia.org/wiki/File:Husqvarna_Garden_entrance.jpg) show the curved entrance, recessed doors, slender posts and tall narrow trees. [East end](https://commons.wikimedia.org/wiki/File:Husqvarna_Garden_east_side.jpg) and [north-east view](https://commons.wikimedia.org/wiki/File:Husqvarna_Garden_from_northeast.jpg) establish the flared window group, separate parking apron, wall equipment and contrasting blue panels. The model uses a 64 × 91 m main volume, approximating the roof curve with segments. Long walls, service wings, lettering, landscaping and parking layout are simplified. The parking row is illustrative and does not indicate capacity.

## Build and evidence limits

These are visual interpretations, not surveyed or current site plans. Proportions are estimated against doors, cars and repeated bays. Paint wear, cracks, drainage, staining, window reflections and unobserved elevations are inferred. All surfaces and signs are generated, with no reference photographs in the models. Preview uses Blender 4.3.2 after GLB import.

Keep the adjacent folders containing `../schools/schools.py` and `../asens-by/build.py`. From this folder, install `python -m pip install numpy pillow trimesh matplotlib "shapely>=2.1"` and run `python places.py` to recreate the three GLBs. The lettering helper uses DejaVu Sans Bold from Matplotlib and GEOS 3.10 or later.
