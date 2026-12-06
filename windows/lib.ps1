# ============================================================================
#  terminal-setup - shared functions for install.ps1, uninstall.ps1, theme.ps1
#  Works on Windows PowerShell 5.1 and PowerShell 7+.
# ============================================================================

$script:TS_VERSION     = '0.3.0'
$script:TS_BEGIN       = '# >>> terminal-setup >>>'
$script:TS_END         = '# <<< terminal-setup <<<'
$script:TS_FONT_FACE   = 'JetBrainsMono Nerd Font'
$script:TS_FONT_FILES  = @('Regular', 'Bold', 'Italic', 'BoldItalic')
$script:TS_FONT_URL    = 'https://raw.githubusercontent.com/ryanoasis/nerd-fonts/v3.5.1/patched-fonts/JetBrainsMono/Ligatures/JetBrainsMonoNerdFont-{0}.ttf'
$script:TS_SCHEME      = 'One Half Dark'
$script:TS_PWSH_GUID   = '{574e775e-4f2a-5b96-ac1e-a2962a402336}'
$script:TS_WINPS_GUID  = '{61c54bbd-c2c6-5271-96e7-009a87ff44bf}'
$script:TS_POLICY      = 'RemoteSigned'

# --- Themes ------------------------------------------------------------------
# Preview segments: T = text, F/B = fallback console colors, FH/BH = exact colors
# (hex, same as the theme files) used when the terminal supports them
$script:TS_THEMES = @(
    @{ Id = 'minimal'; Name = 'Minimal'; Preview = @(
        @{ T = 'user '; F = 'Gray'; FH = '#94a3b8' }, @{ T = 'api '; F = 'Cyan'; FH = '#7dd3fc' },
        @{ T = 'main '; F = 'Magenta'; FH = '#c4b5fd' }, @{ T = '@a1b2c3d '; F = 'Yellow'; FH = '#fde68a' },
        @{ T = '➜'; F = 'Green'; FH = '#34d399' }) }
    @{ Id = 'colorful'; Name = 'Colorful'; Preview = @(
        @{ T = ' user '; F = 'White'; B = 'DarkGray'; FH = '#f1f5f9'; BH = '#475569' }, @{ T = ' ' },
        @{ T = ' api '; F = 'Black'; B = 'Cyan'; FH = '#0f172a'; BH = '#7dd3fc' }, @{ T = ' ' },
        @{ T = ' main '; F = 'Black'; B = 'Magenta'; FH = '#0f172a'; BH = '#c4b5fd' }, @{ T = ' ' },
        @{ T = ' @a1b2c3d '; F = 'Black'; B = 'Yellow'; FH = '#0f172a'; BH = '#fde68a' },
        @{ T = ' ❯'; F = 'Green'; FH = '#34d399' }) }
)
# Theme names used by older versions
$script:TS_THEME_ALIASES = @{ colorido = 'colorful'; completo = 'minimal' }

# --- Output --------------------------------------------------------------------
# Normal mode: only what the user needs to see. -Detailed shows everything.
# Everything is always written to ~\.terminal-setup\logs in case something fails.
$script:TsDetailed = $false
$script:TsLogFile  = $null
$script:TsTaskOpen = $false

function Start-TsLog($Ctx, [string]$Name) {
    $dir = Join-Path $Ctx.TsHome 'logs'
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $script:TsLogFile = Join-Path $dir ("$Name-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
    Write-TsLog "terminal-setup $script:TS_VERSION | PowerShell $($PSVersionTable.PSVersion) | sandbox=$($Ctx.Sandbox)"
}

function Write-TsLog([string]$Text) {
    if (-not $script:TsLogFile) { return }
    try { Add-Content -LiteralPath $script:TsLogFile -Value ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $Text) -Encoding UTF8 } catch { }
}

function Close-TsTaskLine { if ($script:TsTaskOpen) { Write-Host ''; $script:TsTaskOpen = $false } }

