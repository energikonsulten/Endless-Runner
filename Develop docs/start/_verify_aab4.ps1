$outs = @(
  "C:\Users\jimpa\Documents\Endless_Runner\builds\EndlessRunner-release.aab",
  "C:\Users\jimpa\Documents\Endless_Runner\android\build\build\outputs\bundle\standardRelease\build-standard-release.aab"
)
foreach ($p in $outs) {
  if (Test-Path $p) {
    $i = Get-Item $p
    "FILE $($i.FullName) BYTES=$($i.Length) MB=$([math]::Round($i.Length/1MB,2)) MTIME=$($i.LastWriteTime)"
    # AAB is a zip — try listing
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    try {
      $z = [System.IO.Compression.ZipFile]::OpenRead($p)
      "  entries=$($z.Entries.Count) has_bundletool_marker=$($z.Entries.Name -contains 'BundleConfig.pb')"
      $z.Entries | Select-Object -First 8 FullName,Length | Format-Table -AutoSize
      $z.Dispose()
    } catch {
      "  ZIP_OPEN_FAIL $_"
    }
  } else { "MISS $p" }
}
