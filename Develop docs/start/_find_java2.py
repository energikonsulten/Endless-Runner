from pathlib import Path
import os
roots = [
    Path(r"C:\Program Files"),
    Path(r"C:\Program Files (x86)"),
    Path(os.environ["LOCALAPPDATA"]),
    Path(os.environ["USERPROFILE"]),
]
needles = ("jbr", "jdk", "java")
found = []
# shallow search for java.exe under common trees
search = [
    Path(r"C:\Program Files\Android"),
    Path(r"C:\Program Files\Microsoft"),
    Path(r"C:\Program Files\Eclipse Adoptium"),
    Path(r"C:\Program Files\Java"),
    Path(r"C:\Program Files\Microsoft\jdk"),
    Path(os.environ["LOCALAPPDATA"]) / "Android",
    Path(os.environ["LOCALAPPDATA"]) / "Programs",
    Path(os.environ["USERPROFILE"]) / ".jdks",
    Path(r"C:\Users\jimpa\AppData\Local\Android\Sdk"),
]
for root in search:
    if not root.exists():
        print("MISS root", root)
        continue
    print("SCAN", root)
    for p in root.rglob("java.exe"):
        # skip huge unrelated
        s = str(p).lower()
        if "android" in s or "jdk" in s or "jbr" in s or "java" in s:
            found.append(p)
            if len(found) >= 25:
                break
    if len(found) >= 25:
        break
print("=== FOUND ===")
for p in found:
    print(p)
    print("  parent", p.parent.parent)  # usually bin/.. = JAVA_HOME
