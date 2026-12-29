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

function Invoke-TerminalPlugins {
    $ManifestPath = Join-Path $Root 'terminal-plugins.yaml'
    if (-not (Test-Path $ManifestPath)) { return }
    if ($EnvironmentProfile -ne 'personal') {
        Write-Host 'Terminal plugins: corporate profile leaves Tern/Herdr plugin installation to explicit review; nothing installed.'
        return
    }
    $Rows = @()
    $Tool = ''; $Id = ''; $Source = ''; $Ref = ''
    $Flush = {
        if ($script:Tool -and $script:Id -and $script:Source) {
            $script:Rows += [pscustomobject]@{ Tool = $script:Tool; Id = $script:Id; Source = $script:Source; Ref = $script:Ref }
        }
        $script:Id = ''; $script:Source = ''; $script:Ref = ''
    }
    foreach ($Line in Get-Content $ManifestPath) {
        if ($Line -match '^([A-Za-z0-9_-]+):\s*$') {
            & $Flush
            $script:Tool = $Matches[1]
        } elseif ($Line -match '^\s*-\s+id:\s*(.+)$') {
            & $Flush
            $script:Id = $Matches[1].Trim()
        } elseif ($Line -match '^\s+source:\s*(.+)$') {
            $script:Source = $Matches[1].Trim()
        } elseif ($Line -match '^\s+ref:\s*(.+)$') {
            $script:Ref = $Matches[1].Trim()
        }
    }
    & $Flush
    $script:Failures = 0
    foreach ($Plugin in $Rows) {
        if ($Plugin.Tool -eq 'tern') {
            if (-not (Get-Command tern -ErrorAction SilentlyContinue)) {
                Write-Host "Skipping Tern plugin $($Plugin.Id): tern is not on PATH."
                continue
            }
            try { $Installed = (& tern plugin list --json | Out-String) } catch { $Installed = '' }
            if ($Installed -match ('"id"\s*:\s*"' + [regex]::Escape($Plugin.Id) + '"')) {
                Write-Host "Tern plugin $($Plugin.Id) is already installed; leaving it as is."
                continue
            }
            if ($Apply) {
                try { & tern plugin install $Plugin.Source; if ($LASTEXITCODE -ne 0) { throw "exit $LASTEXITCODE" } }
                catch { Write-Warning "Tern plugin $($Plugin.Id) failed to install from $($Plugin.Source): $_"; $script:Failures++ }
            } else {
                Write-Host "Would install Tern plugin $($Plugin.Id): tern plugin install $($Plugin.Source)"
            }
        } elseif ($Plugin.Tool -eq 'herdr') {
            if (-not (Get-Command herdr -ErrorAction SilentlyContinue)) {
                Write-Host "Skipping Herdr plugin $($Plugin.Id): herdr is not on PATH."
                continue
            }
            try { $Installed = (& herdr plugin list --json | Out-String) } catch { $Installed = '' }
            if ($Installed -match ('"plugin_id"\s*:\s*"' + [regex]::Escape($Plugin.Id) + '"')) {
                Write-Host "Herdr plugin $($Plugin.Id) is already installed; leaving it as is."
                continue
            }
            $PluginArgs = @('plugin', 'install', $Plugin.Source)
            if ($Plugin.Ref) { $PluginArgs += @('--ref', $Plugin.Ref) }
            $PluginArgs += '-y'
            if ($Apply) {
                try { & herdr @PluginArgs; if ($LASTEXITCODE -ne 0) { throw "exit $LASTEXITCODE" } }
                catch { Write-Warning "Herdr plugin $($Plugin.Id) failed to install from $($Plugin.Source): $_"; $script:Failures++ }
            } else {
                Write-Host "Would install Herdr plugin $($Plugin.Id): herdr $($PluginArgs -join ' ')"
            }
        } else {
            Write-Warning "Unknown terminal plugin tool in manifest: $($Plugin.Tool)"
            $script:Failures++
        }
    }
    if ($script:Failures -gt 0) { Write-Warning 'Terminal plugin install reported a problem; inspect the output before retrying.' }
}

Invoke-TerminalPlugins

