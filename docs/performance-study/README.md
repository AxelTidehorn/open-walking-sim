# Somewhere · Prestanda och spelarkitektur

Börja med [den tekniska handboken](Handbok.md). Den beskriver hur Somewhere använder minne, hur brännvidden påverkar detaljnivån och vilka optimeringar som går att testa med oförändrad bild.

| Dokument | Användning |
|---|---|
| [Interaktiv handbok](Somewhere.html) | Ladda ned HTML-filen och öppna den lokalt i webbläsaren för att prova objektivmodellen. Bilder och reglage ingår i filen. |
| [Handbok som PDF](Somewhere.pdf) | 13 sidor för läsning och utskrift. |
| [Spelstudier](Spelstudier.md) | Tekniker från Horizon Zero Dawn, Ghost of Tsushima och The Witness med länkar till utvecklarnas källor. |
| [Mätpaket](Somewhere-matpaket.zip) | Testskript, experimentella patchar, bildpar, kontrollsummor och loggar. Läs `underlag/README.md` i arkivet och använd separata testkopior. |

## Ärenden

Varje förslag i handboken har ett ärende. Prestandaärendena är underärenden till [#18](https://github.com/AxelTidehorn/open-walking-sim/issues/18), som i sin tur ligger under produktplanen [#59](https://github.com/AxelTidehorn/open-walking-sim/issues/59). Mätpaketets patchar är mätinstrument, inte färdiga ändringar.

| Avsnitt i handboken | Ärende |
|---|---|
| Fyra frågor när något går långsamt, testprotokoll för iPad | #11, #15, #63 |
| Det dolda minnet i världsgeneratorn (inklusive minnestoppen vid ortsbyte) | #60, #47 |
| Prova vad ett teleobjektiv kostar | #45, #14, #53 (låsning under exponering: #37, #45, #48) |
| Bildtestet som nästan var gratis (plogvallar) | #62 |
| En cache som växer när du går längs kanten | #61 |
| Horizon Zero Dawn: försök A / försök B | #64 / #49 |
| Ghost of Tsushima: gemensam molnfunktion / molnens kostnad | #56 / #12 |
| The Witness: sensorupplösning och skuggor i rörelse | #16, #19 |
| The Witness: spelarens steg som testverktyg | #63 |
| Dolda ytor (occlusion i Jokkmokk) | #67 |
| Tre tester i grafikdelen: sökaren, paletten, första gången | #12, #66 |
| Låt testkameran hitta ett synligt motiv | #65 |
| Igenkännbart för- och mellanplan på stora fasader | #70 |
| Ge spelaren tid att märka att något händer | #58, #57; rörelse hos renar finns kvar som kandidat i #59 |

Alla tider kommer från Godot 4.7.2 med mjukvarurendering. CI kör 4.5.2, så kör om `bench.sh` på 4.5.2 innan en budgetavvikelse (#45) åtgärdas.

## Versioner och tolkning

Handboken utgår från [cc34604](https://github.com/AxelTidehorn/open-walking-sim/tree/cc34604). De första spelstudierna och [Sälkas benchmarklogg](salka-benchmark.txt) utgår från [6c187ff](https://github.com/AxelTidehorn/open-walking-sim/tree/6c187ff). Från den första granskningen finns även [Moheda i dagsljus](moheda.png) och [Sälka i kvällsljus](salka.png).

Mätningarna är experiment i Godot 4.7.2. Grafikproven använder Mobile med mjukvarurendering på Linux. Tiderna behöver mätas separat på iPad. Förslagen kompletterar [färdplanen i #59](https://github.com/AxelTidehorn/open-walking-sim/issues/59). Gällande arkitekturbeslut finns i [DECISIONS.md](../DECISIONS.md).

Kartdata © [OpenStreetMaps bidragsgivare](https://www.openstreetmap.org/copyright). Höjder © Lantmäteriet, Markhöjdmodell grid 1+, CC BY 4.0. Marktäckning från NMD, Naturvårdsverket. Se [spelets källförteckning](../../game/README.md).
