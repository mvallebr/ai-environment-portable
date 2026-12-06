#Requires -Version 5.1
[CmdletBinding()]
param(
[Alias('Profile')]
[ValidateSet('personal', 'corporate')]
[string]$EnvironmentProfile,
    [string]$RepoDir,
    [switch]$Apply,
    [switch]$CorporateTargetsReviewed
)
$ErrorActionPreference = 'Stop'

if (-not $EnvironmentProfile) {
    $EnvironmentProfile = Read-Host 'Choose profile (personal/corporate)'
    if ($EnvironmentProfile -notin @('personal', 'corporate')) { throw 'Profile must be personal or corporate.' }
}
$ScriptRoot = (Resolve-Path $PSScriptRoot).Path
$Root = if ($RepoDir) { (Resolve-Path $RepoDir).Path } else { $ScriptRoot }
$Manifest = Join-Path $Root '.portable-environment.yaml'
if (-not (Test-Path $Manifest) -or -not (Test-Path (Join-Path $Root 'skills'))) {
    throw 'The selected directory is not a Skillshare portable resource repository.'
}
if (-not (Select-String -Path $Manifest -Pattern "^repository_profile:\s+$EnvironmentProfile(?:\s|$)" -Quiet)) {
    throw "Repository profile does not match -Profile $EnvironmentProfile; refusing cross-profile use."
}

if ($EnvironmentProfile -eq 'corporate' -and $Apply) {
    if (-not $CorporateTargetsReviewed) { throw 'Corporate apply requires review of dedicated harness account/config directories and target paths; pass -CorporateTargetsReviewed only after that review.' }
    if (-not (Select-String -Path $Manifest -Pattern '^corporate_target_isolation:\s+verified$' -Quiet)) {
        throw 'Corporate apply requires corporate_target_isolation: verified in the approved corporate manifest.'
    }
}
if ($CorporateTargetsReviewed -and ($EnvironmentProfile -ne 'corporate')) {
    throw '-CorporateTargetsReviewed is valid only with -Profile corporate.'
}

$Arch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
Write-Host "Platform: Windows ($Arch)"
$PackageManagers = @('winget', 'choco', 'scoop', 'uv', 'pipx') | Where-Object { Get-Command $_ -ErrorAction SilentlyContinue }
Write-Host "Package managers: $(if ($PackageManagers) { $PackageManagers -join ', ' } else { 'none detected' })"
$HarnessCommands = @('omp', 'opencode', 'codex', 'claude', 'gemini', 'pi', 'cursor', 'aider', 'amp', 'copilot', 'dsh', 'kiro-cli')
$Harnesses = $HarnessCommands | Where-Object { Get-Command $_ -ErrorAction SilentlyContinue }
Write-Host "Harnesses found on PATH: $(if ($Harnesses) { $Harnesses -join ', ' } else { 'none from the checked CLI names; Skillshare will also run its own discovery' })"
if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw 'Missing dependency: git. Install it using an approved package manager, then rerun.' }

$ConfigFile = Join-Path $Root 'config.yaml'
if ($env:SKILLSHARE_CONFIG -and ([IO.Path]::GetFullPath($env:SKILLSHARE_CONFIG) -ne [IO.Path]::GetFullPath($ConfigFile))) {
    if ($EnvironmentProfile -ne 'corporate') { throw "SKILLSHARE_CONFIG already selects another config; refusing to override it: $env:SKILLSHARE_CONFIG" }
    Write-Host 'Corporate profile uses its separate repository config; the existing Skillshare config is left untouched.'
}
$DefaultConfig = Join-Path $env:APPDATA 'skillshare/config.yaml'
if ($env:XDG_CONFIG_HOME) { $DefaultConfig = Join-Path $env:XDG_CONFIG_HOME 'skillshare/config.yaml' }
if ((Test-Path $DefaultConfig) -and ([IO.Path]::GetFullPath($DefaultConfig) -ne [IO.Path]::GetFullPath($ConfigFile))) {
    if ($EnvironmentProfile -ne 'corporate') { throw "Existing Skillshare config detected at $DefaultConfig. Inspect it first; personal bootstrap will not create a second manager for the same targets." }
    Write-Host 'Existing default Skillshare config will remain untouched; corporate mode will not auto-discover its targets.'
}
$Marker = Join-Path $Root '.bootstrap-profile'
if ((Test-Path $ConfigFile) -and -not (Test-Path $Marker)) {
    throw 'Unmarked config.yaml already exists in this repository. It is preserved; inspect it and reconcile with Skillshare first.'
}
if (Test-Path $Marker) {
    $Expected = "$EnvironmentProfile|$Root"
    if ((Get-Content -Raw $Marker) -ne $Expected) { throw 'Existing bootstrap marker belongs to another profile or repository path; refusing to reuse it.' }
}

