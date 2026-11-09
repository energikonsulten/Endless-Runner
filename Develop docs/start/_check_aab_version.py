import zipfile
from pathlib import Path
aab = Path(r"C:\Users\jimpa\Documents\Endless_Runner\builds\EndlessRunner-release.aab")
print("size", aab.stat().st_size, "mtime", aab.stat().st_mtime)
with zipfile.ZipFile(aab) as z:
    names = z.namelist()
    print("entries", len(names))
    for n in names:
        if "manifest" in n.lower() or "BundleConfig" in n or "version" in n.lower():
            print(" ", n)
    # try read base/manifest/AndroidManifest.xml as binary sniff for versionName
    for cand in ("base/manifest/AndroidManifest.xml", "META-INF/MANIFEST.MF"):
        if cand in names:
            data = z.read(cand)
            print(cand, "bytes", len(data))
            # ascii strings containing 0.2
            ascii_chunks = []
            cur = bytearray()
            for b in data:
                if 32 <= b < 127:
                    cur.append(b)
                else:
                    if len(cur) >= 3:
                        ascii_chunks.append(cur.decode("ascii"))
                    cur = bytearray()
            hits = [s for s in ascii_chunks if "0.2" in s or "version" in s.lower() or s.isdigit()]
            print("interesting strings:", hits[:40])
