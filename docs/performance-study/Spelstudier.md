# Tre spel, fyra lärdomar för Somewhere

När en spelare höjer 135 mm-objektivet blir en avlägsen stuga plötsligt huvudmotivet. Det gör Somewhere till ett ovanligt bra stresstest för optimeringar. En förändring behöver fungera i tre lägen. Gå genom landskapet, håll kameran stilla och granska den sparade bilden.

Här skiljer jag på vad spelutvecklarna själva har beskrivit, vad jag har mätt i Somewhere och vad som återstår att prova. Koden och mätningarna utgår från [version 6c187ff](https://github.com/AxelTidehorn/open-walking-sim/tree/6c187ff/game).

## 1. Horizon Zero Dawn väljer först var saker hör hemma

**Så gjorde Guerrilla.** Jaap van Muijden visar hur studion delade upp naturen i olika livsmiljöer. Tvådimensionella kartor beskriver bland annat terräng, vägar, vatten och var skog får växa. Reglerna gör om informationen till en täthetskarta. Därefter väljer systemet enskilda positioner och placerar objekten. Världsdata går att läsa in områdesvis. En konstnär kan påverka skogsbrynet utan att placera varje träd för hand.

Källa • [Guerrilla, GDC 2017](https://www.guerrilla-games.com/read/gpu-based-procedural-placement-in-horizon-zero-dawn) · [Presentation, s. 2, 6–15 och 23–32](https://www.guerrilla-games.com/media/News/Files/GDC2017_VanMuijden_GPUBasedProceduralPlacementInHorizonZeroDawn.pdf#page=6).

**Vad jag hittade i Sälka.** [FjallGenerator](https://github.com/AxelTidehorn/open-walking-sim/blob/6c187ff/game/world/fjall_generator.gd#L633-L746) vet redan vilka 50 × 50-metersrutor som ligger nära en led. Men två slingor väljer slumpmässiga positioner över hela kartområdet och frågar sedan om positionen ligger i en sådan ruta. Jag räknade positionerna i en separat kopia av spelet.

| Område | Rutor i ledens närhet | Slumpade positioner | Kvar efter första urvalet |
|---|---:|---:|---:|
| Sälka | 860 av 2 304 | 530 667 | 198 421 |
| Norr om Sälka | 595 av 2 304 | 530 667 | 137 096 |
| Totalt | 1 455 av 4 608 | 1 061 334 | 335 517 |

**68,4 procent av positionerna föll bort direkt.** De dyrare frågorna om fukt, lutning och närhet till byggnader kommer senare. Att ta bort 68,4 procent av försöken ger därför sannolikt en betydligt mindre vinst i laddningstid. Under själva promenaden är arbetet redan gjort.

**Så upprepas mätningen.** Kör Godot 4.7.2 utan grafik och anropa `FjallGenerator.new().build(D)` en gång per JSON-fil, med en ny generator varje gång. I `_boulders()` och `_life()`, räkna varven före och efter `if not band.has(...): continue`. De två slingorna provar 170 667 respektive 360 000 positioner per område. För Sälka passerade 63 621 respektive 134 800, för den norra delen 44 179 respektive 92 917. Siffrorna anger möjliga positioner. Ytterligare villkor styr hur många stenar och växter som faktiskt hamnar där.

**Försök A, identisk värld.** I `_life()` kan man kontrollera närhet till väg och byggnad före beräkningen av markfukt och höjd. I `_wetness()` kan Naturvårdsverkets våtmarksklasser 200–299 ge svaret 1 direkt, eftersom den andra termen redan begränsas till intervallet 0–1. Läs marktäckningen en gång. Behåll ordningen på slumptalen. Mät varje ändring separat. Jämför genererade data före och efter med `game/tests/world_hash.gd` och utöka kontrollen till den norra kartdelen. Båda ska ge identiskt resultat.

**Försök B, snabbare framtida generation.** Gå direkt igenom de godkända rutorna. Behåll ungefär samma mängd möjliga positioner per kvadratmeter, i genomsnitt 74 för småsten och 156 för växter per hel ruta. Fördela avrundningen deterministiskt. Ge varje ruta och objekttyp en egen slumpföljd utifrån platsens koordinater. Då ska en extra blomma i en ruta lämna grannrutans renar och stenblock på sina gamla platser. Det här kan flytta dagens detaljer. Prova först i en separat världsversion och kontrollera äldre fotoplatser, synliga rutgränser och fördelningen längs leden. Se [#49](https://github.com/AxelTidehorn/open-walking-sim/issues/49).

## 2. Ghost of Tsushima låter himlen ta längre tid än kameran

**Så gjorde Sucker Punch.** Molnen täckte hela himlen i en textur på 768 × 768 pixlar. Två texturer gled med vinden och blandades medan en tredje räknades om under 60 bildrutor. Där en pixel täckte en för stor del av molnet minskade teamet molntätheten för att motverka flimrande kanter. På sidorna 95–96 syns skillnaden.

Källa • [Jasmin Patry, Real-Time Samurai Cinema, SIGGRAPH 2021, s. 94–96](https://advances.realtimerendering.com/s2021/jpatry_advances2021.pdf#page=94).

**Vad Somewhere kan använda.** [Himlen](https://github.com/AxelTidehorn/open-walking-sim/blob/6c187ff/game/shaders/post.gdshader#L69-L71) och [skuggorna på marken](https://github.com/AxelTidehorn/open-walking-sim/blob/6c187ff/game/shaders/world.gdshader#L55-L58) har två kopior av samma molnfunktion. Det är en bra visuell idé. Ett moln som passerar solen bör kasta sin skugga på rätt ställe. Flytta först den gemensamma matematiken till en fil som båda shaderprogrammen inkluderar. Det underlättar underhåll och ska i sig ge oförändrad bild och kostnad.

**Mät sedan om molnen är dyra.** Ersätt molnberäkningen tillfälligt med ett konstant täckningsvärde enbart för markskuggor och sedan enbart för himlen. Mät GPU-tiden under samma panorering på en iPad. Detta diagnostiska test visar ungefär hur stor kostnad som alls finns att hämta.

Om kostnaden märks, prova att lagra de två bruslagren i en liten återanvändbar textur och förflytta dem med de befintliga vindkoordinaterna. Behåll separata mjuka kanter för skugga och himmel. En extra texturläsning kan bli dyrare än dagens enkla matematik. Slopa experimentet om vinsten uteblir eller mönstret upprepar sig synligt i teleobjektivet. Att kopiera hela systemet med tre himmelstexturer vore en stor investering för dagens enklare molnmodell.

**Överför också idén till fjället.** När flera små stenar ryms inom en pixel, låt deras genomsnittliga färg leva vidare och dämpa själva kontrasten. I [bergmaterialet](https://github.com/AxelTidehorn/open-walking-sim/blob/6c187ff/game/shaders/world.gdshader#L84-L90) kan man först tona detaljfaktorn mot 1 när pixeln blir stor. Att i stället tona bruset mot 0 före ett tröskelvärde kan göra hela berget mörkare. Kontrollera panorering i 24 och 135 mm och jämför fjällets medelljus i samma utsnitt.

## 3. The Witness behandlar läsbarhet som en egen kvalitetsfråga

**Olika delar av bilden har olika uppgifter.** I ett av PS4 Pro-lägena ritade The Witness världen i 1440p och skalade upp den till 4K. Text och gränssnitt ritades direkt i 4K. Det läget siktade på 60 bilder per sekund. Spelaren kunde också välja 4K för hela bilden med 30 bilder per sekund.

Källa • [Jonathan Blow, PS4 Pro patch update, 2016](https://the-witness.net/news/2016/11/ps4-pro-patch-update/).

Somewhere har redan samma grundidé i [main.gd](https://github.com/AxelTidehorn/open-walking-sim/blob/6c187ff/game/main.gd#L366-L375). Världen ligger i en mindre bildbuffert och sökaren ritas separat. Behåll den uppdelningen. Nästa fråga är vad som händer med ett sparat fotografi om den interna upplösningen ändras. Vid 480 rader är originalet 720 × 480 före tredubblingen i [PhotoCamera.expose()](https://github.com/AxelTidehorn/open-walking-sim/blob/6c187ff/game/photo_camera.gd#L85-L106). Vid 270 rader är det 405 × 270. Samma storlek på bildskärmen kan alltså dölja en stor skillnad i fotografiet.

**Förslag.** Om adaptiv upplösning införs, erbjud en fast kvalitetsnivå när kameran höjs. Låt sökaren visa den verkliga bildkvaliteten innan spelaren väljer fokus. Lås upplösningen över hela exponeringen. Mät också fördröjningen när kameran höjs. Ett hack som gör att tåget hinner passera skulle förstöra nyttan.

**Skuggor behöver bedömas i rörelse.** Ignacio Castaño beskriver hur skuggfel blev iögonfallande mot spelets stiliserade ytor. Teamet ändrade hur skuggkartan filtrerades och visade hur flera närliggande prov kunde kombineras. I Somewhere skulle jag först filma ett vitt staket, en lång husskugga och en björk medan kameran långsamt sidoförflyttas. Jämför 4096 och 2048 i den befintliga skugginställningen. Kontrollera särskilt om en smal skugga blinkar till eller flyttar sig i steg. Behåll den högre nivån där den ger synlig nytta.

Källa • [Ignacio Castaño, Shadow Mapping Summary, Part 1, avsnittet Filtering](https://the-witness.net/news/2013/09/shadow-mapping-summary-part-1/).

## 4. The Witness använde spelarens steg som testverktyg

Casey Muratori byggde två sätt att undersöka ön. Det ena skickade simulerade tangent- och muskommandon. Det andra använde förflyttningskoden för att se om spelaren kunde gå mellan punkter. Genom att sprida provsteg från redan nådda platser blev det möjligt att se luckor och otillgängliga partier. Metoden gav utvecklarna konkreta felplatser.

Källa • [Casey Muratori, Mapping the Island’s Walkable Surfaces, 2012](https://the-witness.net/news/2012/12/mapping-the-islands-walkable-surfaces/).

**Första testet i Somewhere.** Välj en trottoarkant i Moheda, en passage under järnvägen och skarven mellan kartdelarna i Sälka. Spela upp en kort promenad i båda riktningarna genom samma steg, lutning och kollisionskontroll som [spelet använder](https://github.com/AxelTidehorn/open-walking-sim/blob/6c187ff/game/main.gd#L532-L565). Logga första steget där spelaren fastnar, största höjdändringen och längsta bildtiden. Spara position, riktning, tid och inmatning så att felet går att upprepa.

Börja med tre turer. Om de fångar verkliga fel kan samma verktyg senare prova fler tillfarter runt ett hus eller en bro. Det kostar inget under vanlig vandring och fångar sådant en stillbild eller ett test av enskilda kollisionspunkter lätt missar.

---

**Prioritering.** Börja med de tre promenaderna och lägg till ett ögonblick då kameran höjs. Använd dem sedan för att jämföra en enda ändring i taget. Skilj alltid på väntan innan promenaden, störningar medan man går och kvaliteten i det sparade fotografiet. En förbättring behöver kunna förklaras i just den del av upplevelsen den påverkar.
