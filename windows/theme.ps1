<#
.SYNOPSIS
    Switches the prompt theme. Used as:  terminal-setup theme
.PARAMETER Theme
    minimal | colorful  (without it, a menu is shown)
.PARAMETER Reset
    Puts the chosen theme back to its original colors.
#>
[CmdletBinding()]
param([string]$Theme, [switch]$Reset)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib.ps1')

$ctx   = Get-TsContext
$state = Get-TsState $ctx
if (-not $state) {
    Write-Host '  terminal-setup is not installed. Run install.cmd first.' -ForegroundColor Yellow
    return
}
Start-TsLog $ctx 'theme'

if ($Theme -and -not (Get-TsTheme $Theme)) {
    Write-TsErr "There is no '$Theme' theme. Options: $(($script:TS_THEMES | ForEach-Object { $_.Id }) -join ', ')"
    return
}
if ($Theme) { $choice = (Get-TsTheme $Theme).Id }
else {
    Write-Host ''
    Write-Host '  Choose a theme'
    Write-Host ''
    $choice = Read-TsThemeChoice (Get-TsActiveTheme $ctx $state)
}

$reset = [bool]$Reset
if (-not $Reset -and -not $Theme -and (Test-TsThemeEdited $ctx $choice)) {
    Write-Host ''
    $reset = Read-TsYesNo '  This theme has your custom colors. Go back to the original colors?' $false
}
if ($reset) {
    $saved = Reset-TsTheme $ctx $choice
    if ($saved) { Write-TsNote "Your colors were saved in: $saved" 'DarkGray' }
}

Set-TsActiveTheme $ctx $state $choice
Save-TsState $ctx $state

Write-Host ''
Write-TsNote "Done: $((Get-TsTheme $choice).Name) theme. You will see it on the next command." 'Green'
Write-TsNote 'To change its colors: terminal-setup config' 'DarkGray'
Write-Host ''