$DataBase = Join-Path $env:LOCALAPPDATA "ai-environment/$EnvironmentProfile/data"
$StateBase = Join-Path $env:LOCALAPPDATA "ai-environment/$EnvironmentProfile/state"
$CacheBase = Join-Path $env:LOCALAPPDATA "ai-environment/$EnvironmentProfile/cache"
$env:SKILLSHARE_CONFIG = $ConfigFile
$env:XDG_DATA_HOME = $DataBase
$env:XDG_STATE_HOME = $StateBase
$env:XDG_CACHE_HOME = $CacheBase

$Skillshare = Get-Command skillshare -ErrorAction SilentlyContinue
if (-not $Skillshare) {
    $Candidate = Join-Path $env:LOCALAPPDATA 'Programs/skillshare/skillshare.exe'
    if (Test-Path $Candidate) { $Skillshare = Get-Item $Candidate }
}
if (-not $Skillshare) {
    if (-not $Apply) {
        Write-Host 'Skillshare is not installed. Preview only; -Apply will run the official PowerShell installer:'
        Write-Host '  irm https://raw.githubusercontent.com/runkids/skillshare/main/install.ps1 | iex'
        Write-Host 'No files or harness settings were changed.'
        exit 0
    }
    Write-Host 'Installing Skillshare with the official Windows PowerShell installer; no AI harnesses will be installed.'
    irm https://raw.githubusercontent.com/runkids/skillshare/main/install.ps1 | iex
    $Skillshare = Get-Command skillshare -ErrorAction SilentlyContinue
    if (-not $Skillshare) {
        $Candidate = Join-Path $env:LOCALAPPDATA 'Programs/skillshare/skillshare.exe'
        if (Test-Path $Candidate) { $Skillshare = Get-Item $Candidate }
    }
    if (-not $Skillshare) { throw 'Skillshare installer completed but the binary is unavailable. Restart PowerShell if PATH changed.' }
}
$SkillsharePath = if ($Skillshare.Source) { $Skillshare.Source } elseif ($Skillshare.FullName) { $Skillshare.FullName } else { $Skillshare.Path }
function Invoke-Skillshare {
    & $script:SkillsharePath @args
    if ($LASTEXITCODE -ne 0) { throw "Skillshare exited with code $LASTEXITCODE" }
}
Write-Host "Skillshare: $((Invoke-Skillshare version | Select-Object -Last 1))"
Write-Host "Profile: $EnvironmentProfile`nRepository: $Root"

