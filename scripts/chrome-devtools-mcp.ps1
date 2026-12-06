# Requires -Version 5.1
<#
Launches chrome-devtools-mcp with a Chrome/Chromium binary that exists on this machine.
The MCP definition in mcp.yaml calls the installed wrapper by name, so the shared
source never carries a machine-specific path.
#>
param([string]$BrowserUrl = $env:CHROME_BROWSER_URL)

$ErrorActionPreference = 'Stop'
$mcpVersion = '1.8.0'

function Find-Browser {
    if ($env:CHROME_PATH -and (Test-Path -PathType Leaf $env:CHROME_PATH)) { return $env:CHROME_PATH }
    foreach ($name in @('google-chrome-stable', 'google-chrome', 'chromium', 'chromium-browser', 'chrome')) {
        $found = Get-Command $name -ErrorAction SilentlyContinue
        if ($found) { return $found.Source }
    }
    $candidates = @(
        (Join-Path $HOME '.cache/puppeteer/chrome/*/chrome-win64/chrome.exe'),
        (Join-Path $HOME '.cache/ms-playwright/chromium-*/chrome-win/chrome.exe'),
        (Join-Path $env:LOCALAPPDATA 'ms-playwright/chromium-*/chrome-win/chrome.exe')
    )
    foreach ($pattern in $candidates) {
        $hit = Get-ChildItem -Path $pattern -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    return $null
}

$browser = Find-Browser
if (-not $browser) {
    Write-Error 'skillshare-chrome-devtools-mcp: no Chrome or Chromium found. Install one or set CHROME_PATH.'
    exit 4
}

$arguments = @('-y', "chrome-devtools-mcp@$mcpVersion")
if ($BrowserUrl) { $arguments += @('--browserUrl', $BrowserUrl) } else { $arguments += @('--executablePath', $browser) }
& npx @arguments @args
exit $LASTEXITCODE