# Technical detail: goes to the log, shown on screen only with -Detailed
function Write-TsTitle([string]$Text) { Write-TsLog "== $Text"; if ($script:TsDetailed) { Close-TsTaskLine; Write-Host ''; Write-Host "== $Text ==" -ForegroundColor Cyan } }
function Write-TsStep([string]$Text)  { Write-TsLog "-> $Text"; if ($script:TsDetailed) { Close-TsTaskLine; Write-Host "  -> $Text" } }
function Write-TsOk([string]$Text)    { Write-TsLog "OK $Text"; if ($script:TsDetailed) { Close-TsTaskLine; Write-Host "  [OK] $Text" -ForegroundColor Green } }
function Write-TsSkip([string]$Text)  { Write-TsLog "-- $Text"; if ($script:TsDetailed) { Close-TsTaskLine; Write-Host "  [--] $Text" -ForegroundColor DarkGray } }
function Write-TsWarn([string]$Text)  { Write-TsLog "!! $Text"; if ($script:TsDetailed) { Close-TsTaskLine; Write-Host "  [!] $Text" -ForegroundColor Yellow } }
# Always visible
function Write-TsErr([string]$Text)   { Write-TsLog "XX $Text"; Close-TsTaskLine; Write-Host "  $Text" -ForegroundColor Red }
function Write-TsNote([string]$Text, [string]$Color = 'Gray') { Write-TsLog $Text; Close-TsTaskLine; Write-Host "  $Text" -ForegroundColor $Color }

# "  Installing Starship ............ done"
function Start-TsTask([string]$Label) {
    Write-TsLog "== $Label"
    Close-TsTaskLine
    if ($script:TsDetailed) { Write-Host ''; Write-Host "== $Label ==" -ForegroundColor Cyan; return }
    Write-Host ('  ' + ($Label + ' ').PadRight(34, '.') + ' ') -NoNewline
    $script:TsTaskOpen = $true
}

function Complete-TsTask([string]$Status = 'ok', [string]$Text) {
    $colors = @{ ok = 'Green'; skip = 'DarkGray'; warn = 'Yellow'; fail = 'Red' }
    if (-not $Text) { $Text = @{ ok = 'done'; skip = 'already done'; warn = 'with warnings'; fail = 'failed' }[$Status] }
    Write-TsLog "=> $Status $Text"
    if ($script:TsDetailed) { Close-TsTaskLine; Write-Host "  => $Text" -ForegroundColor $colors[$Status]; return }
    if (-not $script:TsTaskOpen) { Write-Host '  ' -NoNewline }
    Write-Host $Text -ForegroundColor $colors[$Status]
    $script:TsTaskOpen = $false
}

# Runs an external program (winget...) and saves its output to the log
function Invoke-TsNative([string]$Exe, [string[]]$Arguments) {
    Write-TsLog "$ $Exe $($Arguments -join ' ')"
    $out = & $Exe @Arguments 2>&1
    $code = $LASTEXITCODE
    foreach ($line in @($out)) { $l = "$line".Trim(); if ($l -and $l -notmatch '^[\s\-\\|/█▒]+$') { Write-TsLog "   $l" } }
    Write-TsLog "   (exit code $code)"
    if ($script:TsDetailed) { Close-TsTaskLine; $out | Out-Host }
    return $code
}

function Read-TsYesNo([string]$Question, [bool]$Default) {
    $hint = 'Y/n'; if (-not $Default) { $hint = 'y/N' }
    while ($true) {
        $answer = Read-Host "$Question [$hint]"
        if ([string]::IsNullOrWhiteSpace($answer)) { return $Default }
        switch -Regex ($answer.Trim()) {
            '^(y|yes)$' { return $true }
            '^(n|no)$'  { return $false }
        }
        Write-Host '     Please type Y (yes) or N (no).' -ForegroundColor DarkGray
    }
}

