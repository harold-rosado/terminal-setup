<#
.SYNOPSIS
    Undoes what terminal-setup did and puts your terminal back the way it was.
    Can also be run with:  terminal-setup uninstall

.DESCRIPTION
    By default it reverts ONLY what terminal-setup changed:
      - Removes the marked block from your PowerShell profiles and Git Bash files
        (the rest of those files stays as it is).
      - Sets every Windows Terminal setting that was changed back to its old value.
        If you changed that same setting by hand later, your change is kept.
      - Restores the execution policy.
    Before reverting, it saves a copy of how the files are right now.
    Installed programs stay, unless you choose to remove them.

.PARAMETER Yes
    Do not ask (and keep the programs, unless -RemovePrograms is used).
.PARAMETER RemovePrograms
    Also uninstall the programs that terminal-setup installed.
.PARAMETER RestoreBackup
    Restore the exact copies of your files from before the first install.
.PARAMETER Detailed
    Show all the technical details on screen.
#>
[CmdletBinding()]
param(
    [switch]$Yes,
    [switch]$RemovePrograms,
    [switch]$RestoreBackup,
    [switch]$Detailed
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
. (Join-Path $PSScriptRoot 'lib.ps1')
$script:TsDetailed = [bool]$Detailed

$ctx   = Get-TsContext
$state = Get-TsState $ctx

Write-Host ''
Write-Host '  terminal-setup' -ForegroundColor Cyan -NoNewline
Write-Host '  ·  undo changes' -ForegroundColor DarkGray
if ($ctx.Sandbox) { Write-TsNote "SANDBOX MODE: everything happens inside $env:TERMINAL_SETUP_SANDBOX" 'Yellow' }

$knownFiles = @($ctx.Editions | ForEach-Object { $_.Profile })
$knownFiles += Join-Path $ctx.BashHome '.bashrc'
$knownFiles += Join-Path $ctx.BashHome '.bash_profile'
$strayBlocks = @($knownFiles | Where-Object { Test-TsProfileBlock $_ })
if (-not $state -and $strayBlocks.Count -eq 0) {
    Write-Host ''
    Write-TsNote 'Nothing to undo: terminal-setup is not installed.' 'Green'
    Write-Host ''
    exit 0
}
if (-not $state) { $state = New-TsState }

# ============================================================================
#  What will be reverted (details only with -Detailed)
# ============================================================================
$files = @(@($state.profiles | ForEach-Object { $_.path }) + $strayBlocks | Select-Object -Unique)
foreach ($p in $files) { Write-TsStep "File: $p" }
foreach ($wt in $state.windowsTerminal) { Write-TsStep "Windows Terminal ($(@($wt.changes).Count) settings): $($wt.path)" }
foreach ($pol in $state.executionPolicy) { Write-TsStep "ExecutionPolicy ($($pol.edition)) -> $($pol.previous)" }

$programs = @()
if ($state.starship) { $programs += 'Starship' }
if ($state.zoxide)   { $programs += 'zoxide' }
if (@($state.fontFiles).Count -gt 0) { $programs += 'JetBrainsMono font' }
if (@($state.modules).Count -gt 0)   { $programs += 'icons' }

Write-Host ''
Write-TsNote 'Your terminal will go back to how it was before terminal-setup.' 'White'

$removePkgs = [bool]$RemovePrograms
if ($programs.Count -gt 0 -and -not $RemovePrograms -and -not $Yes) {
    Write-Host ''
    $removePkgs = Read-TsYesNo "  Also remove what was installed? ($($programs -join ', '))" $false
}
if (-not $Yes) {
    if (-not (Read-TsYesNo '  Continue?' $true)) { Write-TsNote 'Cancelled. Nothing was changed.' 'DarkGray'; exit 0 }
}
Write-Host ''

Start-TsLog $ctx 'uninstall'
Write-TsLog "RemovePrograms=$removePkgs RestoreBackup=$RestoreBackup"

# ============================================================================
#  Copy of how things are right now (just in case)
# ============================================================================
$stamp     = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupDir = Join-Path $ctx.BackupRoot "before-uninstall-$stamp"
$manifest  = [ordered]@{}
foreach ($p in $files) {
    $name = ($p -replace '[:\\/]', '_')
    if (Backup-TsFile $ctx $p $backupDir $name) { $manifest[$name] = $p }
}
$n = 0
foreach ($wt in $state.windowsTerminal) {
    $n++
    if (Backup-TsFile $ctx $wt.path $backupDir "wt$n-settings.json") { $manifest["wt$n-settings.json"] = $wt.path }
}
# Themes whose colors the user changed are saved before cleaning up
$keptThemes = @()
foreach ($t in $script:TS_THEMES) {
    if (Test-TsThemeEdited $ctx $t.Id) {
        if (Backup-TsFile $ctx (Get-TsThemeFile $ctx $t.Id) (Join-Path $backupDir 'themes') "$($t.Id).toml") { $keptThemes += $t.Name }
    }
}
if ($manifest.Count -gt 0) { Write-TsText (Join-Path $backupDir 'manifest.json') ($manifest | ConvertTo-Json) $false }

$problems = 0

# Removes the block from one file (or restores its original copy)
function Restore-TsFile([string]$Path) {
    $rec = Find-TsItem $state.profiles 'path' $Path
    if ($RestoreBackup -and $rec -and $rec.originalBackup -and (Test-Path $rec.originalBackup)) {
        Copy-Item $rec.originalBackup $Path -Force
        Write-TsOk "Restored $Path"
    } elseif ($RestoreBackup -and $rec -and -not $rec.existed -and (Test-Path $Path)) {
        Remove-Item $Path -Force
        Write-TsOk "Deleted $Path (it did not exist before)"
    } elseif (Test-Path $Path) {
        $empty = Remove-TsProfileBlock $Path
        if ($empty -and $rec -and -not $rec.existed) {
            Remove-Item $Path -Force
            Write-TsOk "Deleted $Path (it did not exist before)"
        } else {
            Write-TsOk "Block removed from $Path"
        }
    } else {
        Write-TsSkip "$Path no longer exists"
    }
}

$bashFiles = @($files | Where-Object { $r = Find-TsItem $state.profiles 'path' $_; ($r -and $r.edition -eq 'gitbash') -or (-not $r -and (Split-Path $_ -Leaf) -like '.bash*') })
$psFiles   = @($files | Where-Object { $bashFiles -notcontains $_ })

# ============================================================================
#  PowerShell: profiles and execution policy
# ============================================================================
Start-TsTask 'Restoring PowerShell'
$taskProblems = 0
foreach ($p in $psFiles) {
    try { Restore-TsFile $p } catch { $taskProblems++; Write-TsWarn "$p : $($_.Exception.Message)" }
}
if (-not $ctx.Sandbox) {
    foreach ($pol in $state.executionPolicy) {
        $ed = $ctx.Editions | Where-Object { $_.Key -eq $pol.edition } | Select-Object -First 1
        if (-not $ed) { continue }
        $now = Get-TsPolicy $ed
        if ($now.CurrentUser -ne $pol.set) { Write-TsSkip "$($ed.Name): policy changed by hand later; left as is"; continue }
        [void](Invoke-TsEdition $ed "Set-ExecutionPolicy -ExecutionPolicy $($pol.previous) -Scope CurrentUser -Force -ErrorAction SilentlyContinue")
        Write-TsOk "$($ed.Name): ExecutionPolicy CurrentUser = $($pol.previous)"
    }
}
$problems += $taskProblems
if ($taskProblems -eq 0) { Complete-TsTask 'ok' } else { Complete-TsTask 'warn' }

# ============================================================================
#  Git Bash
# ============================================================================
if ($bashFiles.Count -gt 0) {
    Start-TsTask 'Restoring Git Bash'
    $taskProblems = 0
    foreach ($p in $bashFiles) {
        try { Restore-TsFile $p } catch { $taskProblems++; Write-TsWarn "$p : $($_.Exception.Message)" }
    }
    $problems += $taskProblems
    if ($taskProblems -eq 0) { Complete-TsTask 'ok' } else { Complete-TsTask 'warn' }
}

# ============================================================================
#  Windows Terminal
# ============================================================================
if (@($state.windowsTerminal).Count -gt 0) {
    Start-TsTask 'Restoring Windows Terminal'
    $taskProblems = 0
    foreach ($wt in $state.windowsTerminal) {
        try {
            if (-not (Test-Path $wt.path)) { Write-TsSkip "$($wt.path) no longer exists"; continue }
            if ($RestoreBackup -and $wt.originalBackup -and (Test-Path $wt.originalBackup)) {
                Copy-Item $wt.originalBackup $wt.path -Force
                Write-TsOk "Restored $($wt.path)"
                continue
            }
            $settings = Read-TsJson $wt.path
            $changes = @($wt.changes)
            [array]::Reverse($changes)
            foreach ($c in $changes) {
                $obj = Get-TsWtTarget $settings $c.target
                if (-not $obj) { continue }
                $cur = Get-TsJsonProp $obj $c.key
                $label = "$($c.key)"; if ($c.target -ne 'defaults') { $label = "$($c.key) of profile $($obj.name)" }
                if (-not $cur.Exists -or "$($cur.Value)" -cne "$($c.new)") {
                    Write-TsSkip "$label was changed by hand later; left as is"
                    continue
                }
                if ($c.existed) { Set-TsJsonProp $obj $c.key $c.old } else { Remove-TsJsonProp $obj $c.key }
                Write-TsOk "$label reverted"
            }
            Save-TsJson $wt.path $settings
        } catch { $taskProblems++; Write-TsWarn "$($wt.path): $($_.Exception.Message)" }
    }
    $problems += $taskProblems
    if ($taskProblems -eq 0) { Complete-TsTask 'ok' } else { Complete-TsTask 'warn' }
}

# ============================================================================
#  Programs (optional) - checks that they were really removed
# ============================================================================
$leftovers = @()
if ($removePkgs -and $programs.Count -gt 0 -and -not $ctx.Sandbox) {
    Start-TsTask 'Removing programs'
    $wingetArgs = @('-e', '--source', 'winget', '--accept-source-agreements', '--disable-interactivity')
    if ($state.starship) {
        [void](Invoke-TsNative 'winget' (@('uninstall', '--id', 'Starship.Starship') + $wingetArgs))
        Update-TsPath
        if (Get-Command starship -ErrorAction SilentlyContinue) { $leftovers += 'Starship' } else { Write-TsOk 'Starship removed' }
    }
    if ($state.zoxide) {
        [void](Invoke-TsNative 'winget' (@('uninstall', '--id', 'ajeetdsouza.zoxide') + $wingetArgs))
        Update-TsPath
        if (Get-Command zoxide -ErrorAction SilentlyContinue) { $leftovers += 'zoxide' } else { Write-TsOk 'zoxide removed' }
    }
    if (@($state.fontFiles).Count -gt 0) {
        $regKey = 'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
        $fontLeft = $false
        foreach ($f in $state.fontFiles) {
            Remove-ItemProperty -Path $regKey -Name $f.registryName -ErrorAction SilentlyContinue
            Unregister-TsFontFile $f.path
            try { Remove-Item $f.path -Force -ErrorAction Stop }
            catch { $fontLeft = $true; Write-TsWarn "Could not delete $($f.path) (in use)" }
        }
        Send-TsFontChange
        if ($fontLeft) { $leftovers += 'font (it will be deleted after you restart your PC)' } else { Write-TsOk 'Font removed' }
    }
    foreach ($m in $state.modules) {
        $ed = $ctx.Editions | Where-Object { $_.Key -eq $m.edition } | Select-Object -First 1
        if (-not $ed) { continue }
        [void](Invoke-TsEdition $ed "Uninstall-Module -Name '$($m.name)' -AllVersions -Force -ErrorAction SilentlyContinue")
        if (Test-TsModule $ed $m.name) { $leftovers += "icons ($($ed.Name))" } else { Write-TsOk "$($m.name) removed from $($ed.Name)" }
    }
    if ($leftovers.Count -eq 0) { Complete-TsTask 'ok' }
    else { Complete-TsTask 'warn' "left: $($leftovers -join ', ')" }
}

# ============================================================================
#  Clean up ~\.terminal-setup (backups and logs stay)
# ============================================================================
if (Test-Path $ctx.TsHome) {
    Get-ChildItem $ctx.TsHome -Force | Where-Object { @('backups', 'logs') -notcontains $_.Name } |
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
if ($problems -gt 0) {
    Write-TsNote 'Finished, but something could not be fully reverted.' 'Yellow'
    Write-TsNote "Details: $script:TsLogFile" 'DarkGray'
} else {
    Write-TsNote 'Done! Your terminal is back the way it was. Close and reopen it.' 'Green'
}
if ($leftovers.Count -gt 0) {
    Write-TsNote "Could not remove: $($leftovers -join ', '). You can do it from Settings > Apps." 'Yellow'
    Write-TsNote "Details: $script:TsLogFile" 'DarkGray'
}
if ($keptThemes.Count -gt 0) {
    Write-TsNote "Your colors ($($keptThemes -join ', ')) were saved in: $(Join-Path $backupDir 'themes')" 'DarkGray'
}
Write-TsStep "Backups: $($ctx.BackupRoot)"
Write-Host ''
