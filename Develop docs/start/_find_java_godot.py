from pathlib import Path
import os
candidates = [
    Path(r"C:\Program Files\Android\Android Studio\jbr"),
    Path(r"C:\Program Files\Android\Android Studio\jre"),
    Path(os.environ.get("LOCALAPPDATA", "")) / "Programs" / "Android" / "Android Studio" / "jbr",
    Path(r"C:\Program Files\Java"),
]
print("=== java candidates ===")
for c in candidates:
    print(("OK " if c.exists() else "MISS"), c)
# list Android Studio
as_root = Path(r"C:\Program Files\Android")
if as_root.exists():
    for p in as_root.iterdir():
        print("AS", p)
# Godot settings
godot = Path(os.environ.get("APPDATA", "")) / "Godot"
print("=== godot dir", godot, godot.exists())
if godot.exists():
    for p in godot.glob("editor_settings*"):
        print("SETTINGS", p)
        text = p.read_text(encoding="utf-8", errors="replace")
        for line in text.splitlines():
            low = line.lower()
            if "java" in low or "android_sdk" in low or "export/android" in low:
                print(" ", line.strip()[:200])
# SDK
sdk = Path(os.environ.get("LOCALAPPDATA", "")) / "Android" / "Sdk"
print("SDK", sdk, sdk.exists())
