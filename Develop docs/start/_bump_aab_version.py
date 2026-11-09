from pathlib import Path
p = Path(r"C:\Users\jimpa\Documents\Endless_Runner\export_presets.cfg")
text = p.read_text(encoding="utf-8")
text2 = text.replace("version/code=1", "version/code=2")
text2 = text2.replace('version/name="0.1.0-debug"', 'version/name="0.2.0-debug"')
text2 = text2.replace('version/name="0.1.0"', 'version/name="0.2.0"')
if text2 == text:
    raise SystemExit("no version lines changed")
p.write_text(text2, encoding="utf-8")
for line in text2.splitlines():
    if "version/" in line:
        print(line)
print("OK")
