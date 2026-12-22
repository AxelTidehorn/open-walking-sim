# Så bygger vi en trovärdig plats i Somewhere

**Del 2 av placeringshandboken · Arbetsförslag (Candidate)**

Börja med [Så växer en svensk ort fram](VARLDSBYGGE.md) för sambanden mellan landskap, bebyggelse och vardagsliv. Här går vi närmare enskilda placeringar och hur de kan granskas. Kapitelnumren börjar om i varje del.

En cykel lutar mot väggen vid bageriet. Det är tomt i cykelstället runt hörnet. Den som bara ska in och köpa en fralla har valt den kortaste vägen. Cykeln står så att dörren fortfarande går att öppna.

Det är den sortens samband vi vill se när vi går genom Somewhere. **Varför står den här, hur kom den hit och vad måste fortfarande fungera runt den?** Om vi saknar ett bra svar får platsen vara tom.

Reglerna gäller när vi genererar, handplacerar och granskar miljöer. De är förslag på hur vi bygger världen. Kapitel 2 beskriver vad som redan finns i koden. Måtten i övriga kapitel är provvärden i spelmeter. De behöver utvärderas till fots och ska inte användas som byggnormer eller trafikanvisningar.

**Så läser du reglerna.** Ett krav som skyddar funktion, stöd eller passage gäller före önskemål om utseende. Ord som ”gärna” och ”kan” beskriver valfria detaljer. Pröva dem först när alla krav är uppfyllda.

**Hitta i handboken**

- **01–04** · Beslut, dagens generator, fria ytor och variation.
- **05–09** · Kvarter, bostäder, gator och kollektivtrafik.
- **10–14** · Handel, arbete, lek, gemensamma platser och strand.
- **15–19** · Landsbygd, natur, rörelse, slitage och årstid.
- **20–22** · Räkneexempel, kvalitetsprov och mall för nya föremål.

## 01 · När en sak får finnas

En tom yta kan vara en infart, en köplats eller vägen till sjön. Börja med att identifiera platsen och vem som använder den.

1. **Läs kartan först.** Följ kända hus, vatten, spår, vägar, höjder och verksamheter. Om en bänk hamnar i en bäck flyttar vi bänken.
2. **Kräv ett samband.** En brevlåda hör till en infart eller en grupp hushåll. En kabeltrumma hör till ett arbete eller ett upplag. Skriv ut sambandet innan modellen väljs.
3. **Skilj närhet från tillhörighet.** En uteplats två meter från köket på andra sidan grannens häck hör inte till huset. Sök på rätt sida av gränsen, även om avståndet blir längre.
4. **Kräv starkare belägg för större ingrepp.** Ett befintligt fönster räcker för en krukväxt. Ett helt torg behöver en sammanhängande offentlig yta, anslutningar och en anledning till att människor samlas där.
5. **Vid motstridiga uppgifter** ska en känd funktion väga tyngre än antaganden från färg, storlek eller närmaste granne. Markera en verklig konflikt för granskning. Avstå från beroende tillägg så länge den är olöst.
6. **Skydda platsens funktion.** En låst grind, brant slänt eller järnväg kan skilja två ytor åt. Kontrollera hur man faktiskt tar sig mellan dem.
7. **Dela upp gruppen.** Bestäm vad som måste höra ihop, vad som får strykas och vad som bara får förekomma ibland. Ett parasoll kan försvinna utan att uteserveringen blir obegriplig.
8. **När två förslag konkurrerar** går passage och sikt först, sedan platsens huvudfunktion, sedan fasta tillbehör och sist tillfälliga spår. Kontrollera hela gruppen igen efter varje ändring.
9. **En förbindelse slutar där den ska.** En uppfart, grind, stig eller brygga börjar och slutar på det den förbinder. Kontrollera ändpunkten mot den verkliga vägen eller stranden, aldrig mot en rak förlängning av den: en väg tar slut och svänger. Lägg samma kontroll som ett test på alla orter, så att felet inte kommer tillbaka.

## 02 · Vad spelet redan gör

Genomgången gäller huvudgrenen vid `114f7f5`, med luckorna nedan uppdaterade 2026-12-20. Badplats, gårdsbod, centrum och vägarbete ingår som fiktiva tillägg i spelvärlden.

