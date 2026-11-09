# Överlämning – spela på mobil

## Status just nu

| Del | Status |
|-----|--------|
| Spelet (Godot 4.7, portrait, 3D) | Klart att köra på PC |
| Android export presets | Klara (`export_presets.cfg`) |
| Package id | `com.jimpa.endlessrunner` |
| Version | `0.1.0` / versionCode `1` |
| Debug APK byggd | **Nej** – saknas Android SDK + Java på maskinen |
| Android Studio / SDK | **Saknas** (sökväg var tom) |
| Export templates 4.7 | Kontrollera i Godot (Manage Export Templates) |
| Ads / IAP | Fortfarande **mock** (OK för intern test) |

**Du kan inte installera spelet på telefonen förrän du byggt en APK.**  
Allt som går att förbereda i projektet är gjort – resten är verktyg på din PC + telefon.

---

## Dina 4 steg (gör i ordning)

### 1) Installera Android Studio
https://developer.android.com/studio  

Öppna **SDK Manager** och installera:
- Android SDK Platform 34  
- SDK Build-Tools  
- Platform-Tools (adb)  
- Command-line Tools  

Standard sökväg:
`C:\Users\jimpa\AppData\Local\Android\Sdk`

### 2) Godot 4.7 – templates + sökvägar
1. Öppna **Godot 4.7**
2. **Editor → Manage Export Templates → Download and Install**
3. **Editor Settings → Export → Android**
   - **Android SDK Path:** `C:\Users\jimpa\AppData\Local\Android\Sdk`
   - **Java SDK Path:** t.ex. `C:\Program Files\Android\Android Studio\jbr`
4. (Valfritt) kör `tools\create_debug_keystore.bat` om keystore saknas

### 3) Bygg APK
**Antingen** i Godot:
- **Project → Export → Android Debug → Export Project**  
- Spara: `builds/EndlessRunner-debug.apk`

**Eller** dubbelklicka:
```
tools\export_android.bat
```

### 4) Installera på telefon
- USB-felsökning på  
- `tools\install_apk.bat`  
**eller** kopiera APK till telefonen och öppna filen.

---

## Filer jag skapat/uppdaterat åt dig

| Fil | Vad den gör |
|-----|-------------|
| `export_presets.cfg` | Debug APK + Release AAB presets |
| `docs/MOBILE_EXPORT.md` | Full guide (Android/iOS/Play) |
| `HANDOFF_MOBILE.md` | Denna snabbstart |
| `tools/export_android.bat` | CLI-export |
| `tools/install_apk.bat` | adb install |
| `tools/create_debug_keystore.bat` | Debug-signering |
| `builds/` | Output-mapp |
| `project.godot` | version 0.1.0 + emulate touch from mouse |

---

## När det funkar på telefonen

Testa:
- Swipe vänster/höger/upp/ned  
- Portrait (stående)  
- Ljud  
- Play → Casual / Hardcore  
- Död → Play again  

Sedan (valfritt release):
1. Egen release-keystore  
2. Export **Android Release** → AAB  
3. Google Play Console → Internal testing  

Ads/IAP: se `docs/ADMOB.md` och `docs/IAP.md` när du går live.

---

## Support-tips om export failar

1. Godot-version **måste vara 4.7.x** (templates matchar).  
2. Öppna **Project → Export** – röda feltexten säger oftast exakt vad som saknas (SDK/Java/templates).  
3. Första exporten tar lång tid.

Lycka till – när APK ligger i `builds/` är du i mål för “ladda ner och spela”.
