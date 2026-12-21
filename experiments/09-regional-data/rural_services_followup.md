# Small settlements: commercial premises, services and accessibility

Research only, 2026-12-21. No raw establishment inventory downloaded, no licence
clearance for assets or distribution, no production generation policy.

## Data that describes context, not mesh placement

- Tillväxtverket, [Tillgänglighet till grundläggande kommersiell service 2024](https://tillvaxtverket.se/download/18.5eafc64b18ee72dfa42537a/1713437212174/Tillga%CC%88nglighet_grundla%CC%88ggande_kommersiell_service_2024__%20%28TG%29.pdf), tables 1–5: the JSON preserves 110 rows (five services × 21 counties + national row for each). 2022 distances are separate from changes in percentage points since 2012 or 2016, and the reported population thousands remain table-specific. Blank cells are null, not zero; rounding differences are retained. The grocery table covers full-range grocery stores; postal access includes postal agents and business centres. Neither implies an independent building.
- [Statistics Denmark, 2024:04](https://www.dst.dk/en/Statistik/nyheder-analyser-publ/Analyser/visanalyse?cid=53371): reported national grocery stores 4,470 in 2012 and 3,960 in 2022; residents more than 5 km from one approximately 194,000 and 229,000 respectively. In 2022, 23% of rural/small-village residents (settlements below 500 inhabitants in that study) were beyond 5 km. Different definitions and bins prevent direct combination with the Swedish tables. These numbers describe accessibility and store counts at different geographic/temporal scales, not spawn rates, storefront counts, or a closure prediction for an individual village.
- [Tillväxtverket service points](https://tillvaxtverket.se/tillvaxtverket/guiderochverktyg/guiderochverktyg/servicepunkter.2877.html) and [Finnish village-store aid](https://www.ruokavirasto.fi/tuet/uutiset/kylakauppatuen-haku-paattyy-25.5.2026) show why a single grocery can carry multiple functions. Distinguish grocery, fuel, pharmacy agent, parcel service and cash withdrawal from independent premises.

## Commercial primitives

The catalogue adds 17 scoped shopfront examples, six commercial-building examples
and three service-context references. Local guides indicate possible components
such as pilasters, stall risers, glazing bay divisions, inset entrances,
separate-letter signs, awnings following bays and projecting signs. The mapped
building footprint and entrance take priority over a typology. Record separately:
building shell, frontage bay(s), available service(s), era, material family,
sign slot, glazing arrangement and optional canopy. Use fictional business
names and original low-resolution geometry/materials; no copying specific
shops or sign artwork. Service access, register category and observation are
independent evidence. Abandoned and adapted premises also need a separate
physical-presence check, rather than a blanket spawn rule.

## Registration sources

France INSEE BPE is a promising source of equipment/service types and geography.
2020/2021 example TYPEQU code mappings are explicitly historical and cannot be
silently joined to 2025. Business categories and sales floor area are not an
asset's external footprint. The 2025 dictionary remains to be verified.
Fuel reporting, food-safety registers, Norwegian legal business addresses and
Swedish statistical business zones have different coverage and privacy
implications. Exclude personal addresses and never treat a business register
as a full physical storefront inventory. Germany's open BKG POI subset is
not an open retail inventory.

## Later experiment

Do not make an otherwise empty village artificially busy to match national
service averages. A later offline pilot should compare exact mapped shop or
service facts and a modest contextual fallback in two already-built scenes.
At a shared site, attach service signs to one building rather than creating
one asset per service; preserve mapped absence and unknowns. Measure the
additional render cost of frontage primitives, not the number of source rows.
Keep city-specific and rural examples separate.
