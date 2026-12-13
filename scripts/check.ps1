# Runs scripts/check.sh in the Podman container from Containerfile.
# -Fix lets StyLua rewrite files before linting. -Rebuild forces a fresh image.
param(
    [switch]$Fix,
    [switch]$Rebuild
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$image = 'consumables-check-dev'

podman image exists $image
$imageFound = $LASTEXITCODE -eq 0
if ($Rebuild -or -not $imageFound) {
    podman build -t $image -f "$root/Containerfile" $root
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

$checkArgs = @('scripts/check.sh')
if ($Fix) { $checkArgs += '--fix' }

podman run --rm -v "${root}:/src" $image bash @checkArgs
exit $LASTEXITCODE
