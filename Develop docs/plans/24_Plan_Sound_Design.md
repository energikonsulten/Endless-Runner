# Plan – Professionell Ljuddesign (Cyberpunk)
**Datum:** 2026-08-04  
**Mål:** Premium ljudkänsla som matchar cyberpunk-runnern

---

## 1. Musik
- Loopande cyberpunk-track
- Intensitet ökar med hastighet/nivå (lager eller pitch/filter)
- Tystare / mörkare variant i Underjord
- Fade in/out på död och meny

## 2. Kärn-SFX (måste kännas juiciga)
| Händelse          | Känsla                  |
|-------------------|-------------------------|
| Hopp              | Snappy, mekanisk        |
| Rull/slide        | Låg whoosh + metall     |
| Filbyte           | Kort whoosh             |
| Mynt              | Crisp pop + “CREDITS”   |
| High-value mynt   | Mer premium “ching”     |
| Near Miss         | Spänningston            |
| Död               | Tung impact + glitch    |
| Power-up          | Distinct aktivering     |
| Ramp upp          | Boost / whoosh          |
| Drop till underjord | Djup fall-ljud        |
| Exit underjord    | Uppstigning             |

## 3. Ambient & Feedback
- Underjord: mörkare ambient + mer reverb
- Varning före hinder (subtil puls)
- Level-up / SYSTEM UPGRADE
- UI-knappar (klick, hover)

## 4. Tekniska krav
- Allt går via AudioManager
- Respektera Sound On/Off
- Bra volymbalans (musik aldrig överröstar SFX)
- Inga clipping / pops
- Fungerar på både Casual och Hardcore

## 5. Genomförandeordning
1. AudioManager-struktur + grundläggande bus
2. Kärn-SFX (hopp, rull, mynt, död, filbyte)
3. Musik + intensitet
4. Underjord-specifikt ljud + ramp/drop
5. UI + feedback-ljud
6. Balans + sluttest
