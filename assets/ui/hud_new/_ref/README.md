# HUD-grafik (hud_new) – Cyber Runner

Alla filer är RGBA-PNG, ingen text i någon bild (siffror ritas av Godot-labels). Skapade procedurellt av `/workspace/make_hud_assets.py`, `hud_lib.py`, `make_hud_preview.py` (ritade i 4x och nedskalade). Ingen spelkod ändrad. **TimeStop är medvetet borttagen** (ingen ikon finns).

## Filer, storlek, 9-slice-marginaler (vänster / topp / höger / botten)
| Fil | Storlek | 9-slice | Anmärkning |
|---|---|---|---|
| `hud_top_panel.png` | 192x72 | 24 / 8 / 24 / 16 | Mörk navy, alpha 0.55 överst -> 0.35 nederst. Neonlinje i nederkant (cyan -> magenta åt höger), hörnticks ligger i sidomarginalerna. Stretch bara horisontellt (axis_stretch_horizontal = STRETCH, vertical = STRETCH funkar också, linjen ligger i bottenmarginalen och förvrängs inte). |
| `battery_bar_frame.png` | 160x32 | 12 / 12 / 12 / 12 | Kapsel, cyan-kant 2 px, inre alpha ~0.5. Hörnradie 12 = marginal. |
| `battery_bar_nub.png` | 12x16 | ingen (stretchas ej) | Separat kontakt. Vänstra kanten är öppen. Placera med vänsterkant = frame höger kant − 3 px, vertikalt centrerad. |
| `battery_bar_fill.png` | 128x24 | 8 / 8 / 8 / 8 | Grön -> lime (#17B84A -> #39FF6A -> #A6FF4D). |
| `battery_bar_fill_mid.png` | 128x24 | 8 / 8 / 8 / 8 | Amber, för 25–50 %. |
| `battery_bar_fill_low.png` | 128x24 | 8 / 8 / 8 / 8 | Röd -> orange, för < 25 %. |
| `icon_coin.png` | 64x64 | – | Guldring + bult. |
| `icon_battery.png` | 64x64 | – | Lime-cell, tre laddstaplar. |
| `icon_level.png` | 64x64 | – | Cyan hexagon med två staplade chevrons. |
| `powerup_magnet.png` | 64x64 | – | Röd hästskomagnet, rund mörk bricka. |
| `powerup_shield.png` | 64x64 | – | Isblå sköld. |
| `powerup_extralife.png` | 64x64 | – | Rosa hjärta. |
| `powerup_speedboost.png` | 64x64 | – | Amber dubbel-chevron. |
| `powerup_doublecoins.png` | 64x64 | – | Guldmynt + grönt batteri + två staplade chevrons (ny, utan text; `icon_double.png` innehåller "2x" och återanvändes därför inte). |
| `powerup_slot_frame.png` | 72x72 | – | Cyan-ring, mörk mitt (alpha ~0.85). Lägg ikonen (64 eller ~56 px) mitt i. |
| `powerup_timer_ring.png` | 72x72 | – | Vit ring (4 px), full cirkel, för TextureProgressBar (radial) – tinta med `tint_progress`. |
| `hud_divider.png` | 4x24 | – | Lodrät separator cyan -> magenta. Skala gärna till 4x(24–32). |
| `hud_preview.png` | 1080x640 | – | Mockup (punch-hole, säkerhetslinje gul streckad, panel, ikoner, batteribar 70 %, 3 aktiva power-ups). |

## Färger
cyan `#00F0FF`, magenta `#FF2BD6`, lime `#39FF6A`, guld `#FFC83A`, röd `#FF3B3B`, isblå `#6FD8FF`, rosa `#FF5FA8`, amber `#FFA31A`, navy `#0A1030`. Fyllningar: grön `#17B84A→#39FF6A→#A6FF4D`, amber `#E08A00→#FFA31A→#FFE04A`, röd `#D01818→#FF3B3B→#FF8A2A`.

## Batteribar (förslag)
1. `TextureRect`/`NinePatchRect` med `battery_bar_frame.png` (patch margins 12/12/12/12), t.ex. bredd 200–270 px, höjd 32.
2. `TextureProgressBar` ovanpå, inskjuten ~4 px på alla sidor (höjd ~22–24):
   - `texture_progress` = `battery_bar_fill.png`, `nine_patch_stretch = true`
   - `stretch_margin_left/right = 8`, `stretch_margin_top/bottom = 8`
   - `min_value = 0`, `max_value = 100`, `fill_mode = Left to Right`
   - Eftersom nine-patch-stretch skalar texturen efter hela kontrollens storlek behöver 0–100 % inte klippas manuellt; bar-värdet styr bredden. (Alternativ: `NinePatchRect` med `region_rect`/bredd satt till `value/100 * full_width`.)
3. Byt `texture_progress` till `_mid.png` vid 25–50 % och `_low.png` vid < 25 %.
4. `battery_bar_nub.png` som egen `TextureRect` vid frame-högerkant (−3 px överlapp), ej 9-slice.

## Säkerhetsområde / punch-hole
Panelen är 72 px hög (3x densitet = 24 dp) och går i full bredd. Placera den så att de övre ~24 px (1/3) hamnar bakom systemets säkra topp-inset (notch/punch-hole), dvs. panel_top = inset_top − 24 px. Innehållsraden (ikoner 36–40 px, siffror, batteribar) ligger i panelens nedre 2/3, ovanför neonlinjen (som ligger ~2–3 px från underkanten). Banan börjar under panelen; power-up-raden (72 px slots) läggs under panelen i sidled utanför mittfilen.
Ikoner är gjorda för att läsas vid 32 px.
