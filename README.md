# Endless Runner

Hybrid-casual 3D endless runner (Godot 4.7, portrait, Android-first).

## Kör på PC
- Dubbelklicka `start_game.bat`, **eller**
- Öppna mappen i Godot 4.7 → Play.

## Kör på mobil (Android)
Se **`HANDOFF_MOBILE.md`** (snabbstart) och **`docs/MOBILE_EXPORT.md`** (detaljer).

Kortversion:
1. Android Studio + SDK  
2. Godot export templates 4.7  
3. `Project → Export → Android Debug` → `builds/EndlessRunner-debug.apk`  
4. Installera på telefon (`tools/install_apk.bat` eller kopiera APK)

## Scripts
| Script | Syfte |
|--------|--------|
| `start_game.bat` | Starta i Godot |
| `tools/export_android.bat` | Bygg debug-APK |
| `tools/install_apk.bat` | `adb install` |
| `tools/create_debug_keystore.bat` | Debug-signering |

## Package
- Application ID: `com.jimpa.endlessrunner`
- Version: `0.1.0`

## Docs
- `docs/` – export, AdMob, IAP (ship docs)
- `Develop docs/` – design, plans & AI prompts (se `Develop docs/README.md`)
- `progress_logs/` – chronologiska utvecklingsloggar (se `progress_logs/README.md`)
