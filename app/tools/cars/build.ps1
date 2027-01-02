# Run from app. Generation and rendering leave the in-game models untouched.
param([switch]$Publish)
$ErrorActionPreference='Stop'
$env:PYTHONUTF8='1'
$py=if($env:PYTHON){$env:PYTHON}else{'python'}
$stage='.rig/r3-cars'
New-Item -ItemType Directory -Force -Path $stage | Out-Null
if (!(Test-Path "$stage/pilot.dat")) {
  & $py ../tools/colab/job.py r3-cars tools/cars/driver.py --out $stage --in ../tools/cars/pilot.py
  if ($LASTEXITCODE) { throw "Pilot job failed" }
}
node --experimental-strip-types --no-warnings tools/cars/coachwork.mjs
if ($LASTEXITCODE) { throw "Coachwork failed" }
# The distributed normal map already includes the shoulder cell.
Copy-Item public/models/cars/normal.webp "$stage/normal.webp"
if ($Publish) {
  node tools/cars/check.mjs --publish
  if ($LASTEXITCODE) { throw "Validation failed" }
}