| Här finns stödet | Vad det faktiskt ger |
| --- | --- |
| [WorldGenerator](../game/world/generator.gd) | Bygger från kartdata och höjdmodell. Indexerar vägar, byggnader, infarter, sikt och marktyper. Har egna regler för bland annat tomter, möbler, parkering och skyltar. |
| `_match_pois()` | Försöker koppla en känd verksamhet till byggnaden som innehåller kartpunkten. Söker annars inom 4 m, för mackar 12 m. En sådan träff säger ännu inget om var kunden går in. |
| [Places](../game/world/town/places.gd) | `clear()` sållar bland annat på gångkollision, gata, sikt, vatten, spår och startpunkt. Vissa kontroller har undantag för infarter och korsande rörelser. |
| `tried()` och `report()` | Räknar varje bortvalt läge per modell och orsak (kant, upptaget, gata, vatten, spår, lutning, granne, förgård, ingen infart, inget ärende). `test_town.gd` skriver ut rapporten för Moheda (regel 21.6). |
| `fits()` | Provar ett vridet fotavtryck med högst 0,6 m mellan proven. Normal tolerans är 0,14 m från mitthöjden. En tunn stolpe eller ett enskilt bordsben kan hamna mellan proven. |
| [WorldView](../game/world_view.gd) | `blocked()` tar hänsyn till spelarens radie på 0,30 m. `walk_height()` kan skilja brodäcket från marken under det. |
| [Grödkalendern](../game/world/crops.gd) | Anger grödans höjd, färg, skördeskede och när vallbalar kan synas. Tidpunkterna varierar med breddgrad och är uppskattningar. |
| `crop_at()` i WorldGenerator | Ger skiftets gröda i en punkt, eller -1 utanför åker och på vändtegen. Gårdsrekvisita och hagar används bara på vall, bete och vändteg. |
| [Pick](../game/world/pick.gd) | Stabila val per ort, funktion, rutnätscell och kanal (#49). Åkerskiftena använder det; övriga placeringar i Places drar ännu ur en gemensam slumpföljd i fast ordning. |
| [Life](../game/world/town/life.gd) och [StreetWear](../game/world/street_wear.gd) | Styr bland annat djurrörelse, synlighet för vissa årstidsdetaljer och lokala spår av slitage. |

**Luckor att börja med**

- ~~`yards()` utgår från en husmitt och en riktning.~~ Åtgärdat 2026-12-20: punkten måste ligga närmast det egna huset (`house_at()`), och vedbod, växthus och torkvinda står inte i förgården. Släp, husvagnar och båtsläp i `plots()` står bredvid tomtens egen infart med dragstången mot vägen.
- ~~`roadsides()` väljer stora fordon bara utifrån vägklass.~~ Åtgärdat 2026-12-20 (`errand()`): traktor och mjölkbil vid åker, mjölkbilen också vid en gård, timmerbil vid barrskog, sopbil bland hus. Utan marktäckedata gäller den gamla regeln.
- Brevlådor och sopkärl (`Generator._props`): åtgärdat 2026-12-20. Kärlen står vid husets hörn och ställs ut vid grinden bara på ortsdelens tömningsdag. Hus vid landsväg utan gata inom 40 m har fått brevlåda, och grannar där delar en lådrad (regel 7.1–7.3, del 1).
- Uppfarter och bilar på dem (`Generator._plots`, `_to_drives`): åtgärdat 2026-12-20 (#51). En uppfart drogs längs en rak förlängning av vägen och kunde börja på gräset där vägen tog slut eller svängde (26 i Moheda, 119 i Bräcke); nu måste den börja på en bilväg (regel 1.9), annars prövas andra gaveln eller blir det en grind. Ungefär två av fem lediga uppfarter har en bil, vald med `Pick`; bilen står inte där det lutar mer än 12 % längs eller 8 % tvärs. Grusuppfarter får hjulspår och lite utdraget grus på gatan (regel 18.3).
- Stora släta fasader (`Generator._facade_doors`): prövat 2026-12-20 (#70, Experiment). Industrihallar, butiker och stora otypade hus med platt tak får sockel i annan ton, obruten takkant och en dörr; hallar och butiker från 400 m² också lastportar med slitet förkläde. Dörren sitter på husets egen vägg mot gården eller närmaste väg, och dess framsida får inte gå in i hus, staket, häck, stolpe, parkerad bil eller vatten eller ut på en körbana (regel 1.9, 3 och 11.6). `test_generator.gd` prövar varje dörr på alla fyra orterna. Stora otypade hus får ingen lastport, eftersom användningen är okänd (regel 5.7). En lastport kräver att lastbilen når den, genom gårdens grind eller från en bilväg inom 16 m utan hinder (regel 11.1), och en hallgård får nu sin grind när en väg ligger inom 30 m från väggarna.
- `rivers()` kan hitta vatten för en brygga. Kontrollera också vägen fram till landfästet.
- Ett fritt prov framför ett föremål garanterar ingen sammanhängande väg dit. Testa förbindelsen efter att grannarna har tillkommit.

## 03 · Mät det som måste få plats

Rita fyra ytor för varje förslag. **Stödet** är hjul, ben, sockel eller fäste. **Kroppen** är det som tar emot spelaren. **Bruksytan** är platsen där någon står, öppnar eller backar. **Passagen** är stråket som andra behöver förbi.

| Prova först | Mått i spelet | Om det inte går |
| --- | --- | --- |
| Fri gång förbi ett nytt föremål | 1,5 m sammanhängande bredd, gärna 1,8 m vid möten | Bevara hela bredden om stråket redan är smalare. Flytta tillskottet. |
| Entré med utåtgående dörr | Dörrens svep och 1,2 m fritt bortom svepet | Flytta skylten till handtagets sida utanför svepet eller stryk den. |
| Person vid automat eller lucka | 0,9 × 1,2 m framför den aktiva delen | Vänd mot en egen ficka. Låt kön ligga utanför genomgången. |
| Utdragen stol | 0,75 m från bordskant mot ryggstöd | Minska antalet stolar innan gångstråket smalnas av. |
| Höjd över gång | 2,2 m under fri kant, gren eller bom | Flytta eller höj bara om konstruktionen fortfarande fungerar. |
| Bord, vagn eller bod på fast mark | Högst 0,03 m glapp vid varje synlig stödpunkt | Följ lutningen med hjulen, ge boden plintar eller välj planare mark. |
| Skylt, staket och smal stolpe | Prova båda ändar, varje fot och hela linjen mellan dem | Korta sektionen eller dela den vid terrängbrottet. |

Mät mellan färdiga kanter och i rätt höjd. Räkna inte in spelarens radie två gånger när `blocked()` används. En utdragen stol och en kund får aldrig tävla om samma utrymme samtidigt. Ett tak får skjuta ut över en lägre yta om höjden räcker.

**Pröva hela vägen.** Följ en sammanhängande remsa från gångbanan fram till målet. Mät där det är som smalast, även i kurvan runt en stolpe. Upprepa med dörren öppen och stolen utdragen. Om en förbipasserande måste ut i gatan faller förslaget.

## 04 · Välj mellan flera bra lägen

1. **Sök lokalt.** Börja vid rätt dörr, grind, kaj eller stigände. Följ fasaden eller kanten åt båda håll. Sluta när tomten, verksamheten eller gatans sida byts.
2. **Stryk omöjliga lägen.** Fel underlag, bruten gångväg, blockerad sikt, otillåtet intrång eller saknat stöd slår ut läget direkt. En fin utsikt kan aldrig kompensera för ett sådant fel.
3. **Jämför de godkända i ordning.** Rätt koppling till användaren går först. Jämför därefter användbarhet, markkontakt, riktning, upprepning längs promenaden och sist bildverkan. Använd samma ordning för alla alternativ.
4. **Utgå från verklig riktning.** Rikta fast utrustning efter vägg, kant eller normal mot gångstråket. Vrid en lös stol några grader efter hur den drogs ut. Vrid aldrig hela möbelgruppen för att skapa variation.
5. **Ge grannarna en gemensam historia.** Flera hus kan ha samma staketmodell. Ett hus har bytt grinden och ett annat har målat om. Välj först vad som delas, sedan vad som skiljer.
6. **Låt tomt vara ett utfall.** Pröva högst två iögonfallande, påhittade grupper per 100 m vanlig bostadsgata. En lång tom sträcka är tillåten. Kända verksamheter och nödvändiga vägmärken undantas.
7. **Variera stabilt.** Låt val av detaljer bero på ort, beständig lokal identitet och typ av detalj. En ny blomlåda ska inte flytta grannens bil. Använd samma beslut på båda sidor om en kartskarv.
8. **Avsluta sökningen.** Prova först gruppen som tänkt, sedan en mindre giltig variant. Om inget fungerar, spara orsaken och gå vidare.

## 05 · Ortens form och husens framsidor

1. **Läs orten längs promenaden.** Hitta var vägen går från skog till spridda gårdar, villaområde, centrum och industri. Gör en övergång med färre infarter och glesare belysning innan ett nytt område tar över.
2. **Behåll gatans rytm.** Använd grannhus på samma sida för att uppskatta förgårdsdjup och takriktning när kartan är tyst. En tvärgata eller ett vattendrag bryter jämförelsen.
3. **Följ husets form.** Lägg normalt nocken längs den långa huskroppen. Dela en vinklad byggnad i läsbara volymer. En liten tillbyggnad får ett underordnat tak.
4. **Hitta entrén genom att gå dit.** Använd en känd dörr först, sedan en entrégång som slutar vid fasaden, sedan en anslutning till infart. En fönsterrad mot genomfartsleden kan vara baksidan.
5. **Skilj sockel från fasad.** Låt sockeln ta upp markskillnad. På sluttning kan samma hus ha ett steg fram och flera bak. Fönster och dörrar följer våningsplanet.
6. **Gör hörnet trovärdigt.** Ge en hörnbutik en huvudskylt där entrén nås. Sidogatan kan ha skyltfönster eller en mindre utstickande skylt. Dubblera inte huvudentrén.
7. **Respektera långa väggar.** Portar, stuprör, lastkaj och sockel delar upp en hall. En stor okänd byggnad får förbli neutral tills användningen är belagd.
8. **Behåll luckorna.** En öppen glänta mellan två hus kan visa kyrktornet eller skogen bakom. Bevara minst en sådan utblick längs en annars sluten sträcka när terrängen medger det.

## 06 · Villan från gata till baksida

1. **Tomten har flera sidor.** Koppla först vägen till grind, huvudentré och garage. Lägg sedan det vardagliga arbetet vid sidan av huset och det privata livet i lä.
2. **Brevlådan** står vid den sida av öppningen där posten kan lämnas från vägen. Luckan ska gå att nå utan att sträcka sig över häcken. En gemensam lådrad behöver flera anslutande hushåll.
3. **Sopkärlet** ska gå att rulla ut utan trappsteg. Pröva en plats bakom häckens slut eller längs garaget. På tömningsdagen kan flera kärl stå framme längs samma sträcka.
4. **Cykeln** behöver stöd och en väg ut. Låt styret ha plats bredvid väggen. En barncykel kan ligga kvar vid sandlådan. En pendlarcykel står oftare nära dörren.
5. **Torkvindan** behöver ljus och plats för hela snurradien. Avstå om tvätten skulle svepa genom en gren, över grannens häck eller in i gångvägen.
6. **Växthuset** söker en ljus, sammanhängande trädgårdsyta. En vattenkanna hör hemma nära öppningen. Lämna en gång förbi den öppna dörren.
7. **Vedboden** behöver en väg för skottkärran. Låt veden ta slut från en åtkomlig ände. En ny stapel får kortare gräs framför sig och några flisor vid huggplatsen.
8. **Studsmattan** kräver en sammanhängande plan yta. Ta med nät, stege och fri höjd. Den får inte pressas in i sista luckan mellan uppfart och väg.
9. **Ett släp måste gå att backa in.** Pröva vägen från infarten med dragbil och släp ihop. Låt dragstången peka ut mot en fri kopplingsyta. Ett ledigt hörn bakom ett helt staket går bort.
10. **Välj ett vardagsmotiv.** Tre likadana hus kan ha en köksträdgård, en bil under arbete respektive en nästan tom gräsmatta. Undvik att ge varje hushåll hela katalogen.

## 07 · Flerbostadshus och gemensamma gårdar

1. **Läs portarna.** Låt flera uppgångar dela en gång längs huset. Varje port ska kunna nås från den gången. Lämna plats vid porttelefon och brevfack.
2. **Placera cykelstället där man kliver av.** Rikta framhjulen mot stället. Reservera cykelns hela längd och plats att dra ut den. Ett ställ med två cyklar i samma fack ser fel ut även när hjulen ryms.
3. **Skilj gård och service.** Sophus behöver en gång från portarna och en körbar sida för hämtning. Låt den tunga vägen gå runt lekytan.
4. **Bänken hör till en vy.** Vänd bänken vid lekplatsen mot den del där barnen rör sig. En annan kan vända sig mot kvällsljuset. Från sitthöjd ska häcken inte bli hela utsikten.
5. **Respektera de nedersta fönstren.** Håll gemensamma sittgrupper borta från marklägenheternas privata uteplatser. Använd rabatt, låg häck eller nivåskillnad där en gräns behövs.
6. **Låt rörelse skapa genvägar.** En sliten diagonal över gräs kräver två mål som faktiskt sparar en omväg. Låt spåret upphöra vid beläggningen och smalna vid en öppning.
7. **Variera fönstren per bostad.** Gardiner och lampor i angränsande rum kan höra ihop. Låt trapphusets ljus följa en annan rytm. En hel mörk våning är möjlig.
8. **Visa vem som sköter gården.** Likadana plåtkärl, belysningsstolpar och planteringar kan återkomma inom samma gård. En enda ersatt del får avvika i ålder eller färg.

## 08 · Gatan, diket och korsningen

1. **Läs tvärsnittet på båda sidor.** En småortsgata kan ha gångbana på ena sidan och gräs, grus eller dike på den andra. Följ övergången en bit. Undvik att skapa en ensam meter trottoar vid varje hus.
2. **Låt kantstenen ta slut begripligt.** Sänk den vid infart, ramp och övergång. Avsluta mot en anslutande yta. Ett sista block ska inte sticka upp som ett litet hinder mitt i linjen man går.
3. **Skydda sikten från rätt höjd.** Prova korsningen från en förares position och från en gående bakom ett parkerat fordon. Håll även häckar, stora reklamskyltar och snöhögar utanför siktfältet.
4. **En skylt gäller en rörelse.** Väjningsmärket ska läsas från vägen som ska lämna företräde. Kontrollera stolpe, sida, riktning, avstånd till beslutet och vad som skymmer märket.
5. **Samla tekniken.** Låt lyktstolpar och skyltar följa en möbleringslinje. Flytta en stolpe längs linjen för en infart. Gör hellre ett längre mellanrum än att ställa stolpen i mitten av gångbanan.
6. **Vatten rinner nedåt.** Lägg brunnar i lokala lågpunkter nära kant. En infart över ett öppet dike behöver en passage för vattnet. Fortsätt diket på andra sidan.
7. **Parkering kräver en manöver.** Kontrollera hur bilen kom in och ska lämna platsen. Prova förardörren mot väggar och stolpar. Låt hjulen möta samma underlag som karossen står över.
8. **Laga det som grävts upp.** En smal asfaltsremsa kan förbinda ett elskåp med ett hus. En större lagning kan bryta en gammal markering. Låt lagningen följa gatan över flera segment.

## 09 · Hållplats, station och järnväg

1. **Börja med färdriktningen.** Koppla hållplatsen till rätt körbana och trafikens sida. Två hållplatser med samma namn kan ligga förskjutna längs vägen. Spegla dem inte automatiskt.
2. **Prova en verklig ankomst.** Kör den längsta bussen som trafikerar hållplatsen genom infart, stopp och utfart. Kontrollera bakändens svep, speglar, hållplatsstolpe och hela dörrsidan.
3. **Reservera avstigning först.** Håll en sammanhängande yta från framdörr och övriga dörrar till gångvägen. Sikta på 1,5 m djup där det ryms. En papperskorg får inte bli det första man kliver in i.
4. **En kur behöver en väntplats.** Placera öppningen mot väntytan och ge den sittande en glimt av ankommande buss. Vid smal vägren kan en ensam stolpe med tidtabell vara den trovärdiga lösningen.
5. **Låt resenärerna komma någonstans ifrån.** En stig från gårdarna kan möta en grusficka. Vid stationen leder cykelparkering och gångstråk mot en verklig plattformsanslutning.
6. **Behandla spår som gränser.** En kortare gång får inte skapa en ny övergång. Håll plattformskant, kontaktledningar, växlar, bommar och signalers sikt fria även på andra sidan en kartskarv.
7. **Skilj väntan från passage.** Den som väntar kan stå vid kurens torra sida. Den som går förbi behöver ett obrutet stråk. Flytta väntande när dörrarna öppnas.
8. **Behåll verkliga resmål.** Kontrollera linjer och destinationer mot kartdata och trafikbolagets uppgifter enligt D-008. Lämna hellre en uppgift öppen än att uppfinna en tur för att fylla hållplatsen.

## 10 · Butik, kiosk och torghandel

1. **Hitta kundsidan.** Följ en gång från gata, parkering eller torg till rätt entré. Lagerport, privat bakgård och motsatt sida av vägen är egna platser även inom samma sökradie.
2. **Pröva hela kundbesöket.** Gå fram, läs menyn, beställ, vänta åt sidan och lämna med brickan. Placera ståbordet där man ändå stannar. Framsidan av luckan ska förbli fri.
3. **Låt uteserveringen växa från fasaden.** Börja med ett bord. Lägg till nästa först när serveringsväg, utdragna stolar, dörr och förbipasserande ryms samtidigt. Kontrollera parasoll mot markis och vägskylt.
4. **Gatuprataren ska synas snett framifrån.** Placera den vid sidan om dörren där man har tid att läsa. Ta bort den om folk måste kliva ut i körbanan. Placera glassgubben vid samma försäljningsställe.
5. **Pant och kundvagnar kräver rätt butik.** Sök en dagligvarubutik med åtkomst till butikens egen förplats. Ställ vagnarna med handtagen mot användaren och en fri sträcka att dra ut en hel vagn.
6. **Torgståndet behöver en baksida.** Kunden står vid varorna, säljaren bakom bordet. Kartonger och tombackar ska kunna bäras dit. Ett stånd intill lokalen får inte täcka dess skyltfönster eller port.
7. **Visa hur dagen gått.** Låt ett fåtal tomma jordgubbstråg stå i en stapel bakom disken. Vid stängning återstår kanske en fuktig rektangel efter blomsterhinkarna.
8. **Tillåt en tom förplats.** Om det bara finns en smal gräsremsa mellan butik och väg kan butiken få en fasadskylt och ingenting mer.

## 11 · Industri, byggbod och vägarbete

1. **Följ leveransen.** En hjullastare behöver en körbar väg från grind till upplag. Kontrollera grindbredd, sväng och fri höjd. Låt inte en stängd gård få sin maskin via en gångbro.
2. **Gör arbetet läsbart.** Välj ett arbete per grupp. Rör, kabeltrumma och schaktning kan höra ihop. Lägg brädspill vid boden eller i byggflaket. Håll upplagen parallella med den kant som används vid lossning.
3. **Välj arbetsläge.** En parkerad grävmaskin vilar med skopan lågt. Ge banden och skopan markkontakt var för sig. Ge en arbetande maskin plats för motvikt och hela armens rörelse.
4. **Avgränsa det som behöver skydd.** Låt grindarna följa arbetsytans kant med en begriplig början och ett slut. En öppning ska leda in i arbetsområdet. Lämna en tydlig väg förbi på utsidan.
5. **Håll bodens trappa fri.** Prova vägen från grinden till nedersta steget och vidare till dörren. Sätt ett kärl vid kortsidan. En container får inte stänga in boden.
6. **Lämna plats för hämtning.** Ett lastväxlarflak behöver plats för lastbilen i flakets längdriktning. Lägg inga rör, stolpar eller parkerade bilar i den sträckan.
7. **Låt ljuset tala sant.** Ett uppställt tillfälligt trafikljus kan vara släckt eller varna med gult. Rött och grönt förutsätter att bilar faktiskt följer signalen. Undvik falska körfält och köer.
8. **Låt spåren överleva maskinerna.** När arbetet är klart kan en rektangulär asfaltslagning, ny kantsten och ljusare gräs finnas kvar. Ta då bort tillfälliga skyltar och deras kollisioner.

## 12 · Skolgård, lek och idrott

1. **Kräv rätt mark.** Utgå från känd skolgård, lekplats, idrottsyta eller tydligt avgränsad gemensam gård. En gräsfläck intill en skolbyggnad kan lika gärna vara räddningsväg.
2. **Kontrollera hela markytan.** Prova varje stöd, landning och tillfart. En klätterställning kan stå plant i mitten medan ett ben hänger i luften. Välj ett mindre redskap när marken bryter.
3. **Gungan behöver sin båge.** Rita upp rörelsen både framåt och bakåt. Håll genomgång, bänk, andra redskap och grenar utanför hela bågen med marginal. Saknas rörelsemått får gungan vänta.
4. **Följ barnet genom rutschkanan.** Från stege till landning och tillbaka ska det gå att ta sig runt utan att korsa en gunga eller hamna vid ett staket.
5. **Underlaget berättar var leken sker.** En grop i sanden vid stegfoten, en fördjupning under sitsen och en liten vall vid sandlådans utsida hör till olika rörelser.
6. **Ett fotbollsmål behöver en plan.** Vänd det in mot en sammanhängande spelyta. Ett andra mål ska dela mittlinje med det första. Lämna utrymme bakom nätet och vid sidlinjen.
7. **Skateytor hänger ihop.** Pröva ansats, ramp, landning och utrullning som en bana. Ett räcke tvärs över landningen tar bort hela poängen med rampen.
8. **Utegym och vila.** Låt en stig nå redskapen från sidan. Håll varje rörlig del fri från nästa. Ställ bänken utanför träningen med sikt över ytan.
9. **En stängd skolgård kan vara tyst.** Cyklar vid ett ställ och kvarlämnade kritstreck räcker en eftermiddag. Låt kvällens aktivitet bero på öppen grind, ljus och årstid.

## 13 · Parker, kyrkogårdar och stilla rum

1. **Läs gränsen från båda håll.** En kyrkogård kan ligga intill en park med samma gräsfärg. Följ mur, grind och kartpolygon. Behandla oklar mark intill gravar försiktigt.
2. **Bevara siktlinjer.** Låt gången från grinden till kyrkporten förbli läsbar. Sätt sittplatser längs sidorna. Undvik nytillagda reklamskyltar, upplag och försäljning i denna vy.
3. **Respektera varje gravrad.** Rikta lyktor och planteringar efter en belagd rad eller sten. Finns bara områdets yttergräns läggs raderna tvärs kyrkans längdriktning, fria från gångar, träd och siktlinjen från grinden till kyrkan (`churches.gd`, en gissning, 2026-12-22). Uppfinn inga inskrifter.
4. **Skötsel har en egen plats.** Gemensamma vattenkannor hör till en tappplats med gång fram. Lövkorgar och redskap hör hemma vid en serviceingång.
5. **I parken får en bänk gärna stå ensam.** Välj mellan utsikt, eftermiddagssol och vindskydd. Lämna utrymme bredvid för någon som inte sitter på bänken.
6. **Håll isär evenemang och vardag.** En tom yta framför musikpaviljongen är användbar. Marknadsstånd kräver en aktiv marknadsdag och framkomlig leveransväg.
7. **Ge gamla träd rum.** Låt stigen böja sig om platsen stöder det. Lägg löv i lä längs murfoten och bevara slitna genvägar endast där de har en rimlig fortsättning.
8. **Bedöm störningen på plats.** En sjö på andra sidan kyrkogårdsmuren blir inte en bra badplats bara för att ett avståndsvillkor är uppfyllt. Sök en annan anslutning och kontrollera utsikten från båda sidor.

## 14 · Strand, bad och rastplats

1. **Börja från land.** Följ vägen från stig, parkering eller bostadsområde till vattnet. En remsa mellan järnväg, bullerplank och vatten är en dålig badplats även om alla modeller ryms.
2. **Skilj vatten från badvatten.** En kartlagd badplats väger tungt. Utan belägg krävs en bekräftat långgrund strand, en gångväg dit och lugnt vatten. Välj en enkel utsiktsplats om botten eller strömmen är okänd.
3. **Bryggan ska landa.** Följ landfästet steg för steg med spelarens fötter. Håll strandänden i kontakt med gångytan. Prova båda kanterna, ytteränden och övergången från land.
4. **Flotten ligger helt i vatten.** Kontrollera alla hörn, stegen, stegens djup och avståndet till bryggor, båtstråk och vass. Vänd stegen mot den tänkta ankomsten.
5. **Livbojen behöver en fri väg till vattnet.** Den ska synas från stranden och gå att nå utan att runda en låst grind. Skylten om badplatsen ska kunna läsas på vägen dit.
6. **Kanoten ska kunna bäras ut.** Prova med hela kanotens längd genom svängen mellan ställ och strand. Låt en omklädningshytt ha en avskild öppning med torr mark utanför.
7. **Skilj dagbad från övernattning.** Välj ett eget torrt läge för tält och vindskydd. Tältöppningen behöver en fri yta. Underlaget ska inte vara ett avrinningsstråk.
8. **Rastplatsen ska fungera i regn.** Ge skyddet en torr ingång och håll passagen till bänken fri. En grill kräver lämplig öppen mark och fri höjd. Vid osäkerhet räcker bord och vindskydd.

## 15 · Åker, gård och skogsbryn

1. **Följ fältet inåt.** Kontrollera flera punkter från vägkanten, längs kanten och längre in. En enda träff i marktäckedata kan ligga på andra sidan ett dike eller en villahäck.
2. **Hitta infarten.** En traktor, vattenvagn eller balvagn kräver en sammanhängande väg över diket. Prova ekipagets bredd, sväng och höjd. Placera dragstången så att den kan nås.
3. **Läs arbetets skede.** Stående gröda, färska strängar, utspridda balar och staplat vinterfoder berättar olika delar av året. Läs av grödkalendern för det aktuella skiftet. På en nyslagen vall kan det ligga strängar medan grannens vall ännu står hög.
4. **Låt spåren fortsätta.** Hjulspår går in genom öppningen, delar sig vid vändplatsen och följer arbetsriktningen. Avsluta dem före stenmur eller vattendrag.
5. **Hagen kräver en hel gräns.** Följ stängslet runt hela ytan. Placera grinden mot en brukbar väg. Djur, vatten och skugga hör till samma nåbara del av hagen.
6. **Gårdsboden har två besökare.** Kunden kommer från vägen och odlaren fyller på bakifrån. En bil ska kunna stanna utanför körbanan om läget bygger på bilkunder. Välj annars ett gångnära läge.
7. **Bikupor står på stadig mark.** Låt luckorna vetta mot en öppen yta utan gångtrafik. Ett honungsskåp får stå närmare vägen än kuporna. En skylt behöver ingen egen svärm.
8. **Åkerrenen är en gräns.** Låt stenrösen, sly och högt gräs samlas där maskinen vänder eller inte kommer åt. Håll den brukade delen sammanhängande.
9. **Skilj skörd från lager.** En lagrad bal kan finnas kvar från en tidigare skörd. Placera den vid en åtkomlig kant. Kontrollera att grödkalendern och en separat balmodell inte fyller samma plats två gånger.
10. **Välj bort överflöd.** En gård med ensilage behöver varken hässja, gårdsbutik eller bikupor. Låt specialfallen vara värda en omväg.

## 16 · Skog, stigar och fjäll

1. **Bygg skog i bestånd.** Låt flera träd dela ålder och art. Bryt upp längs ljusare bryn, fuktstråk och hyggen. Ett träd mitt på en öppen vall behöver en egen förklaring.
2. **Låt kanten följa skötseln.** Gräs växer högre vid sten, stolpfot och dikeskant. Under en tät gran kan marken vara nästan bar. Håll klippta och upptrampade stråk öppna.
3. **Träd är större än stammarna.** Kontrollera kronan mot tak, fasad, kontaktledning och körhöjd. Om en gren behöver kapas ska den kapade sidan vända mot hindret.
4. **Stigen har ett ärende.** Låt den förbinda två mål, nå en utsikt eller följa en terrängform. En stig som slutar i en vägg eller i kanten på en dataruta behöver granskas.
5. **I blöt mark** kan en spång ta över där fotavtryck börjar sjunka. Brädorna behöver upplag. Båda ändar ska mynna där man kan gå vidare.
6. **Vägvisare hör till vägval.** Rikta varje pil längs den första delen av den verkliga vägen. Efter en svår korsning kan en liten ledmarkering bekräfta riktningen.
7. **Låt fjället vara glest.** Utgå från led, vatten, terräng, stugor och kända anläggningar i Sälka. En öppen yta vid en fjällstuga är ingen signal för villastaket, brevlådor eller kommunala parkmöbler.
8. **Pröva båda sidor av en kartskarv.** En bäck ska fortsätta på samma nivå, leden nå nästa del och staket få ett slut. En gemensam bro eller skylt ska finnas exakt en gång.

## 17 · Människor, fordon och djur

1. **Ge rörelsen ett mål.** En person som går från stationen ska kunna lämna perrongen, hitta en gång och nå nästa mål. Avstå från en rutt som kräver att personen går genom en häck.
2. **Den som stannar går åt sidan.** Låt en fotgängare läsa anslaget från läsavstånd, en resenär se längs gatan och två bekanta prata vända mot varandra.
3. **Tänk på nästa steg.** En person vid bageriet behöver en väg vidare. En kund med en vagn behöver större sväng än en ensam gående. Låt en grupp smalna vid en grind.
4. **Fordon lämnar plats efter sig.** Ett parkerat fordon som blir rörligt ska lämna sin plats fri. En bil som redan står i rutan får inte också passera på vägen.
5. **Skilj rast från arbete.** En distributionsbil passar vid en nåbar lastdörr. En sopbil behöver en gata där det faktiskt finns kärl. Samla inte alla specialfordon på första möjliga väg.
6. **Fåglar väljer underlag.** En sädesärla kan söka föda på grus. En småfågel kan återvända till samma häck. Prova att fötterna träffar grenen och att vingarna går fria när fågeln lyfter.
7. **Vattnet styr änderna.** Följ fri vattenyta mellan strand och vass. Vänd före en bryggpåle. På vintern kräver en simmande fågel synligt öppet vatten.
8. **Vilda djur behöver skydd.** Låt rådjuret söka mot ett nåbart bryn. Kontrollera flyktvägen igen efter att grindar, bilar och nya grupper kommit på plats.
9. **Låt världen vila.** Tomma bänkar och en parkerad cykel kan räcka mellan två möten. Starta inte alla rörelser samtidigt när spelaren kommer nära.

## 18 · Små spår som gör skillnad

Välj en orsak och följ den en liten bit. Det blir ofta mer övertygande än flera oberoende detaljer på samma kvadratmeter.

1. **Händer.** En blank yta på grindens översta regel, nött lack vid låset och mörkare trä runt redskapsbodens handtag ligger där handen faktiskt når.
2. **Fötter.** Under en bänk slits marken framför sitsen. Vid en grind blir spåret smalare vid öppningen och bredare på båda sidor.
3. **Hjul.** Två grussträngar möter gatan i samma vinkel som infarten. Där bilen svänger breddas den yttre strängen. Mellan hjulen kan gräset stå kvar.
4. **Vatten.** En mörk strimma börjar under fönsterbleckets hörn. Från ett stuprör fortsätter spåret över marken med lutningen. Ett läckande tak kan lämna en rad gropar i gruset.
5. **Vind.** Lägg löv i ett hörn, under kanten på ett cykelställ eller mot samma sida av flera staket. Ett kvitto kan fastna under väntkurens bänk.
6. **Sol.** Blekt röd färg är rimlig på den exponerade sidan. Där en gammal skylt har suttit kan en mörkare rektangel finnas kvar.
7. **Reparation.** Byt enstaka spjälor, en takplåt eller en trallbräda. Den nya delen följer den gamla konstruktionen men har en annan ålder.
8. **Underhåll.** En nysopad entré kan ha en rand grus vid kanten. Nymålat räcke och gammal asfalt får finnas tillsammans. Allt åldras inte i samma takt.
9. **Avstånd.** På 30 m ska huset och ljuset dominera. På 8 m syns vad platsen används till. På 1 m kan man upptäcka den nya skruven. Låt många ytor förbli rena.

Se även [Vardagsspår](VARDAGSSPAR.md) för befintliga detaljer och provvyer.

## 19 · Samma plats under året

Behåll byggnader, träd, tomtgränser och hushållens vanor mellan besök. Låt väder, skötsel och användning förändra det som faktiskt flyttas.

| Spelperiod | Det som kan synas | Det som bör minska eller försvinna |
| --- | --- | --- |
| Sommar | Utställda stolar, badstege, grönska längs staket | Snökäppar och upplagd plogsnö |
| Sensommar | Skörd, blekt gräs, några nedfallna äpplen | Full blomning hos alla arter samtidigt |
| Höst | Löv i lä, fukt under träd, indragna parasoll | Fullt jordgubbsstånd utan stöd för säsongen |
| Senhöst | Tomma odlingsbäddar, travade möbler | Tvätt och lösa sommarsaker i ihållande oväder |
| Första snön | Tunna avbrott i snön vid steg och hjul | Djupa plogvallar vid första lätta snöfallet |
| Vinter | Skottad entré, sandad gång, vall med öppningar | Klippare i drift, simning på is och osynliga sommarmöbler med kollision |
| Snösmältning | Grus längs kanten, smältvatten nedanför vallen | Jämnt snötäcke på solig bar asfalt |
| Vår | Kvarvarande sand, första arbetet i rabatten | Fulla lövkronor överallt |
| Försommar | Nyligen utställda bord, klippta kanter | Hela höstens skörd |

**Dygn och väder.** På morgonen kan en leverans pågå vid baksidan. Vid lunch kan två bord vara använda. När kiosken stänger följer meny, brickor och belysning samma beslut. Regn mörkar först det oskyddade träet. Efteråt kan skuggsidan vara våt längre.

**Kontinuitet.** Uppdatera det man ser, det man kan gå emot och vägarna förbi i samma steg. En hopfälld stol blockerar där den står nu. Prova paus, sparning, återbesök och byte av kartdel. Anpassa vegetationen till ort och höjdläge.

## 20 · Fyra beslut från modellpaketen

De här fallen visar hur man kan granska platser i spelet. De två första går att räkna på direkt. De övriga behöver också granskas i miljön.

### A · En för smal uteservering

En tänkt yta är 3,60 m djup. Ett runt bord med 0,95 m diameter och en stol på vardera sidan i djupled behöver 0,75 + 0,95 + 0,75 = 2,45 m. Kvar blir 1,15 m. Det fattas 0,35 m till vårt gångmål. Vrid stolarna längs fasaden och prova deras bredd mot nästa bord. Om det fortfarande blir trångt, stryk ett bord.

### B · Parasollen i centrumpaketet

I [centrumförslaget, PR 111](https://github.com/AxelTidehorn/open-walking-sim/pull/111) är takets kant 2,165 m hög och tyget hänger ned 0,144 m. Nederkanten blir 2,021 m över modellens nollplan. Där en genomgång går under tyget saknas ungefär 18 cm till provvärdet 2,2 m på plan mark. Flytta gånglinjen eller höj hela takkonstruktionen. Spelarens fria fotpunkt avgör inte huvudhöjden.

### C · Föremål som passar men saknar förbindelse

[Gårdsförslaget, PR 110](https://github.com/AxelTidehorn/open-walking-sim/pull/110) söker åkermark 18 m in från vägen. [Badplatsförslaget, PR 109](https://github.com/AxelTidehorn/open-walking-sim/pull/109) håller avstånd till gravområden vid utvalda provpunkter. Båda är användbara första urval. Gå sedan vägen över diket respektive fram till stranden. En barriär utan övergång räcker för att avslå läget.

### D · När en enda låda blir för stor

[Byggförslaget, PR 112](https://github.com/AxelTidehorn/open-walking-sim/pull/112) delar grävmaskinens hinder i underrede och skopa. Prova att gå mot båda, därefter mellan dem. Mät också den lägsta hydraulcylindern över den tänkta passagen. Vid för låg fri höjd ska även den delen spärras.

## 21 · Så granskar vi en ny regel

1. **Bygg två små motfall.** Ett godkänt läge och ett nästan likadant där en enda sak är fel. Exempelvis får bänken rum på båda ställena, men den ena vänder sig mot en vägg på 30 cm avstånd.
2. **Prova en sen granne.** Lägg till en bil, ett staket eller en plogvall efter huvudgruppen. Kontrollera att en tidigare godkänd gångväg fortfarande hänger ihop. Kontrollera alla förekomster av upprepade objekt.
3. **Gå hela sträckan.** Börja 30 m bort. Gå fram, förbi, runt och tillbaka från motsatt håll. Pröva även från sitthöjd och med kamera. Skilj på en skymd kameravinkel och en faktisk felplacering.
4. **Variera förhållandena.** Jämför sommar mitt på dagen, regn i skymning och vinter i lågt ljus. Titta särskilt på glapp, skuggor, speglingar, flimmer och plötsliga byten på avstånd.
5. **Prova flera orter.** Använd Moheda, Vrigstad och Jokkmokk för utveckling. Pröva Sälka för fjäll och kartskarvar. Behåll Bräcke som separat kontrollort. En verkligt ny ort ska bedömas före lokal finjustering enligt [D-008](DECISIONS.md).
6. **Räkna fel och bortval.** Anteckna hur många lägen som prövats, godkänts, förenklats och fallit bort per typ. Noll fel kan betyda att regeln tog bort allt. Redovisa också vad en person som känner orten saknar.
7. **Klassificera orsaken.** Skilj fel i kartunderlag, fel i allmän regel och saknad typ av innehåll. Lägg kamerafel för sig. Prioritera blockerad passage och omöjlig geometri före upprepning och pynt.
8. **Spara ett omprov.** Skriv ort, koordinat, riktning, tid, väder, årstid, revision, skärmklipp, förväntat utfall och verkligt utfall. Gör återkommande fel till generella testfall.

## 22 · Mall för nästa modell

Kopiera tabellen när en modell eller grupp läggs till. Besvara frågorna före första provplaceringen. Här är en ifylld variant för en bänk.

| Beslut | Exempel |
| --- | --- |
| Vem och varför | En gående tar en paus vid en gångväg med utsikt mot vattnet. |
| Vad ger stöd för platsen | En öppning på landsidan, en nåbar gång och fri vy från sitsen. |
| Måste fungera | Alla ben har stöd. Man når sitsen från gången och kan passera en sittande. |
| Vad tar plats | Rygg, fötter, knän och ett fritt sidoutrymme. Mät med modellen vriden som den står. |
| Önskvärt | Kvällsljus, rygg i lä, plats för sällskap. Låt utsikt och åtkomst väga tyngst. |
| Möjliga spår | Nött gräs under skorna eller en utbytt bräda. Välj sällan båda. |
| Förändring | Torr rand under sitsen efter regn. På vintern ska skottad gång och bänk fortfarande mötas. |
| Om läget misslyckas | Prova nästa öppning på samma gång. Om utsikten försvinner, avstå från utsiktsbänken. |
| Motprov | Gången ligger nära i kartan men på andra sidan ett räcke. Förkasta läget. |

**Använd befintliga kontroller.** Kör relevanta kommandon från repots rot efter en kodändring. Dessa är exempel för en importerad Godot-miljö.

```sh
godot --headless --path game --script res://tests/test_town.gd
godot --headless --path game --script res://tests/sweep.gd -- moheda
bash game/tests/review.sh godot moheda /tmp/somewhere-review
```

[Områdessvepet](../game/tests/sweep.gd) letar efter vissa geometrifel i genererad data. [Världens kontrollsumma](../game/tests/world_hash.gd) hjälper vid ändringar som ska ge samma värld. Komplettera med [tätortstestet](../game/tests/test_town.gd), en kontroll av de senare tilläggen och [standardvyerna](../game/tests/review.sh). Ingen av dem avgör om någon skulle vilja sitta på bänken.