if (-not (Test-Path $ConfigFile)) {
    $InitArgs = @('init', '--source', (Join-Path $Root 'skills'), '--git-root', 'root', '--mode', 'merge', '--no-copy', '--no-skill', '--no-targets', '-g')
    if ($Apply) {
        Write-Host 'Initializing an isolated profile config without importing or syncing existing target resources.'
        Invoke-Skillshare @InitArgs
        New-Item -ItemType Directory -Force -Path $StateBase | Out-Null
        Set-Content -NoNewline -Path $Marker -Value "$EnvironmentProfile|$Root"
        Invoke-Skillshare extras source (Join-Path $Root 'extras')
    } else {
        Write-Host 'Skillshare init preview (no targets, no import, no sync):'
        Invoke-Skillshare @InitArgs --dry-run
        if ($EnvironmentProfile -eq 'personal') {
            Write-Host 'Next: discover targets, review the sync preview, then apply with -Apply.'
        } else {
            Write-Host 'Corporate profile is source-only until approved account-specific Skillshare targets are configured; default harness targets are not discovered.'
        }
        exit 0
    }
}

if ($EnvironmentProfile -eq 'personal') {
    if ($Apply) {
        Write-Host 'Discovering supported installed harnesses; this updates Skillshare target configuration only.'
        Invoke-Skillshare init --discover -g
    } else {
        Write-Host 'Previewing Skillshare target discovery:'
        Invoke-Skillshare init --discover --dry-run -g
    }
} else {
    Write-Host 'Corporate profile: automatic target discovery is disabled. Only explicitly configured and reviewed harness-account targets can receive resources.'
}

if (($EnvironmentProfile -eq 'personal') -and (Get-Command omp -ErrorAction SilentlyContinue)) {
    $ExtraName = 'omp-personal-agents'
    $ExtraList = (Invoke-Skillshare extras list --no-tui -g 2>$null | Out-String)
    if ($ExtraList -notmatch "(?m)^$ExtraName\s") {
        $OmpRoot = if ($env:PI_CODING_AGENT_DIR) { $env:PI_CODING_AGENT_DIR } else { Join-Path $HOME '.omp/agent' }
        $OmpAgents = Join-Path $OmpRoot 'agents'
        if ($Apply) {
            Invoke-Skillshare extras init $ExtraName --source (Join-Path $Root 'extras/omp-agents') --target $OmpAgents `
                --include minimax-reviewer.md --include luna-reviewer.md --include deepseek-reviewer.md --no-tui -g
        } else {
            Write-Host 'Would register selected OMP agents through Skillshare extras; M4 remains opt-in.'
        }
    }
}

if ($Apply) {
    Write-Host 'Previewing managed Skillshare resources. Conflicts are not forced or overwritten:'
    Invoke-Skillshare sync --all --dry-run --json -g
    Invoke-Skillshare sync --all -g
    try {
        Invoke-Skillshare sync plugins --dry-run --json -g
        Invoke-Skillshare sync plugins -g
    } catch { Write-Warning "Plugin sync reported an error; inspect before retrying: $_" }
} else {
    Write-Host 'Previewing managed Skillshare resources only:'
    Invoke-Skillshare sync --all --dry-run --json -g
    try { Invoke-Skillshare sync plugins --dry-run --json -g } catch { Write-Warning "Plugin preview reported an error: $_" }
    Write-Host 'No target files were changed. Re-run with -Apply after reviewing this plan.'
    exit 0
}

Write-Host 'Health check: skillshare doctor --json -g'
try { Invoke-Skillshare doctor --json -g } catch { Write-Warning "Health check returned an error: $_" }
Write-Host 'Health check: skillshare status --json -g'
try { Invoke-Skillshare status --json -g } catch { Write-Warning "Health check returned an error: $_" }
Write-Host 'Health check: skillshare mcp check --json --no-dns -g'
try { Invoke-Skillshare mcp check --json --no-dns -g } catch { Write-Warning "Health check returned an error: $_" }
Write-Host 'Health check: skillshare plugin list --json -g'
try { Invoke-Skillshare plugin list --json -g } catch { Write-Warning "Health check returned an error: $_" }
if ($EnvironmentProfile -eq 'corporate') {
    Write-Host 'Corporate bootstrap used only explicit reviewed targets; native auth, session history, and memory remain isolated in each harness.'
} else {
    Write-Host 'Bootstrap complete. Authentication and native memory remain in each harness; no harness was installed.'
}
