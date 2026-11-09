Get-Content "C:\Users\jimpa\terminals\446220.txt" -TotalCount 12
$a = "C:\Users\jimpa\Documents\Endless_Runner\builds\EndlessRunner-release.aab"
if (Test-Path $a) {
  $i1 = Get-Item $a
  Start-Sleep -Seconds 5
  $i2 = Get-Item $a
  "SIZE1 $($i1.Length) SIZE2 $($i2.Length) STABLE=$($i1.Length -eq $i2.Length)"
}
# look for gradle home logs
$glog = Get-ChildItem "$env:USERPROFILE\.gradle\daemon" -Recurse -Filter "*.log" -ErrorAction SilentlyContinue |
  Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($glog) {
  "GRADLE_LOG $($glog.FullName) $($glog.LastWriteTime)"
  Get-Content $glog.FullName -Tail 15
}
# android build folder
$ab = "C:\Users\jimpa\Documents\Endless_Runner\android\build"
if (Test-Path $ab) {
  Get-ChildItem $ab -Recurse -Filter "*.aab" -ErrorAction SilentlyContinue | Select-Object FullName,Length,LastWriteTime
}
