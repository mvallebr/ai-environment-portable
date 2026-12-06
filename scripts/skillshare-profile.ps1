#Requires -Version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][Alias('Profile')][ValidateSet('personal', 'corporate')][string]$EnvironmentProfile,
    [string]$RepoDir,
    [Parameter(Mandatory = $true, ValueFromRemainingArguments = $true)][string[]]$SkillshareArgs
)
$ErrorActionPreference = 'Stop'
$Root = if ($RepoDir) { (Resolve-Path $RepoDir).Path } else { (Resolve-Path (Join-Path $PSScriptRoot '..')).Path }
$Manifest = Join-Path $Root '.portable-environment.yaml'
if (-not (Test-Path $Manifest) -or -not (Select-String -Path $Manifest -Pattern "^repository_profile:\s+$EnvironmentProfile(?:\s|$)" -Quiet)) { throw 'Portable profile/repository mismatch.' }
if (($EnvironmentProfile -eq 'corporate') -and -not (Select-String -Path $Manifest -Pattern '^corporate_target_isolation:\s+verified$' -Quiet)) {
    throw 'Corporate Skillshare commands require corporate_target_isolation: verified after reviewing isolated native targets.'
}
if (-not (Test-Path (Join-Path $Root 'config.yaml'))) { throw 'Profile has not been bootstrapped; run bootstrap.ps1 first.' }
$env:SKILLSHARE_CONFIG = Join-Path $Root 'config.yaml'
$env:XDG_DATA_HOME = Join-Path $env:LOCALAPPDATA "ai-environment/$EnvironmentProfile/data"
$env:XDG_STATE_HOME = Join-Path $env:LOCALAPPDATA "ai-environment/$EnvironmentProfile/state"
$env:XDG_CACHE_HOME = Join-Path $env:LOCALAPPDATA "ai-environment/$EnvironmentProfile/cache"
$Skillshare = Get-Command skillshare -ErrorAction SilentlyContinue
if (-not $Skillshare) {
    $Candidate = Join-Path $env:LOCALAPPDATA 'Programs/skillshare/skillshare.exe'
    if (Test-Path $Candidate) { $Skillshare = Get-Item $Candidate }
}
if (-not $Skillshare) { throw 'Skillshare CLI is not installed.' }
$SkillsharePath = if ($Skillshare.Source) { $Skillshare.Source } elseif ($Skillshare.FullName) { $Skillshare.FullName } else { $Skillshare.Path }
& $SkillsharePath @SkillshareArgs
exit $LASTEXITCODE