# --- Paths and context -----------------------------------------------------------
# When $env:TERMINAL_SETUP_SANDBOX points to a folder, everything happens inside it
# (no programs are installed and your system is not touched). Used for testing.
function Get-TsContext {
    $sandbox = $env:TERMINAL_SETUP_SANDBOX
    $ctx = [ordered]@{ Sandbox = [bool]$sandbox }

    if ($sandbox) {
        $ctx.Home      = Join-Path $sandbox 'home'
        $ctx.Documents = Join-Path $ctx.Home 'Documents'
        $ctx.FontDir   = Join-Path $sandbox 'fonts'
        $ctx.BashHome  = $ctx.Home
        $pwshExe       = 'pwsh.exe'
        $winPsExe      = 'powershell.exe'
        $bashExe       = 'bash.exe'
        $wt            = @(Get-ChildItem (Join-Path $sandbox 'wt\*\settings.json') -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
    } else {
        $ctx.Home      = [Environment]::GetFolderPath('UserProfile')
        $ctx.Documents = [Environment]::GetFolderPath('MyDocuments')
        $ctx.FontDir   = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
        $ctx.BashHome  = $ctx.Home; if ($env:HOME) { $ctx.BashHome = $env:HOME }   # Git Bash uses %HOME% if it is set
        $pwshCmd       = Get-Command pwsh.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        $pwshExe       = $null; if ($pwshCmd) { $pwshExe = $pwshCmd.Source }
        $winPsExe      = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $bashExe       = Find-TsGitBash
        $wt = @()
        $wt += @(Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal*\LocalState\settings.json') -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
        $unpackaged = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\settings.json'
        if (Test-Path $unpackaged) { $wt += $unpackaged }
    }

    $ctx.TsHome     = Join-Path $ctx.Home '.terminal-setup'
    $ctx.StateFile  = Join-Path $ctx.TsHome 'state.json'
    $ctx.BackupRoot = Join-Path $ctx.TsHome 'backups'
    $ctx.WtSettings = $wt
    $ctx.GitBash    = $bashExe

    $editions = @()
    if ($pwshExe) {
        $editions += [ordered]@{ Key = 'pwsh'; Name = 'PowerShell 7'; Exe = $pwshExe
            Profile = Join-Path $ctx.Documents 'PowerShell\Microsoft.PowerShell_profile.ps1' }
    }
    $editions += [ordered]@{ Key = 'powershell'; Name = 'Windows PowerShell 5.1'; Exe = $winPsExe
        Profile = Join-Path $ctx.Documents 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1' }
    $ctx.Editions = $editions
    return $ctx
}

function Find-TsGitBash {
    $candidates = @()
    $git = Get-Command git.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($git) {
        $dir = Split-Path $git.Source -Parent           # ...\Git\cmd  or  ...\Git\mingw64\bin
        for ($i = 0; $i -lt 3; $i++) { $dir = Split-Path $dir -Parent; if ($dir) { $candidates += Join-Path $dir 'bin\bash.exe' } }
    }
    $candidates += Join-Path $env:ProgramFiles 'Git\bin\bash.exe'
    $candidates += Join-Path $env:LOCALAPPDATA 'Programs\Git\bin\bash.exe'
    foreach ($c in $candidates) { if ($c -and (Test-Path $c)) { return $c } }
    return $null
}

# Runs a command in another PowerShell edition (pwsh / powershell) without a profile.
function Invoke-TsEdition($Edition, [string]$Command) {
    $saved = $env:PSExecutionPolicyPreference
    $env:PSExecutionPolicyPreference = $null   # let the child see its real policy
    try {
        $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Command))
        & $Edition.Exe -NoLogo -NoProfile -NonInteractive -EncodedCommand $encoded 2>&1 | ForEach-Object { "$_" }
    } finally {
        $env:PSExecutionPolicyPreference = $saved
    }
}

function Update-TsPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user    = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = "$machine;$user"
}