$Arch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
Write-Host "Platform: Windows ($Arch)"
$PackageManagers = @('winget', 'choco', 'scoop', 'uv', 'pipx') | Where-Object { Get-Command $_ -ErrorAction SilentlyContinue }
Write-Host "Package managers: $(if ($PackageManagers) { $PackageManagers -join ', ' } else { 'none detected' })"
$HarnessCommands = @('omp', 'opencode', 'codex', 'claude', 'gemini', 'pi', 'cursor', 'aiderdesk', 'aider-desk', 'amp', 'copilot', 'dsh', 'kiro-cli', 'grok', 'minimax-code', 'zcode', 'agy', 'cline', 'goose', 'hermes', 'qwen', 'droid', 'windsurf', 'warp')
$Harnesses = @($HarnessCommands | Where-Object { Get-Command $_ -ErrorAction SilentlyContinue })
Write-Host "Harnesses found on PATH: $(if ($Harnesses) { $Harnesses -join ', ' } else { 'none from the checked CLI names' })"
$SelectedTargets = @()
$CodexFound = $false
function Add-SelectedTarget {
    param([string]$Name)
    if ($script:SelectedTargets -notcontains $Name) { $script:SelectedTargets += $Name }
}
$TargetMappings = @(
    @{ Command = 'omp'; Target = 'omp' }, @{ Command = 'opencode'; Target = 'opencode' },
    @{ Command = 'codex'; Target = 'universal' }, @{ Command = 'claude'; Target = 'claude' },
    @{ Command = 'gemini'; Target = 'gemini' }, @{ Command = 'pi'; Target = 'pi' },
    @{ Command = 'cursor'; Target = 'cursor' }, @{ Command = 'aiderdesk'; Target = 'aiderdesk' },
    @{ Command = 'aider-desk'; Target = 'aiderdesk' }, @{ Command = 'amp'; Target = 'amp' },
    @{ Command = 'copilot'; Target = 'copilot' }, @{ Command = 'dsh'; Target = 'deepseek-harness' },
    @{ Command = 'kiro-cli'; Target = 'kiro' }, @{ Command = 'grok'; Target = 'grok' },
    @{ Command = 'minimax-code'; Target = 'minimax-code' }, @{ Command = 'zcode'; Target = 'zcode' },
    @{ Command = 'agy'; Target = 'antigravity-cli' }, @{ Command = 'cline'; Target = 'cline' },
    @{ Command = 'goose'; Target = 'goose' }, @{ Command = 'hermes'; Target = 'hermes' },
    @{ Command = 'qwen'; Target = 'qwen' }, @{ Command = 'droid'; Target = 'droid' },
    @{ Command = 'windsurf'; Target = 'windsurf' }, @{ Command = 'warp'; Target = 'warp' }
)
foreach ($Mapping in $TargetMappings) {
    if (Get-Command $Mapping.Command -ErrorAction SilentlyContinue) { Add-SelectedTarget $Mapping.Target }
    if ($Mapping.Command -eq 'codex' -and (Get-Command codex -ErrorAction SilentlyContinue)) { $CodexFound = $true }
}
if (Test-Path (Join-Path $HOME '.claude/settings.json')) { Add-SelectedTarget 'claude' }
if (Test-Path (Join-Path $HOME '.gemini/settings.json')) { Add-SelectedTarget 'gemini' }
if ((Test-Path (Join-Path $HOME '.gemini/config/mcp_config.json')) -or (Test-Path (Join-Path $HOME '.gemini/config/plugins'))) { Add-SelectedTarget 'antigravity' }
if (Test-Path (Join-Path $HOME '.gemini/antigravity-cli/bin')) { Add-SelectedTarget 'antigravity-cli' }
if ((Test-Path (Join-Path $HOME '.copilot/config.json')) -or (Test-Path (Join-Path $HOME '.copilot/mcp-config.json'))) { Add-SelectedTarget 'copilot' }
if ((Test-Path (Join-Path $HOME '.cursor/argv.json')) -or (Test-Path (Join-Path $HOME '.cursor/extensions'))) { Add-SelectedTarget 'cursor' }
if ((Test-Path (Join-Path $HOME '.kiro/agents')) -or (Test-Path (Join-Path $HOME '.kiro/settings')) -or (Test-Path (Join-Path $HOME '.kiro/steering'))) { Add-SelectedTarget 'kiro' }
if ((Test-Path (Join-Path $HOME '.minimax/agents')) -or (Test-Path (Join-Path $HOME '.minimax/bin'))) { Add-SelectedTarget 'minimax-code' }
if ((Test-Path (Join-Path $HOME '.zcode/v2')) -or (Test-Path (Join-Path $HOME '.zcode/bin'))) { Add-SelectedTarget 'zcode' }
if (Test-Path (Join-Path $HOME '.grok/config.toml')) { Add-SelectedTarget 'grok' }
$CodexHome = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }
if ((Get-Command codex -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $CodexHome 'config.toml'))) { $CodexFound = $true }
if ($CodexFound -or $SelectedTargets.Count -gt 0) { Add-SelectedTarget 'universal' }
Write-Host "Skillshare targets selected: $(if ($SelectedTargets) { $SelectedTargets -join ', ' } else { 'none' })"

