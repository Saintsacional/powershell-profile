# Git-aware PowerShell 7 profile
# Uses the git CLI; no modules required.

Set-Location -LiteralPath 'C:\workspace'

# PowerShell 7's native file-listing colors are blue/green by default. Change those
# accents to the prompt's red/orange Berserk palette. PowerShell 5.1 has no PSStyle.
$style = Get-Variable -Name PSStyle -ValueOnly -ErrorAction SilentlyContinue
if ($style) {
    $orange = $style.Foreground.FromRgb(255, 165, 0)
    $style.FileInfo.Directory = $style.Foreground.Red
    $style.FileInfo.SymbolicLink = $style.Foreground.BrightRed
    $style.FileInfo.Executable = $style.Foreground.Red
    $style.Formatting.TableHeader = $orange
    $style.Formatting.CustomTableHeaderLabel = $orange
}

$global:GitPromptShowSubmodules = $true

function Get-GitSnapshot {
    param([string]$Path = (Get-Location).Path)

    $root = git -C $Path rev-parse --show-toplevel 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $root) { return $null }
    $root = ($root | Select-Object -First 1).Trim()

    $branch = git -C $root symbolic-ref --quiet --short HEAD 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $branch) {
        $branch = 'detached@' + (git -C $root rev-parse --short HEAD 2>$null | Select-Object -First 1)
    }
    $branch = ([string]$branch).Trim()

    $status = @(git -C $root status --porcelain=v1 --untracked-files=all 2>$null)
    $staged = 0; $changed = 0; $untracked = 0; $conflicts = 0
    foreach ($line in $status) {
        if ($line.Length -lt 2) { continue }
        $code = $line.Substring(0, 2)
        if ($code -eq '??') { $untracked++; continue }
        if ($code.Contains('U') -or $code -eq 'AA' -or $code -eq 'DD') { $conflicts++; continue }
        if ($code[0] -ne ' ') { $staged++ }
        if ($code[1] -ne ' ') { $changed++ }
    }

    $ahead = 0; $behind = 0
    $upstream = git -C $root rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>$null
    if ($LASTEXITCODE -eq 0 -and $upstream) {
        $divergence = git -C $root rev-list --left-right --count 'HEAD...@{upstream}' 2>$null
        if ($LASTEXITCODE -eq 0 -and $divergence) {
            $parts = ([string]($divergence | Select-Object -First 1)).Trim() -split '\s+'
            if ($parts.Count -ge 2) { $ahead = [int]$parts[0]; $behind = [int]$parts[1] }
        }
        $upstream = ([string]($upstream | Select-Object -First 1)).Trim()
    } else { $upstream = $null }

    $submodules = @()
    if ($global:GitPromptShowSubmodules) {
        $subStatus = @(git -C $root submodule status --recursive 2>$null)
        foreach ($entry in $subStatus) {
            if ($entry -notmatch '^([ +-U])([0-9a-fA-F]+)\s+(.+)$') { continue }
            $marker = $matches[1]
            $subPath = ($matches[3] -replace '\s+\(.*\)$', '').Trim()
            $fullPath = Join-Path $root $subPath
            if (-not (Test-Path (Join-Path $fullPath '.git'))) {
                # A submodule's .git may be a file, or absent when uninitialized.
                if ($marker -eq '-') {
                    $submodules += [pscustomobject]@{ Path = $subPath; Branch = 'uninitialized'; Marker = $marker; Dirty = $false }
                    continue
                }
            }
            $subBranch = git -C $fullPath symbolic-ref --quiet --short HEAD 2>$null
            if ($LASTEXITCODE -ne 0 -or -not $subBranch) {
                $subBranch = 'detached@' + (git -C $fullPath rev-parse --short HEAD 2>$null | Select-Object -First 1)
            }
            $subBranch = ([string]$subBranch).Trim()
            if (-not $subBranch -or $subBranch -eq 'detached@') { $subBranch = 'unavailable' }
            $subDirty = @(git -C $fullPath status --porcelain --untracked-files=normal 2>$null).Count -gt 0
            $submodules += [pscustomobject]@{ Path = $subPath; Branch = $subBranch; Marker = $marker; Dirty = $subDirty }
        }
    }

    return [pscustomobject]@{
        Root = $root; Branch = $branch; Staged = $staged; Changed = $changed
        Untracked = $untracked; Conflicts = $conflicts; Ahead = $ahead
        Behind = $behind; Upstream = $upstream; Submodules = $submodules
    }
}

