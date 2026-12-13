# Regional boundary data

The game loads first-level administrative boundaries (ADM1) on demand from the public **World-GeoJSON** repository: https://github.com/andresgmg/World-GeoJSON . The app requests the simplified per-country preview GeoJSON from `data/earth/{ISO3}/preview/{ISO3}_ADM1.preview.geojson`, stores it in the local Godot user cache, and can reuse it offline after the first successful download.

World-GeoJSON documents coverage, source and per-country licensing in its index and manifests. The underlying data includes geoBoundaries gbOpen and national sources; the applicable license varies by country. Source: https://github.com/andresgmg/World-GeoJSON/blob/main/data/index.json . Boundary names and disputed status are data references and do not imply political recognition.

## Current leaders

`current_leaders.json` is a dated snapshot (2026-12-08) for 28 tracked countries from https://github.com/open-data-archive/world-leaders-current . It is not a complete world register. Countries not in the file are shown as “нет данных” rather than receiving invented leaders. The source project is CC BY-SA 4.0. Review and refresh this snapshot when updating the game.


## Natural Earth administrative provinces

The offline province generator downloads the Natural Earth 1:10m Admin-1 states/provinces GeoJSON from the Natural Earth Vector project into `Tools/ne_10m_admin_1_states_provinces.geojson`. Natural Earth vector data is public domain (see the Natural Earth Terms of Use). The downloaded source is used only by the developer-side generator; the game reads the generated `Data/world_provinces.json` and makes no network requests.
