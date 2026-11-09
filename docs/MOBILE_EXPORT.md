# Mobil-export – Endless Runner (Android)

Projektet är förberett för **Godot 4.7** + **Android** (portrait, mobile renderer).

| Fil | Syfte |
|-----|--------|
| `export_presets.cfg` | Android Debug (APK) + Android Release (AAB) |
| `builds/` | Hit hamnar APK/AAB |
| `tools/export_android.bat` | Bygg debug-APK via CLI |
| `tools/install_apk.bat` | Installera APK via `adb` |
| `tools/create_debug_keystore.bat` | Skapa debug-keystore (valfritt) |

Package-id: **`com.jimpa.endlessrunner`** (byt i Godot om du vill).

---

## Det du måste göra (en gång)

### A. Android Studio + SDK
1. Installera [Android Studio](https://developer.android.com/studio).
2. Öppna **SDK Manager** och installera:
   - Android SDK Platform **34** (eller senaste)
   - Android SDK Build-Tools
   - Android SDK Command-line Tools
   - (valfritt) en emulator
3. Notera SDK-sökväg, t.ex.  
   `C:\Users\<dig>\AppData\Local\Android\Sdk`

### B. Godot export templates
1. Öppna **Godot 4.7**.
2. **Editor → Manage Export Templates → Download and Install**.

### C. Peka Godot mot SDK + Java
1. **Editor → Editor Settings → Export → Android**
2. Fyll i:
   - **Android SDK Path** = sökvägen ovan
   - **Java SDK Path** = ofta Android Studio JBR, t.ex.  
     `C:\Program Files\Android\Android Studio\jbr`
3. Om Godot klagar på debug keystore: kör `tools\create_debug_keystore.bat`  
   eller låt Godot skapa en i Export-dialogens “Keystore”-sektion.

### D. Öppna projektet en gång
Dubbelklicka `start_game.bat` eller öppna mappen i Godot så att assets importeras.

---

## Bygg APK (debug – testa på telefon)

### Via Godot (enklast)
1. **Project → Export**
2. Välj **Android Debug**
3. **Export Project** → spara som `builds/EndlessRunner-debug.apk`

### Via script
```bat
tools\export_android.bat
```
Kräver att Godot + templates + SDK redan är konfigurerade.

---

## Installera på telefon

1. Aktivera **Utvecklaralternativ → USB-felsökning**.
2. Koppla USB, tillåt datorn.
3. Kör:
```bat
tools\install_apk.bat
```
eller:
```bat
adb install -r builds\EndlessRunner-debug.apk
```

**Utan adb:** kopiera APK till telefonen (Drive/USB) och öppna filen.  
Tillåt “Installera okända appar”.

---

## Release (Google Play)

1. Release-keystore är skapad (spara lösenordet — utan det kan du inte uppdatera appen på Play):
   - Path: `%APPDATA%\Godot\keystores\endlessrunner_release.keystore`
   - User/alias: `endlessrunner`
   - Lösenord: se `%APPDATA%\Godot\keystores\endlessrunner_release.txt`
   - DN: `CN=Jimmy Sundberg, OU=VD, O=Energikonsulten, L=Skutskär, ST=Sverige, C=SE`  
     (`C` måste vara landskod **SE**. `81440` är postnummer, inte C=.)
2. I Godot Export → **Android Release** är path / user / password redan ifyllda i `export_presets.cfg`.
   - Bump `version/code` (heltal, måste öka varje uppladdning)
3. Exportera **AAB** → `builds/EndlessRunner-release.aab`
4. Ladda upp i [Play Console](https://play.google.com/console) → Internal testing.

---

## iOS (kort)

Kräver Mac + Xcode + Apple Developer.  
Godot: Export → iOS → öppna i Xcode → signera → kör på enhet.  
Gör **Android först**.

---

## Ads / IAP

Just nu: **mock** (fungerar offline i spelet).  
Android-export har **inte** `INTERNET` / `ACCESS_NETWORK_STATE` medan ads är mock; slå på dem igen när live AdMob kopplas (se `docs/ADMOB.md`).  
Innan riktig release: se `docs/ADMOB.md` och `docs/IAP.md`.

---

## Felsökning

| Problem | Åtgärd |
|---------|--------|
| “No export template” | Ladda templates i Godot 4.7 |
| “Unable to find Android SDK” | Sätt SDK-path i Editor Settings |
| “Java not found” | Peka på Android Studio `jbr` |
| APK installeras inte | USB-felsökning; eller “okända appar” |
| Svart skärm | Testa med debug-APK; kolla `adb logcat` |
| Package name conflict | Byt `com.jimpa.endlessrunner` till ditt unika id |

---

## Checklista innan du lämnar över till dig själv

- [ ] Android Studio + SDK 34
- [ ] Godot 4.7 export templates
- [ ] Editor Settings → Android SDK + Java
- [ ] Export **Android Debug** → APK i `builds/`
- [ ] Installera på telefon och testa swipe/jump
- [ ] (Senare) release keystore + AAB + Play Internal test