# MCP receiving clients: detected per machine, so a new harness is picked up without
# touching the portable source. Clients that cannot hold an environment reference block
# the whole MCP sync, so they are never selected; a client whose MCP file is a symlink
# is skipped because Skillshare only manages regular files.
$script:McpTargets = @()
$script:McpSkipped = @()
function Add-McpClient {
    param([string]$Id, [string]$File, [string]$Dir)
    if ($script:McpTargets -contains $Id) { return }
    if ($File -and (Test-Path -PathType Leaf $File)) {
        $item = Get-Item -Force $File
        if ($item.LinkType) { $script:McpSkipped += "$Id (symlinked MCP file: $File)"; return }
        $script:McpTargets += $Id
        return
    }
    if ($Dir -and (Test-Path -PathType Container $Dir)) { $script:McpTargets += $Id }
}
function Test-SelectedTarget { param([string]$Name) return $SelectedTargets -contains $Name }

$OmpHome = if ($env:PI_CODING_AGENT_DIR) { $env:PI_CODING_AGENT_DIR } else { Join-Path $HOME '.omp/agent' }
$OpenCodeDir = if ($env:OPENCODE_CONFIG_DIR) { $env:OPENCODE_CONFIG_DIR } else { Join-Path $HOME '.config/opencode' }
$ClaudeHome = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }
$GrokHome = if ($env:GROK_HOME) { $env:GROK_HOME } else { Join-Path $HOME '.grok' }
if (Test-SelectedTarget 'omp') { Add-McpClient 'omp' (Join-Path $OmpHome 'mcp.json') $OmpHome }
if (Test-SelectedTarget 'opencode') { Add-McpClient 'opencode' (Join-Path $OpenCodeDir 'opencode.json') $OpenCodeDir }
if ($CodexFound) { Add-McpClient 'codex' (Join-Path $CodexHome 'config.toml') $CodexHome }
if (Test-SelectedTarget 'claude') { Add-McpClient 'claude' "$ClaudeHome.json" $ClaudeHome }
if (Test-SelectedTarget 'gemini') { Add-McpClient 'gemini' (Join-Path $HOME '.gemini/settings.json') (Join-Path $HOME '.gemini') }
if (Test-SelectedTarget 'cursor') { Add-McpClient 'cursor' (Join-Path $HOME '.cursor/mcp.json') (Join-Path $HOME '.cursor') }
if (Test-SelectedTarget 'copilot') { Add-McpClient 'copilot' (Join-Path $HOME '.copilot/mcp-config.json') (Join-Path $HOME '.copilot') }
if (Test-SelectedTarget 'kiro') { Add-McpClient 'kiro' (Join-Path $HOME '.kiro/settings/mcp.json') (Join-Path $HOME '.kiro') }
if (Test-SelectedTarget 'grok') { Add-McpClient 'grok' (Join-Path $GrokHome 'config.toml') $GrokHome }
if (Test-SelectedTarget 'amp') { Add-McpClient 'amp' (Join-Path $HOME '.config/amp/settings.json') (Join-Path $HOME '.config/amp') }
if (Test-SelectedTarget 'cline') { Add-McpClient 'cline' (Join-Path $HOME '.cline/data/settings/cline_mcp_settings.json') (Join-Path $HOME '.cline') }
if (Test-SelectedTarget 'hermes') { Add-McpClient 'hermes' (Join-Path $HOME '.hermes/config.yaml') (Join-Path $HOME '.hermes') }
if (Test-SelectedTarget 'windsurf') { Add-McpClient 'windsurf' (Join-Path $HOME '.codeium/windsurf/mcp_config.json') (Join-Path $HOME '.codeium/windsurf') }
if ((Get-Command code -ErrorAction SilentlyContinue) -or (Test-Path (Join-Path $HOME '.config/Code/User/mcp.json'))) {
    Add-McpClient 'vscode' (Join-Path $HOME '.config/Code/User/mcp.json') (Join-Path $HOME '.config/Code')
}
Write-Host "MCP receiving clients: $(if ($script:McpTargets) { $script:McpTargets -join ', ' } else { 'none detected' })"
foreach ($skipped in $script:McpSkipped) { Write-Host "MCP client skipped: $skipped" }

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

