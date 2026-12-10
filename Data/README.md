# World map and country data

## Geographic layers
- `world_countries.txt` — simplified Natural Earth Admin 0 country polygons, 1:110m.
- `world_cities.json` — major populated places from Natural Earth Populated Places, 1:110m.
- `current_capitals.json` — current capital markers and selected additional government seats. Moved-capital corrections and multi-seat arrangements are reviewed separately from the older populated-place layer.
- `world_country_profiles.json` — country/area identity, reference population estimate, area, currency, languages, land-neighbor codes, capital, and initial game-state attributes.

## Sources and limitations
- Natural Earth: https://www.naturalearthdata.com/ — public domain.
- GeoNames: https://download.geonames.org/export/dump/ — CC BY 4.0; country reference snapshot captured 2026-07-20.
- CIA World Factbook: https://www.cia.gov/the-world-factbook/ — use public-domain structured fields when added to the project.

Population values in the current profile file are GeoNames reference estimates, not live census values. City points are a generalized cartographic selection and do not include every settlement. Some states and territories have disputed or partially recognized status; the map records geographic display entities without making a diplomatic recognition claim.

Capital corrections include Burundi (Gitega), Kazakhstan (Astana), Equatorial Guinea (Ciudad de la Paz, designated by Decree-Law 1/2026 on 2 January 2026), Japan (Tokyo), Philippines (Manila), Chile (Santiago), Morocco (Rabat), Palau (Ngerulmud), and other reviewed moved-capital or multi-seat cases.


## Country-state simulation foundation
- Scripts/country_state.gd converts a reference profile into a runtime country state.
- It provides bounded stability changes, population changes, treasury changes, GDP growth (only when a sourced GDP value exists), and infrastructure investment.
- Missing GDP, unemployment, political-system, and resource values remain explicitly unknown. They are not replaced with invented real-world statistics.
- Political-regime classifications should be imported as a separate field from constitutional government form. V-Dem / Our World in Data distinguish four broad regime categories and provide observations through 2025.
- World Bank indicators should supply GDP and unemployment values, with the observation year stored for each value.

Political-regime source: https://ourworldindata.org/grapher/political-regime
World Bank API documentation: https://datahelpdesk.worldbank.org/knowledgebase/articles/898599-indicator-api-queries
