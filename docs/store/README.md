# Pictures for the shop

Steam's sizes as of December 2026. Everything is from the running game (`godot/tests/art.gd`), nothing is painted over; only the name is put on top. All of it again, e.g. after a change of the logo: `python3 tools/make-store-art.py`.

**Version a**: the player, a bat, rain, a car that has seen better days. **Version b**: a car in the air at dusk. Pick one and stay with it: shop and library should look alike.

| File | Size | Where it goes in Steamworks |
| --- | --- | --- |
| `store/header_capsule_*` | 920 × 430 | Store: header capsule |
| `store/small_capsule_*` | 462 × 174 | Store: small capsule (search, lists) |
| `store/main_capsule_*` | 1232 × 706 | Store: main capsule (front page) |
| `store/vertical_capsule_*` | 748 × 896 | Store: vertical capsule (sales) |
| `store/page_background` | 1438 × 810 | Store: page background, optional |
| `library/library_capsule_*` | 600 × 900 | Library: capsule |
| `library/library_header_*` | 920 × 430 | Library: header |
| `library/library_hero_*` | 3840 × 1240 | Library: hero. Without the name, as demanded |
| `library/library_logo`, `library_logo_stacked` | 1280 wide / 720 high, transparent | Library: logo, lies over the hero. One of the two |
| `icons/app_icon_*` | 184 × 184 JPG | Community: app icon |
| `icons/shortcut_icon_*` | 256 × 256 PNG and ICO | Shortcut on the desktop |
| `landscape`, `landscape_logo` | 2560 × 1440 | Not for Steam: website, video, press |

What else Steam wants, and when: [release guide](../steam-release.md).

Still missing: at least five screenshots, 1920 × 1080 or larger, of somebody actually playing.
