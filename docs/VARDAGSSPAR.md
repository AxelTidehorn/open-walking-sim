# Vardagsspår i Somewhere

Målet är en svensk småort där någon lagade vägen i våras och någon annan glömde sitt kvitto i går. På promenadavstånd ska ljuset, husen och vägen dominera. På nära håll ska man kunna upptäcka spår av människorna som använder platsen.

## Titta i spelet

Kör från projektroten på grenen `study/vardagsspar`.

```sh
godot --headless --path game --import
godot --headless --path game --script res://tests/wear_views.gd -- moheda
```

Skriptet skriver ut startkommandon. Kopiera från ordet `godot` på en rad för att starta i dagsljus framför ett föremål. Välj mellan `tag` för tusch, `rust` för rost, `bench` för papper vid en bänk och `shelter` för en väntkur. Urvalet kommer från kartans möbler. Enstaka platser kan ha skymd sikt. Byt till vrigstad eller jokkmokk för fler exempel.

1. Gå fram till ett elskåp och backa sedan över gatan. Tuschstrecket ska gå att upptäcka nära och lämna husets silhuett i fred på avstånd.
2. Titta under sittbrädan i väntkuren. Där samlas smuts och ett papper kan ha blåst in. Om pappret svävar på en sluttning, kontrollera markhöjden vid varje hörn.
3. Följ asfalten ett kvarter. Leta efter mörkare lagningar med tätade kanter. Kontrollera vägmarkeringar, övergångsställen och trottoarer. Titta också i regn och snö, särskilt i låg betraktningsvinkel.
4. Kör samma startkommando på basrevisionen för jämförelse. Testa även med filmkorn genom att ta bort `--grain=0`. Kontrollera flimmer, skuggor och bildtid i rörelse.

## Om uttrycket behöver tonas ned

- I `game/world/street_wear.gd` används platsbaserade urval. Cirka 7 procent av elskåpen får små tuschtaggar, 32 procent får rost och smuts. Grupperna kan överlappa. Ungefär 16 procent av bänkarna får en papperslapp. Det är sannolikheter, inte uppmätta antal. Väntkurer får en smutsrand, ett rostspår och en lapp. Inga bostadsväggar får klotter.
- Detaljerna delar en 3D-modell per upptagen ruta på 32 meter. De använder befintligt material och en synlighetsgräns på 48 meter från gruppen. De påverkar varken kollisioner eller generatorns slumptalsföljd. Det tillkommer geometri och arbete för renderaren.
- I `game/shaders/world.gdshader` väljer `repair()` ut tänkbara lagningar i världskoordinater. Mörk asfalt skiljs från ljusa ytor i samma materialklass med den befintliga grundfärgen. Justera gränsen om vägmaterialen ändras. Lagningarna kan skäras av vid vägkanten och följer inte enskilda körfälts riktning. De delar vägens befintliga ljus, väta och snö.
- Om en detalj känns upprepad, glesa först ut den. Behåll stora rena ytor. Första justeringen för tät asfalt är att minska gränsen för `pick` från 0,30 till 0,18.

## Tester

`bash game/tests/run_all.sh` omfattar även `test_street_wear.gd`. Testet använder syntetiska platser för att kontrollera rena föremål, en vriden skåpdörr, färger, gruppering, markhöjd och upprepbarhet. Shadereffekter och bildtid måste bedömas med en riktig rendering.