function global:gs {
    $info = Get-GitSnapshot
    if (-not $info) { Write-Host 'Not inside a Git repository.' -ForegroundColor DarkGray; return }

    Write-Host "Repository : $($info.Root)" -ForegroundColor Red
    Write-Host "Branch     : $($info.Branch)" -ForegroundColor Yellow
    if ($info.Upstream) {
        Write-Host "Upstream   : $($info.Upstream)  (ahead $($info.Ahead), behind $($info.Behind))" -ForegroundColor DarkYellow
    } else { Write-Host 'Upstream   : none configured' -ForegroundColor DarkGray }
    Write-Host "Working tree: $($info.Staged) staged, $($info.Changed) modified, $($info.Untracked) untracked, $($info.Conflicts) conflicts"

    $rawStatus = git -C $info.Root status --short --branch
    if ($rawStatus) { $rawStatus | ForEach-Object { Write-Host "  $_" } }

    if ($info.Submodules.Count -gt 0) {
        Write-Host 'Submodules:' -ForegroundColor Red
        foreach ($sub in $info.Submodules) {
            $label = "$($sub.Path) [$($sub.Branch)]"
            if ($sub.Marker -eq '+') { $label += ' (commit differs from recorded gitlink)' }
            elseif ($sub.Marker -eq 'U') { $label += ' (merge conflict)' }
            if ($sub.Dirty) { $label += ' *dirty*' }
            $color = if ($sub.Marker -eq 'U' -or $sub.Dirty) { 'Red' } elseif ($sub.Marker -eq '+') { 'Yellow' } else { 'DarkYellow' }
            Write-Host "  $label" -ForegroundColor $color
        }
    } else { Write-Host 'Submodules : none' -ForegroundColor DarkGray }
}

function global:prompt {
    $path = (Get-Location).Path
    # Keep the interactive prompt cheap: don't scan untracked files, query
    # upstream history, or walk submodules here. Use `gs` for full detail.
    $root = git -C $path rev-parse --show-toplevel 2>$null
    if ($LASTEXITCODE -eq 0 -and $root) {
        $root = ([string]($root | Select-Object -First 1)).Trim()
        $gitStatus = @(git -C $root status --short --branch --untracked-files=no 2>$null)
        if ($LASTEXITCODE -ne 0) { $gitStatus = @() }
    } else { $gitStatus = @() }

    Write-Host "PS $path" -ForegroundColor DarkGray
    if ($gitStatus.Count -gt 0) {
        $repoName = Split-Path $root -Leaf
        $header = ([string]$gitStatus[0]) -replace '^##\s*', ''
        $branch = ($header -split '\.\.\.')[0] -replace '\s+\[.*\]$', ''
        if ($branch -match '^HEAD\s+\(no branch\)$') {
            $shortCommit = git -C $root rev-parse --short HEAD 2>$null
            if ($LASTEXITCODE -eq 0 -and $shortCommit) {
                $branch = 'detached@' + ([string]($shortCommit | Select-Object -First 1)).Trim()
            } else { $branch = 'detached' }
        }
        Write-Host '  ' -NoNewline
        Write-Host "[$repoName]" -NoNewline -ForegroundColor Red
        Write-Host "  $branch" -NoNewline -ForegroundColor Yellow

        $staged = 0; $changed = 0; $conflicts = 0
        foreach ($line in ($gitStatus | Select-Object -Skip 1)) {
            if ($line.Length -lt 2) { continue }
            $code = $line.Substring(0, 2)
            if ($code.Contains('U') -or $code -eq 'AA' -or $code -eq 'DD') { $conflicts++ }
            else {
                if ($code[0] -ne ' ') { $staged++ }
                if ($code[1] -ne ' ') { $changed++ }
            }
        }
        Write-Host '  |  ' -NoNewline -ForegroundColor DarkGray
        if ($staged -or $changed -or $conflicts) {
            $parts = @()
            if ($staged) { $parts += "+$staged staged" }
            if ($changed) { $parts += "~$changed modified" }
            if ($conflicts) { $parts += "!$conflicts conflicts" }
            Write-Host ($parts -join '  ') -NoNewline -ForegroundColor Red
        } else { Write-Host 'tracked clean' -NoNewline -ForegroundColor DarkYellow }

        if ($header -match '\[(ahead [^\]]+|behind [^\]]+)\]') {
            $divergence = $matches[1] -replace ',\s*', ' '
            Write-Host "  $divergence" -NoNewline -ForegroundColor DarkYellow
        }
        Write-Host ''
    }
    Write-Host '>' -NoNewline -ForegroundColor Red
    return ' '
}

Set-Alias -Name gst -Value gs -Scope Global
