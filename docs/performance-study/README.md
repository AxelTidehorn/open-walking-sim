# Somewhere · Prestanda och spelarkitektur

Börja med [den tekniska handboken](Handbok.md). Den beskriver hur Somewhere använder minne, hur brännvidden påverkar detaljnivån och vilka optimeringar som går att testa med oförändrad bild.

| Dokument | Användning |
|---|---|
| [Interaktiv handbok](Somewhere.html) | Ladda ned HTML-filen och öppna den lokalt i webbläsaren för att prova objektivmodellen. Bilder och reglage ingår i filen. |
| [Handbok som PDF](Somewhere.pdf) | 13 sidor för läsning och utskrift. |
| [Spelstudier](Spelstudier.md) | Tekniker från Horizon Zero Dawn, Ghost of Tsushima och The Witness med länkar till utvecklarnas källor. |
| [Mätpaket](Somewhere-matpaket.zip) | Testskript, experimentella patchar, bildpar, kontrollsummor och loggar. Läs `underlag/README.md` i arkivet och använd separata testkopior. |

## Versioner och tolkning

Handboken utgår från [cc34604](https://github.com/AxelTidehorn/open-walking-sim/tree/cc34604). De första spelstudierna och [Sälkas benchmarklogg](salka-benchmark.txt) utgår från [6c187ff](https://github.com/AxelTidehorn/open-walking-sim/tree/6c187ff). Från den första granskningen finns även [Moheda i dagsljus](moheda.png) och [Sälka i kvällsljus](salka.png).

Mätningarna är experiment i Godot 4.7.2. Grafikproven använder Mobile med mjukvarurendering på Linux. Tiderna behöver mätas separat på iPad. Förslagen kompletterar [färdplanen i #59](https://github.com/AxelTidehorn/open-walking-sim/issues/59). Gällande arkitekturbeslut finns i [DECISIONS.md](../DECISIONS.md).

Kartdata © [OpenStreetMaps bidragsgivare](https://www.openstreetmap.org/copyright). Höjder © Lantmäteriet, Markhöjdmodell grid 1+, CC BY 4.0. Marktäckning från NMD, Naturvårdsverket. Se [spelets källförteckning](../../game/README.md).
