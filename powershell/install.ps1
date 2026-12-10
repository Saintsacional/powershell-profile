# Install this profile for the current PowerShell edition/user.
$ErrorActionPreference = 'Stop'

if ($PSVersionTable.PSVersion.Major -lt 7) {
    throw 'Run this installer from PowerShell 7 (pwsh), not Windows PowerShell 5.1.'
}

$source = Join-Path $PSScriptRoot 'Microsoft.PowerShell_profile.ps1'
$destination = $PROFILE

if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
    throw "Profile source not found: $source"
}
if ([string]::IsNullOrWhiteSpace($destination)) {
    throw 'PowerShell did not provide a profile destination.'
}

$destinationDirectory = Split-Path -Parent $destination
New-Item -ItemType Directory -Force -Path $destinationDirectory | Out-Null

if (Test-Path -LiteralPath $destination -PathType Leaf) {
    $sourceHash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
    $destinationHash = (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash
    if ($sourceHash -eq $destinationHash) {
        Write-Host "PowerShell profile is already up to date: $destination" -ForegroundColor Yellow
        return
    }

    $backup = "$destination.$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
    if (Test-Path -LiteralPath $backup) {
        $backup = "$destination.$([guid]::NewGuid().ToString('N')).bak"
    }
    Copy-Item -LiteralPath $destination -Destination $backup
    Write-Host "Backed up existing profile to: $backup" -ForegroundColor DarkYellow
}

Copy-Item -LiteralPath $source -Destination $destination -Force
Write-Host "Installed PowerShell profile: $destination" -ForegroundColor Red
Write-Host 'Restart PowerShell 7 to load it.' -ForegroundColor DarkYellow
