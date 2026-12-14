# BASELINE_03 — efter arketyper (D-008, steg 3)

Status: **Experiment**. Samma standardvyer som BASELINE_01/02, renderade med mobile-renderern (lavapipe), inga handändringar. Bilder: `docs/baseline-03/<ort>/*.jpg`, översikt `docs/baseline-03/<ort>_sheet.jpg`.

## Vad som ändrats sedan BASELINE_02

- Träd och buskar runt stora byggnader samt spridda träd på öppen mark (gräsmatteglappet).
- Arketyper för namngivna platser (`ARCH`): matbutik, apotek, bensinmack, mat, skola, förskola, brandstation, vård, kommun, bibliotek, hotell, biltvätt, idrott. Material/färg/tak per typ, kedjefärger (`CHAIN`).
- En byggnad per POI (`_match_pois`), mackar matchas upp till 12 m.
- Enplansbutiker med skyltfönster (karmar, pelare, dubbeldörr), portar för brandstation/biltvätt.
- Shader `SHOPGLASS` (interiörmappning, emissiv) för skyltfönster.
- Skyltar (blade + väggskylt, pylon), mackkåpa med pumpar, skolgårdar (lekplats, cykelskjul).
- Broar (tidigare, c7fdd18) och vägprober (ingen ojämnhet hittad).

## Vad bladen visar

- **Vrigstad:** kyrka med torn och spira, raden av hus längs vattnet, `water`-vyn bra (reflexer, vass). **Kvarstår:** gråa stora plattor dominerar `edge`, `spawn`, `shops` (miss 3 i D-008, oförändrad).
- **Jokkmokk:** huvudgata och trähus bra; `edge` står nu framför ett gult trähus i sand; `shops` visar en skyltfönsterbyggnad. **Kvarstår:** `water`-vyn slutar mot en slät grå fasad (valet av kameraplats, inte generatorn).
- **Moheda:** trähus med fasadpartier, tegelhus, kyrka och klockstapel; inga uppenbara regressioner. Vissa mörka plåt-/brädfasader i `shops` och `main_street` är stora släta ytor.

## Fortfarande fel

1. Stora gråa byggnader utan känd typ (miss 3): ~~kräver att användaren säger vad de är i Vrigstad~~ besvarat, se tillägget nedan. Kvar: industrihallarna på nära håll (#65, #70).
2. Gräsmatteglapp i trädgårdar, gårdar, stigar.
3. Trottoarslut med kantstensblock på Vrigstads huvudgata.
4. Skyltfönster: emissivt (ingen solskugga), vertikal utsmetning på nära håll, samma interiör för likartade butiker.
5. Lekplatser står plant i spotens mitt (kan sväva/sjunka i sluttning). Qstars mark är sandig.

## Inte verifierat

- Prisstolpar (syns inte vid Circle K), butiksinteriörer på nära håll, hotell/vård/kommun utöver fasadfärg.
- iPad (Mobile), Compatibility-renderer, skymning/natt för skyltfönster.
- Prestanda: bildtid, bygg-tid, trädantal.
- Sälkas broar och gångbroar.
- Moheda/Jokkmokk: arketypmatchningar utöver bladen ovan.

Tester: `tests/run_all.sh` → 13 PASS (på e3c3718).

## Tillägg: lokal kunskap om Vrigstads stora byggnader (ägarens uppgifter, 2026-12)

- Regel i `build_world.py` (alla orter): en otypad byggnad ≥ 250 m² vars mittpunkt ligger på `landuse=industrial` blir `industrial` (blå plåthall). Tillämpad på `data/vrigstad.json` (38 byggnader: Smålandsvillan, sågverk/gjuteri, mekanisk verkstad, timmerindustri, återvinningscentralen) och `data/jokkmokk.json` (13). Moheda och Sälka är inte ombyggda, eftersom regeln flyttar generatorns slumpström (Moheda-testerna pinnar den).
- `LOCAL` för Vrigstad: enplans kedjehus (4), flerbostadshus 2–3 plan (4), särskilt boende (arketyp `care`).
- Sportringen matchas som butiksarketyp. Hemköp matchades redan.
- Kontrollerat i bild: enplans kedjehus och flerbostadshus. Ej kontrollerat: industrihallarna på nära håll (kameran hamnade inne i en hall), särskilt boendets fasad, Jokkmokk efter ändringen. Ändringen av `data/*.json` är handpåförd i JSON (OSM kan inte hämtas om här).
