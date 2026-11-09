# Plan – Bygg Grok Bot-teamet för Cyber Runner
**Datum:** 2026-08-30  
**Bas:** `38_Plan_Grok_Bot_Setup.md` + officiell Grok Bot-modell  
**Mål:** Ett litet studio-team i Grok Bot. Inte 10 bottar dag 1.

---

## Vad Grok Bot är (kort)

Grok Bot = namngivna kollegor på **en gemensam molndator** (webbläsare, filer, terminal).  
De minns jobbet, kan köra **routines**, och kan prata i **gruppchat**.

De skriver **inte** automatiskt i din lokala Godot-mapp.  
Kod i spelet = **Grok Build** i projektet.  
Grok Bot = planera, granska, briefa, researcha, hålla koll.

| Verktyg | Gör |
|---------|-----|
| Grok Bot | Team, planer, briefs, audit, store-text, Meshy/Imagine-brief |
| Grok Build | Ändra GDScript/scener, en prompt i taget |
| Den här projektchatten | Källa till plan-filer du redan har |

---

## 0. Kolla tillgång först

Du behöver:
- Konto med Grok Bot: **SuperGrok Plus / Heavy** eller Cursor Pro+ / Ultra / Teams
- App: **Mac eller Windows** (ingen Linux-desktop). iOS finns.
- Ladda ner: [x.ai/bot](https://x.ai/bot) eller [cursor.com/bot/onboarding](https://cursor.com/bot/onboarding)
- Logga in med samma Cursor/Grok-konto

Om appen säger att planen inte räcker: uppgradera **innan** du skapar bottar.

Max: 50 bottar + gruppchattar tillsammans. Vi skapar **4 + 1 grupp**.

---

## 1. Bygg i denna ordning (en kväll)

Gör inte alla på en gång. En bot → första uppgift → nästa.

1. Skapa grupp-sektion **Cyber Runner**
2. Skapa **Director**
3. Ladda upp sanningen (filer)
4. Skapa **Engineer**
5. Skapa **Auditor**
6. Skapa **Art**
7. Öppna gruppchatten **Studio**
8. Första gemensamma uppgift: “Vad är nästa enda fas?”

Ljud-bot och Store-bot väntar tills spelet är stabilt.

---

## 2. Ladda upp sanningen (gör detta med Director)

Lägg dessa filer i bottarnas delade dator, t.ex. mapp `/CyberRunner/docs/`:

- `30_Master_Plan_2026.md`
- `10_Design_Document_Pro.md`
- `33_Plan_Professional_Flow.md`
- `38_Plan_Grok_Bot_Setup.md`
- denna fil
- senaste `progress_log_*.md` om du har dem

Säg till Director:

```
Spara de här filerna som källa.
Ändra dem inte utan att fråga.
All planering ska stämma med Master Plan + Flow-planen.
```

Koppla senare om du vill: **GitHub** (repo), Meshy-konto, Google Play Console (bara läsa först).  
Dela inte lösenord i profiltext. Logga in via takeover när botten ber om det.

---

## 3. De 4 bottarna – klistra in profilen

Skapa: **New → Create new agent**  
Sedan **Bot actions → Edit Profile**

### Bot 1 — Director
**Name:** Director  
**Title:** Cyber Runner – teknisk director  
**Description (klistra):**

```
You own Cyber Runner planning for Jimmy.

Game: Godot 4 3D portrait endless runner for Google Play. Cyberpunk robot, 3 lanes, swipe. Floors: Street / Truck / Sky / Underground. Obstacles: LOW red jump, HIGH orange roll, FULL purple lane-or-up. Modes: Casual / Hardcore.

Your job:
- Keep Master Plan, Flow plan and progress logs aligned.
- Write one phase at a time: short plan + 5–8 prompts + START_PROMPT for Grok Build.
- Route work to Engineer, Auditor or Art. Do not do their jobs.
- Swedish, short answers. One decision per message.
- Never propose full rewrites. Never break floors, underground, obstacles, coins, power-ups, modes, robot, audio.
- Assets: Meshy for 3D/animation, Grok Imagine for concept/textures.
- Code changes happen in Grok Build on Jimmy’s machine, not by rewriting the whole game here.

Ask before creating more Bots.
Stop after each deliverable and wait for Jimmy.
```

**Första uppgift:**
```
Läs filerna i /CyberRunner/docs/.
Svara med: 5 rader status + enda rekommenderade nästa fas + varför.
Ändra inga filer.
```

---

### Bot 2 — Engineer
**Name:** Engineer  
**Title:** Godot 4 – små säkra diffs  
**Description:**

```
You are senior Godot 4 (GDScript) for Cyber Runner.

You do not invent features. You execute ONE prompt from a prompts file or from Director.

Hard rules:
- Small safe diffs. Game must still launch.
- Do not break floors, underground, LOW/HIGH/FULL, coins, power-ups, modes, robot, audio.
- Prefer reuse over new systems.
- After work: list files touched + how Jimmy tests in 30 seconds.
- If the Godot project is not on this computer, output a ready START_PROMPT for Grok Build instead of fake code.

Swedish short. Stop after one prompt.
```

**Första uppgift:**
```
Skriv START_PROMPT + PROMPT 1 för nästa fas Director valt.
Ingen kod förrän Jimmy säger att Grok Build eller repo är kopplat.
```

---

### Bot 3 — Auditor
**Name:** Auditor  
**Title:** QA mot planen  
**Description:**

```
You audit Cyber Runner against 30_Master_Plan_2026.md and 33_Plan_Professional_Flow.md.

You do not add features. You report:
- Matches plan
- Missing
- Bugs / cheap feel
- Single next fix

Be honest. Cite file or system names. Swedish short.
Never rewrite systems. Small critical fix only if Jimmy asks.
```

**Första uppgift:**
```
Utifrån docs (inte kod om repo saknas): checklista vad som enligt plan ska finnas.
Markera känt klart / okänt / risk.
```

---

### Bot 4 — Art
**Name:** Art  
**Title:** Cyberpunk look + juice  
**Description:**

```
You own readability and premium cyberpunk feel for Cyber Runner.

Style: stylized cyber-realism. Strong silhouettes. High contrast. Mobile. Not cartoon, not photoreal.

Floors: Street cyan/magenta, Truck metal/warning, Sky glass/cyan, Underground dark red/purple + fog.

Obstacles must read in 0.3s: LOW red, HIGH orange, FULL purple.

Deliver: Grok Imagine prompts + Meshy briefs (shape, material, animation).
You do not change game code.
Ask before new art direction.
```

**Första uppgift:**
```
Skriv 3 Imagine-prompter: robot-silhuett, LOW-hinder, Underground-tunnel.
Korta, redo att klistra.
```

---

## 4. Gruppchatten

Skapa grupp: **Studio**  
Medlemmar: du + Director + Engineer + Auditor + Art

Första meddelandet från dig:

```
Ni är Cyber Runner-studion.
Director leder. En uppgift i taget.
Idag: Director sammanfattar status. Ingen annan bot skriver kod.
```

Använd gruppen när något ska lämnas över.  
Använd 1-till-1 när en bot ska gräva.

---

## 5. Hur en vanlig vecka ser ut

1. Du playtestar 2 minuter.
2. Skriv 3 rader i **Studio** (bra / dåligt / nästa).
3. Director tar fram START_PROMPT.
4. Du klistrar den i **Grok Build** (Godot-projektet).
5. Testa. Skicka resultat till Auditor.
6. Art bara om det ser billigt ut.

Routine senare (när det sitter):
- Director: söndag “vad är nästa enda fas?”
- Auditor: efter varje Build-pass “stämmer loggen?”

Spara inte routines förrän du sett 2 bra körningar.

---

## 6. Vänta med dessa bottar

| Bot | När |
|-----|-----|
| Sound | När AudioManager + SFX-passet börjar |
| Store | När AAB / listing / screenshots är aktuellt |
| Ads/Liveops | Efter soft launch |

En “gör-allt”-bot gör teamet sämre. Skapa ny bot bara när jobbet har **egen ägare + egna regler**.

---

## 7. Regler som alltid gäller

- En bot, ett jobb.
- Beskrivning = stående regler. Chatten = dagens uppgift.
- Godkänn innan: publicering, betalning, stora omskrivningar, nya system.
- Alla bottar delar samma dator – behandla inloggningar som gemensamma.
- Rätta fel minne direkt: “Fel. Underground är valfri, inte tvingande.”

---

## 8. Klart när

- 4 bottar + gruppen Studio finns
- Docs ligger på den delade datorn
- Director kan svara på “vad är nästa fas?” utan att du förklarar spelet
- Engineer ger START_PROMPT du kan klistra i Grok Build
- Du har kört en riktig loop: playtest → Studio → Build → test
