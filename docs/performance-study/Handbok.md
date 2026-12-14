# Hur mycket värld behövs för en bild?

När du står på en bro i Vrigstad behöver du känna att vattnet fortsätter under bron, att husen ligger på rätt plats och att ett teleobjektiv faktiskt avslöjar mer. Spelmotorn får gärna ta genvägar så länge den håller de löftena.



![Vrigstad ur projektets tredje bildgranskning. Vattnet, byggnaderna och horisonten ställer olika krav på renderingen.](../baseline-03/vrigstad/water.jpg)

**Min rekommendation är att börja med livslängden på data.** Det mest lovande jag kunde mäta krävde ingen ändring av färg, upplösning, skuggor eller modeller. Därefter skulle jag skala detaljer efter vad kameran kan urskilja. Sist skulle jag överväga en generell kvalitetsinställning.

Granskningen utgår från [main vid cc34604](https://github.com/AxelTidehorn/open-walking-sim/tree/cc34604). Vrigstad och Jokkmokk ingår efter PR #54. Projektexempel och utvecklarnas källor ligger längre ned. Alla egna experiment kördes på separata kopior.

## Fyra frågor när något går långsamt

| Symtom | Första mätning | Billigt försök som skiljer orsakerna åt |
|---|---|---|
| Jag väntar länge på att få gå | Tid till meny, första spelbara bild och första jämna sekund | Logga filinläsning, generering, överföring till Godot och första renderingen var för sig. |
| Det hackar första gången jag höjer kameran | Längsta bildrutan och antal nya grafikpipelines | Upprepa samma rörelse varm. Kontrollera även att viewporten inte allokeras om i onödan. |
| Det går trögt hela tiden | CPU- och GPU-tid i samma vy | Byt från 480 till 270 interna rader som diagnostik. Då återstår cirka 32 % av de interna pixlarna. Separera skärmupplöst slutpass, skuggor och simulering om tiden knappt ändras. |
| Spelet stängs efter flera ortsbyten | Minnestopp och kvarvarande minne efter varje byte | Prova A → B → A fem gånger. Jämför samma ort efter att borttagningarna i scenen hunnit köras. |

**Bildtid är väntetiden som spelaren känner.** 60 bilder/s ger 16,67 ms per bild och 30 ger 33,33 ms. En enda bild på 100 ms kan förstöra en mjuk panorering trots ett bra snitt. Spara medianen, p95, p99 och värsta bildrutan. P95 är tiden som 95 procent av bilderna klarar. CPU och GPU kan arbeta parallellt, så deras tider kan överlappa.

## Det dolda minnet i världsgeneratorn

`WorldGenerator` fyller arrayer med hörn, färger och objekt. `WorldView` skapar sedan Godots meshresurser och delar upp dem geografiskt. Generatorn lever vidare eftersom spelet fortfarande frågar den om marken. Därmed kan också de ursprungliga ritlistorna leva kvar.

Jag körde `WorldView.build()` i en egen Godot-process för varje plats. Efter bygget mätte jag minnet och släppte i tur och ordning referenserna till färdiga ritlistor, generatorns geometri och instansdata. Slutligen frågade jag världen om samma saker igen.

| Plats | Före, MiB | Efter, MiB | Frigjort, MiB | Minskning |
|---|---:|---:|---:|---:|
| Jokkmokk | 745,7 | 368,9 | **376,8** | 50,5 % |
| Vrigstad | 662,4 | 343,9 | **318,5** | 48,1 % |
| Moheda | 595,0 | 312,2 | **282,7** | 47,5 % |
| Sälka, två rutor | 301,2 | 163,3 | **137,9** | 45,8 % |

**Vad detta mäter.** Godot 4.7.2, headless, en körning per ort. [OS.get_static_memory_usage](https://docs.godotengine.org/en/4.5/classes/class_os.html#class-os-method-get-static-memory-usage) mäter statiskt allokerat minne i en debugversion. Ett MiB är 1 048 576 byte. Värdena beskriver den här testprocessen efter bygget. De visar varken spelets totala minne på iPad, grafikminnet eller högsta minnet under laddning. Att frigöra minne kan ge plats för fler områden utan att höja FPS.

**Vad som faktiskt verifierades.** Samtliga 5 000 provpositioner gav samma svar för gånghöjd, markhöjd, kollision, marktyp, närmaste vatten och vattenljud. Proven täckte 1 000 punkter per kartområde, inklusive båda fjällrutorna. De utesluter inte regressioner vid sömmar eller i andra delsystem.

**Bildkontroll.** Jag upprepade försöket i Moheda med Mobile-renderaren. Räknaren sjönk med 296 486 132 byte (282,8 MiB). Kartan byggdes om efter frigöringen. De fyra paren PNG-filer från världens viewport var identiska byte för byte. Det är den starkaste kandidaten för en första ändring.

### Så skulle jag bygga det

1. **Behåll ägandet tydligt.** Låt [WorldView.build](https://github.com/AxelTidehorn/open-walking-sim/blob/cc34604/game/world_view.gd#L77-L110) äga ordningen. Vänta tills `_meet_far`, `_add`, kartunderlag, vattenkarta och alla index är färdiga. Anropa sedan en lokal `release_build_buffers()` på varje generator. Skilj på det som behövs under bygget och det som behövs under promenaden.
2. **Släpp alla aktuella referenser.** I försöket tömdes `out.meshes`, `out.lines`, `geo`, `near_geo`, `lamp_groups` och `out.inst`. I Moheda frigjorde de två första bara runt 64 MiB. Ytterligare ungefär 210 MiB kom när även `geo` och `near_geo` släpptes. Två behållare kan peka på samma data.
3. **Behåll spelvärlden.** Höjder, brodäck, kollisionsindex, vägar för trafiken, lövträd, vatten, terrängklassning, kartunderlag och fjällens avlägsna höjdringar måste överleva. En framtida rutsöm behöver ombyggbara kantdata. Behåll smala originalremsor eller regenerera kanten innan en granne byts in.
4. **Gör testvägen explicit.** `test_fjall_tiles.gd` läser `gen.out.meshes` efter bygget. Låt det testet begära kvarhållna byggdata och lägg till ett produktionslikt test med frigöring. `world_hash.gd` ska kunna läsa råresultatet innan någon rensning sker. Testa också ortsbyte, karta, foto, snö och ny granne.
5. **Mät toppen separat.** `main.gd::set_area` köar den gamla scenen för borttagning och bygger nästa synkront. Där kan två orter överlappa i minnet. Mät Moheda → Jokkmokk och omvänt. Prova frigöring under laddningsvyn efter att målfilen validerats. Behåll en fungerande väg tillbaka vid fel.

> **En enkel tumregel**  
> Fråga för varje stor array vem som läser den efter den första bilden. Om svaret är ”bara ett test” är det värt att skilja testets behov från det som följer med spelaren hela promenaden.

## Prova vad ett teleobjektiv kostar

Ett föremål på 20 cm som ligger 100 meter bort upptar knappt en pixel med 24 mm vid 480 rader. Med 135 mm fyller det drygt fem pixlar. En avståndsgräns som fungerar under vandring kan få ett räcke att försvinna precis när spelaren höjer kameran.

> [Ladda ned den interaktiva handboken](Somewhere.html) och öppna filen i en webbläsare för att prova olika objektiv, avstånd och upplösningar.

Den lilla formeln bakom reglagen är `bildhöjd i pixlar ≈ höjd i meter × brännvidd i mm × interna rader / (24 × avstånd i meter)`. Den gäller för en detalj parallell med bildplanet. Den bortser från oskärpa, distorsion och dis. Spelets tredubbla uppskalning av PNG-bilden skapar inga nya optiska detaljer.

**Välj detaljnivå efter det synliga felet.** För en husmodell ska höjden i formeln vara höjdskillnaden mellan full och förenklad takprofil, inte höjden på hela huset. Om skillnaden blir en halv pixel är förenklingen en kandidat. Prova med låga kontraster och med ett mörkt tak mot ljus himmel, där minsta flimmer syns.

- [Godots visibility ranges](https://docs.godotengine.org/en/4.5/tutorials/3d/visibility_ranges.html) mäter mot mitten av objektets avgränsningslåda. Somewhere grupperar redan många instanser i 128 m-rutor. En tät kvadrat kan sträcka sig ungefär 90 m från mitten till ett hörn. En blomma vid spelarens fötter kan därför hamna i en grupp vars mitt ligger långt bort.
- [Mesh LOD](https://docs.godotengine.org/en/4.5/tutorials/3d/mesh_lod.html) använder en annan urvalsprincip med skärmyta. Projektet skapar `ArrayMesh` i kod. Importens automatiska förenkling producerar inga extra varianter åt de här arrayerna. Prova mindre grupper enbart för kortlivade närdetaljer, exempelvis 32/64/128 m, och mät både renderingsanrop och försvunna objekt.
- **Undvik att hela världen byter nivå vid zoom.** Räkna först på de rutor som skär sökarens smala synfält. Ge närliggande nivåer olika trösklar upp och ned, så kallad hysteres. Vid en hård växling låter du ett gemensamt beslut välja exakt en modell. Två fristående marginaler kan ge hål eller dubbel geometri.
- **Lås den valda representationen under exponeringen.** Förbered den vid kameralyft, inte vid avtryck. Under en exponering på flera sekunder ska motiv få röra sig. Undvik att en levererad terrängruta eller ny miljömodell plötsligt ändrar silhuetten mitt i bilden. Begränsa låset till synliga berörda rutor och släpp det även vid avbrott.

## Bildtestet som nästan var gratis

![Moheda. Första vyn i A/B-testet, direkt ur Godots interna viewport på 853 × 480.](banks_0_true.png)

I [world.gdshader](https://github.com/AxelTidehorn/open-walking-sim/blob/cc34604/game/shaders/world.gdshader#L140) sänks plogvallar ned under marken när snön är borta. Det gör att samma plats kan byta årstid snabbt. Motorn skickar ändå geometri för vallarna.

Jag pausade speluppdateringen, låste shaderklockan och jämförde samma sommarvy med och utan de 102 noder som tillhörde snövallarna. Riktningen anges som tillägg till startvinkeln. Siffrorna inkluderar vy och skugga. Varje vy innehåller 409 440 pixlar.

| Vinkel | Primitiver med → utan | Färre anrop | Ändrade RGB-pixlar |
|---|---:|---:|---:|
| 0° | 1 236 979 → 1 188 801 | 29 | 3 |
| 90° | 1 342 959 → 1 293 153 | 30 | 0 |
| 180° | 1 630 488 → 1 578 135 | 27 | 0 |
| 270° | 1 751 741 → 1 686 023 | 35 | 2 |

**Slutsats.** Cirka 3,2–3,9 % mindre inskickad geometri i dessa vyer. Två par var pixelidentiska. De fem övriga avvikelserna ligger på avstånd i bilden. Orsaken behöver jämföras med upprepade identiska kontrollbilder. Ingen uppmätt FPS-vinst. Att en triangel redan döljs av marken kan göra dess pixelkostnad liten.

**Nästa test.** Samla noderna i `WorldView.add_mesh`. Ändra `visible` bara när snömängden passerar från noll till positiv eller tvärtom. Behåll resurserna för omedelbart vinterbyte. Kontrollera särskilt diken, nivåskillnader, broar, vinter → sommar → första snön och låga kameravinklar. Avstå om kostnadsvinsten är försumbar på målenheten.

## En cache som växer när du går längs kanten

[WorldView._lift](https://github.com/AxelTidehorn/open-walking-sim/blob/cc34604/game/world_view.gd#L225-L241) får närterrängen att möta fjärrterrängen. Funktionen sparar uträkningar med exakta flyttalskoordinater som nycklar. Det är användbart när många trianglar delar hörn. En spelare som går vidare lämnar däremot hela tiden nya koordinater.

Jag frågade `walk_height` 18 000 gånger per stråk, motsvarande fem minuters rak gång i 2,2 m/s vid 60 Hz. Mitt i rutan skapades noll nya poster. Tio meter innanför den östra ytterkanten skapades **17 990 nya poster** och räknaren ökade med 1 593 776 byte. Tio meter utanför användes fjärrterrängen och ytterligare noll poster skapades. Detta var ett syntetiskt test i Sälka, ingen körning på en vanlig vandringsled.

Låt byggfasen behålla sitt tillfälliga uppslag. Beräkna samma funktion direkt för godtyckliga spelarpositioner eller använd en liten begränsad cache. Testa samma stråk i båda riktningar och jämför höjder, sömmar och CPU-tid. Undvik att avrunda spelarens position till hela meter, eftersom det kan skapa steg i kameran. När grannarna ändras måste gamla kantvärden ogiltigförklaras.

## Vad andra spel gör

Studierna av spelen är hämtade från utvecklarnas egna artiklar och föredrag. Räknarna för Sälkas kandidater kördes på 6c187ff. Berörda fjällslingor och kartfiler är oförändrade i cc34604.

### 1. Horizon Zero Dawn väljer först var saker hör hemma

**Så gjorde Guerrilla.** Jaap van Muijden visar hur studion delade upp naturen i olika livsmiljöer. Tvådimensionella kartor beskriver bland annat terräng, vägar, vatten och var skog får växa. Reglerna gör om informationen till en täthetskarta. Därefter väljer systemet enskilda positioner och placerar objekten. Världsdata går att läsa in områdesvis. En konstnär kan påverka skogsbrynet utan att placera varje träd för hand.

Källa • [Guerrilla, GDC 2017](https://www.guerrilla-games.com/read/gpu-based-procedural-placement-in-horizon-zero-dawn) · [Presentation, s. 2, 6–15 och 23–32](https://www.guerrilla-games.com/media/News/Files/GDC2017_VanMuijden_GPUBasedProceduralPlacementInHorizonZeroDawn.pdf#page=6).

**Vad jag hittade i Sälka.** [FjallGenerator](https://github.com/AxelTidehorn/open-walking-sim/blob/cc34604/game/world/fjall_generator.gd#L633-L746) vet redan vilka 50 × 50-metersrutor som ligger nära en led. Men två slingor väljer slumpmässiga positioner över hela kartområdet och frågar sedan om positionen ligger i en sådan ruta. Jag räknade positionerna i en separat kopia av spelet.

| Område | Rutor i ledens närhet | Slumpade positioner | Kvar efter första urvalet |
|---|---:|---:|---:|
| Sälka | 860 av 2 304 | 530 667 | 198 421 |
| Norr om Sälka | 595 av 2 304 | 530 667 | 137 096 |
| Totalt | 1 455 av 4 608 | 1 061 334 | 335 517 |

**68,4 procent av positionerna föll bort direkt.** De dyrare frågorna om fukt, lutning och närhet till byggnader kommer senare. Att ta bort 68,4 procent av försöken ger därför sannolikt en betydligt mindre vinst i laddningstid. Under själva promenaden är arbetet redan gjort.

**Så upprepas mätningen.** Kör Godot 4.7.2 utan grafik och anropa `FjallGenerator.new().build(D)` en gång per JSON-fil, med en ny generator varje gång. I `_boulders()` och `_life()`, räkna varven före och efter `if not band.has(...): continue`. De två slingorna provar 170 667 respektive 360 000 positioner per område. För Sälka passerade 63 621 respektive 134 800, för den norra delen 44 179 respektive 92 917. Siffrorna anger möjliga positioner. Ytterligare villkor styr hur många stenar och växter som faktiskt hamnar där.

**Försök A, identisk värld.** I `_life()` kan man kontrollera närhet till väg och byggnad före beräkningen av markfukt och höjd. I `_wetness()` kan Naturvårdsverkets våtmarksklasser 200–299 ge svaret 1 direkt, eftersom den andra termen redan begränsas till intervallet 0–1. Läs marktäckningen en gång. Behåll ordningen på slumptalen. Mät varje ändring separat. Jämför genererade data före och efter med `game/tests/world_hash.gd` och utöka kontrollen till den norra kartdelen. Båda ska ge identiskt resultat.

**Försök B, snabbare framtida generation.** Gå direkt igenom de godkända rutorna. Behåll ungefär samma mängd möjliga positioner per kvadratmeter, i genomsnitt 74 för småsten och 156 för växter per hel ruta. Fördela avrundningen deterministiskt. Ge varje ruta och objekttyp en egen slumpföljd utifrån platsens koordinater. Då ska en extra blomma i en ruta lämna grannrutans renar och stenblock på sina gamla platser. Det här kan flytta dagens detaljer. Prova först i en separat världsversion och kontrollera äldre fotoplatser, synliga rutgränser och fördelningen längs leden. Se [#49](https://github.com/AxelTidehorn/open-walking-sim/issues/49).

### 2. Ghost of Tsushima låter himlen ta längre tid än kameran

**Så gjorde Sucker Punch.** Molnen täckte hela himlen i en textur på 768 × 768 pixlar. Två texturer gled med vinden och blandades medan en tredje räknades om under 60 bildrutor. Där en pixel täckte en för stor del av molnet minskade teamet molntätheten för att motverka flimrande kanter. På sidorna 95–96 syns skillnaden.

Källa • [Jasmin Patry, Real-Time Samurai Cinema, SIGGRAPH 2021, s. 94–96](https://advances.realtimerendering.com/s2021/jpatry_advances2021.pdf#page=94).

**Vad Somewhere kan använda.** [Himlen](https://github.com/AxelTidehorn/open-walking-sim/blob/cc34604/game/shaders/post.gdshader#L69-L71) och [skuggorna på marken](https://github.com/AxelTidehorn/open-walking-sim/blob/cc34604/game/shaders/world.gdshader#L55-L58) har två kopior av samma molnfunktion. Det är en bra visuell idé. Ett moln som passerar solen bör kasta sin skugga på rätt ställe. Flytta först den gemensamma matematiken till en fil som båda shaderprogrammen inkluderar. Det underlättar underhåll och ska i sig ge oförändrad bild och kostnad.

**Mät sedan om molnen är dyra.** Ersätt molnberäkningen tillfälligt med ett konstant täckningsvärde enbart för markskuggor och sedan enbart för himlen. Mät GPU-tiden under samma panorering på en iPad. Detta diagnostiska test visar ungefär hur stor kostnad som alls finns att hämta.

Om kostnaden märks, prova att lagra de två bruslagren i en liten återanvändbar textur och förflytta dem med de befintliga vindkoordinaterna. Behåll separata mjuka kanter för skugga och himmel. En extra texturläsning kan bli dyrare än dagens enkla matematik. Slopa experimentet om vinsten uteblir eller mönstret upprepar sig synligt i teleobjektivet. Att kopiera hela systemet med tre himmelstexturer vore en stor investering för dagens enklare molnmodell.

**Överför också idén till fjället.** När flera små stenar ryms inom en pixel, låt deras genomsnittliga färg leva vidare och dämpa själva kontrasten. I [bergmaterialet](https://github.com/AxelTidehorn/open-walking-sim/blob/cc34604/game/shaders/world.gdshader#L84-L90) kan man först tona detaljfaktorn mot 1 när pixeln blir stor. Att i stället tona bruset mot 0 före ett tröskelvärde kan göra hela berget mörkare. Kontrollera panorering i 24 och 135 mm och jämför fjällets medelljus i samma utsnitt.

### 3. The Witness behandlar läsbarhet som en egen kvalitetsfråga

**Olika delar av bilden har olika uppgifter.** I ett av PS4 Pro-lägena ritade The Witness världen i 1440p och skalade upp den till 4K. Text och gränssnitt ritades direkt i 4K. Det läget siktade på 60 bilder per sekund. Spelaren kunde också välja 4K för hela bilden med 30 bilder per sekund.

Källa • [Jonathan Blow, PS4 Pro patch update, 2016](https://the-witness.net/news/2016/11/ps4-pro-patch-update/).

Somewhere har redan samma grundidé i [main.gd](https://github.com/AxelTidehorn/open-walking-sim/blob/cc34604/game/main.gd#L366-L375). Världen ligger i en mindre bildbuffert och sökaren ritas separat. Behåll den uppdelningen. Nästa fråga är vad som händer med ett sparat fotografi om den interna upplösningen ändras. Vid 480 rader är originalet 720 × 480 före tredubblingen i [PhotoCamera.expose()](https://github.com/AxelTidehorn/open-walking-sim/blob/cc34604/game/photo_camera.gd#L85-L106). Vid 270 rader är det 405 × 270. Samma storlek på bildskärmen kan alltså dölja en stor skillnad i fotografiet.

**Förslag.** Om adaptiv upplösning införs, erbjud en fast kvalitetsnivå när kameran höjs. Låt sökaren visa den verkliga bildkvaliteten innan spelaren väljer fokus. Lås upplösningen över hela exponeringen. Mät också fördröjningen när kameran höjs. Ett hack som gör att tåget hinner passera skulle förstöra nyttan.

**Skuggor behöver bedömas i rörelse.** Ignacio Castaño beskriver hur skuggfel blev iögonfallande mot spelets stiliserade ytor. Teamet ändrade hur skuggkartan filtrerades och visade hur flera närliggande prov kunde kombineras. I Somewhere skulle jag först filma ett vitt staket, en lång husskugga och en björk medan kameran långsamt sidoförflyttas. Jämför 4096 och 2048 i den befintliga skugginställningen. Kontrollera särskilt om en smal skugga blinkar till eller flyttar sig i steg. Behåll den högre nivån där den ger synlig nytta.

Källa • [Ignacio Castaño, Shadow Mapping Summary, Part 1, avsnittet Filtering](https://the-witness.net/news/2013/09/shadow-mapping-summary-part-1/).

### 4. The Witness använde spelarens steg som testverktyg

Casey Muratori byggde två sätt att undersöka ön. Det ena skickade simulerade tangent- och muskommandon. Det andra använde förflyttningskoden för att se om spelaren kunde gå mellan punkter. Genom att sprida provsteg från redan nådda platser blev det möjligt att se luckor och otillgängliga partier. Metoden gav utvecklarna konkreta felplatser.

Källa • [Casey Muratori, Mapping the Island’s Walkable Surfaces, 2012](https://the-witness.net/news/2012/12/mapping-the-islands-walkable-surfaces/).

**Första testet i Somewhere.** Välj en trottoarkant i Moheda, en passage under järnvägen och skarven mellan kartdelarna i Sälka. Spela upp en kort promenad i båda riktningarna genom samma steg, lutning och kollisionskontroll som [spelet använder](https://github.com/AxelTidehorn/open-walking-sim/blob/cc34604/game/main.gd#L532-L565). Logga första steget där spelaren fastnar, största höjdändringen och längsta bildtiden. Spara position, riktning, tid och inmatning så att felet går att upprepa.

Börja med tre turer. Om de fångar verkliga fel kan samma verktyg senare prova fler tillfarter runt ett hus eller en bro. Det kostar inget under vanlig vandring och fångar sådant en stillbild eller ett test av enskilda kollisionspunkter lätt missar.

---
## Hur delarna ska hänga ihop

En bra gräns mellan system märks när du ändrar ett av dem. Du ska kunna sänka kostnaden för en fjärrmodell utan att ändra var spelaren står, hur ett hus ser ut på nära håll eller vilka ljud som hörs. Projektet har redan en användbar gräns mellan generator och visning. Utveckla den stegvis.

| Livslängd | Ägare i dagens kod | Vad får ändras? |
|---|---|---|
| Tills kartan byggs om | `tools/build_world.py` och lokala datafiler | Geografiska fakta, källor och rättelser. |
| Medan en ruta skapas | `WorldGenerator` / `FjallGenerator` | Tillfälliga hörn, färger, kandidater och hjälpindex. |
| Så länge rutan används | `WorldView`, terräng, kartdata | Höjder, hinder, vatten, semantiska vägdata och vad som behöver byggas om vid sömmen. |
| När blick eller objektiv ändras | `WorldView` och den aktiva kameran | Synlighet, detaljnivå och materialparametrar inom en kostnadsram. |
| Under en exponering | `PhotoCamera` | Frysta kamerainställningar, rörelse i världen och ackumulering av bilden. |
| Efter promenaden | Sparfil och fotografier | Beständiga fakta med versionshantering. Undvik hänvisningar till tillfälliga Godot-noder. |

### Felsök en bildruta i rätt ordning

**CPU.** Spelkoden flyttar spelaren, gör uppslag, skickar nya värden och hanterar synlighet. `main.gd` räknar flera uppdateringar i bildrutor. En uppgift var femtonde bild körs var 250 ms vid 60 FPS men var 500 ms vid 30 FPS. En uppgift var 8:e, 10:e och 15:e bild sammanfaller dessutom var 120:e bild. Logga om just de bilderna blir långsamma. Uppdatera markljud efter rörelse eller tid, lampor efter relevanta ändringar och text vid händelser. Sprid bara ut uppgifter som ger mätbara toppar.

**Geometri.** Ett renderingsanrop är ett paket arbete som CPU skickar till GPU. En liten brevlåda kan kosta flera anrop medan en stor grupp träd ryms i ett. [Godots MultiMesh](https://docs.godotengine.org/en/4.5/classes/class_multimesh.html) delar synlighetsbeslut för hela gruppen. Mät därför både antal anrop och antal inskickade primitiver. Många anrop med få trianglar och få anrop med väldigt många trianglar kan kräva motsatta lösningar.

**Dolda ytor.** I Jokkmokk kan en sammanhängande husrad dölja mycket. Testa enkla, ogenomskinliga volymer något innanför stora väggar, utan att täcka skyltfönster eller passager. Kontrollera från markhöjd och med tele. [Godots occlusion culling](https://docs.godotengine.org/en/4.5/tutorials/3d/occlusion_culling.html) använder CPU-tid. I en öppen dal kan vinsten vara liten. Börja med en gata och jämför med Sälka som kontroll.

**Pixlar och minnestrafik.** [Apple visar hur grafikprocessorn arbetar i små bildrutor](https://developer.apple.com/videos/play/wwdc2020/10602/?time=459) i sitt föredrag om Metal. Lokala beräkningar kan ske i snabbt minne på chipet. När ett efterbehandlingssteg vill läsa grannpixlar ur en färdig bild eller dess djup kan data behöva skrivas ut och läsas igen. [Godots beskrivning av Mobile-renderaren](https://docs.godotengine.org/en/4.5/engine_details/architecture/internal_rendering_architecture.html) förklarar begränsningen. Somewhere läser både färg och djup i `post.gdshader`. Ett nytt helskärmsfilter kan därför ha en kostnad även när matematiken verkar billig.

### Tre tester jag skulle göra i grafikdelen

1. **Mät sökaren för sig.** Ett oskarpt bildelement kan i [post.gdshader](https://github.com/AxelTidehorn/open-walking-sim/blob/cc34604/game/shaders/post.gdshader#L152-L175) få 19 extra anrop till `shade`. En vattenreflektion kan kräva flera djupavläsningar i samma beräkning. Jämför samma 135 mm-motiv i manuell fokus vid full öppning och f/11. Lås ljus och matcha exponering. Isolera sedan oskärpan och vattenreflektionen en i taget i en testvariant. Optimera först den kombination som verkligen ger långa bildrutor.
2. **Bevara färgerna exakt.** `Atmosphere.palette()` fyller oanvända platser med den första färgen. Sökningen testar upp till 64 färger per pixel, vilket vid 853 × 480 motsvarar ca 26,2 miljoner kandidater i källkoden. Prova att skicka med verkligt antal färger för båda paletterna och hoppa över enbart utfyllnaden. Bevara ordningen vid lika avstånd. Dynamiska slingor kan vara långsammare på GPU. Behåll ändringen bara vid identiska bilder och mätbar tidsvinst på målenheten.
3. **Mät första gången separat.** Kallstarta, öppna sökaren, byt till ett gammalt objektiv och utlös slutaren. Upprepa. Följ Godots [räknare för pipelinekompilering](https://docs.godotengine.org/en/4.5/tutorials/performance/pipeline_compilations.html). Om den ökar precis vid hacket, prova att instansiera de specifika materialen under laddningen. Om bara avtrycket hackar, mät i stället `get_image()`, skalningen och PNG-skrivningen var för sig. Överföring från GPU kan kräva väntan även om filskrivningen flyttas till en annan tråd.

**En egenhet för foton.** Vid 480 rader läser `expose()` en bild på 720 × 480 och skalar den till 2 160 × 1 440 med närmaste granne. Varje originalpixel blir nio. Prova att visa förhandsgranskningen från den lilla bilden med samma skarpa filtrering. Skala och skriv originalet separat från en privat bildkopia, med högst ett fåtal väntande jobb. Mät om användaren märker skillnad. Behåll dagens PNG-format, rapportera sparfel och låt inga bakgrundsjobb hantera scennoder.

### Tre förbättringar som märks på själva promenaden

![Jokkmokk, butiksvyn med skyltfönster till vänster](../baseline-03/jokkmokk/shops.jpg)

![Jokkmokk, vyn märkt vatten visar en husvägg](../baseline-03/jokkmokk/water.jpg)

**Låt testkameran hitta ett synligt motiv.** [review_views.py](https://github.com/AxelTidehorn/open-walking-sim/blob/cc34604/game/tools/review_views.py) väljer punkter på vägar och jämför avstånd till byggnaders mittpunkter. En lång fasad kan ligga i vägen trots godkänt avstånd. Välj några kandidater, kontrollera startpositionen med `blocked` och testa siktlinjer mot tre delar av målet. Börja med byggnadspolygoner och jämför lagom många höjdprov längs sträckan. Behåll även en misslyckad bild för felsökning. Skilj på ”vattnet saknas” och ”kameran stod fel”. Det gör D-008:s granskning av nya orter mer rättvis.

**Låt bilder få ett igenkännbart för- och mellanplan.** Vid en grå industrifasad kan en port, en sockel i annan ton, ett slitet lastområde och en obruten takprofil säga mer än hundratals små detaljer. Välj sådant som har stöd i kartdata, funktion eller en tydligt markerad generell regel. Bevara portens proportioner i fjärrmodellen. Låt det närmaste skyltfönstret få ett fåtal verkliga, skuggade objekt när perspektivet avslöjar den platta interiören. Testa ett hus i varje tätort innan funktionen sprids.

**Ge spelaren tid att märka att något händer.** Renar finns redan i `FjallGenerator._life()` som grupperade instanser. Prova en långsam huvudrörelse hos ett fåtal närliggande djur med fötterna förankrade. Lägg ett avlägset ljud vid en bro eller låt en molnskugga passera en stuga. Första speltestet kan vara en femminuterspromenad där du bara registrerar när spelaren stannar, varför kameran höjs och om de hittar tillbaka. Det avslöjar var världen saknar intressanta ögonblick.

## I vilken ordning skulle jag utveckla vidare?

| Ordning | Avgränsad förändring | Krav för att behålla den |
|---|---|---|
| 1 | Utöka #11 och #15 med alla orter, ett ortsbyte och en fotografering. Promenaderna i #63. | Samma promenad kan köras igen med samma väder, seed, input och kameravinkel. |
| 2 | Släpp byggdata efter överföringen (#60). Gör en separat korrigering av kantcachen (#61) innan #48. | Minne sjunker även med grafik. Samma höjder, kartor, foton och kollisioner. Ingen växande cache på kantpromenaden. |
| 3 | Testa sommarvallarna (#62) separat från shaderändringar i #46. | Ingen synlig förlust och mätbar vinst på riktig enhet. Årstidsbyten fungerar. |
| 4 | Prova projektionsstyrda detaljer i #45 och #53. | En filmad panorering i 24 och 135 mm håller ihop, även vid gränser och under pågående exponering. |
| 5 | Optimera genereringen med befintliga resultat låsta (#64), därefter nya lokala slumptalsföljder i #49. | Oförändrade hashvärden för första steget. Avsiktliga förändringar kan avgränsas och förklaras i andra steget. |
| 6 | Utvärdera #40 och #41 med samma fotoplats i två årstider. | Spelaren kan återvända, hitta samma utsnitt och välja dagens ljus. |

Se [projektets färdplan #59](https://github.com/AxelTidehorn/open-walking-sim/issues/59). Numren pekar på ärenden i GitHub. Varje avsnitt i handboken har ett eget ärende, se [README](README.md#ärenden). Om ni levererar en spelbar version nu kvarstår prioriteten på säker fotosparning och fungerande touchfokus.

### Ett kort testprotokoll för iPad

- Kör på samma enhet, motorversion och upplösning. Logga batteriläge och hur länge enheten varit varm. Separera kallstart från upprepade promenader. Kör A och B i växlande ordning, minst tre gånger per variant.
- Moheda i våt skymning för lampor, Vrigstad från bron för vatten, Jokkmokk tätt intill skyltfönster och Sälka med utsikt över båda kartområdena. Använd samma riktning och exakt samma tid inom varje par.
- Mät 60 sekunder vandring, 15 sekunder panorering och en serie med kameralyft, objektivbyte och lång exponering. Lägg till en längre runda för temperatur och minnesutveckling. Logga råa tider före `dt = minf(dt, .05)` i `main.gd`. Klippningen döljer annars långa hack i en egen mätare.
- Jämför tidsserier, små utsnitt och sparade original. Oförändrad bild kan kontrolleras med bildhash när tiden är låst. För avsiktliga förändringar, granska rörelse, linjer, skuggor och fokus. Jämför två identiska kontrollkörningar för att se normalt brus.

### Begränsningar och underlag

Experimenten använde Godot 4.7.2 på Linux. Grafikproven kördes med Mobile via Vulkan på llvmpipe, alltså mjukvarurendering. Bildtesterna frös shaderklockan och speluppdateringen och jämförde den interna viewporten på 853 × 480 i fyra riktningar från startpunkten. Testerna täcker inte varje sparad exponering eller årstid. Inga tider här anger prestanda på en fysisk iPad. Vissa korta testprocesser rapporterade kvarvarande objekt och resurser vid avslut. Det behöver följas upp med kontrollerade ortsbyten innan man drar slutsatser om läckor i spel.

Underlag i mätpaketet omfattar testskript, loggar, bildpar och versionsuppgifter. De tre referensbilderna från Vrigstad och Jokkmokk kommer från [BASELINE_03](https://github.com/AxelTidehorn/open-walking-sim/blob/cc34604/docs/BASELINE_03_AFTER_ARCHETYPES.md). De kan föregå senare manuella ändringar av kartdata. Kartdata © [OpenStreetMaps bidragsgivare](https://www.openstreetmap.org/copyright), höjder © Lantmäteriet, Markhöjdmodell grid 1+, CC BY 4.0. Marktäckning från NMD, Naturvårdsverket. Se [projektets datakällor](https://github.com/AxelTidehorn/open-walking-sim/blob/cc34604/game/README.md).