function Set-McpConfiguration {
    $rel = 'mcp.yaml'
    if (-not (Test-Path (Join-Path $Root $rel))) {
        Write-Host 'No portable MCP source in this repository; MCP connections are left to each harness.'
        return
    }
    if ($script:McpTargets.Count -eq 0) {
        Write-Host 'No MCP receiving client detected; the portable MCP source stays in the repository only.'
        return
    }
    if (-not $Apply) {
        Write-Host "Would use the portable MCP source ($rel) for: $($script:McpTargets -join ', ')"
        return
    }
    $text = Get-Content -Raw $ConfigFile
    if ($text -notmatch "(?m)^sources:\r?\n(?:[ \t]+.*\r?\n)*?[ \t]+mcp:\s*\S+") {
        if ($text -match '(?m)^sources:\s*$') {
            $text = [regex]::Replace($text, '(?m)^sources:\s*$', "sources:`n  mcp: $rel", 1)
        } else {
            $text = "sources:`n  mcp: $rel`n" + $text
        }
    }
    $text = [regex]::Replace($text, '(?ms)^mcp:\r?\n(?:[ \t]+.*\r?\n)*', '')
    $block = "`nmcp:`n  targets:`n" + (($script:McpTargets | ForEach-Object { "    - $_`n" }) -join '')
    $text = $text.TrimEnd("`r", "`n") + "`n" + $block
    Set-Content -NoNewline -Path $ConfigFile -Value $text
    Write-Host "Portable MCP source configured for: $($script:McpTargets -join ', ')"
}

