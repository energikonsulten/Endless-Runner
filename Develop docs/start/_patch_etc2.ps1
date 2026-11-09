$proj = "C:\Users\jimpa\Documents\Endless_Runner\project.godot"
$txt = Get-Content $proj -Raw
Select-String -Path $proj -Pattern 'vram|etc2|astc|\[rendering\]' | ForEach-Object { $_.Line }

if ($txt -notmatch 'import_etc2_astc') {
  if ($txt -match '\[rendering\]') {
    $txt = $txt -replace '(\[rendering\]\r?\n)', "`$1textures/vram_compression/import_etc2_astc=true`r`n"
  } else {
    $txt = $txt.TrimEnd() + "`r`n`r`n[rendering]`r`ntextures/vram_compression/import_etc2_astc=true`r`n"
  }
  Set-Content -Path $proj -Value $txt -NoNewline
  "Patched import_etc2_astc=true"
} else {
  "Already has etc2 setting:"
  Select-String -Path $proj -Pattern 'etc2|astc' | ForEach-Object { $_.Line }
}
