# Scenario map data and licences

## 1914 historical ownership overlay

- Source: [Historical Basemaps — world_1914.geojson](https://github.com/aourednik/historical-basemaps/blob/master/geojson/world_1914.geojson)
- Licence: GPL-3.0 (see the source repository's LICENSE).
- The game stores only a derived province-center-to-polity ownership lookup, not the source polygons.
- The source maintainer explicitly describes the boundaries as work in progress and asks users to verify them against other sources. The game therefore marks the map approximate and leaves unmatched provinces unknown.
- Commercial distribution of derived data may carry GPL obligations. Review the source licence and the project's distribution model before publishing a commercial build.

## 2025 modern boundary target

- Source: [GTAmap v1.1 global ADM0 2025](https://data.gtamapdata.org/data/packages/v1.1/web/global_adm0_2025.geojson)
- Dataset documentation: [GTAmap project](https://gtamapdata.org/)
- The dataset describes 243 country/territory units and exposes ISO3, geometry origin, confidence, source name, source URL, and source licence fields.
- Features with geometry origin current_carried_back must be excluded: they represent 2026 geometry carried back to 2025, not a verified 2025 boundary.
- GADM fallback features may be non-commercial; the per-feature source licence is authoritative. The generator skips GADM/non-commercial and unlicensed features. ODbL and other share-alike sources require their own attribution and compliance.
- The source project's CC BY 4.0 statement is qualified by upstream restrictions. Preserve per-feature provenance and do not assume the whole dataset is uniformly cleared for commercial use.

## Data policy

Missing or ambiguous province ownership, leaders, armies, relations, goals, and events must remain unknown. A gameplay-neutral default is labelled as a simulation value and is not presented as a real-world statistic.
