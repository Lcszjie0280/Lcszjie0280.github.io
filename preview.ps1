param(
    [switch]$BuildOnly
)

$ErrorActionPreference = 'Stop'

$siteRoot = $PSScriptRoot
$cs106lNotes = Join-Path (Split-Path -Parent $siteRoot) 'CS106L\notes'
$stageDir = Join-Path $env:TEMP 'lcszjie-quartz-content'

if (Test-Path $stageDir) {
    Remove-Item -Path $stageDir -Recurse -Force
}
New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

# 1. Copy site's own content/ (e.g. index.md and future local notes)
Copy-Item -Path (Join-Path $siteRoot 'content\*') -Destination $stageDir -Recurse -Force

# 2. Sync Stanford CS106L notes into CS106L/
if (Test-Path $cs106lNotes) {
    $cs106lTarget = Join-Path $stageDir 'CS106L'
    New-Item -ItemType Directory -Path $cs106lTarget -Force | Out-Null
    Get-ChildItem -Path $cs106lNotes -Force | Where-Object {
        $_.Name -ne '.obsidian' -and $_.Extension -ne '.pdf'
    } | ForEach-Object {
        Copy-Item -Path $_.FullName -Destination $cs106lTarget -Recurse
    }
} else {
    Write-Warning "Sibling CS106L notes not found at $cs106lNotes; building site content only."
}

Set-Location $siteRoot
if ($BuildOnly) {
    node ./quartz/bootstrap-cli.mjs build -d $stageDir
} else {
    node ./quartz/bootstrap-cli.mjs build --serve -d $stageDir
}
