# Plan – Tydliga cyberpunk-hinder + Underjord + Längre sekvenser
**Datum:** 2026-08-04  
**Mål:** Tydligare hinder, mer dimensioner, valbaserad risk/reward, bättre pop-up-text

---

## 1. Tydliga cyberpunk-hinder
- Starka silhuetter + neonfärger så man aldrig tvekar
- **Låg** = röd neon-barriär → hoppa
- **Hög** = orange overhead-ram → rulla
- **Full** = lila solid vägg med tydligt X → byt fil
- Stark varningspuls ~0,7 sek innan träff
- Hinder får aldrig smälta in i miljön

## 2. Längre hinder & val (fler dimensioner)
- Inför **sekvens-hinder** (3–5 hinder i rad)
- Ibland **valfritt** att ta sig upp på långt hinder (risk/reward)
- Ibland **krav** – andra lanes blockeras så man måste upp annars krock
- Sekvenser kan sträcka sig över flera våningar

## 3. Underjord (valbaserad risk/reward)
- Dyker upp ungefär var **4:e nivå**
- Placeras på **en random lane**
- Spelaren **väljer** själv att ta den farliga vägen
- Underjord = mörkare, röd/lila neon, tätare & farligare hinder
- Belöning: **betydligt mer mynt** + speciella höga-värde-mynt
- Tydlig visuell skillnad så valet känns tydligt

| Våning     | Känsla            | Risk   | Mynt     | Access                  |
|------------|-------------------|--------|----------|-------------------------|
| Övre       | Ljus, luftig      | Medel  | Normal   | Ramper / långa hinder   |
| Gata       | Standard          | Normal | Normal   | Start + hål             |
| **Underjord** | Mörk, farlig   | Hög    | 2–3× mer | Valfritt hål (random lane var ~4:e lvl) |

## 4. Pop-up-text (under spring)
- All text som dyker upp medan man springer ska kännas cyberpunk
- Exempel att byta till:
  - “CLOSE!” → “NEAR MISS”
  - “COMBO x3” → “SYNC x3” / “OVERCLOCK x3”
  - Level-up → “SYSTEM UPGRADE”
  - Mynt → “CREDITS +XX”
  - Underjord-entré → “DROPZONE” / “UNDERGRID”
- Korta, stilrena, neon-känsla – ingen barnslig text

## 5. Genomförandeordning (säker)
1. Designa & implementera nya tydliga cyberpunk-hinder
2. Bygg längre sekvens-spawner + valfria/krav-hinder
3. Lägg till Underjord (var ~4:e lvl, random lane, valbaserad)
4. Justera mynt-spawning (mycket mer under jord)
5. Uppdatera all pop-up-text till cyberpunk-ton
6. Balans & polish (Casual vs Hardcore)

---

**Nästa steg:** Skriv färdiga prompts för Grok Build när du ger klartecken.
