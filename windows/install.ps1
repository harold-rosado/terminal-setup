<#
.SYNOPSIS
    Gets PowerShell, Git Bash and Windows Terminal ready for coding: Starship with
    the theme you choose, a Nerd Font, history-based suggestions and Windows
    Terminal configured.

.DESCRIPTION
    - Backs up every file before touching it, in ~\.terminal-setup\backups.
    - Records every change in ~\.terminal-setup\state.json so it can be undone.
    - Does not replace your profiles: it only adds a marked block that is removed cleanly.
    - Safe to run more than once.
    - All technical details are written to ~\.terminal-setup\logs.

.PARAMETER Theme
    minimal | colorful. Without it, a menu is shown.
.PARAMETER Yes
    Do not ask anything (uses the given theme or the one you already had).
.PARAMETER DryRun
    Only show what would be done, without changing anything.
.PARAMETER SkipPackages
    Do not install programs; only configure.
.PARAMETER Detailed
    Show all the technical details on screen.

.EXAMPLE
    .\install.ps1
    .\install.ps1 -Theme colorful -Yes
#>
[CmdletBinding()]
param(
    [string]$Theme,
    [switch]$Yes,
    [switch]$DryRun,
    [switch]$SkipPackages,
    [switch]$Detailed
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'lib.ps1')
$script:TsDetailed = [bool]$Detailed

if ($env:OS -ne 'Windows_NT') {
    Write-Host '  This installer is for Windows. On Mac/Linux use install.sh.' -ForegroundColor Red
    exit 1
}

$themesDir = Get-TsThemesDir $PSScriptRoot
$ctx       = Get-TsContext
$skipPkgs  = $SkipPackages -or $ctx.Sandbox
$state     = Get-TsState $ctx
$isUpdate  = [bool]$state
if (-not $state) { $state = New-TsState }

if ($Theme -and -not (Get-TsTheme $Theme)) {
    Write-TsErr "Unknown theme '$Theme'. Options: $(($script:TS_THEMES | ForEach-Object { $_.Id }) -join ', ')"
    exit 1
}

# --- Header ----------------------------------------------------------------------
Write-Host ''
Write-Host '  terminal-setup' -ForegroundColor Cyan -NoNewline
Write-Host '  ·  your terminal, ready for coding' -ForegroundColor DarkGray
if ($isUpdate) { Write-Host '  Already installed: your setup will be updated.' -ForegroundColor DarkGray }
if ($ctx.Sandbox) { Write-TsNote "SANDBOX MODE: everything happens inside $env:TERMINAL_SETUP_SANDBOX" 'Yellow' }

# ============================================================================
#  1. Theme
# ============================================================================
$interactive = -not $Yes -and -not $DryRun
$currentTheme = Get-TsActiveTheme $ctx $state
if ($Theme) { $chosenTheme = (Get-TsTheme $Theme).Id }
elseif ($interactive) {
    Write-Host ''
    Write-Host '  Choose a theme (you can change it later with "terminal-setup theme")'
    Write-Host ''
    $chosenTheme = Read-TsThemeChoice $currentTheme
} else { $chosenTheme = $currentTheme }

# ============================================================================
#  2. Checks (silent) and short summary
# ============================================================================
# Fresh PATH: finds programs installed after this terminal was opened
if (-not $ctx.Sandbox) { Update-TsPath }
$hasWinget   = [bool](Get-Command winget -ErrorAction SilentlyContinue)
$hasStarship = [bool](Get-Command starship -ErrorAction SilentlyContinue)
$hasFont     = Test-TsFontInstalled $ctx

$editionInfo = @()
foreach ($ed in $ctx.Editions) {
    $info = @{ Edition = $ed; Policy = $null }
    if (-not $ctx.Sandbox) { $info.Policy = Get-TsPolicy $ed }
    $editionInfo += $info
}

$needStarship = -not $skipPkgs -and -not $hasStarship -and $hasWinget
$needFont     = -not $skipPkgs -and -not $hasFont

