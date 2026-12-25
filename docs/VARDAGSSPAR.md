# Vardagsspår i Somewhere

Målet är en svensk småort där någon lagade vägen i våras och någon annan glömde sitt kvitto i går. På promenadavstånd ska ljuset, husen och vägen dominera. På nära håll ska man kunna upptäcka spår av människorna som använder platsen.

I [Så växer en svensk ort fram](VARLDSBYGGE.md) följer vi spåren från bron till badplatsen och tillbaka efter första snön. [Del 2](PLACERINGSREGLER.md) går igenom hur enskilda placeringar kan granskas.

## Titta i spelet

Kör från projektroten på grenen `study/vardagsspar`.

```sh
godot --headless --path game --import
godot --headless --path game --script res://tests/wear_views.gd -- moheda
```

Skriptet skriver ut startkommandon. Kopiera från ordet `godot` på en rad för att starta i dagsljus framför ett föremål. Välj `tag` för tusch, `sticker` för en klisterlapp, `rust` för rost, `picket` för en bytt bräda, `bench` för papper vid en bänk eller `shelter` för en väntkur. Urvalet kommer från kartans möbler. Enstaka platser kan ha skymd sikt. Byt till vrigstad eller jokkmokk för fler exempel.

1. Gå fram till ett elskåp och backa sedan över gatan. Tuschstrecket ska gå att upptäcka nära och lämna husets silhuett i fred på avstånd.
2. Titta under sittbrädan i väntkuren. Där samlas smuts och ett papper kan ha blåst in. Om pappret svävar på en sluttning, kontrollera markhöjden vid varje hörn.
3. Följ asfalten ett kvarter. Leta efter mörkare lagningar med tätade kanter. Kontrollera vägmarkeringar, övergångsställen och trottoarer. Titta också i regn och snö, särskilt i låg betraktningsvinkel.
4. Kör samma startkommando på basrevisionen för jämförelse. Testa även med filmkorn genom att ta bort `--grain=0`. Kontrollera flimmer, skuggor och bildtid i rörelse.

## Andra omgången

Leta efter fem saker som kan göra en gata mer bekant vid nästa promenad.

| Detalj | Placering | Hur den styrs |
| --- | --- | --- |
| Blekt butiksskylt | Några namnskyltar på fasader (sedan bygge 50 de lysande i `signs.gd`). Text och trafikskyltar behåller färgen. | `faded_board` blandar in en varm, matt ton på bakgrunden och avstår om skillnaden i ljushet mot texten blir för liten. |
| Gammalt klistermärke | Ett elskåp med ett litet vikt hörn på märket. | Ungefär 16 procent av skåpen. En lucka får antingen tusch eller klistermärke. |
| Gräs vid trottoaren | I ytterkanten av upphöjda gångbanor, där de möter marken. | Ungefär 8,5 procent av lämpliga kantsegment. Ramper och brodäck väljs bort. |
| Rinnmärken | Två avsmalnande stråk under ena änden av ett fönsterbleck. | Ungefär 8 procent av lämpliga bottenvåningsfönster. Stråken tonas ut ovanför sockeln. |
| Utbytt spjäla | En träfärgad bräda i ett målat staket. | Ungefär en av fyrtio sektioner får en ny bräda. Samma färg på båda sidor. |

I `WorldGenerator` väljs detaljerna från platsens koordinater. Fönster, trottoarer och möbler delar samma grupper av närdetaljer. För trästaket skickas brädans nummer med färgens alfakanal i instansdatan. I `world.gdshader` läser vertexsteget numret innan det återställer alfavärdet för den lodräta trästrukturen. Om spjälornas bredd, delning eller antal ändras i `_plots()` behöver även urvalet i shadern och `picket_colour()` uppdateras.

## Om uttrycket behöver tonas ned

- I `game/world/street_wear.gd` används platsbaserade urval. Cirka 7 procent av elskåpen får små tuschtaggar, 32 procent får rost och smuts. Grupperna kan överlappa. Ungefär 16 procent av bänkarna får en papperslapp. Det är sannolikheter, inte uppmätta antal. Väntkurer får en smutsrand, ett rostspår och en lapp. Inga bostadsväggar får klotter.
- Detaljerna delar en 3D-modell per upptagen ruta på 32 meter. De använder befintligt material och en synlighetsgräns på 48 meter från gruppen. De påverkar varken kollisioner eller generatorns slumptalsföljd. Det tillkommer geometri och arbete för renderaren.
- I `game/shaders/world.gdshader` väljer `repair()` ut tänkbara lagningar i världskoordinater. Mörk asfalt skiljs från ljusa ytor i samma materialklass med den befintliga grundfärgen. Justera gränsen om vägmaterialen ändras. Lagningarna kan skäras av vid vägkanten och följer inte enskilda körfälts riktning. De delar vägens befintliga ljus, väta och snö.
- Om en detalj känns upprepad, glesa först ut den. Behåll stora rena ytor. Första justeringen för tät asfalt är att minska gränsen för `pick` från 0,30 till 0,18.

## Tester

`bash game/tests/run_all.sh` omfattar även `test_street_wear.gd`. Testet använder syntetiska platser för att kontrollera rena föremål, en vriden skåpdörr, färger, gruppering, markhöjd, klistermärken, gräs, rinnmärken, skyltkontrast, spjälornas numrering och upprepbarhet. Shadereffekter och bildtid måste bedömas med en riktig rendering.
