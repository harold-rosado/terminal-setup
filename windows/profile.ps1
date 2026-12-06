# ============================================================================
#  terminal-setup - managed profile
#  Loaded by your PowerShell profile ($PROFILE). Do not edit it: it is replaced
#  when you reinstall. Type "terminal-setup" in the terminal to see the options.
# ============================================================================

$__tsHome = Join-Path $HOME '.terminal-setup'

# --- Active theme (change its colors with: terminal-setup config) ------------
$__tsTheme = 'minimal'
$__tsActive = Join-Path $__tsHome 'active-theme'
if (Test-Path $__tsActive) { $__tsTheme = ([IO.File]::ReadAllText($__tsActive)).Trim() }
$__tsConfig = Join-Path $__tsHome "themes\$__tsTheme.toml"
if (-not (Test-Path $__tsConfig)) { $__tsConfig = Join-Path $__tsHome 'themes\minimal.toml' }
$env:STARSHIP_CONFIG = $__tsConfig

# --- PSReadLine: suggestions from your history and better completion --------
$__psrl = Get-Module PSReadLine
if ($__psrl -and $__psrl.Version -ge [version]'2.2.0') {
    Set-PSReadLineOption -PredictionSource History
    Set-PSReadLineOption -PredictionViewStyle InlineView   # F2 switches to a list view
    Set-PSReadLineOption -HistorySearchCursorMovesToEnd
    Set-PSReadLineKeyHandler -Key Tab       -Function MenuComplete
    Set-PSReadLineKeyHandler -Key UpArrow   -Function HistorySearchBackward
    Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
}

# --- Colors in file listings (ls / dir) -------------------------------------------
# PowerShell 7.2+ shows folders as white text on a blue background. Use bold blue
# text instead, like Git Bash does. (Windows PowerShell 5.1 does not color listings.)
if ($PSStyle -and $PSStyle.FileInfo) {
    $PSStyle.FileInfo.Directory = "$([char]27)[1;34m"
}

# --- Prompt with Starship -------------------------------------------------------
if (Get-Command starship -ErrorAction SilentlyContinue) {
    Invoke-Expression (& starship init powershell)
}

# --- "terminal-setup" command ------------------------------------------------------
function terminal-setup {
    param([Parameter(Position = 0)][string]$Action)
    $h = Join-Path $HOME '.terminal-setup'
    switch ($Action) {
        'theme' { & (Join-Path $h 'theme.ps1'); break }
        { $_ -in 'config', 'colors' } {
            $file = $env:STARSHIP_CONFIG
            if (-not $file -or -not (Test-Path $file)) { $file = Join-Path $h 'themes\minimal.toml' }
            Write-Host ''
            Write-Host '  Change the colors at the top or turn on extras (Node.js, Python, time...)' -ForegroundColor Gray
            Write-Host '  at the end. Save the file and you will see it on the next command. File:' -ForegroundColor Gray
            Write-Host "  $file" -ForegroundColor Cyan
            Write-Host ''
            if (Get-Command code -ErrorAction SilentlyContinue) { code $file } else { notepad $file }
            break
        }
        'uninstall' { & (Join-Path $h 'uninstall.ps1'); break }
        default {
            Write-Host ''
            Write-Host '  terminal-setup' -ForegroundColor Cyan
            Write-Host '    terminal-setup theme       switch theme'
            Write-Host '    terminal-setup config      change colors and extras of the current theme'
            Write-Host '    terminal-setup uninstall   put the terminal back the way it was'
            Write-Host ''
        }
    }
}

Remove-Variable __tsHome, __tsTheme, __tsActive, __tsConfig, __psrl -ErrorAction SilentlyContinue