$toInstall = @()
if ($needStarship) { $toInstall += 'Starship' }
if ($needFont)     { $toInstall += 'JetBrainsMono font' }
$toConfigure = @('PowerShell')
if ($ctx.GitBash) { $toConfigure += 'Git Bash' }
if ($ctx.WtSettings.Count -gt 0) { $toConfigure += 'Windows Terminal' }
$toConfigureText = $toConfigure[0]
if ($toConfigure.Count -gt 1) { $toConfigureText = ($toConfigure[0..($toConfigure.Count - 2)] -join ', ') + ' and ' + $toConfigure[-1] }

Write-Host ''
if ($toInstall.Count -gt 0) { Write-TsNote "Will install:   $($toInstall -join ', ')" 'White' }
Write-TsNote "Will set up:    $toConfigureText ($((Get-TsTheme $chosenTheme).Name) theme)" 'White'
if ($needStarship) { Write-TsNote 'Windows may ask you for administrator permission once.' 'DarkGray' }
if (-not $skipPkgs -and -not $hasStarship -and -not $hasWinget) {
    Write-TsNote 'winget is missing: install Starship from https://starship.rs and run this again.' 'Yellow'
}
foreach ($i in $editionInfo) {
    if ($i.Policy -and $i.Policy.Locked -and (Test-TsPolicyBlocksProfile $i.Policy.Effective)) {
        Write-TsNote "Your organization blocks scripts in $($i.Edition.Name): the theme will not show there." 'Yellow'
    }
}

# Technical details (only with -Detailed)
foreach ($i in $editionInfo) {
    if ($i.Policy -and (Test-TsPolicyBlocksProfile $i.Policy.Effective) -and -not $i.Policy.Locked) {
        Write-TsStep "$($i.Edition.Name): ExecutionPolicy $($i.Policy.Effective) -> $script:TS_POLICY (CurrentUser)"
    }
    Write-TsStep "Profile: $($i.Edition.Profile)"
}
if ($ctx.GitBash) { Write-TsStep "Git Bash: $($ctx.GitBash) -> $(Join-Path $ctx.BashHome '.bashrc')" }
foreach ($wt in $ctx.WtSettings) { Write-TsStep "Windows Terminal: $wt" }
Write-TsStep "Backups: $($ctx.BackupRoot)"

if ($DryRun) {
    Write-Host ''
    Write-TsNote 'Preview only: nothing was changed.' 'Green'
    exit 0
}
if (-not $Yes) {
    Write-Host ''
    $q = '  Install now?'; if ($isUpdate) { $q = '  Apply changes?' }
    if (-not (Read-TsYesNo $q $true)) { Write-TsNote 'Cancelled. Nothing was changed.' 'DarkGray'; exit 0 }
}
Write-Host ''

# ============================================================================
#  3. Apply (state is saved after every step so everything can be undone)
# ============================================================================
New-Item -ItemType Directory -Path $ctx.TsHome -Force | Out-Null
Start-TsLog $ctx 'install'
Write-TsLog "Theme: $chosenTheme | Install: $($toInstall -join ',') | Git Bash: $($ctx.GitBash)"

$stamp     = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupDir = Join-Path $ctx.BackupRoot $stamp
$manifest  = [ordered]@{}