# --- Text files (keeping the BOM as it was) ---------------------------------------
function Read-TsText([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    $bom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    return @{ Text = [IO.File]::ReadAllText($Path); Bom = $bom }
}

function Write-TsText([string]$Path, [string]$Text, [bool]$Bom) {
    $dir = Split-Path $Path -Parent
    if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [IO.File]::WriteAllText($Path, $Text, (New-Object Text.UTF8Encoding($Bom)))
}

# Copies a file for bash: LF line endings, no BOM (bash fails with CRLF)
function Copy-TsUnixFile([string]$Source, [string]$Dest) {
    $text = [IO.File]::ReadAllText($Source) -replace "`r`n", "`n"
    Write-TsText $Dest $text $false
}

# --- State (what the installer did, so it can be undone) ----------------------------
function ConvertTo-TsHashtable($Object) {
    if ($null -eq $Object) { return $null }
    if ($Object -is [System.Management.Automation.PSCustomObject]) {
        $h = [ordered]@{}
        foreach ($p in $Object.PSObject.Properties) { $h[$p.Name] = ConvertTo-TsHashtable $p.Value }
        return $h
    }
    if ($Object -is [System.Collections.IEnumerable] -and $Object -isnot [string] -and $Object -isnot [System.Collections.IDictionary]) {
        $list = New-Object System.Collections.ArrayList
        foreach ($item in $Object) { [void]$list.Add((ConvertTo-TsHashtable $item)) }
        return , $list
    }
    return $Object
}

function New-TsState {
    return [ordered]@{
        version         = $script:TS_VERSION
        installedAt     = (Get-Date).ToString('s')
        updatedAt       = (Get-Date).ToString('s')
        profiles        = (New-Object System.Collections.ArrayList)   # PowerShell profiles and Git Bash files
        windowsTerminal = (New-Object System.Collections.ArrayList)
        executionPolicy = (New-Object System.Collections.ArrayList)
        starship        = $false
        fontFiles       = (New-Object System.Collections.ArrayList)
        theme           = 'minimal'
        # Only filled by older versions (0.2), kept so they can still be uninstalled
        zoxide          = $false
        modules         = (New-Object System.Collections.ArrayList)
    }
}

function Get-TsState($Ctx) {
    if (-not (Test-Path $Ctx.StateFile)) { return $null }
    $raw = [IO.File]::ReadAllText($Ctx.StateFile)
    $state = ConvertTo-TsHashtable ($raw | ConvertFrom-Json)
    # State from older versions: add any missing keys
    $fresh = New-TsState
    foreach ($k in @($fresh.Keys)) { if (-not $state.Contains($k)) { $state[$k] = $fresh[$k] } }
    return $state
}

function Save-TsState($Ctx, $State) {
    $State.version = $script:TS_VERSION
    $State.updatedAt = (Get-Date).ToString('s')
    Write-TsText $Ctx.StateFile ($State | ConvertTo-Json -Depth 20) $false
}

function Find-TsItem($List, [string]$Key, $Value) {
    foreach ($item in $List) { if ($item[$Key] -eq $Value) { return $item } }
    return $null
}

function Backup-TsFile($Ctx, [string]$Path, [string]$BackupDir, [string]$Name) {
    if (-not (Test-Path $Path)) { return $null }
    if (-not (Test-Path $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }
    $dest = Join-Path $BackupDir $Name
    Copy-Item -LiteralPath $Path -Destination $dest -Force
    return $dest
}

# --- Marked block inside profiles (PowerShell and bash) -------------------------------
function Get-TsProfileBlock {
    return @(
        $script:TS_BEGIN
        '# Added by terminal-setup. To remove it: terminal-setup uninstall'
        '$__ts = Join-Path $HOME ''.terminal-setup\profile.ps1'''
        'if (Test-Path $__ts) { . $__ts }'
        'Remove-Variable __ts -ErrorAction SilentlyContinue'
        $script:TS_END
    ) -join "`r`n"
}

function Get-TsBashBlock {
    return @(
        $script:TS_BEGIN
        '# Added by terminal-setup. To remove it: terminal-setup uninstall'
        'if [ -f "$HOME/.terminal-setup/init.bash" ]; then . "$HOME/.terminal-setup/init.bash"; fi'
        $script:TS_END
    ) -join "`n"
}

# For a ~/.bash_profile created by terminal-setup: it does the same thing Git Bash
# would create on its own (load ~/.bashrc), so Git Bash does not show a warning.
function Get-TsBashLoaderBlock {
    return @(
        $script:TS_BEGIN
        '# Created by terminal-setup: loads ~/.bashrc (same as the Git Bash default)'
        'test -f ~/.profile && . ~/.profile'
        'test -f ~/.bashrc && . ~/.bashrc'
        $script:TS_END
    ) -join "`n"
}

function Get-TsBlockRegex {
    return '(?s)(\r?\n)?' + [regex]::Escape($script:TS_BEGIN) + '.*?' + [regex]::Escape($script:TS_END) + '(\r?\n)?'
}

function Test-TsProfileBlock([string]$Path) {
    if (-not (Test-Path $Path)) { return $false }
    return ([IO.File]::ReadAllText($Path) -match (Get-TsBlockRegex))
}

# Adds the block (or replaces it if it is already there). $NL = line ending, $Bom = UTF-8 BOM
function Set-TsProfileBlock([string]$Path, [string]$Block = (Get-TsProfileBlock), [string]$NL = "`r`n", [bool]$Bom = $true) {
    if (Test-Path $Path) {
        $file = Read-TsText $Path
        $text = $file.Text
        if ($text -match (Get-TsBlockRegex)) {
            # '$' is escaped as '$$' so .NET does not treat it as a substitution ($_ , $1...)
            $text = [regex]::Replace($text, (Get-TsBlockRegex), ("$NL$Block$NL").Replace('$', '$$'))
        } else {
            if ($text.Length -gt 0 -and -not $text.EndsWith("`n")) { $text += $NL }
            $text += "$NL$Block$NL"
        }
        Write-TsText $Path $text ($Bom -and ($file.Bom -or $text.Length -eq 0))
    } else {
        Write-TsText $Path "$Block$NL" $Bom
    }
}

# Returns $true if the file ended up empty (so it can be deleted).
function Remove-TsProfileBlock([string]$Path) {
    if (-not (Test-Path $Path)) { return $false }
    $file = Read-TsText $Path
    # The block was added as "<newline>block<newline>": remove all of it, including the newline before it
    $text = [regex]::Replace($file.Text, '(?s)(\r?\n)?' + [regex]::Escape($script:TS_BEGIN) + '.*?' + [regex]::Escape($script:TS_END) + '\r?\n?', '')
    Write-TsText $Path $text $file.Bom
    return [string]::IsNullOrWhiteSpace($text)
}

# --- JSON with comments (Windows Terminal settings.json) ------------------------------
function Remove-TsJsonComments([string]$Text) {
    $sb = New-Object System.Text.StringBuilder
    $i = 0; $n = $Text.Length; $inStr = $false
    while ($i -lt $n) {
        $c = $Text[$i]
        if ($inStr) {
            [void]$sb.Append($c)
            if ($c -eq [char]'\' -and $i + 1 -lt $n) { [void]$sb.Append($Text[$i + 1]); $i += 2; continue }
            if ($c -eq [char]'"') { $inStr = $false }
            $i++; continue
        }
        if ($c -eq [char]'"') { $inStr = $true; [void]$sb.Append($c); $i++; continue }
        if ($c -eq [char]'/' -and $i + 1 -lt $n -and $Text[$i + 1] -eq [char]'/') {
            while ($i -lt $n -and $Text[$i] -ne [char]"`n") { $i++ }
            continue
        }
        if ($c -eq [char]'/' -and $i + 1 -lt $n -and $Text[$i + 1] -eq [char]'*') {
            $i += 2
            while ($i + 1 -lt $n -and -not ($Text[$i] -eq [char]'*' -and $Text[$i + 1] -eq [char]'/')) { $i++ }
            $i += 2; continue
        }
        [void]$sb.Append($c); $i++
    }
    # Second pass: trailing commas before } or ]
    $t = $sb.ToString()
    $sb = New-Object System.Text.StringBuilder
    $i = 0; $n = $t.Length; $inStr = $false
    while ($i -lt $n) {
        $c = $t[$i]
        if ($inStr) {
            [void]$sb.Append($c)
            if ($c -eq [char]'\' -and $i + 1 -lt $n) { [void]$sb.Append($t[$i + 1]); $i += 2; continue }
            if ($c -eq [char]'"') { $inStr = $false }
            $i++; continue
        }
        if ($c -eq [char]'"') { $inStr = $true }
        if ($c -eq [char]',') {
            $j = $i + 1
            while ($j -lt $n -and [char]::IsWhiteSpace($t[$j])) { $j++ }
            if ($j -lt $n -and ($t[$j] -eq [char]'}' -or $t[$j] -eq [char]']')) { $i++; continue }
        }
        [void]$sb.Append($c); $i++
    }
    return $sb.ToString()
}

function Read-TsJson([string]$Path) {
    $text = Remove-TsJsonComments ([IO.File]::ReadAllText($Path))
    return ($text | ConvertFrom-Json)
}

function Save-TsJson([string]$Path, $Object) {
    if ($PSVersionTable.PSVersion.Major -lt 6) {
        # Avoids a PS 5.1 bug that serializes arrays as {"value":[...],"Count":n}
        Remove-TypeData System.Array -ErrorAction SilentlyContinue
    }
    Write-TsText $Path ($Object | ConvertTo-Json -Depth 64) $false
}

# Nested properties with a "a.b.c" key
function Get-TsJsonProp($Object, [string]$Key) {
    $cur = $Object
    foreach ($part in $Key.Split('.')) {
        if ($null -eq $cur -or $cur -isnot [System.Management.Automation.PSCustomObject]) { return @{ Exists = $false; Value = $null } }
        $prop = $cur.PSObject.Properties[$part]
        if (-not $prop) { return @{ Exists = $false; Value = $null } }
        $cur = $prop.Value
    }
    return @{ Exists = $true; Value = $cur }
}

function Set-TsJsonProp($Object, [string]$Key, $Value) {
    $parts = $Key.Split('.')
    $cur = $Object
    for ($i = 0; $i -lt $parts.Length - 1; $i++) {
        $prop = $cur.PSObject.Properties[$parts[$i]]
        if (-not $prop -or $prop.Value -isnot [System.Management.Automation.PSCustomObject]) {
            if ($prop) { $cur.PSObject.Properties.Remove($parts[$i]) }
            $cur | Add-Member -NotePropertyName $parts[$i] -NotePropertyValue ([pscustomobject]@{})
        }
        $cur = $cur.PSObject.Properties[$parts[$i]].Value
    }
    $leaf = $parts[-1]
    if ($cur.PSObject.Properties[$leaf]) { $cur.$leaf = $Value }
    else { $cur | Add-Member -NotePropertyName $leaf -NotePropertyValue $Value }
}

function Remove-TsJsonProp($Object, [string]$Key) {
    $parts = $Key.Split('.')
    $chain = @($Object)
    $cur = $Object
    for ($i = 0; $i -lt $parts.Length - 1; $i++) {
        $prop = $cur.PSObject.Properties[$parts[$i]]
        if (-not $prop) { return }
        $cur = $prop.Value
        $chain += $cur
    }
    $cur.PSObject.Properties.Remove($parts[-1])
    # Remove parent objects that ended up empty (e.g. "font": {})
    for ($i = $parts.Length - 2; $i -ge 0; $i--) {
        $child = $chain[$i + 1]
        if (@($child.PSObject.Properties).Count -eq 0) { $chain[$i].PSObject.Properties.Remove($parts[$i]) } else { break }
    }
}

# Finds the target object: "defaults" or a profile by guid
function Get-TsWtTarget($Settings, [string]$Target) {
    if ($Target -eq 'defaults') {
        if (-not $Settings.PSObject.Properties['profiles']) { return $null }
        $profiles = $Settings.profiles
        if ($profiles -isnot [System.Management.Automation.PSCustomObject]) { return $null }
        if (-not $profiles.PSObject.Properties['defaults']) {
            $profiles | Add-Member -NotePropertyName defaults -NotePropertyValue ([pscustomobject]@{})
        }
        return $profiles.defaults
    }
    $list = $null
    if ($Settings.profiles -is [System.Management.Automation.PSCustomObject]) { $list = $Settings.profiles.list }
    else { $list = $Settings.profiles }
    foreach ($p in @($list)) { if ($p.guid -eq $Target) { return $p } }
    return $null
}

# --- Font -------------------------------------------------------------------------
function Test-TsFontInstalled($Ctx) {
    if ($Ctx.Sandbox) { return [bool](Get-ChildItem (Join-Path $Ctx.FontDir 'JetBrainsMonoNerdFont-*.ttf') -ErrorAction SilentlyContinue) }
    foreach ($key in 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts', 'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts') {
        $props = Get-ItemProperty $key -ErrorAction SilentlyContinue
        if ($props) {
            foreach ($p in $props.PSObject.Properties) {
                if ($p.Name -like 'JetBrainsMono Nerd Font*' -or $p.Name -like 'JetBrainsMono NF*' -or "$($p.Value)" -like '*JetBrainsMonoNerdFont-*') { return $true }
            }
        }
    }
    foreach ($dir in (Join-Path $env:SystemRoot 'Fonts'), $Ctx.FontDir) {
        if (Get-ChildItem (Join-Path $dir 'JetBrainsMonoNerdFont-*.ttf') -ErrorAction SilentlyContinue) { return $true }
    }
    return $false
}

function Register-TsFontFile([string]$Path) {
    if (-not ('TerminalSetup.FontApi' -as [type])) {
        Add-Type -Namespace TerminalSetup -Name FontApi -MemberDefinition @'
[DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int AddFontResourceW(string file);
[DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern bool RemoveFontResourceW(string file);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern System.IntPtr SendMessageTimeoutW(System.IntPtr hWnd, uint msg, System.UIntPtr wParam, System.IntPtr lParam, uint flags, uint timeout, out System.UIntPtr result);
'@
    }
    [void][TerminalSetup.FontApi]::AddFontResourceW($Path)
}

function Unregister-TsFontFile([string]$Path) {
    if ('TerminalSetup.FontApi' -as [type]) { [void][TerminalSetup.FontApi]::RemoveFontResourceW($Path) }
}

function Send-TsFontChange {
    if ('TerminalSetup.FontApi' -as [type]) {
        $r = [UIntPtr]::Zero
        [void][TerminalSetup.FontApi]::SendMessageTimeoutW([IntPtr]0xffff, 0x001D, [UIntPtr]::Zero, [IntPtr]::Zero, 2, 1000, [ref]$r)
    }
}

function Get-TsFontRegistryName([string]$FileName) {
    # JetBrainsMonoNerdFont-BoldItalic.ttf -> JetBrainsMono Nerd Font Bold Italic (TrueType)
    $style = [IO.Path]::GetFileNameWithoutExtension($FileName).Split('-')[-1]
    $style = ($style -creplace '([a-z])([A-Z])', '$1 $2')
    return "$($script:TS_FONT_FACE) $style (TrueType)"
}

# --- Execution policy -------------------------------------------------------------
function Get-TsPolicy($Edition) {
    $out = Invoke-TsEdition $Edition 'Get-ExecutionPolicy -List | ForEach-Object { "{0}={1}" -f $_.Scope, $_.ExecutionPolicy }'
    $map = @{}
    foreach ($line in $out) { if ($line -match '^(\w+)=(\w+)$') { $map[$Matches[1]] = $Matches[2] } }
    $effective = 'Restricted'
    foreach ($scope in 'MachinePolicy', 'UserPolicy', 'CurrentUser', 'LocalMachine') {
        if ($map[$scope] -and $map[$scope] -ne 'Undefined') { $effective = $map[$scope]; break }
    }
    $locked = ($map['MachinePolicy'] -and $map['MachinePolicy'] -ne 'Undefined') -or ($map['UserPolicy'] -and $map['UserPolicy'] -ne 'Undefined')
    $currentUser = $map['CurrentUser']; if (-not $currentUser) { $currentUser = 'Undefined' }
    return @{ Effective = $effective; CurrentUser = $currentUser; Locked = [bool]$locked }
}

function Test-TsPolicyBlocksProfile([string]$Policy) {
    return @('Restricted', 'AllSigned', 'Undefined') -contains $Policy
}

function Test-TsModule($Edition, [string]$Name) {
    $out = Invoke-TsEdition $Edition "if (Get-Module -ListAvailable -Name '$Name') { 'YES' } else { 'NO' }"
    return (@($out) -contains 'YES')
}

# --- Themes -------------------------------------------------------------------------
# In the repo the themes live in ..\themes; in ~\.terminal-setup they live in .\themes
function Get-TsThemesDir([string]$ScriptRoot) {
    $local = Join-Path $ScriptRoot 'themes'
    if (Test-Path $local) { return $local }
    return (Join-Path (Split-Path $ScriptRoot -Parent) 'themes')
}

function Get-TsTheme([string]$Id) {
    if (-not $Id) { return $null }
    $Id = $Id.Trim().ToLower()
    if ($script:TS_THEME_ALIASES.ContainsKey($Id)) { $Id = $script:TS_THEME_ALIASES[$Id] }
    foreach ($t in $script:TS_THEMES) { if ($t.Id -eq $Id) { return $t } }
    return $null
}

# The active theme is stored in ~\.terminal-setup\active-theme (read by PowerShell and Git Bash)
function Get-TsActiveTheme($Ctx, $State) {
    $file = Join-Path $Ctx.TsHome 'active-theme'
    if (Test-Path $file) { $t = Get-TsTheme ([IO.File]::ReadAllText($file)); if ($t) { return $t.Id } }
    if ($State) { $t = Get-TsTheme $State.theme; if ($t) { return $t.Id } }
    return 'minimal'
}

function ConvertTo-TsAnsi([string]$Hex, [int]$Layer) {
    $r = [Convert]::ToInt32($Hex.Substring(1, 2), 16); $g = [Convert]::ToInt32($Hex.Substring(3, 2), 16); $b = [Convert]::ToInt32($Hex.Substring(5, 2), 16)
    "$([char]27)[$Layer;2;$r;$g;${b}m"
}

function Write-TsPreview($Theme, [int]$Indent) {
    $vt = $false
    try { $vt = [bool]$Host.UI.SupportsVirtualTerminal } catch { }
    foreach ($seg in $Theme.Preview) {
        if ($vt) {
            $code = ''
            if ($seg.FH) { $code += ConvertTo-TsAnsi $seg.FH 38 }
            if ($seg.BH) { $code += ConvertTo-TsAnsi $seg.BH 48 }
            Write-Host ($code + $seg.T + "$([char]27)[0m") -NoNewline
            continue
        }
        $params = @{ Object = $seg.T; NoNewline = $true }
        if ($seg.F) { $params.ForegroundColor = $seg.F }
        if ($seg.B) { $params.BackgroundColor = $seg.B }
        Write-Host @params
    }
    Write-Host ''
}
function Read-TsThemeChoice([string]$Current) {
    $default = 1
    for ($i = 0; $i -lt $script:TS_THEMES.Count; $i++) { if ($script:TS_THEMES[$i].Id -eq $Current) { $default = $i + 1 } }
    for ($i = 0; $i -lt $script:TS_THEMES.Count; $i++) {
        $t = $script:TS_THEMES[$i]
        Write-Host ('     {0}) {1,-10} ' -f ($i + 1), $t.Name) -NoNewline
        Write-TsPreview $t 19
    }
    Write-Host ''
    while ($true) {
        $answer = Read-Host "     Theme [$default]"
        if ([string]::IsNullOrWhiteSpace($answer)) { return $script:TS_THEMES[$default - 1].Id }
        $n = 0
        if ([int]::TryParse($answer.Trim(), [ref]$n) -and $n -ge 1 -and $n -le $script:TS_THEMES.Count) { return $script:TS_THEMES[$n - 1].Id }
        $byName = Get-TsTheme $answer
        if ($byName) { return $byName.Id }
    }
}

# Each theme has its own editable file in ~\.terminal-setup\themes\<theme>.toml
# and an untouched copy in ~\.terminal-setup\themes\originals\ so it can be reset.
# So if you change a theme's colors and switch to another theme, your changes are kept.
function Get-TsThemeFile($Ctx, [string]$Id) { return (Join-Path $Ctx.TsHome "themes\$Id.toml") }
function Get-TsThemeOriginal($Ctx, [string]$Id) { return (Join-Path $Ctx.TsHome "themes\originals\$Id.toml") }

function Install-TsThemeFiles($Ctx, [string]$ThemesDir) {
    $origDir = Join-Path $Ctx.TsHome 'themes\originals'
    if (-not (Test-Path $origDir)) { New-Item -ItemType Directory -Path $origDir -Force | Out-Null }
    foreach ($t in $script:TS_THEMES) {
        $src  = Join-Path $ThemesDir "$($t.Id).toml"
        $live = Get-TsThemeFile $Ctx $t.Id
        $orig = Get-TsThemeOriginal $Ctx $t.Id
        if (-not (Test-Path $src)) { throw "Theme '$($t.Id)' is missing from $ThemesDir" }
        if ([IO.Path]::GetFullPath($src) -ieq [IO.Path]::GetFullPath($live)) { continue }   # already in ~\.terminal-setup
        $userEdited = (Test-Path $live) -and (Test-Path $orig) -and ((Get-FileHash $live).Hash -ne (Get-FileHash $orig).Hash)
        Copy-TsUnixFile $src $orig
        if ($userEdited) { Write-TsSkip "Theme $($t.Id): your changes are kept" }
        else { Copy-TsUnixFile $src $live }
    }
}

function Test-TsThemeEdited($Ctx, [string]$Id) {
    $live = Get-TsThemeFile $Ctx $Id; $orig = Get-TsThemeOriginal $Ctx $Id
    if (-not (Test-Path $live) -or -not (Test-Path $orig)) { return $false }
    return ((Get-FileHash $live).Hash -ne (Get-FileHash $orig).Hash)
}

function Reset-TsTheme($Ctx, [string]$Id) {
    $live = Get-TsThemeFile $Ctx $Id
    $backupDir = Join-Path $Ctx.BackupRoot ('theme-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $saved = Backup-TsFile $Ctx $live $backupDir "$Id.toml"
    Copy-Item (Get-TsThemeOriginal $Ctx $Id) $live -Force
    return $saved
}

# Activates a theme: writes it to ~\.terminal-setup\active-theme (read when a terminal
# opens) and also applies it to the current terminal.
function Set-TsActiveTheme($Ctx, $State, [string]$Id) {
    Write-TsText (Join-Path $Ctx.TsHome 'active-theme') $Id $false
    $State.theme = $Id
    if (-not $Ctx.Sandbox) { $env:STARSHIP_CONFIG = Get-TsThemeFile $Ctx $Id }
}

# --- Git Bash -------------------------------------------------------------------------
# Bash reads the first one that exists of these at login (Git Bash opens a login shell)
function Get-TsBashLoginFile($Ctx) {
    foreach ($name in '.bash_profile', '.bash_login', '.profile') {
        $p = Join-Path $Ctx.BashHome $name
        if (Test-Path $p) { return $p }
    }
    return $null
}