function Install-ChromeShim {
    $src = Join-Path $Root 'scripts/chrome-devtools-mcp.ps1'
    if (-not (Test-Path $src)) { return }
    $bin = Join-Path $HOME '.local/bin'
    $dest = Join-Path $bin 'skillshare-chrome-devtools-mcp.cmd'
    if (-not $Apply) {
        Write-Host "Would install the Chrome control shim: $dest"
        return
    }
    New-Item -ItemType Directory -Force -Path $bin | Out-Null
    Set-Content -NoNewline -Path $dest -Value "@echo off`r`npowershell -NoProfile -ExecutionPolicy Bypass -File `"$src`" %*`r`n"
    Write-Host "Installed the Chrome control shim: $dest"
}

if (-not (Test-Path $ConfigFile)) {
    $InitArgs = @('init', '--source', (Join-Path $Root 'skills'), '--git-root', 'root', '--mode', 'merge', '--no-copy', '--no-skill', '--no-targets', '-g')
    if ($Apply) {
        Write-Host 'Initializing an isolated profile config without importing or syncing existing target resources.'
        Invoke-Skillshare @InitArgs
        New-Item -ItemType Directory -Force -Path $StateBase | Out-Null
        Set-Content -NoNewline -Path $Marker -Value "$EnvironmentProfile|$Root"
        Invoke-Skillshare extras source (Join-Path $Root 'extras')
        Set-McpConfiguration
    } else {
        Write-Host 'Skillshare init preview (no targets, no import, no sync):'
        Invoke-Skillshare @InitArgs --dry-run
        Set-McpConfiguration
        if ($EnvironmentProfile -eq 'personal') {
            Write-Host 'Next: discover targets, review the sync preview, then apply with -Apply.'
        } else {
            Write-Host 'Corporate profile is source-only until approved account-specific Skillshare targets are configured; default harness targets are not discovered.'
        }
        exit 0
    }
}
Set-McpConfiguration

if ($EnvironmentProfile -eq 'personal') {
    Install-ChromeShim
    if ($SelectedTargets.Count -gt 0) {
        $TargetSelection = $SelectedTargets -join ','
        if ($Apply) {
            Write-Host "Adding only selected installed harness targets: $TargetSelection"
            Invoke-Skillshare init --discover --select $TargetSelection -g
        } else {
            Write-Host "Previewing selected harness targets only: $TargetSelection"
            Invoke-Skillshare init --discover --select $TargetSelection --dry-run -g
        }
    } else {
        Write-Host 'No supported installed harnesses detected; no targets will be added.'
    }
    if ($script:McpTargets.Count -gt 0) {
        if ($Apply) {
            Write-Host 'Writing the portable MCP connections into the detected clients.'
            try { Invoke-Skillshare sync mcp -g } catch { Write-Warning "MCP sync reported a problem: $_" }
        } else {
            Write-Host 'Previewing the portable MCP connections:'
            try { Invoke-Skillshare sync mcp --dry-run -g } catch { Write-Warning "MCP preview reported a problem: $_" }
        }
    }
} else {
    Write-Host 'Corporate profile: automatic target discovery is disabled. Only explicitly configured and reviewed harness-account targets can receive resources.'
}


function Register-SingleFileExtra {
    param([string]$Name, [string]$TargetFile, [string[]]$TargetDirs)
    if (-not $TargetDirs -or $TargetDirs.Count -eq 0) { return }
    $ExtraList = (Invoke-Skillshare extras list --no-tui -g 2>$null | Out-String)
    if ($ExtraList -match "(?m)^$Name\s") {
        foreach ($TargetDir in $TargetDirs) {
            $DisplayPath = $TargetDir.Replace($HOME, '~')
            if ($ExtraList -notlike "*$DisplayPath*") {
                if ($Apply) {
                    Invoke-Skillshare extras $Name --add-target $TargetDir --as $TargetFile --mode append -g
                } else {
                    Write-Host "Would add append-only steering target: $TargetDir/$TargetFile"
                }
            }
        }
        return
    }
    if (-not $Apply) {
        Write-Host "Would register append-only shared steering extra $Name for $($TargetDirs.Count) target(s)."
        return
    }
    $ExtraArgs = @('extras', 'init', $Name, '--source', (Join-Path $Root 'extras/shared-steering'), '--file', 'AGENTS.md', '--as', $TargetFile, '--mode', 'append', '--no-tui', '-g')
    foreach ($TargetDir in $TargetDirs) { $ExtraArgs += @('--target', $TargetDir) }
    Invoke-Skillshare @ExtraArgs
}

if ($EnvironmentProfile -eq 'personal') {
    $AgentInstructionDirs = @()
    if ($SelectedTargets -contains 'omp') { $AgentInstructionDirs += $(if ($env:PI_CODING_AGENT_DIR) { $env:PI_CODING_AGENT_DIR } else { Join-Path $HOME '.omp/agent' }) }
    if ($SelectedTargets -contains 'opencode') { $AgentInstructionDirs += $(if ($env:OPENCODE_CONFIG_DIR) { $env:OPENCODE_CONFIG_DIR } else { Join-Path $HOME '.config/opencode' }) }
    if ($SelectedTargets -contains 'grok') { $AgentInstructionDirs += $(if ($env:GROK_HOME) { $env:GROK_HOME } else { Join-Path $HOME '.grok' }) }
    if ($SelectedTargets -contains 'kiro') { $AgentInstructionDirs += Join-Path $HOME '.kiro/steering' }
    if ($CodexFound) { $AgentInstructionDirs += $(if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME '.codex' }) }
    if (($SelectedTargets -contains 'cline') -or ($SelectedTargets -contains 'warp')) { $AgentInstructionDirs += Join-Path $HOME '.agents' }
    Register-SingleFileExtra 'shared-steering-agents' 'AGENTS.md' $AgentInstructionDirs

    $GeminiInstructionDirs = @()
    if (($SelectedTargets -contains 'gemini') -or ($SelectedTargets -contains 'antigravity') -or ($SelectedTargets -contains 'antigravity-cli')) { $GeminiInstructionDirs += Join-Path $HOME '.gemini' }
    Register-SingleFileExtra 'shared-steering-gemini' 'GEMINI.md' $GeminiInstructionDirs

    $CopilotInstructionDirs = @()
    if ($SelectedTargets -contains 'copilot') { $CopilotInstructionDirs += Join-Path $HOME '.copilot' }
    Register-SingleFileExtra 'shared-steering-copilot' 'copilot-instructions.md' $CopilotInstructionDirs

    $ClaudeInstructionDirs = @()
    if ($SelectedTargets -contains 'claude') { $ClaudeInstructionDirs += $(if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }) }
    Register-SingleFileExtra 'shared-steering-claude' 'CLAUDE.md' $ClaudeInstructionDirs
}
if (($EnvironmentProfile -eq 'personal') -and ($SelectedTargets -contains 'omp')) {
    $OmpRoot = if ($env:PI_CODING_AGENT_DIR) { $env:PI_CODING_AGENT_DIR } else { Join-Path $HOME '.omp/agent' }
    $OmpAgents = Join-Path $OmpRoot 'agents'
    $ExtraName = 'omp-personal-agents'
    $ExtraList = (Invoke-Skillshare extras list --no-tui -g 2>$null | Out-String)
    if ($ExtraList -notmatch "(?m)^$ExtraName\s") {
        if ($Apply) {
            Invoke-Skillshare extras init $ExtraName --source (Join-Path $Root 'extras/omp-agents') --target $OmpAgents `
                --include minimax-reviewer.md --include luna-reviewer.md --include deepseek-reviewer.md --include muse-reviewer.md --include deepseek-minimax-reviewer.md --include deepseek-opendesign-reviewer.md --include astra-reviewer.md --include kimi-reviewer.md --include prompt-refiner.md --no-tui -g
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
