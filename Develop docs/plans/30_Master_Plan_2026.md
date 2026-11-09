# Master Plan – Cyber Runner (2026-08-04)
**Mål:** Hybrid-casual 3D endless runner för Google Play  
**Target:** Premium känsla, 10M+ users potential

---

## Core Fantasy
Sleek cyber-robot springer genom neon-städer.  
Casual = stiligt & kul. Hardcore = mörkt, snabbt, elit.

---

## Nuvarande Status (vad som finns)
- 3D Godot 4, portrait
- Robot-karaktär + animationer
- 3 lanes + swipe (fil, hopp, rull)
- Två våningar (gata + övre) via ramper + hål
- **Underjord** (valfri, var ~4:e nivå, mer mynt, farligare)
- Cyberpunk-hinder (LOW röd / HIGH orange / FULL lila)
- Längre sekvenser (valfria + required)
- Power-ups, mynt, score, modes (Casual/Hardcore)
- Grundläggande ljud (AudioManager)
- Main Menu + premium-feel pass påbörjad

---

## Huvudmål just nu
1. **Stabilitet & konsistens** – all kod ska följa planen
2. **Premium känsla** – kamera, juice, ljud, meny, läsbarhet
3. **Tydlig risk/reward** – underjord + långa hinder ska kännas värt det
4. **Mobilprestanda** – 60 fps-känsla på mid-range

---

## Måste vara på plats (checklista)
| Område              | Krav |
|---------------------|------|
| Karaktär            | Tydlig silhuett, bra animationer, emission |
| Hinder              | Starka färger + silhuetter, varningspuls |
| Våningar            | Gata / Övre / Underjord tydligt skiljda |
| Underjord           | Valfri, random lane, 2–3× mynt, farligare |
| Långa hinder        | Optional + Required paths |
| Ljud                | Musik + SFX via AudioManager, Sound On/Off |
| Kamera              | Stabil, Subway Surfers-känsla |
| UI / Pop-ups        | Cyberpunk-text (NEAR MISS, CREDITS, etc.) |
| Modes               | Casual vs Hardcore skillnad |
| Prestanda           | Inga stora spikes, mobilvänligt |

---

## Nästa stora steg efter audit
1. Full kod-audit (denna prompt-serie)
2. Fixa allt som avviker från planen
3. Premium-feel polish
4. Balans & playtest
5. Google Play-förberedelse
