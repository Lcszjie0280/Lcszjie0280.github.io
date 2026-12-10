param(
    [switch]$BuildOnly
)

$ErrorActionPreference = 'Stop'
$siteRoot = $PSScriptRoot

Set-Location $siteRoot
if ($BuildOnly) {
    node ./quartz/bootstrap-cli.mjs build
} else {
    node ./quartz/bootstrap-cli.mjs build --serve
}
