# Temporary script: translate remaining Swedish UI strings in .tscn/.gd
from pathlib import Path

REPLACEMENTS = [
    ('text = "Spela"', 'text = "Play"'),
    ('text = "Uppgraderingar"', 'text = "Upgrades"'),
    ('text = "Butik (IAP)"', 'text = "Shop (IAP)"'),
    ('text = "Inställningar"', 'text = "Settings"'),
    ('text = "Portrait · 3 filer · Google Play"', 'text = "Portrait · 3 lanes · Google Play"'),
    ('text = "INSTÄLLNINGAR"', 'text = "SETTINGS"'),
    ('text = "Ljud"', 'text = "Sound"'),
    ('text = "På"', 'text = "On"'),
    ('text = "Kontroller"', 'text = "Controls"'),
    ('text = "Återställ köp"', 'text = "Restore Purchases"'),
    ('text = "Tillbaka"', 'text = "Back"'),
    ('text = "Poäng:  0"', 'text = "Score:  0"'),
    ('text = "Run-mynt:  0"', 'text = "Run coins:  0"'),
    ('text = "Bank (totalt):  0"', 'text = "Bank (total):  0"'),
    ('text = "Distans:  0"', 'text = "Distance:  0"'),
    ('text = "▶ Titta: Extra liv"', 'text = "▶ Watch: Extra Life"'),
    ('text = "▶ Titta: Dubbla mynt"', 'text = "▶ Watch: Double Coins"'),
    ('text = "Spela igen"', 'text = "Play Again"'),
    ('text = "Till meny"', 'text = "Menu"'),
    ('text = "NIVÅ KLAR!"', 'text = "LEVEL COMPLETE!"'),
    ('text = "Du klarade nivå 5"', 'text = "You cleared level 5"'),
    ('text = "Mynt:  0"', 'text = "Coins:  0"'),
    (
        'text = "Nästa: nivå 6\n10 s upprampning efter Fortsätt."',
        'text = "Next: level 6\n10 s speed ramp after Continue."',
    ),
    ('text = "Fortsätt"', 'text = "Continue"'),
    ('text = "UPPGRADERINGAR"', 'text = "UPGRADES"'),
    ('text = "Bank:  0 mynt"', 'text = "Bank:  0 coins"'),
    ('text = "Stäng"', 'text = "Close"'),
    ('text = "POÄNG  0"', 'text = "SCORE  0"'),
    (
        'text = "Fas 4.1 — spelrun\nW hoppa · A/D · Till meny vid död"',
        'text = "W jump · S roll · A/D lane\nObstacles from above"',
    ),
    (
        'text = "Tre topplistor beroende på hur runen spelades."',
        'text = "Three leaderboards depending on how the run was played."',
    ),
    ('text = "Inga extra liv tillåtna"', 'text = "No extra lives allowed"'),
    (
        'text = "Bara mynt & extra liv från sessionen"',
        'text = "Only coins & extra lives from this session"',
    ),
    (
        'text = "Allt tillåtet (inkl. köpta extra liv)"',
        'text = "Everything allowed (incl. purchased lives)"',
    ),
    ('text = "Upplåsta: 0 / 0"', 'text = "Unlocked: 0 / 0"'),
    ('text = "BUTIK"', 'text = "SHOP"'),
    ('text = "In-app-köp (Google Play)"', 'text = "In-app purchases (Google Play)"'),
    ('text = "Annonser: aktiva"', 'text = "Ads: active"'),
    ('text = "Ta bort annonser — 29 kr"', 'text = "Remove Ads — $2.99"'),
    ('text = "+500 mynt — 15 kr"', 'text = "+500 coins — $0.99"'),
    (
        'text = "MOCK-läge: köp är gratis och simuleras (se docs/IAP.md)"',
        'text = "MOCK mode: purchases are free and simulated (see docs/IAP.md)"',
    ),
    # GDScript leftovers
    ('p.text = "KLAR"', 'p.text = "DONE"'),
    ('"Redan maxad!"', '"Already maxed!"'),
    ('"Inte tillräckligt med mynt."', '"Not enough coins."'),
    ('buy_btn.text = "Maxad"', 'buy_btn.text = "Maxed"'),
    ('"%d mynt" % cost', '"%d coins" % cost'),
]


def main() -> None:
    root = Path(__file__).resolve().parents[1]
    updated = 0
    for p in list(root.rglob("*.tscn")) + list(root.rglob("*.gd")):
        if ".godot" in p.parts or p.name.startswith("_i18n"):
            continue
        text = p.read_text(encoding="utf-8")
        orig = text
        for a, b in REPLACEMENTS:
            text = text.replace(a, b)
        if text != orig:
            p.write_text(text, encoding="utf-8")
            updated += 1
            print("updated", p.relative_to(root))
    print("files", updated)


if __name__ == "__main__":
    main()