try {
    # --- Own files in ~\.terminal-setup (silent) ----------------------------------
    foreach ($f in 'profile.ps1', 'lib.ps1', 'uninstall.ps1', 'theme.ps1') {
        $src = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot $f))
        $dest = [IO.Path]::GetFullPath((Join-Path $ctx.TsHome $f))
        if ($src -ine $dest) { Copy-Item $src $dest -Force }
        # If the repo was downloaded as a ZIP, Windows marks the files as "from the
        # internet" and the RemoteSigned policy would block the profile. Unblock them.
        Unblock-File -Path $dest -ErrorAction SilentlyContinue
    }
    $launcher = Join-Path $ctx.TsHome 'uninstall.cmd'
    Write-TsText $launcher (([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'uninstall-launcher.cmd')) -replace "`r?`n", "`r`n")) $false
    Copy-TsUnixFile (Join-Path $PSScriptRoot 'init.bash') (Join-Path $ctx.TsHome 'init.bash')

    # Leftovers from older versions (0.2): backed up, then removed
    foreach ($old in 'starship.toml', 'options.ps1', 'install.ps1') {
        $p = Join-Path $ctx.TsHome $old
        if (Test-Path $p) { [void](Backup-TsFile $ctx $p $backupDir $old); Remove-Item $p -Force }
    }
    foreach ($old in 'colorido', 'completo') {
        $p = Join-Path $ctx.TsHome "themes\$old.toml"
        if (Test-Path $p) { [void](Backup-TsFile $ctx $p (Join-Path $backupDir 'old-themes') "$old.toml"); Remove-Item $p -Force }
    }
    $oldOriginals = Join-Path $ctx.TsHome 'themes\originales'
    if (Test-Path $oldOriginals) { Remove-Item $oldOriginals -Recurse -Force }

    Install-TsThemeFiles $ctx $themesDir
    Set-TsActiveTheme $ctx $state $chosenTheme
    Save-TsState $ctx $state
    Write-TsOk "Files in $($ctx.TsHome)"

    # --- Starship -------------------------------------------------------------------
    if ($needStarship) {
        Start-TsTask 'Installing Starship'
        $code = Invoke-TsNative 'winget' @('install', '--id', 'Starship.Starship', '-e', '--source', 'winget',
            '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
        Update-TsPath
        if (Get-Command starship -ErrorAction SilentlyContinue) {
            $state.starship = $true; Save-TsState $ctx $state
            Complete-TsTask 'ok'
        } else {
            Complete-TsTask 'fail' 'failed (install it from starship.rs)'
            Write-TsLog "winget exited with code $code"
        }
    }

    # --- Font ---------------------------------------------------------------------
    if ($needFont) {
        Start-TsTask 'Installing font'
        if ($PSVersionTable.PSVersion.Major -lt 6) {
            [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        }
        $tmp = Join-Path ([IO.Path]::GetTempPath()) "terminal-setup-font-$stamp"
        New-Item -ItemType Directory -Path $tmp -Force | Out-Null
        New-Item -ItemType Directory -Path $ctx.FontDir -Force | Out-Null
        $regKey = 'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
        if (-not (Test-Path $regKey)) { New-Item -Path $regKey -Force | Out-Null }
        foreach ($style in $script:TS_FONT_FILES) {
            $name = "JetBrainsMonoNerdFont-$style.ttf"
            $download = Join-Path $tmp $name
            Write-TsLog "Downloading $($script:TS_FONT_URL -f $style)"
            Invoke-WebRequest -Uri ($script:TS_FONT_URL -f $style) -OutFile $download -UseBasicParsing
            $dest = Join-Path $ctx.FontDir $name
            Copy-Item $download $dest -Force
            $regName = Get-TsFontRegistryName $name
            New-ItemProperty -Path $regKey -Name $regName -Value $dest -PropertyType String -Force | Out-Null
            Register-TsFontFile $dest
            [void]$state.fontFiles.Add([ordered]@{ path = $dest; registryName = $regName })
            Save-TsState $ctx $state
        }
        Send-TsFontChange
        Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
        Complete-TsTask 'ok'
    }

    # --- PowerShell: execution policy and profiles ------------------------------------
    Start-TsTask 'Setting up PowerShell'
    $warnings = 0
    if (-not $ctx.Sandbox) {
        foreach ($i in $editionInfo) {
            if (-not $i.Policy -or -not (Test-TsPolicyBlocksProfile $i.Policy.Effective) -or $i.Policy.Locked) { continue }
            if (-not (Find-TsItem $state.executionPolicy 'edition' $i.Edition.Key)) {
                [void]$state.executionPolicy.Add([ordered]@{ edition = $i.Edition.Key; previous = $i.Policy.CurrentUser; set = $script:TS_POLICY })
                Save-TsState $ctx $state
            }
            [void](Invoke-TsEdition $i.Edition "Set-ExecutionPolicy -ExecutionPolicy $script:TS_POLICY -Scope CurrentUser -Force -ErrorAction SilentlyContinue")
            $now = Get-TsPolicy $i.Edition
            if ($now.Effective -eq $script:TS_POLICY) { Write-TsOk "$($i.Edition.Name): ExecutionPolicy CurrentUser = $script:TS_POLICY" }
            else { $warnings++; Write-TsWarn "$($i.Edition.Name): could not change the policy (still $($now.Effective))" }
        }
    }

    foreach ($ed in $ctx.Editions) {
        $backupName = "$($ed.Key)-Microsoft.PowerShell_profile.ps1"
        if (Test-Path $ed.Profile) {
            [void](Backup-TsFile $ctx $ed.Profile $backupDir $backupName)
            $manifest[$backupName] = $ed.Profile
        }
        if (-not (Find-TsItem $state.profiles 'path' $ed.Profile)) {
            $original = $null
            if (Test-Path $ed.Profile) { $original = Join-Path $backupDir $backupName }
            [void]$state.profiles.Add([ordered]@{ edition = $ed.Key; path = $ed.Profile; existed = [bool](Test-Path $ed.Profile); originalBackup = $original })
            Save-TsState $ctx $state
        }
        Set-TsProfileBlock $ed.Profile
        Write-TsOk "$($ed.Name): $($ed.Profile)"
    }
    if ($warnings -eq 0) { Complete-TsTask 'ok' } else { Complete-TsTask 'warn' }

    # --- Git Bash: ~/.bashrc (and ~/.bash_profile if needed) ----------------------------
    if ($ctx.GitBash) {
        Start-TsTask 'Setting up Git Bash'
        # Records a bash file before changing it (only the first time)
        $trackBashFile = {
            param([string]$Path)
            $name = 'gitbash-' + (Split-Path $Path -Leaf)
            if (Test-Path $Path) { [void](Backup-TsFile $ctx $Path $backupDir $name); $manifest[$name] = $Path }
            if (-not (Find-TsItem $state.profiles 'path' $Path)) {
                $original = $null
                if (Test-Path $Path) { $original = Join-Path $backupDir $name }
                [void]$state.profiles.Add([ordered]@{ edition = 'gitbash'; path = $Path; existed = [bool](Test-Path $Path); originalBackup = $original })
                Save-TsState $ctx $state
            }
        }

        $bashrc = Join-Path $ctx.BashHome '.bashrc'
        & $trackBashFile $bashrc
        Set-TsProfileBlock $bashrc (Get-TsBashBlock) "`n" $false
        Write-TsOk "Git Bash: $bashrc"

        # Git Bash opens a login shell, which reads ~/.bash_profile (not ~/.bashrc).
        $login = Get-TsBashLoginFile $ctx
        if (-not $login) {
            # Same thing Git Bash would create (avoids its "no ~/.bash_profile" warning)
            $login = Join-Path $ctx.BashHome '.bash_profile'
            & $trackBashFile $login
            Set-TsProfileBlock $login (Get-TsBashLoaderBlock) "`n" $false
            Write-TsOk "Git Bash: created $login (loads ~/.bashrc)"
        } elseif (-not (Test-TsProfileBlock $login) -and ([IO.File]::ReadAllText($login) -notmatch 'bashrc')) {
            # The login file does not load ~/.bashrc: add the block there too
            & $trackBashFile $login
            Set-TsProfileBlock $login (Get-TsBashBlock) "`n" $false
            Write-TsOk "Git Bash: $login"
        }
        Complete-TsTask 'ok'
    }

    # --- Windows Terminal -------------------------------------------------------------
    if ($ctx.WtSettings.Count -gt 0) {
        Start-TsTask 'Setting up Windows Terminal'
        $n = 0; $wtWarnings = 0
        foreach ($wtPath in $ctx.WtSettings) {
            $n++
            $backupName = "wt$n-settings.json"
            [void](Backup-TsFile $ctx $wtPath $backupDir $backupName)
            $manifest[$backupName] = $wtPath

            $entry = Find-TsItem $state.windowsTerminal 'path' $wtPath
            if (-not $entry) {
                $entry = [ordered]@{ path = $wtPath; originalBackup = (Join-Path $backupDir $backupName); changes = (New-Object System.Collections.ArrayList) }
                [void]$state.windowsTerminal.Add($entry)
            }

            try { $settings = Read-TsJson $wtPath }
            catch { $wtWarnings++; Write-TsWarn "Could not read $wtPath (skipped): $($_.Exception.Message)"; continue }

            $desired = @(
                @{ target = 'defaults'; key = 'font.face';         value = $script:TS_FONT_FACE }
                @{ target = 'defaults'; key = 'colorScheme';       value = $script:TS_SCHEME }
                @{ target = 'defaults'; key = 'startingDirectory'; value = '%USERPROFILE%' }
            )
            $defaultCmd = @{
                $script:TS_PWSH_GUID  = 'pwsh.exe'
                $script:TS_WINPS_GUID = '%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe'
            }
            foreach ($guid in $script:TS_PWSH_GUID, $script:TS_WINPS_GUID) {
                $profileObj = Get-TsWtTarget $settings $guid
                if (-not $profileObj) { continue }
                $recorded = $null
                foreach ($c in $entry.changes) { if ($c.target -eq $guid -and $c.key -eq 'commandline') { $recorded = $c } }
                $cur = Get-TsJsonProp $profileObj 'commandline'
                $base = $defaultCmd[$guid]
                if ($recorded -and $recorded.existed) { $base = $recorded.old }
                elseif (-not $recorded -and $cur.Exists -and $cur.Value) { $base = $cur.Value }
                if ($base -match '(?i)(^|\s)-nologo(\s|$)') { continue }
                $desired += @{ target = $guid; key = 'commandline'; value = "$base -NoLogo" }
            }

            foreach ($d in $desired) {
                $obj = Get-TsWtTarget $settings $d.target
                if (-not $obj) { continue }
                $cur = Get-TsJsonProp $obj $d.key
                $rec = $null
                foreach ($c in $entry.changes) { if ($c.target -eq $d.target -and $c.key -eq $d.key) { $rec = $c } }
                if (-not $rec) {
                    [void]$entry.changes.Add([ordered]@{ target = $d.target; key = $d.key; existed = $cur.Exists; old = $cur.Value; new = $d.value })
                } else {
                    $rec.new = $d.value
                }
                Set-TsJsonProp $obj $d.key $d.value
            }
            Save-TsJson $wtPath $settings
            Save-TsState $ctx $state
            Write-TsOk $wtPath
        }
        if ($wtWarnings -eq 0) { Complete-TsTask 'ok' } else { Complete-TsTask 'warn' }
    }

    if ($manifest.Count -gt 0) {
        Write-TsText (Join-Path $backupDir 'manifest.json') ($manifest | ConvertTo-Json) $false
    }
    Save-TsState $ctx $state
}
catch {
    Write-TsLog "ERROR: $($_.Exception.Message)`n$($_.ScriptStackTrace)"
    if ($script:TsTaskOpen) { Complete-TsTask 'fail' }
    Save-TsState $ctx $state
    Write-Host ''
    Write-TsErr "Something went wrong: $($_.Exception.Message)"
    Write-TsNote "Details: $script:TsLogFile" 'DarkGray'
    Write-TsNote 'To undo what was applied: uninstall.cmd' 'DarkGray'
    exit 1
}

# ============================================================================
#  4. Done
# ============================================================================
Write-Host ''
Write-TsNote 'Done! Close and reopen your terminal.' 'Green'
Write-Host ''
Write-TsNote 'Then, in the terminal:' 'Gray'
Write-TsNote '  terminal-setup theme       switch theme' 'DarkGray'
Write-TsNote '  terminal-setup config      change colors and extras' 'DarkGray'
Write-TsNote '  terminal-setup uninstall   put everything back the way it was' 'DarkGray'
Write-TsStep "Log: $script:TsLogFile"
Write-Host ''
