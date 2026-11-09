from pathlib import Path
settings = Path(r"C:\Users\jimpa\AppData\Roaming\Godot\editor_settings-4.7.tres")
java = r"C:/Program Files/Microsoft/jdk-17.0.20.8-hotspot"
text = settings.read_text(encoding="utf-8")
old = 'export/android/java_sdk_path = ""'
new = f'export/android/java_sdk_path = "{java}"'
if old not in text:
    # maybe already set to something
    import re
    m = re.search(r'export/android/java_sdk_path = ".*"', text)
    print("current:", m.group(0) if m else "NOT FOUND")
    if m and java.replace("\\", "/") in m.group(0).replace("\\", "/"):
        print("already set")
    elif m:
        text = text.replace(m.group(0), new)
        settings.write_text(text, encoding="utf-8")
        print("replaced")
    else:
        raise SystemExit("java_sdk_path line missing")
else:
    settings.write_text(text.replace(old, new), encoding="utf-8")
    print("set empty->jdk")
# verify
for line in settings.read_text(encoding="utf-8").splitlines():
    if "java_sdk_path" in line or "android_sdk_path" in line:
        print(line.strip())
