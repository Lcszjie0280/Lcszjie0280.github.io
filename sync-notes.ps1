# Sync local CS106L Markdown notes into content/CS106L/ (excluding .obsidian and *.pdf)
$ErrorActionPreference = 'Stop'

$siteRoot = $PSScriptRoot
$cs106lNotes = Join-Path (Split-Path -Parent $siteRoot) 'CS106L\notes'
$targetDir = Join-Path $siteRoot 'content\CS106L'

if (-not (Test-Path $cs106lNotes)) {
    throw "Cannot find CS106L notes at: $cs106lNotes"
}

if (Test-Path $targetDir) {
    Remove-Item -Path $targetDir -Recurse -Force
}
New-Item -ItemType Directory -Path $targetDir -Force | Out-Null

Get-ChildItem -Path $cs106lNotes -Force | Where-Object {
    $_.Name -ne '.obsidian' -and $_.Extension -ne '.pdf'
} | ForEach-Object {
    Copy-Item -Path $_.FullName -Destination $targetDir -Recurse
}

Write-Host "Synced CS106L notes into $targetDir"
