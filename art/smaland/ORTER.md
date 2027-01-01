# Byggnader och landmärken per ort

Öppna en ort före nybygge. Sök även på närliggande orter och stadsdelar. Exempelvis ligger Sandagymnasiet under Huskvarna.

Ortsfilerna skiljer fristående GLB-filer från namngivna modeller i spelkoden. En byggnad kan finnas i båda. Kartans generiska hus, fordon och interiörer ingår inte. Antalen nedan avser registerrader, inte unika byggnader.

Ortsfil | GLB | Spelkod
---|---:|---:
[Barnarp](orter/barnarp.md) | 0 | 1
[Berga](orter/berga.md) | 1 | 0
[Emmaboda](orter/emmaboda.md) | 1 | 0
[Gränna](orter/granna.md) | 1 | 0
[Haurida](orter/haurida.md) | 3 | 0
[Hjälmseryd](orter/hjalmseryd.md) | 0 | 1
[Hok](orter/hok.md) | 0 | 1
[Hultsfred](orter/hultsfred.md) | 1 | 0
[Huseby](orter/huseby.md) | 1 | 0
[Huskvarna](orter/huskvarna.md) | 1 | 0
[Jokkmokk](orter/jokkmokk.md) | 0 | 1
[Jönköping](orter/jonkoping.md) | 17 | 4
[Kalmar](orter/kalmar.md) | 2 | 0
[Lammhult](orter/lammhult.md) | 0 | 2
[Ljungarum](orter/ljungarum.md) | 0 | 1
[Mariannelund](orter/mariannelund.md) | 2 | 0
[Moheda](orter/moheda.md) | 1 | 3
[Månsarp](orter/mansarp.md) | 1 | 0
[Oskarshamn](orter/oskarshamn.md) | 1 | 0
[Svenarum](orter/svenarum.md) | 0 | 1
[Sävsjö](orter/savsjo.md) | 1 | 0
[Taberg](orter/taberg.md) | 1 | 0
[Vetlanda](orter/vetlanda.md) | 1 | 0
[Vireda](orter/vireda.md) | 1 | 0
[Virserum](orter/virserum.md) | 1 | 0
[Vrigstad](orter/vrigstad.md) | 0 | 2
[Värnamo](orter/varnamo.md) | 2 | 0
[Västervik](orter/vastervik.md) | 2 | 0
[Växjö](orter/vaxjo.md) | 1 | 4
[Älmhult](orter/almhult.md) | 1 | 0
[Öhr](orter/ohr.md) | 0 | 1
[Öjaby](orter/ojaby.md) | 0 | 1

## Snabbsökning

Från repots rot söker `python art/smaland/orter/register.py jonkoping` på ort, byggnad och filnamn. Sök exempelvis på `hovratt` för bara de raderna. Å, ä och ö fungerar även som a, a och o. Åsens by ligger under Haurida.

Spelkoden är inventerad på [main 87ccd84](https://github.com/AxelTidehorn/open-walking-sim/tree/87ccd84f11eb88ff4185aaa41b6fb336c2dda58f/game/world). Uppdatera [kallor.tsv](orter/kallor.tsv) vid nya modeller. Ange ort, källa och motiv med tabbar emellan. Kör `python art/smaland/orter/register.py` för att bygga om registret. Med `--check` kontrolleras filerna utan ändringar. Nya kodmodeller behöver registreras manuellt.
