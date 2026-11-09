# Copy Endless Runner project to OnePlus 12 via MTP
$ErrorActionPreference = "Stop"
$zipPath = "C:\Users\jimpa\Documents\EndlessRunner_Mobile.zip"
$folderPath = "C:\Users\jimpa\Documents\EndlessRunner_Mobile"

if (-not (Test-Path $zipPath)) {
  Write-Host "ERROR: Zip saknas: $zipPath"
  exit 1
}

Write-Host "Letar efter OnePlus 12..."
Write-Host "Pa telefonen: las upp skarmen, valj 'Filoverforing' / 'File transfer' i USB-notisen."
Write-Host ""

$shell = New-Object -ComObject Shell.Application
$deadline = (Get-Date).AddMinutes(3)
$destFolder = $null
$phoneName = $null

while ((Get-Date) -lt $deadline) {
  $phone = $null
  foreach ($item in $shell.NameSpace(17).Items()) {
    if ($item.Name -match 'OnePlus|CPH2581') { $phone = $item; break }
  }
  if ($phone) {
    $phoneName = $phone.Name
    $subs = @($phone.GetFolder.Items())
    if ($subs.Count -gt 0) {
      Write-Host "Hittade lagringsplatser pa $phoneName :"
      foreach ($s in $subs) { Write-Host "  - $($s.Name)" }
      # Prefer Internal shared storage / Internt delat lagringsutrymme / sdcard
      $target = $null
      foreach ($s in $subs) {
        if ($s.Name -match 'Internal|Internt|shared|sdcard|Phone|Telefon') { $target = $s; break }
      }
      if (-not $target) { $target = $subs[0] }
      Write-Host "Anvander: $($target.Name)"

      # Find or use Download / Hämta / Documents
      $rootItems = @($target.GetFolder.Items())
      $download = $null
      foreach ($r in $rootItems) {
        if ($r.Name -match 'Download|H.mtade|Documents|Dokument') { $download = $r; break }
      }
      if ($download) {
        $destFolder = $download.GetFolder
        Write-Host "Malmapp: $($download.Name)"
      } else {
        $destFolder = $target.GetFolder
        Write-Host "Malmapp: rot pa $($target.Name)"
      }
      break
    }
  }
  Write-Host ("  vantar... " + (Get-Date -Format "HH:mm:ss"))
  Start-Sleep -Seconds 3
}

if (-not $destFolder) {
  Write-Host ""
  Write-Host "KUNDE INTE NA TELEFONENS LAGRING."
  Write-Host "Gor sa har pa OnePlus 12:"
  Write-Host "  1. Las upp skarmen"
  Write-Host "  2. Dra ner notiser -> USB-anslutning -> Filoverforing (MTP)"
  Write-Host "  3. Kor detta skript igen"
  Write-Host ""
  Write-Host "Zip ligger redo pa PC: $zipPath"
  exit 2
}

Write-Host "Kopierar zip..."
$destFolder.CopyHere($zipPath, 16)  # 16 = Yes to all / no UI progress sometimes

# Also copy the folder if possible (may be slower)
Write-Host "Kopierar projektmapp (kan ta en stund)..."
$destFolder.CopyHere($folderPath, 16)

# CopyHere is async for MTP - wait until zip appears or timeout
Write-Host "Vantar pa att kopiering ska slutforas (MTP ar asynkront)..."
$ok = $false
for ($i = 0; $i -lt 60; $i++) {
  Start-Sleep -Seconds 2
  try {
    $names = @($destFolder.Items() | ForEach-Object { $_.Name })
    if ($names -contains 'EndlessRunner_Mobile.zip' -or $names -contains 'EndlessRunner_Mobile') {
      $ok = $true
      Write-Host "Hittade fil(er) pa telefonen: $($names -join ', ')"
      break
    }
  } catch {}
  if ($i % 5 -eq 0) { Write-Host "  fortfarande kopierar... ($i)" }
}

if ($ok) {
  Write-Host ""
  Write-Host "KLART! Pa telefonen:"
  Write-Host "  1. Oppna Filhanterare -> Hämta/Download (eller den mapp som anvandes)"
  Write-Host "  2. Packa upp EndlessRunner_Mobile.zip"
  Write-Host "  3. Oppna Godot -> Import -> valj mappen med project.godot"
  Write-Host "  4. Tryck Play"
} else {
  Write-Host "Kopiering startades men kunde inte verifiera. Kolla Filhanteraren pa telefonen."
  Write-Host "Om zip saknas, kor skriptet igen nar Filoverforing ar aktivt."
}
